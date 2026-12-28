/*
 * Copyright (c) 2026 Eclipse Oniro for OpenHarmony contributors.
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
import ServiceExtensionAbility from '@ohos.app.ability.ServiceExtensionAbility';
import type { Configuration } from '@ohos.app.ability.Configuration';
import Want from '@ohos.app.ability.Want';
import commonEventManager from '@ohos.commonEventManager';
import rpc from '@ohos.rpc';
import sceneSessionManager from '@ohos.sceneSessionManager';
import SessionManagerService from '@ohos.sessionManagerService';
import systemParameter from '@ohos.systemParameterEnhance';
import util from '@ohos.util';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { BaseTask, TaskPool } from '@ohos/basicutils/src/main/ets/taskpool/TaskPool';
import { AccountMgr, CEManager, DebugCommandManager, GlobalContext, RdbStoreConfig, rdbStoreHelper } from '@ohos/frameworkwrapper';
import {
  SCBDeviceScreenConfig,
  scbEventExclusiveManager,
  scbGestureManager,
  SCBRecoverManager,
  SCBSceneSessionManager,
  SCBScreenSessionManager,
  sSCBOobeManager
} from '@ohos/windowscene';

const TAG = 'WatchMainAbility';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.SCB, TAG);
/** Set by the ability manager when SceneBoard is started again after a crash. */
const RECOVERY_PARAM = 'ohos.app.recovery';
const DEVICE_TYPE = 'wearable';
const DATABASE_WAIT_MS = 3000;

/** Starts the window manager side of SceneBoard and loads the watch interface. */
export default class MainAbility extends ServiceExtensionAbility {
  onCreate(want: Want): void {
    log.showWarn('onCreate');
    this.context.area = 0;
    globalThis.desktopContext = this.context;
    GlobalContext.getInstance().setObject('desktopContext', this.context);
    this.start(want).catch((e: Error) => {
      log.showError(`start failed: ${e?.message} ${e?.stack}`);
      this.setParameter('init.sceneboard.finish', 'false');
    });
  }

  private async start(want: Want): Promise<void> {
    const recovering: boolean = Boolean(want?.parameters?.[RECOVERY_PARAM]);
    this.initTaskPool();
    GlobalContext.setContext(this.context);
    await sSCBOobeManager.init(this.context);
    this.initSessions(recovering);
    // Tells the window manager which user is active and which apps come and go. Without the user
    // the ability manager gets no root session, and no app can be started from outside SceneBoard.
    AccountMgr.init();
    CEManager.init();

    AppStorage.setOrCreate('deviceType', DEVICE_TYPE);
    AppStorage.setOrCreate('device', DEVICE_TYPE);
    AppStorage.setOrCreate('hasVoiceCapability', false);
    AppStorage.setOrCreate('systemLanguage', this.context.config.language);
    AppStorage.setOrCreate('fontSizeScale', this.context.config.fontSizeScale || 1);

    // A start without the list of running apps beats no start.
    await Promise.race([this.initDatabase(),
      new Promise<void>((resolve) => setTimeout(resolve, DATABASE_WAIT_MS))]);

    if (recovering) {
      log.showWarn('recovering after a crash');
      SCBRecoverManager.getInstance().beginRecovering();
    }
    SCBDeviceScreenConfig.getInstance().loadDeviceScreenConfig();
    SCBSceneSessionManager.getInstance().loadContent('pages/EntryView', this.context);
    scbGestureManager.initGestureNavigationManager();
    scbEventExclusiveManager.initEventExclusiveManager();
    SCBSceneSessionManager.getInstance().initWithRenderServiceAdded();
    DebugCommandManager.getInstance().subscribe();
    this.reportStarted();
    log.showWarn('started');
  }

  /** Holds the list of running apps, which is read when this process starts again after a crash. */
  private async initDatabase(): Promise<void> {
    try {
      await rdbStoreHelper.initRdb(() => {
      });
      // The only table of the phone's launcher that a watch needs.
      await rdbStoreHelper.getRdbStore().executeSql(RdbStoreConfig.sessionPersistInfo.createTable);
    } catch (e) {
      log.showError(`database failed: ${e?.code} ${e?.message}`);
    }
  }

  private initSessions(recovering: boolean): void {
    const sessions: SCBSceneSessionManager = SCBSceneSessionManager.getInstance();
    sessions.init();
    sessions.setSupportFunctionType(
      sceneSessionManager.SupportFunctionType.ALLOW_KEYBOARD_WILL_ANIMATION_NOTIFICATION);
    sessions.supportFollowParentWindowLayout();
    sessions.supportSnapshotAllSessionStatus();
    sessions.supportPreloadStartingWindow();
    sessions.supportZLevel();
    sessions.supportCreateFloatWindow();
    if (recovering) {
      sessions.isAbnormalRecovery = true;
    }
    SessionManagerService.initSessionManagerService();
    SCBScreenSessionManager.getInstance().init();
  }

  private initTaskPool(): void {
    this.context.resourceManager.getRawFileContent('basicutils_taskpool.json').then((value: Uint8Array) => {
      const tasks = JSON.parse(new util.TextDecoder('utf-8').decodeToString(value)) as Array<BaseTask>;
      tasks.forEach((task: BaseTask) => {
        TaskPool.config.set(task.taskType, task);
      });
    }).catch((e: Error) => {
      log.showError(`task pool config failed: ${e?.message}`);
    });
  }

  private reportStarted(): void {
    this.setParameter('init.sceneboard.finish', 'true');
    // The shutdown dialog then asks this process for the restart and power off page.
    this.setParameter('systemui.poweroff.verify', 'true');
    commonEventManager.publish('initSceneBoard_event', { isSticky: true }, (err) => {
      if (err?.code) {
        log.showWarn(`publish started failed: ${err.code}`);
      }
    });
  }

  private setParameter(name: string, value: string): void {
    try {
      systemParameter.setSync(name, value);
    } catch (e) {
      log.showError(`set ${name} failed: ${e?.code}`);
    }
  }

  onConfigurationUpdated(config: Configuration): void {
    AppStorage.setOrCreate('currColorMode', config.colorMode);
    AppStorage.setOrCreate('fontSizeScale', config.fontSizeScale || 1);
    AppStorage.setOrCreate('systemLanguage', config.language);
  }

  onConnect(want: Want): rpc.RemoteObject {
    log.showInfo(`onConnect ${want?.bundleName}`);
    return new rpc.RemoteObject('WatchSceneBoard');
  }

  onDestroy(): void {
    scbGestureManager.destroyGestureNavigationManager();
  }
}
