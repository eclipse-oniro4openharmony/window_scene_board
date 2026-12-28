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
import { SceneConstants } from '@ohos/commonconstants';
import {
  KEYBOARD_STATE_MAP,
  KeyboardChangeCallback,
  KeyboardState,
  SCBKeyboardManager,
  SCBKeyboardPanelManager,
  SCBKeyboardPanelSession,
  SCBKeyboardSession,
  SCBScreenProperty,
  SCBSessionRect,
  SCBSpecificSession
} from '@ohos/windowscene';
import { WatchZIndex } from './WatchZIndex';

const TAG = 'WatchKeyboard';
const log = LogHelper.getLogHelper(LogDomain.WINDOW, TAG);

function keyboardZIndex(session: SCBKeyboardSession | undefined): number {
  switch (SCBKeyboardManager.getInstance().getKeyboardState()) {
    case KeyboardState.SHOW_IN_BELOW_SPECIFIC_SCENE:
      return WatchZIndex.KEYBOARD_BELOW_KEYGUARD;
    case KeyboardState.SHOW_IN_ABOVE_SPECIFIC_SCENE: {
      const calling = session?.getCallingSession();
      return calling instanceof SCBSpecificSession &&
        calling.session?.type === sceneSessionManager.SessionType.TYPE_VOICE_INTERACTION ?
        WatchZIndex.KEYBOARD_VOICE : WatchZIndex.KEYBOARD_ABOVE_KEYGUARD;
    }
    default:
      return 0;
  }
}

/** The keyboard's window inside its panel, which also covers the strip below the keys. */
@Component
struct WatchKeyboard {
  @ObjectLink keyboardSession: SCBKeyboardSession;
  @ObjectLink keyboardPanelSession: SCBKeyboardPanelSession;
  @ObjectLink panelRect: SCBSessionRect;
  @ObjectLink keyboardRect: SCBSessionRect;
  private stopHiding = (): void => {
    if (this.keyboardSession) {
      this.keyboardSession.isActive = false;
    }
  };

  aboutToAppear(): void {
    this.keyboardSession?.addRefCount();
    SCBKeyboardManager.getInstance().registerHideAnimationInterruptionCallback(this.stopHiding);
  }

  aboutToDisappear(): void {
    this.keyboardSession?.decRefCount();
    SCBKeyboardManager.getInstance().unregisterHideAnimationInterruptionCallback();
  }

  private px(value: number | undefined): string {
    return (value ?? 0) + 'px';
  }

  build() {
    WindowScene(this.keyboardPanelSession?.session.persistentId) {
      if (this.keyboardRect?.height.getPx() > 0) {
        WindowScene(this.keyboardSession?.session.persistentId)
          .id(`keyboard${this.keyboardSession?.session.persistentId}`)
          .position({
            x: this.px(this.keyboardRect?.left.getPx() - this.panelRect?.left.getPx()),
            y: this.px(this.keyboardSession?.needRaiseKeyboard() ? 0 :
              this.keyboardRect?.top.getPx() - this.panelRect?.top.getPx())
          })
          .size({ width: this.keyboardRect?.width.getPxSizeStr(), height: this.keyboardRect?.height.getPxSizeStr() })
          .zIndex(1)
      }
    }
    .id(`keyboardPanel${this.keyboardPanelSession?.session.persistentId}`)
    .zIndex(keyboardZIndex(this.keyboardSession))
    .position({
      x: this.panelRect?.left.getPxStr(),
      y: this.px((this.keyboardSession?.needRaiseKeyboard() ?
        this.keyboardSession?.rectForFingerprint?.top.getPx() : this.panelRect?.top.getPx()) +
        this.keyboardSession?.keyboardOffset)
    })
    .size({ width: this.panelRect?.width.getPxStr(), height: this.panelRect?.height.getPxStr() })
    .translate({ y: this.px(this.keyboardSession?.translatePosY) })
    .visibility(this.keyboardSession?.visibility ? Visibility.Visible : Visibility.Hidden)
    .focusable(this.keyboardPanelSession?.isFocusable)
    .hitTestBehavior(this.keyboardPanelSession?.isTouchable ? HitTestMode.Default : HitTestMode.None)
    .transition(TransitionEffect.IDENTITY)
  }
}

/** Shows the keyboard in one of the places it can be in: over an app, or over the system windows. */
@Component
export struct WatchKeyboardPanel {
  @Link screenProperty: SCBScreenProperty;
  @Link keyboardState: KeyboardState;
  @ObjectLink keyboardSession: SCBKeyboardSession;
  @ObjectLink keyboardPanelSession: SCBKeyboardPanelSession;
  @ObjectLink panelRect: SCBSessionRect;
  @ObjectLink keyboardRect: SCBSessionRect;
  name: string = '';
  private callback: KeyboardChangeCallback = {
    onRectChangeChange: (): void => this.updateRect(),
    onSessionTouchableChange: (touchable: boolean): void => {
      this.keyboardSession?.setTouchable(touchable);
    },
    onCustomAnimationPlaying: (playing: boolean): void => {
      this.keyboardSession.isCustomAnimationPlaying = playing;
    },
    onForceHide: (hide: boolean): void => {
      this.keyboardSession.visibility = !hide;
    },
    getZIndex: (): number => keyboardZIndex(this.keyboardSession),
    onKeyboardGravityChange: (): void => {},
    onVirtualScreenStateChange: (): void => {},
    onCallingSessionChange: (): void => {}
  };

  aboutToAppear(): void {
    SCBKeyboardManager.getInstance().registerKeyboardChangeCallback(this.name, this.callback);
    this.keyboardSession?.setSpecialWindowEffectConfig();
    this.updateRect();
  }

  aboutToDisappear(): void {
    SCBKeyboardManager.getInstance().unRegisterRectChangeCallbackOfKeyboardPanel(this.name);
  }

  private updateRect(): void {
    if (!(this.keyboardSession instanceof SCBKeyboardSession) ||
      KEYBOARD_STATE_MAP.get(this.name) !== this.keyboardState) {
      return;
    }
    const keyboard: SCBSessionRect = new SCBSessionRect(0, 0, 0, 0);
    const panel: SCBSessionRect = new SCBSessionRect(0, 0, 0, 0);
    const fingerprint: SCBSessionRect = new SCBSessionRect(0, 0, 0, 0);
    SCBKeyboardPanelManager.getInstance().calculateKeyboardAndPanelRect(this.keyboardSession.session.persistentId,
      keyboard, panel, fingerprint);
    this.keyboardRect?.copyFrom(keyboard);
    this.panelRect?.copyFrom(panel);
    this.keyboardSession.rectForFingerprint?.copyFrom(fingerprint);
    log.showInfo(`${this.name} keyboard ${keyboard.printPx()} panel ${panel.printPx()}`);
  }

  @Builder
  keyboard() {
    WatchKeyboard({
      keyboardSession: this.keyboardSession,
      keyboardPanelSession: this.keyboardPanelSession,
      keyboardRect: this.keyboardSession?.currRect,
      panelRect: this.keyboardPanelSession?.currRect
    })
  }

  build() {
    if (this.keyboardSession?.isActive && KEYBOARD_STATE_MAP.get(this.name) === this.keyboardState) {
      if (this.keyboardState === KeyboardState.SHOW_IN_BELOW_SCENE_PANEL) {
        this.keyboard()
      } else {
        WindowScene(SceneConstants.TRANSFORM_SCENE) {
          this.keyboard()
        }
        .id(`WatchKeyboard${this.name}`)
        .zIndex(keyboardZIndex(this.keyboardSession))
        .position({ x: 0, y: 0 })
        .size({ width: this.screenProperty.width + 'px', height: this.screenProperty.height + 'px' })
        .hitTestBehavior(HitTestMode.None)
      }
    }
  }
}
