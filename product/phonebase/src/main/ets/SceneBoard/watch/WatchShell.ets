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
import batteryInfo from '@ohos.batteryInfo';
import preferences from '@ohos.data.preferences';
import systemParameter from '@ohos.systemParameterEnhance';
import { ArcSwiper, ArcSwiperAttribute } from '@kit.ArkUI';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { BaseViewController } from '@ohos/frameworkcommon';
import { localEventManager, viewMgrPolicy, ViewType } from '@ohos/frameworkwrapper';
import { EventConstants } from '@ohos/launchercommon';
import { LauncherStartup, StartupStep } from '@ohos/launchercommon/src/main/ets/tools/LauncherStartup';
import { LockEventType, SlServerHelper } from '@ohos/screenlockcommon';
import { SCBSceneSessionManager, SCBScreenProperty, StartAbilityUtil } from '@ohos/windowscene';
import { WATCH_FACE_NAMES, WatchFace } from './WatchFace';
import { WatchLauncher } from './WatchLauncher';
import { WatchApp, WatchAppModel, WatchNotification, WatchNotificationModel } from './WatchModel';
import { WatchCards, WatchNotifications, WatchQuickSettings, WatchToday } from './WatchPanels';
import { WatchSettings } from './WatchSettings';
import { WatchStyle } from './WatchStyle';

const TAG = 'WatchShell';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.HOME, TAG);
const STORE = 'oniro_watch';
const KEY_FACE = 'face';

enum WatchPanel {
  NONE,
  NOTIFICATIONS,
  QUICK,
  TODAY,
  CARDS
}

/**
 * The desktop scene of a watch. The face is the root; the four panels follow the finger from their edge over the
 * blurred face, and the crown button (Home key) opens the app list or steps back to the face.
 */
@Component
export struct WatchShell {
  persistentId: number = 0;
  @Link screenProp: SCBScreenProperty;
  @State now: Date = new Date();
  @State battery: number = 100;
  @State panel: WatchPanel = WatchPanel.NONE;
  @State progress: number = 0;
  @State launcherOpen: boolean = false;
  @State pickerOpen: boolean = false;
  @State settingsOpen: boolean = false;
  @State face: number = 0;
  @State apps: WatchApp[] = [];
  @State notifications: WatchNotification[] = [];
  private viewController: BaseViewController = new BaseViewController(ViewType.DESKTOP);
  private closing: boolean = false;
  private closeTimer: number = -1;
  private dragFromOpen: boolean = false;
  private timer: number = -1;
  private store: preferences.Preferences | undefined = undefined;
  private appModel: WatchAppModel = new WatchAppModel();
  private notificationModel: WatchNotificationModel = new WatchNotificationModel();
  private homeListener: ESObject = {
    onReceiveEvent: (event: string): void => {
      if (event === EventConstants.HOME_KEY_INPUT) {
        this.onCrownPress();
      }
    }
  };

  aboutToAppear(): void {
    log.showInfo('aboutToAppear');
    viewMgrPolicy.registerViewController(ViewType.DESKTOP, this.viewController);
    this.viewController.updateId(this.persistentId);
    this.viewController.show();
    LauncherStartup.getInstance().passStep(StartupStep.SCB_DESKTOP);
    this.tick();
    this.timer = setInterval(() => this.tick(), 1000);
    localEventManager.registerEventListener(this.homeListener, [EventConstants.HOME_KEY_INPUT]);
    this.loadFace();
    this.reloadApps();
    this.appModel.watch(() => this.reloadApps());
    this.reloadNotifications();
    this.notificationModel.watch(() => this.reloadNotifications());
    this.finishBoot();
  }

  aboutToDisappear(): void {
    clearInterval(this.timer);
    clearTimeout(this.closeTimer);
    localEventManager.unregisterEventListener(this.homeListener);
  }

  /** The phone's lock screen and desktop report these; without them the boot never completes. */
  private finishBoot(): void {
    try {
      systemParameter.setSync('bootevent.lockscreen.ready', 'true');
      systemParameter.setSync('bootevent.launcher.ready', 'true');
    } catch (e) {
      log.showError(`report boot failed: ${e?.code} ${e?.message}`);
    }
    // There is no lock screen, so the screen lock service must not wait for one.
    SlServerHelper.getInstance().sendScreenLockEvent(LockEventType.SCREEN_DRAW_DONE);
    SlServerHelper.getInstance().sendScreenLockEvent(LockEventType.UNLOCK_SCREEN_RESULT);
  }

  private dia(): number {
    return px2vp(Math.min(this.screenProp.width, this.screenProp.height));
  }

  private tick(): void {
    this.now = new Date();
    this.battery = batteryInfo.batterySOC;
  }

  private async reloadApps(): Promise<void> {
    this.apps = await this.appModel.load();
    log.showInfo(`apps: ${this.apps.length}`);
  }

  private async reloadNotifications(): Promise<void> {
    this.notifications = await this.notificationModel.load();
  }

  private async loadFace(): Promise<void> {
    try {
      this.store = await preferences.getPreferences(getContext(this), STORE);
      this.face = await this.store.get(KEY_FACE, 0) as number;
    } catch (e) {
      log.showError(`load face failed: ${e?.code} ${e?.message}`);
    }
  }

  private async saveFace(face: number): Promise<void> {
    this.face = face;
    try {
      await this.store?.put(KEY_FACE, face);
      await this.store?.flush();
    } catch (e) {
      log.showError(`save face failed: ${e?.code} ${e?.message}`);
    }
  }

  private onCrownPress(): void {
    // The scene panel handles the same key and sends the app to the background: only the face shows then.
    const appInFront: boolean = SCBSceneSessionManager.getInstance().hasFullSceneSession(this.screenProp.screenId);
    log.showInfo(`crown press, app in front: ${appInFront}`);
    if (this.closing) {
      this.closePanelNow();
    }
    if (appInFront) {
      this.launcherOpen = false;
      this.pickerOpen = false;
      this.settingsOpen = false;
      this.closePanelNow();
    } else if (this.pickerOpen) {
      this.pickerOpen = false;
    } else if (this.settingsOpen) {
      this.toggleSettings(false);
    } else if (this.panel !== WatchPanel.NONE) {
      this.settle(false);
    } else {
      this.toggleLauncher(!this.launcherOpen);
    }
  }

  private toggleLauncher(open: boolean): void {
    animateTo({ duration: WatchStyle.SETTLE_MS, curve: Curve.EaseOut }, () => {
      this.launcherOpen = open;
    });
  }

  private closePanelNow(): void {
    clearTimeout(this.closeTimer);
    this.panel = WatchPanel.NONE;
    this.progress = 0;
    this.closing = false;
  }

  private settle(open: boolean): void {
    clearTimeout(this.closeTimer);
    this.closing = !open;
    animateTo({ duration: WatchStyle.SETTLE_MS, curve: Curve.EaseOut }, () => {
      this.progress = open ? 1 : 0;
    });
    if (this.closing) {
      // Not onFinish of the animation: it can come more than half a second late.
      this.closeTimer = setTimeout(() => this.closePanelNow(), WatchStyle.SETTLE_MS);
    }
  }

  private launch(bundle: string, ability: string, module: string): void {
    log.showInfo(`launch ${bundle}/${ability}`);
    StartAbilityUtil.startLauncherAbility(ability, bundle, module);
  }

  private toggleSettings(open: boolean): void {
    animateTo({ duration: WatchStyle.SETTLE_MS, curve: Curve.EaseOut }, () => {
      this.settingsOpen = open;
    });
  }

  private isHorizontal(): boolean {
    return this.panel === WatchPanel.TODAY || this.panel === WatchPanel.CARDS;
  }

  /** Finger travel towards "open", as a fraction of the screen. */
  private travel(e: GestureEvent): number {
    const d: number = this.isHorizontal() ? e.offsetX : e.offsetY;
    const towardsOpen: number = this.panel === WatchPanel.TODAY || this.panel === WatchPanel.QUICK ? d : -d;
    return towardsOpen / this.dia();
  }

  private panStart(e: GestureEvent): void {
    if (this.closing) {
      // The panel is on its way out: this swipe belongs to the face, not to the panel.
      this.closePanelNow();
    }
    this.dragFromOpen = this.panel !== WatchPanel.NONE;
    if (this.dragFromOpen) {
      return;
    }
    if (Math.abs(e.offsetX) > Math.abs(e.offsetY)) {
      this.panel = e.offsetX > 0 ? WatchPanel.TODAY : WatchPanel.CARDS;
    } else {
      this.panel = e.offsetY > 0 ? WatchPanel.QUICK : WatchPanel.NOTIFICATIONS;
    }
    this.progress = 0;
  }

  private panUpdate(e: GestureEvent): void {
    if (this.panel !== WatchPanel.NONE) {
      this.progress = Math.max(0, Math.min(1, (this.dragFromOpen ? 1 : 0) + this.travel(e)));
    }
  }

  private panEnd(): void {
    if (this.panel !== WatchPanel.NONE) {
      this.settle(this.dragFromOpen ? this.progress > 1 - WatchStyle.OPEN_THRESHOLD :
        this.progress > WatchStyle.OPEN_THRESHOLD);
    }
  }

  private panelOffset(): Position {
    const rest: number = (1 - this.progress) * this.dia();
    switch (this.panel) {
      case WatchPanel.NOTIFICATIONS:
        return { x: 0, y: rest };
      case WatchPanel.QUICK:
        return { x: 0, y: -rest };
      case WatchPanel.TODAY:
        return { x: -rest, y: 0 };
      default:
        return { x: rest, y: 0 };
    }
  }

  @Builder
  panelContent() {
    if (this.panel === WatchPanel.NOTIFICATIONS) {
      WatchNotifications({
        dia: this.dia(), now: this.now, items: this.notifications,
        onClear: (): void => {
          this.notificationModel.clear().then(() => this.reloadNotifications());
        }
      })
    } else if (this.panel === WatchPanel.QUICK) {
      WatchQuickSettings({ dia: this.dia(), onSettings: (): void => this.toggleSettings(true) })
    } else if (this.panel === WatchPanel.TODAY) {
      WatchToday({ dia: this.dia(), now: this.now, battery: this.battery })
    } else if (this.panel === WatchPanel.CARDS) {
      WatchCards({ dia: this.dia(), battery: this.battery })
    }
  }

  @Builder
  facePicker() {
    Column() {
      ArcSwiper() {
        ForEach(WATCH_FACE_NAMES, (name: string, i: number) => {
          Column({ space: this.dia() * 0.04 }) {
            Text(name).fontSize(this.dia() * 0.075).fontWeight(FontWeight.Medium).fontColor(WatchStyle.TEXT)
            WatchFace({ face: i, dia: this.dia() * 0.6, now: this.now, battery: this.battery })
              .onClick(() => {
                this.saveFace(i);
                this.pickerOpen = false;
              })
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
        }, (name: string) => name)
      }
      .index(this.face)
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
  }

  /** The face and its edge panels; only these react to the panel gestures. */
  @Builder
  faceAndPanels() {
    Stack() {
      Stack() {
        WatchFace({ face: this.face, dia: this.dia(), now: this.now, battery: this.battery })
      }
      .width('100%')
      .height('100%')
      .blur(this.isCovered() ? WatchStyle.BLUR : Math.min(1, this.progress * 1.6) * WatchStyle.BLUR)
      .brightness(this.isCovered() ? 0.5 : 1 - 0.5 * this.progress)

      if (this.panel !== WatchPanel.NONE) {
        Stack() {
          this.panelContent()
        }
        .width('100%')
        .height('100%')
        .offset(this.panelOffset())
        .visibility(this.isCovered() ? Visibility.Hidden : Visibility.Visible)
      }
    }
    .width('100%')
    .height('100%')
    .gesture(
      GestureGroup(GestureMode.Exclusive,
        PanGesture({ distance: 8 })
          .onActionStart((e: GestureEvent) => this.panStart(e))
          .onActionUpdate((e: GestureEvent) => this.panUpdate(e))
          .onActionEnd(() => this.panEnd())
          .onActionCancel(() => this.panEnd()),
        LongPressGesture({ duration: 600 })
          .onAction(() => {
            if (this.panel === WatchPanel.NONE) {
              this.pickerOpen = true;
            }
          })
      )
    )
  }

  private isCovered(): boolean {
    return this.launcherOpen || this.settingsOpen;
  }

  private coverTransition(): TransitionEffect {
    return TransitionEffect.OPACITY.combine(TransitionEffect.scale({ x: 0.8, y: 0.8 }));
  }

  build() {
    Stack() {
      this.faceAndPanels()
      if (this.launcherOpen) {
        WatchLauncher({
          dia: this.dia(), apps: this.apps,
          onLaunch: (app: WatchApp): void => this.launch(app.bundleName, app.abilityName, app.moduleName)
        })
          .transition(this.coverTransition())
          // Both directions are taken so that no sideways swipe ends as a click on a row.
          .priorityGesture(PanGesture({ direction: PanDirection.Horizontal, distance: 20 })
            .onActionEnd((e: GestureEvent) => {
              if (e.offsetX > this.dia() * WatchStyle.CLOSE_THRESHOLD) {
                this.toggleLauncher(false);
              }
            }))
      }
      if (this.settingsOpen) {
        WatchSettings({
          dia: this.dia(),
          onFaces: (): void => {
            this.pickerOpen = true;
          }
        })
          .transition(this.coverTransition())
          // Both directions are taken so that no sideways swipe ends as a click on a row.
          .priorityGesture(PanGesture({ direction: PanDirection.Horizontal, distance: 20 })
            .onActionEnd((e: GestureEvent) => {
              if (e.offsetX > this.dia() * WatchStyle.CLOSE_THRESHOLD) {
                this.toggleSettings(false);
              }
            }))
      }
      if (this.pickerOpen) {
        this.facePicker()
      }
    }
    .id('WatchShell')
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
  }
}
