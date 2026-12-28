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
import Want from '@ohos.app.ability.Want';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { BaseViewController } from '@ohos/frameworkcommon';
import { EventManager, EvtBus, viewMgrPolicy } from '@ohos/frameworkwrapper';
import { SysDialogZOrder } from '@ohos/systemdialog/src/main/ets/common/Constants';
import { DialogDataEvent, ISystemDialogData } from '@ohos/systemdialog/src/main/ets/common/DialogDataEvent';
import SystemDialogController from '@ohos/systemdialog/src/main/ets/controller/Controller';
import { SCBSceneSessionManager } from '@ohos/windowscene';
import { watchScenes } from './WatchSceneModel';

const TAG = 'WatchDialogs';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.SYS_UI, TAG);
/** A dialog that does not come up in this time is given up, so that it does not block the screen. */
const READY_MS = 5000;

/** One dialog that a system service asked for. Another process draws it. */
@Component
struct WatchDialog {
  item: ISystemDialogData = { id: '', connectId: '', want: {} };
  private timer: number = -1;

  aboutToAppear(): void {
    this.timer = setTimeout(() => {
      log.showWarn(`${this.item.want.abilityName} is not ready in time`);
      this.close();
    }, READY_MS);
  }

  aboutToDisappear(): void {
    clearTimeout(this.timer);
  }

  private close(): void {
    clearTimeout(this.timer);
    const controller = SystemDialogController.getInstance();
    controller.closeByConnectId(this.item.connectId, this.item.sysDialogZOrder ?? SysDialogZOrder.DEFAULT, true,
      this.item.want.abilityName);
    controller.requestDestroy();
  }

  build() {
    UIExtensionComponent(this.item.want as Want)
      .id(`watchDialog${this.item.id}`)
      .defaultFocus(true)
      .width('100%')
      .height('100%')
      .backgroundColor(Color.Transparent)
      .onRemoteReady(() => clearTimeout(this.timer))
      .onRelease(() => this.close())
      .onTerminated(() => this.close())
      .onResult(() => this.close())
      .onError((e) => {
        log.showError(`${this.item.want.abilityName} failed: ${e?.code} ${e?.message}`);
        this.close();
      })
  }
}

/** The layer of the system dialogs, below or above the lock screen. */
@Component
export struct WatchDialogs {
  persistentId: number = 0;
  upper: boolean = false;
  @State items: Array<ISystemDialogData> = [];
  private events: EventManager = EvtBus.createEventManager();
  private controller: BaseViewController | undefined = undefined;

  aboutToAppear(): void {
    const name: string = `${TAG}${this.upper ? 'Upper' : 'Default'}`;
    this.controller = new BaseViewController(name);
    viewMgrPolicy.registerViewController(name, this.controller);
    this.controller.updateId(this.persistentId);
    this.events.on(DialogDataEvent, (event: DialogDataEvent) => this.update(event));
    watchScenes.onHome.add(this.closeAll);
    // Until this is set the service refuses the dialogs.
    SystemDialogController.getInstance().setSysDialogStatus(true);
  }

  aboutToDisappear(): void {
    watchScenes.onHome.delete(this.closeAll);
    this.events.offAll();
  }

  /** The home key takes the user back to the face, also out of a dialog. */
  private closeAll = (): void => {
    if (this.items.length > 0) {
      SystemDialogController.getInstance().closeAll();
    }
  };

  private update(event: DialogDataEvent): void {
    const items: Array<ISystemDialogData> = this.upper ? event.upperList : event.defaultList;
    if (items.length === 0 && this.items.length === 0) {
      return;
    }
    this.items = [...items];
    const session = SCBSceneSessionManager.getInstance().getSystemSceneSessionWithId(this.persistentId);
    if (this.items.length > 0) {
      this.controller?.show();
      session?.setFocusable(true);
      SCBSceneSessionManager.getInstance().requestFocus(this.persistentId);
    } else {
      session?.setFocusable(false);
      this.controller?.hide();
    }
  }

  build() {
    Stack() {
      ForEach(this.items, (item: ISystemDialogData) => {
        WatchDialog({ item: item })
      }, (item: ISystemDialogData) => `${item.id}${item.timestamp}`)
    }
    .width('100%')
    .height('100%')
  }
}
