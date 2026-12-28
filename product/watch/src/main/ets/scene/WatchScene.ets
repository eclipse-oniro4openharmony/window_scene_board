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
import sceneSessionManager from '@ohos.sceneSessionManager';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import {
  KeyboardState,
  SCBKeyboardPanelSession,
  SCBKeyboardSession,
  SCBSceneContainerSession,
  SCBSceneSession,
  SCBScreenProperty,
  SCBSessionCbType,
  SCBSpecificSceneSessionList,
  SCBSpecificSession,
  SCBSystemBarProperty
} from '@ohos/windowscene';
import { WatchKeyboardPanel } from './WatchKeyboard';
import { CLOSE_MS } from './WatchSceneModel';
import { WatchSpecificScene } from './WatchSpecificScene';
import { WatchSubWindows } from './WatchSubWindows';

const TAG = 'WatchScene';
const log = LogHelper.getLogHelper(LogDomain.WINDOW, TAG);
const OPEN_MS = 250;
const SMALL = 0.8;

/** The window of one app, with its sub windows and the keyboard. */
@Component
export struct WatchScene {
  @ObjectLink @Watch('onContainerChange') container: SCBSceneContainerSession;
  @ObjectLink sceneSession: SCBSceneSession;
  @ObjectLink subSessionList: SCBSpecificSceneSessionList;
  @Link screenProperty: SCBScreenProperty;
  @Link keyboardState: KeyboardState;
  @ObjectLink keyboardSession: SCBKeyboardSession;
  @ObjectLink keyboardPanelSession: SCBKeyboardPanelSession;
  @State progress: number = 0;
  @State present: boolean = false;
  private wasActive: boolean = false;
  private hideTimer: number = -1;
  private subWindows: WatchSubWindows = new WatchSubWindows();

  aboutToAppear(): void {
    const session: SCBSceneSession = this.sceneSession;
    log.showInfo(`aboutToAppear ${session.sceneInfo.bundleName} ${session.session.persistentId}`);
    this.subWindows.init(session.session.persistentId, this.subSessionList, this.screenProperty.screenId);
    session.addRefCount();
    session.registerCreateSubSessionCallback((parent: SCBSceneSession, sub: sceneSessionManager.SceneSession) =>
      this.subWindows.addSub(sub));
    session.registerCreateDialogCallback((dialog: sceneSessionManager.SceneSession) =>
      this.subWindows.addDialog(dialog));
    session.registerSessionTouchableChangeCallback((touchable: boolean) => {
      this.sceneSession?.setTouchable(touchable);
    });
    session.on(SCBSessionCbType.RECOVER, () => {
      log.showWarn(`recover ${this.sceneSession?.session.persistentId}`);
    });
    session.registerNeedAvoidCallback((need: boolean) => {
      if (this.sceneSession) {
        this.sceneSession.needAvoid = need;
      }
    });
    session.registerSessionSystemBarPropertyCallback((property: SCBSystemBarProperty) => {
      if (this.sceneSession) {
        this.sceneSession.statusVisible = property.enable;
      }
    });
    this.onContainerChange();
  }

  aboutToDisappear(): void {
    log.showInfo(`aboutToDisappear ${this.sceneSession?.sceneInfo.bundleName}`);
    clearTimeout(this.hideTimer);
    this.sceneSession?.unregisterSessionStateChange();
    this.sceneSession?.decRefCount();
    this.sceneSession?.unRegisterAll();
  }

  /** The window grows out of the middle when its app comes to the front and shrinks back when it leaves. */
  private onContainerChange(): void {
    const active: boolean = this.container.isActive;
    if (active === this.wasActive) {
      return;
    }
    this.wasActive = active;
    clearTimeout(this.hideTimer);
    if (active) {
      this.present = true;
    } else {
      // Not onFinish of the animation: it can come more than half a second late.
      this.hideTimer = setTimeout(() => {
        this.present = false;
      }, CLOSE_MS);
    }
    this.getUIContext().animateTo({ duration: active ? OPEN_MS : CLOSE_MS, curve: Curve.EaseOut }, () => {
      this.progress = active ? 1 : 0;
    });
  }

  private hasKeyboard(): boolean {
    if (!this.container.isKeyboardEnableShow || !(this.keyboardSession instanceof SCBKeyboardSession)) {
      return false;
    }
    const id: number = this.sceneSession.session.persistentId;
    const callingId: number = this.keyboardSession.getCallingSessionId();
    return callingId === id || this.keyboardSession.getParentComponentId() === id ||
      (callingId === 0 && this.keyboardSession.sessionData.animCnt > 0);
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      WindowScene(this.sceneSession?.session.persistentId) {
        ForEach(this.subSessionList, (item: SCBSpecificSession) => {
          if (item !== null) {
            WatchSpecificScene({
              specificSession: item,
              screenProperty: $screenProperty,
              rect: item.currRect,
              subSessionList: item.subSessionList
            })
          }
        }, (item: SCBSpecificSession) => item.session.persistentId.toString())
        if (this.hasKeyboard()) {
          WatchKeyboardPanel({
            screenProperty: $screenProperty,
            keyboardState: $keyboardState,
            keyboardSession: this.keyboardSession,
            keyboardPanelSession: this.keyboardPanelSession,
            panelRect: this.keyboardPanelSession?.currRect,
            keyboardRect: this.keyboardSession?.currRect,
            name: 'BelowScenePanel'
          })
        }
      }
      .id(`session${this.sceneSession?.session.persistentId}`)
      .size({ width: '100%', height: '100%' })
      .visibility(this.sceneSession?.visibility ? Visibility.Visible : Visibility.Hidden)
      .focusable(this.sceneSession?.isFocusable)
      .hitTestBehavior(this.sceneSession?.isTouchable ? HitTestMode.Default : HitTestMode.None)
    }
    .size({ width: this.screenProperty.width + 'px', height: this.screenProperty.height + 'px' })
    .opacity(this.progress)
    .scale({ x: SMALL + (1 - SMALL) * this.progress, y: SMALL + (1 - SMALL) * this.progress })
    .visibility(this.present ? Visibility.Visible : Visibility.Hidden)
    .hitTestBehavior(HitTestMode.None)
  }
}
