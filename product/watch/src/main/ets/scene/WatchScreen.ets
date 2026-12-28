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
import display from '@ohos.display';
import sceneSessionManager from '@ohos.sceneSessionManager';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import {
  KeyboardState,
  SCBKeyboardManager,
  SCBKeyboardPanelSession,
  SCBKeyboardSession,
  SCBSceneSessionManager,
  SCBScreenProperty,
  SCBScreenSession,
  SCBSessionRect,
  SCBSystemSceneSession,
  SpecificPanelZOrder,
  SystemBarType
} from '@ohos/windowscene';
import {
  SCBSystemScene,
  SystemSceneBuilderParam,
  SystemSceneOptions,
  WindowAnimationUtils
} from '@ohos/windowscene/Index';
import { WatchRoundMask } from '../shell/WatchRoundMask';
import { WatchShell } from '../shell/WatchShell';
import { BACK_WIDTH, WatchBack } from './WatchBack';
import { WatchDialogs } from './WatchDialogs';
import { WatchKeyboardPanel } from './WatchKeyboard';
import { WatchScenePanel } from './WatchScenePanel';
import { WatchSpecificPanel } from './WatchSpecificPanel';
import { WatchVolume } from './WatchVolume';
import { WATCH_PANELS, WatchZIndex } from './WatchZIndex';

const TAG = 'WatchScreen';
const log = LogHelper.getLogHelper(LogDomain.WINDOW, TAG);
/** Lets touches that are not a sideways swipe through to the window below. */
const INPUT_LEFT_RIGHT = 18;

@Builder
function shellBuilder($$: SystemSceneBuilderParam) {
  WatchShell({ persistentId: $$.persistentId, screenProp: $$.screenProp })
}

@Builder
function dialogDefaultBuilder($$: SystemSceneBuilderParam) {
  WatchDialogs({ persistentId: $$.persistentId, upper: false })
}

@Builder
function dialogUpperBuilder($$: SystemSceneBuilderParam) {
  WatchDialogs({ persistentId: $$.persistentId, upper: true })
}

@Builder
function volumeBuilder($$: SystemSceneBuilderParam) {
  WatchVolume({ persistentId: $$.persistentId })
}

@Builder
function backBuilder($$: SystemSceneBuilderParam) {
  WatchBack({ persistentId: $$.persistentId })
}

/** The screen: every window of the watch, layer by layer. */
@Component
export struct WatchScreen {
  @ObjectLink screenSession: SCBScreenSession;
  @State screenProperty: SCBScreenProperty = new SCBScreenProperty();
  @State keyboardSession: SCBKeyboardSession | undefined = undefined;
  @State keyboardPanelSession: SCBKeyboardPanelSession | undefined = undefined;
  @State keyboardState: KeyboardState = KeyboardState.UNDEFINED;
  private windowAnimation: WindowAnimationUtils = WindowAnimationUtils.getInstance();
  private isRound: boolean = display.getDefaultDisplaySync().screenShape === display.ScreenShape.ROUND;
  private panels: Array<SpecificPanelZOrder> = Array.from(WATCH_PANELS.keys());

  aboutToAppear(): void {
    this.screenProperty.copyBounds(this.screenSession.physicalBounds);
    this.screenProperty.screenId = this.screenSession.session.screenId;
    log.showWarn(`screen ${this.screenProperty.width}x${this.screenProperty.height} round ${this.isRound}`);
    this.screenSession.registerIsInEmergencyOrThermalSafe(() => false);
    this.screenSession.isRotatable = false;
    SCBKeyboardManager.getInstance().registerKeyboardActiveChangeCallback((state: KeyboardState,
      sessionState: sceneSessionManager.SessionState, active: boolean) => {
      this.onKeyboardChange(state, sessionState, active);
    });
    this.reportZIndex();
    this.keyboardSession = SCBKeyboardManager.getInstance().getKeyboardSession();
    this.keyboardPanelSession = SCBKeyboardManager.getInstance().getPanelSession();
  }

  /** The window manager sorts the windows of apps and services with these. */
  private reportZIndex(): void {
    const z = SCBSceneSessionManager.getInstance().getPanelZIndex();
    z.bottom = WatchZIndex.BOTTOM;
    z.scenePanel = WatchZIndex.SCENE_PANEL;
    z.floatingScenePanel = WatchZIndex.FLOATING_SCENE_PANEL;
    z.mutiScreenCollaboration = WatchZIndex.MULTI_SCREEN;
    z.specificAboveScenePanel = WatchZIndex.ABOVE_SCENE_PANEL;
    z.pipScenePanel = WatchZIndex.PIP;
    z.specificAboveSystemUI = WatchZIndex.ABOVE_SYSTEMUI;
    z.specificMeidaControlTemp = WatchZIndex.MEDIA_CONTROL;
    z.specialScenePanel = WatchZIndex.SPECIAL_SCENE_PANEL;
    z.voiceInteraction = WatchZIndex.VOICE;
    z.floatNavigation = WatchZIndex.FLOAT_NAVIGATION;
    z.specificAboveKeyguard = WatchZIndex.ABOVE_KEYGUARD;
    z.volume = WatchZIndex.VOLUME;
    z.systemToast = WatchZIndex.SYSTEM_TOAST;
    z.screenshot = WatchZIndex.SCREENSHOT;
    z.screenControl = WatchZIndex.SCREEN_CONTROL;
    z.top = WatchZIndex.TOP;
    z.walletSwipeCard = WatchZIndex.WALLET;
    z.dynamic = WatchZIndex.DYNAMIC;
    z.magnification = WatchZIndex.MAGNIFICATION;
    z.magnificationMenu = WatchZIndex.MAGNIFICATION_MENU;
    SCBSceneSessionManager.getInstance().setPanelLists();
  }

  private onKeyboardChange(state: KeyboardState, sessionState: sceneSessionManager.SessionState,
    active: boolean): void {
    this.keyboardSession = this.keyboardSession ?? SCBKeyboardManager.getInstance().getKeyboardSession();
    this.keyboardPanelSession = this.keyboardPanelSession ?? SCBKeyboardManager.getInstance().getPanelSession();
    const session: SCBKeyboardSession | undefined = this.keyboardSession;
    if (!session || !this.keyboardPanelSession || sessionState === sceneSessionManager.SessionState.STATE_CONNECT) {
      return;
    }
    const calling = session.getCallingSession();
    if (calling instanceof SCBSystemSceneSession) {
      calling.notifyInputMethodChange(active ? this.keyboardPanelSession.getPanelRealHeight() : 0);
    }
    if (sessionState === sceneSessionManager.SessionState.STATE_DISCONNECT) {
      session.isActive = false;
      this.keyboardSession = undefined;
      this.keyboardState = KeyboardState.UNDEFINED;
      return;
    }
    log.showInfo(`keyboard state ${state} active ${active}`);
    const callingId: number = session.getCallingSessionId();
    const rect: SCBSessionRect = session.getKeyboardPanelRealRect();
    const animate: boolean = session.isWindowShowAnimate && !session.isCloseKeyboardAnimation &&
      !session.isRectAbnormal(active, this.screenProperty, rect);
    if (animate) {
      if (session.IsNeedOpenSyncTransaction(session.isActive, active)) {
        session.openKeyboardSyncTransaction();
      }
      this.moveKeyboard(session, callingId, rect, state, active);
    } else {
      this.setKeyboard(session, state, active, 0);
      SCBKeyboardManager.getInstance().closeKeyboardAnimation(false);
    }
    SCBKeyboardManager.getInstance().NotifyAnimationSyncCallbacks();
    session.closeKeyboardSyncTransaction(active, animate, false);
    session.notifyKeyboardAnimationCompleted(callingId, active, rect);
  }

  private setKeyboard(session: SCBKeyboardSession, state: KeyboardState, active: boolean, offset: number): void {
    session.isActive = active;
    this.keyboardState = state;
    if (active) {
      session.translatePosY = offset;
    } else {
      session.updateKeyboardEnableShow(false);
    }
  }

  private moveKeyboard(session: SCBKeyboardSession, callingId: number, rect: SCBSessionRect, state: KeyboardState,
    active: boolean): void {
    if (session.animCnt >= 1) {
      session.notifyKeyboardAnimationCompleted(callingId, session.isShowAnimation, rect);
    }
    session.sessionData.animCnt++;
    session.sessionData.isShowAnimation = active;
    const below: number = session.getKeyboardPanelTranslateY();
    if (active) {
      this.setKeyboard(session, state, true, below);
    }
    const type: string = active ? 'enter' : 'exit';
    this.getUIContext().animateTo({
      duration: this.windowAnimation.getInputAnimationDuration(type),
      curve: this.windowAnimation.getInputAnimationCurve(type),
      finishCallbackType: FinishCallbackType.LOGICALLY,
      onFinish: () => {
        session.sessionData.animCnt--;
        if (session.animCnt <= 0) {
          if (session.sessionState === sceneSessionManager.SessionState.STATE_BACKGROUND) {
            this.setKeyboard(session, state, false, 0);
          }
          session.sessionData.animCnt = 0;
          session.notifyKeyboardAnimationCompleted(callingId, active, rect);
        }
      }
    }, () => {
      session.translatePosY = active ? 0 : below;
    });
  }

  @Builder
  layer(builder: ($$: SystemSceneBuilderParam) => void, type: sceneSessionManager.SessionType, name: string, z: number,
    options: SystemSceneOptions, inputType?: number) {
    SCBSystemScene({
      contextBuilder: builder,
      systemSessionInfo: {
        systemType: type,
        sceneName: name,
        sceneZIndex: z,
        isFocusable: options.focusable,
        isBlockingFocus: options.blockingFocus,
        isTouchable: options.touchable,
        privacyMode: options.privacyMode,
        hitTestMode: options.hitTestMode,
        isRotatable: false,
        visibility: options.visibility,
        opacity: options.opacity,
        scbKeepKeyboardFlag: options.scbKeepKeyboardFlag,
        responseRegion: options.responseRegion,
        systemBarType: SystemBarType.UNDEFINE,
        windowInputType: inputType,
        isLandscapeStartRotatable: false,
        sceneType: options.sceneType,
        isFollowDeskTop: false,
        isFollowFocus: false,
        enableActiveModeChange: true,
        alwaysNeedAnimateWhenRotation: false
      },
      screenProperty: $screenProperty
    })
  }

  @Builder
  keyboard(name: string) {
    WatchKeyboardPanel({
      screenProperty: $screenProperty,
      keyboardState: $keyboardState,
      keyboardSession: this.keyboardSession,
      keyboardPanelSession: this.keyboardPanelSession,
      panelRect: this.keyboardPanelSession?.currRect,
      keyboardRect: this.keyboardSession?.currRect,
      name: name
    })
  }

  private dialogOptions(): SystemSceneOptions {
    return new SystemSceneOptions({
      focusable: true, blockingFocus: true, touchable: true, hitTestMode: HitTestMode.Default
    });
  }

  @Builder
  layers() {
    this.layer(shellBuilder, sceneSessionManager.SessionType.TYPE_DESKTOP, 'SCBDesktop', WatchZIndex.DESKTOP,
      new SystemSceneOptions({ focusable: true, touchable: true, hitTestMode: HitTestMode.Default }))

    WatchScenePanel({
      screenProperty: $screenProperty,
      keyboardState: $keyboardState,
      keyboardSession: this.keyboardSession,
      keyboardPanelSession: this.keyboardPanelSession
    })

    ForEach(this.panels, (zorder: SpecificPanelZOrder) => {
      WatchSpecificPanel({ screenProperty: $screenProperty, zorder: zorder })
    }, (zorder: SpecificPanelZOrder) => zorder.toString())

    this.layer(dialogDefaultBuilder, sceneSessionManager.SessionType.TYPE_VOLUME_OVERLAY, 'SCBSysDialogDefault',
      WatchZIndex.DIALOG_DEFAULT, this.dialogOptions())
    this.keyboard('BelowSpecificScene')
    this.layer(dialogUpperBuilder, sceneSessionManager.SessionType.TYPE_VOLUME_OVERLAY, 'SCBSysDialogUpper',
      WatchZIndex.DIALOG_UPPER, this.dialogOptions())
    this.keyboard('AboveSpecificScene')
    this.layer(volumeBuilder, sceneSessionManager.SessionType.TYPE_VOLUME_OVERLAY, 'SCBVolumePanel',
      WatchZIndex.VOLUME_PANEL, new SystemSceneOptions({}))
    this.layer(backBuilder, sceneSessionManager.SessionType.TYPE_VOLUME_OVERLAY, 'SCBGestureBack',
      WatchZIndex.GESTURE_BACK, new SystemSceneOptions({
        touchable: true,
        responseRegion: [{ x: 0, y: 0, width: vp2px(BACK_WIDTH), height: this.screenProperty.height }]
      }), INPUT_LEFT_RIGHT)
  }

  build() {
    Screen(this.screenSession.session.screenId) {
      Stack() {
        this.layers()
      }
      .width('100%')
      .height('100%')

      if (this.isRound) {
        WatchRoundMask({ screenWidth: this.screenProperty.width, screenHeight: this.screenProperty.height })
          .zIndex(4)
      }
    }
    .id('SCBScreen')
    .position({ x: this.screenProperty.left + 'px', y: this.screenProperty.top + 'px' })
    .width(this.screenProperty.width + 'px')
    .height(this.screenProperty.height + 'px')
  }
}
