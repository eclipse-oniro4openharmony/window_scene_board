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
import inputConsumer from '@ohos.multimodalInput.inputConsumer';
import { KeyCode } from '@ohos.multimodalInput.keyCode';
import sceneSessionManager from '@ohos.sceneSessionManager';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { CallToState } from '@ohos/commonconstants';
import {
  ActiveReason,
  CommonResult,
  FocusChangeReason,
  GestureType,
  PcKeyType,
  SCBEventId,
  scbGestureManager,
  SCBRecoverManager,
  SCBSceneContainerSession,
  SCBSceneContainerSessionArray,
  SCBSceneInfo,
  SCBSceneMode,
  SCBSceneSession,
  SCBSceneSessionManager,
  SCBScreenProperty,
  ScenePanelState
} from '@ohos/windowscene';
import { WatchZIndex } from './WatchZIndex';

const TAG = 'WatchSceneModel';
const log = LogHelper.getLogHelper(LogDomain.WINDOW, TAG);
const STATE_KEY = 'scenePanelState';
/** How long a closed app stays in the tree so that it can fade out. */
export const CLOSE_MS = 250;

type SceneCallback = (persistentId?: number, containerId?: number) => void;
type StartCallback = (to: SCBSceneInfo | Array<SCBSceneInfo>, from?: SCBSceneInfo) => CommonResult;

/**
 * The app windows of a watch. One app is in front, full screen; the others wait behind it. Phones add split, floating
 * and rotated windows to this, which a watch has no use for.
 */
export class WatchSceneModel {
  readonly sessions: SCBSceneContainerSessionArray = new SCBSceneContainerSessionArray();
  private readonly noSessions: SCBSceneContainerSessionArray = new SCBSceneContainerSessionArray();
  /** Called for every press of the home key. */
  readonly onHome: Set<() => void> = new Set();
  /** The shell decides what the key does on the face. */
  onHomeKey: (appInFront: boolean) => void = () => {};
  private screen: SCBScreenProperty = new SCBScreenProperty();
  private manager: SCBSceneSessionManager = SCBSceneSessionManager.getInstance();
  private homeKey: inputConsumer.KeyOptions = {
    preKeys: [], finalKey: KeyCode.KEYCODE_HOME, isFinalKeyDown: true, finalKeyDownDuration: 0
  };

  init(screen: SCBScreenProperty): void {
    this.screen = screen;
    AppStorage.setOrCreate(STATE_KEY, ScenePanelState.HOME);
    this.registerLists();
    this.registerStart();
    this.registerStop();
    this.registerKeys();
    this.registerRecovery();
    this.manager.registerAppExitListener();
    // Last: the starts that came in before now are run from here.
    this.manager.registerGetScenePanelStateCallback(screen.screenId, WatchZIndex.SCENE_PANEL, () => this.state());
    this.manager.registerUpdateScenePanelStateCallback(screen.screenId, WatchZIndex.SCENE_PANEL,
      (state: ScenePanelState) => this.setState(state));
    this.manager.registerGetScenePanelStateCallback(screen.screenId, WatchZIndex.SPECIAL_SCENE_PANEL,
      () => ScenePanelState.HOME);
  }

  release(): void {
    inputConsumer.off('key', this.homeKey);
    scbGestureManager.unregisterPcKeyCallback(TAG);
  }

  private state(): ScenePanelState {
    return AppStorage.get<ScenePanelState>(STATE_KEY) ?? ScenePanelState.HOME;
  }

  private setState(state: ScenePanelState): void {
    log.showInfo(`panel state ${this.state()} -> ${state}`);
    AppStorage.setOrCreate(STATE_KEY, state);
  }

  private registerLists(): void {
    const id: number = this.screen.screenId;
    this.manager.registerGetContainerSessionListCallback(() => this.sessions, id);
    this.manager.registerGetContainerSessionListNotShowRecentCallback(() => this.noSessions, id);
    this.manager.registerGetFloatingSessionListCallback(() => this.noSessions);
    this.manager.registerGetSpecialContainerSessionListCallback(() => this.noSessions);
    this.manager.registerStartSceneWithRotationIfNeedCallback(() => {});
  }

  private registerStart(): void {
    const start: StartCallback = (to: SCBSceneInfo | Array<SCBSceneInfo>): CommonResult =>
      this.start(Array.isArray(to) ? to[to.length - 1] : to);
    [SCBEventId.START_SCENE_FROM_ICON, SCBEventId.START_SCENE_FROM_RECENT, SCBEventId.START_SCENE_FROM_OTHER,
      SCBEventId.START_SCENE_FROM_VIRTUAL, SCBEventId.START_SCENE_TRANSITION, SCBEventId.START_SCENE_FROM_NOTIFICATION,
      SCBEventId.BACK_SCENE_TRANSITION].forEach((event: SCBEventId) => {
      this.manager.on(event, this.screen.screenId, start);
    });
    this.manager.on(SCBEventId.START_SCENE_BYCALL, this.screen.screenId,
      (to: SCBSceneInfo | Array<SCBSceneInfo>, from?: SCBSceneInfo): CommonResult =>
      this.startByCall(Array.isArray(to) ? to[to.length - 1] : to));
  }

  private registerStop(): void {
    const on = (events: Array<SCBEventId>, callback: SceneCallback): void => {
      events.forEach((event: SCBEventId) => this.manager.on(event, this.screen.screenId, callback));
    };
    on([SCBEventId.TERMINATE_SCENE, SCBEventId.DESTROY_SCENE],
      (id?: number, containerId?: number) => this.close(this.find(id, containerId), false));
    on([SCBEventId.CLOSE_SCENE, SCBEventId.SESSION_EXCEPTION],
      (id?: number, containerId?: number) => this.close(this.find(id, containerId), true));
    on([SCBEventId.MINIMIZE_SCENE, SCBEventId.BACKGROUND_SCENE, SCBEventId.BACKGROUND_SCENE_FOR_DELEGATOR],
      (id?: number, containerId?: number) => this.minimize(this.find(id, containerId)));
    on([SCBEventId.MINIMIZE_ALL_SCENE], () => this.goHome());
    on([SCBEventId.SESSION_RAISE_TO_TOP, SCBEventId.ACTIVATE_SCENE], (id?: number, containerId?: number) => {
      const session: SCBSceneContainerSession | null = this.find(id, containerId);
      // Every tap in a window asks for this. Starting an app that is in front already would take its focus away.
      if (session !== null && session.containerId !== this.sessions.getTopActiveSession()?.containerId) {
        this.bringToFront(session, false);
      }
    });
    on([SCBEventId.EXIT_RECENT], () => {});
    this.manager.on(SCBEventId.ORIENTATION_CHANGE, this.screen.screenId, () => {});
  }

  private registerKeys(): void {
    try {
      inputConsumer.on('key', this.homeKey, () => {
        const appInFront: boolean = this.sessions.getTopActiveSession() !== null;
        this.onHome.forEach((callback: () => void) => callback());
        this.goHome();
        this.onHomeKey(appInFront);
      });
    } catch (e) {
      log.showError(`home key failed: ${e?.code} ${e?.message}`);
    }
    scbGestureManager.registerPcKeyCallback(TAG, (type: PcKeyType) => {
      if (type === PcKeyType.BACK) {
        this.back();
      }
    });
    scbGestureManager.registerGestureEvent(GestureType.BACK, TAG, () => this.back());
  }

  /** Lets the window in front handle "back"; an app without a page to go back to sends itself to the background. */
  back(): void {
    const front: SCBSceneContainerSession | null = this.sessions.getTopActiveSession();
    log.showInfo(`back, app in front: ${front?.getName()}`);
    if (this.manager.processSystemBackEvent(this.screen.screenId)) {
      return;
    }
    if (front !== null) {
      sceneSessionManager.processBackEvent();
    }
  }

  goHome(): void {
    const front: SCBSceneContainerSession | null = this.sessions.getTopActiveSession();
    if (front !== null) {
      front.requestBackground(false, true, true);
    }
    this.setState(ScenePanelState.HOME);
  }

  /** Shows an app that runs already. */
  open(container: SCBSceneContainerSession): void {
    this.bringToFront(container, false);
  }

  /** The apps that were used, the last one first. */
  recents(): Array<SCBSceneContainerSession> {
    return this.sessions.slice().reverse();
  }

  private find(persistentId?: number, containerId?: number): SCBSceneContainerSession | null {
    if (persistentId) {
      return this.sessions.findByPersistentId(persistentId, true);
    }
    return containerId ? this.sessions.findByContainerId(containerId) : null;
  }

  private create(info: SCBSceneInfo): SCBSceneSession | null {
    try {
      const native: sceneSessionManager.SceneSession | null = this.manager.requestSceneSession(info);
      if (native) {
        const session: SCBSceneSession = new SCBSceneSession(native, info);
        session.sessionData.isNewWant = false;
        return session;
      }
    } catch (e) {
      log.showError(`create ${info.bundleName} failed: ${e?.code} ${e?.message}`);
    }
    return null;
  }

  private request(info: SCBSceneInfo): SCBSceneSession | null {
    let session: SCBSceneSession | null = null;
    if (info.persistentId) {
      session = this.sessions.findByPersistentId(info.persistentId)?.primarySession ?? null;
    } else if (!info.callerPersistentId && !info.isNewInstance) {
      session = this.sessions.getSceneSessionTupleBySceneInfo(info, true)?.[0] ?? null;
      if (session !== null && info.want) {
        sceneSessionManager.updateSceneSessionWant({
          bundleName: session.sceneInfo.bundleName,
          moduleName: session.sceneInfo.moduleName,
          abilityName: session.sceneInfo.abilityName,
          appIndex: session.sceneInfo.appIndex,
          persistentId: session.sceneInfo.persistentId
        }, info.want, info.requestId);
      }
    }
    if (session !== null) {
      session.sceneInfo.requestId = info.requestId;
    } else {
      session = this.create(info);
    }
    if (session !== null && info.callerPersistentId !== session.session.persistentId) {
      session.sceneInfo.callerPersistentId = info.callerPersistentId ?? 0;
    }
    return session;
  }

  private containerOf(session: SCBSceneSession): SCBSceneContainerSession {
    const known: SCBSceneContainerSession | null = this.sessions.findByPersistentId(session.session.persistentId);
    if (known !== null) {
      return known;
    }
    const container: SCBSceneContainerSession = new SCBSceneContainerSession(session, this.screen);
    container.initAll();
    this.sessions.push(container);
    return container;
  }

  private start(info: SCBSceneInfo): CommonResult {
    log.showWarn(`start ${info?.bundleName}/${info?.abilityName} id ${info?.persistentId} ` +
      `caller ${info?.callerPersistentId}`);
    const session: SCBSceneSession | null = info ? this.request(info) : null;
    if (session === null) {
      return CommonResult.FAIL;
    }
    const container: SCBSceneContainerSession = this.containerOf(session);
    this.bringToFront(container, session.sessionData.isNewWant);
    session.sessionData.isNewWant = true;
    this.manager.updateFullSceneEnd(info.bundleName, info.abilityName);
    return CommonResult.SUCCESS;
  }

  /** An ability that another one calls into: it asks for a window in front, or to stay behind. */
  private startByCall(info: SCBSceneInfo): CommonResult {
    const session: SCBSceneSession | null = info ? this.request(info) : null;
    if (session === null) {
      return CommonResult.FAIL;
    }
    const container: SCBSceneContainerSession = this.containerOf(session);
    session.sessionData.isNewWant = true;
    if (info.callState === CallToState.FOREGROUND) {
      this.bringToFront(container, false, true);
    } else {
      container.requestActivationByCall(container.isActive);
    }
    return CommonResult.SUCCESS;
  }

  private bringToFront(container: SCBSceneContainerSession, isNewWant: boolean, byCall: boolean = false): void {
    const front: SCBSceneContainerSession | null = this.sessions.getTopActiveSession();
    const index: number = this.sessions.findIndexByContainerId(container.containerId);
    if (index !== -1 && index !== this.sessions.length - 1) {
      this.sessions.splice(index, 1);
      this.sessions.push(container);
    }
    if (byCall) {
      container.requestActivationByCall(true);
    } else {
      container.requestActivation(isNewWant);
    }
    if (front !== null && front.containerId !== container.containerId) {
      front.requestBackground();
    }
    this.setState(ScenePanelState.FULLSCENE);
    this.manager.refreshZOrder();
    this.manager.requestFocus(container.getPersistentId(), true, FocusChangeReason.MOVE_UP);
  }

  private callerOf(container: SCBSceneContainerSession): SCBSceneContainerSession | null {
    const id: number = container.primarySession?.sceneInfo.callerPersistentId ?? 0;
    return id > 0 && id !== container.getPersistentId() ? this.sessions.findByPersistentId(id) : null;
  }

  /** The app that started this one comes back, or else the face. */
  private leave(container: SCBSceneContainerSession): void {
    const caller: SCBSceneContainerSession | null = this.callerOf(container);
    if (caller !== null) {
      this.bringToFront(caller, false);
    } else {
      this.setState(ScenePanelState.HOME);
    }
    if (container.primarySession) {
      container.primarySession.sceneInfo.callerPersistentId = 0;
    }
  }

  private minimize(container: SCBSceneContainerSession | null): void {
    if (container === null || !container.isActive) {
      return;
    }
    log.showInfo(`minimize ${container.getName()}`);
    this.leave(container);
    if (container.isActive) {
      container.requestBackground();
    }
  }

  close(container: SCBSceneContainerSession | null, clearData: boolean): void {
    if (container === null) {
      return;
    }
    log.showInfo(`close ${container.getName()}`);
    if (container.isActive) {
      this.leave(container);
    }
    container.requestDestruction(true, clearData);
    setTimeout(() => {
      const index: number = this.sessions.findIndexByContainerId(container.containerId);
      if (index !== -1 && !container.isActive) {
        this.sessions.splice(index, 1);
        this.manager.refreshZOrder();
      }
    }, CLOSE_MS);
  }

  private recoveredFront: SCBSceneContainerSession | null = null;

  /** After a crash of this process the apps are still running: their windows are taken over again. */
  private registerRecovery(): void {
    this.manager.getScenePersistent().hasRecover = true;
    if (!SCBRecoverManager.getInstance().isAbnormalRecovery()) {
      // From here on the running apps are written down for the next recovery.
      this.manager.getScenePersistent().setRecoverFinished();
      return;
    }
    this.manager.registerRecoverSessionCallback((native: sceneSessionManager.SceneSession,
      info: sceneSessionManager.SceneRecoverInfo) => this.recover(native, info));
    SCBRecoverManager.getInstance().setOnRecoverFinishedCallback(() => {
      if (this.recoveredFront?.isActive) {
        this.manager.requestFocus(this.recoveredFront.getPersistentId(), true, FocusChangeReason.MOVE_UP);
      }
      this.recoveredFront = null;
      this.manager.refreshZOrder();
    });
  }

  private recover(native: sceneSessionManager.SceneSession, info: sceneSessionManager.SceneRecoverInfo): void {
    if (!native || !info) {
      return;
    }
    log.showWarn(`recover ${info.bundleName} state ${info.sessionState}`);
    const sceneInfo: SCBSceneInfo = new SCBSceneInfo(info.bundleName, info.moduleName, info.abilityName, info.appIndex,
      native.persistentId);
    sceneInfo.updateWindowModeAndSync(SCBSceneMode.FULLSCREEN);
    sceneInfo.supportWindowModes = info.supportWindowModes;
    const session: SCBSceneSession = new SCBSceneSession(native, sceneInfo);
    session.sessionData.sessionState = info.sessionState as sceneSessionManager.SessionState;
    const container: SCBSceneContainerSession = this.containerOf(session);
    if (info.sessionState === sceneSessionManager.SessionState.STATE_ACTIVE && this.recoveredFront === null) {
      // It is in front already. Without this reason the ability manager is asked to start it, refuses, and it is closed.
      container.requestActivation(false, ActiveReason.RECOVER);
      this.recoveredFront = container;
      this.setState(ScenePanelState.FULLSCENE);
    }
  }
}

export const watchScenes: WatchSceneModel = new WatchSceneModel();
