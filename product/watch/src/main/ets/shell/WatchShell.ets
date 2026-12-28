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
import common from '@ohos.app.ability.common';
import { BusinessError } from '@ohos.base';
import commonEventManager from '@ohos.commonEventManager';
import preferences from '@ohos.data.preferences';
import screenLock from '@ohos.screenLock';
import systemParameter from '@ohos.systemParameterEnhance';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { BaseViewController } from '@ohos/frameworkcommon';
import { viewMgrPolicy, ViewType } from '@ohos/frameworkwrapper';
import { SCBScreenProperty, StartAbilityUtil } from '@ohos/windowscene';
import { watchScenes } from '../scene/WatchSceneModel';
import { FIRST_SQUARE_FACE, WatchChargeBadge, WatchFace } from './WatchFace';
import { WatchFacePicker } from './WatchFacePicker';
import { WatchLauncher } from './WatchLauncher';
import { WatchApp, WatchAppModel, WatchNotification, WatchNotificationModel } from './WatchModel';
import { WATCH_CARDS, WatchCards, WatchNotifications, WatchQuickSettings, WatchToday } from './WatchPanels';
import { WatchRecents } from './WatchRecents';
import { WatchPage, WatchSettings, WatchUnplugged } from './WatchSettings';
import { WatchStyle } from './WatchStyle';
import { WatchWifi } from './WatchWifi';
import { WatchWrist } from './WatchWrist';

const TAG = 'WatchShell';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.HOME, TAG);
const STORE = 'oniro_watch';
const KEY_UNPLUGGED = 'unplugged';
const KEY_FACE = 'face';
const KEY_GRID = 'grid';
const KEY_CARDS = 'cards';
const KEY_WRIST = 'wrist';
/** Two presses of the crown within this time open the recents. */
const DOUBLE_PRESS_MS = 400;
const REARM_MS = 5000;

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
  /** The time on the face; it stands still while something covers the face. */
  @State faceNow: Date = new Date();
  @State battery: number = 100;
  /** On the charger, also once the battery is full. */
  @StorageLink('watchCharging') charging: boolean = false;
  /** Since when the watch runs on its battery, for the battery page. */
  @StorageLink('watchUnplugged') unplugged: WatchUnplugged = { at: 0, level: 0 };
  /** The switch "Raise to wake" in the settings. */
  @StorageLink('watchWrist') @Watch('saveWrist') raiseToWake: boolean = true;
  @State @Watch('tickFace') panel: WatchPanel = WatchPanel.NONE;
  @State progress: number = 0;
  @State @Watch('tickFace') launcherOpen: boolean = false;
  @State pickerOpen: boolean = false;
  @State @Watch('tickFace') settingsOpen: boolean = false;
  @State wifiOpen: boolean = false;
  @State @Watch('tickFace') recentsOpen: boolean = false;
  @State lampOn: boolean = false;
  @State grid: boolean = false;
  @State cards: string[] = [WATCH_CARDS[0], WATCH_CARDS[1]];
  @State face: number = 0;
  @State apps: WatchApp[] = [];
  @State notifications: WatchNotification[] = [];
  private viewController: BaseViewController = new BaseViewController(ViewType.DESKTOP);
  private settingsPage: WatchPage = WatchPage.MAIN;
  private closing: boolean = false;
  private lastPress: number = 0;
  private lastFromApp: boolean = false;
  private closeTimer: number = -1;
  private dragFromOpen: boolean = false;
  private timer: number = -1;
  private screenEvents: commonEventManager.CommonEventSubscriber | undefined = undefined;
  private store: preferences.Preferences | undefined = undefined;
  private appModel: WatchAppModel = new WatchAppModel();
  private notificationModel: WatchNotificationModel = new WatchNotificationModel();
  private wrist: WatchWrist = new WatchWrist(() => this.raiseToWake &&
    batteryInfo.pluggedType === batteryInfo.BatteryPluggedType.NONE);

  aboutToAppear(): void {
    log.showInfo('aboutToAppear');
    viewMgrPolicy.registerViewController(ViewType.DESKTOP, this.viewController);
    this.viewController.updateId(this.persistentId);
    this.viewController.show();
    this.startClock();
    this.watchScreen();
    this.wrist.start();
    watchScenes.onHomeKey = (appInFront: boolean): void => this.onCrownPress(appInFront);
    this.loadStore();
    this.reloadApps();
    this.appModel.watch(() => this.reloadApps());
    this.reloadNotifications();
    this.notificationModel.watch(() => this.reloadNotifications());
    this.finishBoot();
  }

  aboutToDisappear(): void {
    this.stopClock();
    this.wrist.stop();
    if (this.screenEvents !== undefined) {
      commonEventManager.unsubscribe(this.screenEvents);
    }
    clearTimeout(this.closeTimer);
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
    this.sendLockEvent('screenDrawDone');
    this.sendLockEvent('unlockScreenResult');
    setTimeout(() => this.rearmAlarms(), REARM_MS);
  }

  /** The alarms of the watch apps do not survive a restart by themselves. */
  private rearmAlarms(): void {
    const context = getContext(this) as common.ServiceExtensionContext;
    context.startServiceExtensionAbility({ bundleName: 'org.oniroproject.watchapps', abilityName: 'RearmService' })
      .catch((e: BusinessError) => log.showWarn(`rearm alarms: ${e?.code} ${e?.message}`));
  }

  private sendLockEvent(event: string): void {
    try {
      screenLock.sendScreenLockEvent(event, 0, (err) => {
        if (err?.code) {
          log.showError(`${event} failed: ${err.code}`);
        }
      });
    } catch (e) {
      log.showError(`${event} failed: ${e?.code} ${e?.message}`);
    }
  }

  private dia(): number {
    return px2vp(Math.min(this.screenProp.width, this.screenProp.height));
  }

  private high(): number {
    return px2vp(Math.max(this.screenProp.width, this.screenProp.height));
  }

  private startClock(): void {
    clearInterval(this.timer);
    this.tick();
    this.timer = setInterval(() => this.tick(), 1000);
  }

  private stopClock(): void {
    clearInterval(this.timer);
    this.timer = -1;
  }

  /** Nobody sees the hands while the screen is off, and every tick costs a layout and a frame. */
  private async watchScreen(): Promise<void> {
    try {
      this.screenEvents = await commonEventManager.createSubscriber({
        events: [commonEventManager.Support.COMMON_EVENT_SCREEN_ON, commonEventManager.Support.COMMON_EVENT_SCREEN_OFF]
      });
      commonEventManager.subscribe(this.screenEvents, (err, data) => {
        if (data?.event === commonEventManager.Support.COMMON_EVENT_SCREEN_OFF) {
          this.stopClock();
          this.wrist.screenOff();
        } else if (data?.event === commonEventManager.Support.COMMON_EVENT_SCREEN_ON) {
          this.startClock();
        }
      });
    } catch (e) {
      log.showError(`watch screen failed: ${e?.code} ${e?.message}`);
    }
  }

  /** Moving hands behind a blurred cover cost several times the plain face, and nobody can see them. */
  private tickFace(): void {
    if (!this.isCovered() && this.panel === WatchPanel.NONE) {
      this.faceNow = new Date();
    }
  }

  private tick(): void {
    this.now = new Date();
    this.tickFace();
    this.battery = batteryInfo.batterySOC;
    this.charging = batteryInfo.pluggedType !== batteryInfo.BatteryPluggedType.NONE;
    this.followCharger();
  }

  private followCharger(): void {
    if (this.store === undefined) {
      return;
    }
    const since: WatchUnplugged = this.unplugged;
    if (this.charging) {
      if (since.at !== 0) {
        this.setUnplugged({ at: 0, level: 0 });
      }
    } else if (since.at === 0 || this.battery > since.level + 1 || since.at > Date.now()) {
      // A higher level: it was charged while the watch was off.
      this.setUnplugged({ at: Date.now(), level: this.battery });
    }
  }

  private setUnplugged(since: WatchUnplugged): void {
    this.unplugged = since;
    this.save(KEY_UNPLUGGED, [since.at, since.level]);
  }

  private async reloadApps(): Promise<void> {
    this.apps = await this.appModel.load();
    log.showInfo(`apps: ${this.apps.length}`);
  }

  private async reloadNotifications(): Promise<void> {
    this.notifications = await this.notificationModel.load();
  }

  private async loadStore(): Promise<void> {
    try {
      const store = await preferences.getPreferences(getContext(this), STORE);
      const since = await store.get(KEY_UNPLUGGED, [0, 0]) as number[];
      this.unplugged = { at: since[0], level: since[1] };
      this.store = store;
      this.face = await this.store.get(KEY_FACE, this.high() !== this.dia() ? FIRST_SQUARE_FACE : 0) as number;
      this.grid = await this.store.get(KEY_GRID, this.grid) as boolean;
      this.raiseToWake = await this.store.get(KEY_WRIST, true) as boolean;
      this.cards = await this.store.get(KEY_CARDS, this.cards) as string[];
    } catch (e) {
      log.showError(`load choices failed: ${e?.code} ${e?.message}`);
    }
  }

  private saveWrist(): void {
    this.save(KEY_WRIST, this.raiseToWake);
  }

  private async save(key: string, value: preferences.ValueType): Promise<void> {
    try {
      await this.store?.put(key, value);
      await this.store?.flush();
    } catch (e) {
      log.showError(`save ${key} failed: ${e?.code} ${e?.message}`);
    }
  }

  /** With an app in front the key has already sent it to the background, so only the face shows then. */
  private onCrownPress(appInFront: boolean): void {
    log.showInfo(`crown press, app in front: ${appInFront}`);
    const now: number = Date.now();
    if (now - this.lastPress < DOUBLE_PRESS_MS) {
      this.lastPress = 0;
      this.closeAll();
      this.recentsOpen = true;
      return;
    }
    this.lastPress = now;
    this.lastFromApp = appInFront;
    if (this.closing) {
      this.closePanelNow();
    }
    const pageOpen: boolean = this.pickerOpen || this.wifiOpen || this.settingsOpen || this.recentsOpen || this.lampOn;
    if (appInFront || pageOpen) {
      this.closeAll();
    } else if (this.panel !== WatchPanel.NONE) {
      this.settle(false);
    } else {
      this.toggleLauncher(!this.launcherOpen);
    }
  }

  private closeAll(): void {
    this.launcherOpen = false;
    this.pickerOpen = false;
    this.settingsOpen = false;
    this.wifiOpen = false;
    this.recentsOpen = false;
    this.lampOn = false;
    this.closePanelNow();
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

  /** What stands behind a card. The stopwatch card is complete in itself. */
  private openCard(name: string): void {
    if (name === 'Calendar') {
      this.launch('org.oniroproject.watchapps', 'CalendarAbility', 'entry');
    } else if (name === 'Media') {
      this.launch('org.oniroproject.music', 'MainAbility', 'entry');
    } else if (name === 'Battery') {
      this.settingsPage = WatchPage.BATTERY;
      this.toggleSettings(true);
    }
  }

  private toggleSettings(open: boolean): void {
    animateTo({ duration: WatchStyle.SETTLE_MS, curve: Curve.EaseOut }, () => {
      this.settingsOpen = open;
    });
  }

  private toggleWifiPage(open: boolean): void {
    animateTo({ duration: WatchStyle.SETTLE_MS, curve: Curve.EaseOut }, () => {
      this.wifiOpen = open;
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
        onOpen: (item: WatchNotification): void => {
          this.closePanelNow();
          this.notificationModel.open(item);
          this.notificationModel.remove(item.key).then(() => this.reloadNotifications());
        },
        onClear: (): void => {
          this.notificationModel.clear().then(() => this.reloadNotifications());
        }
      })
    } else if (this.panel === WatchPanel.QUICK) {
      WatchQuickSettings({
        dia: this.dia(), battery: this.battery,
        onSettings: (): void => {
          this.settingsPage = WatchPage.MAIN;
          this.toggleSettings(true);
        },
        onLamp: (): void => {
          this.lampOn = true;
        }
      })
    } else if (this.panel === WatchPanel.TODAY) {
      WatchToday({
        dia: this.dia(), now: this.now, battery: this.battery,
        onCard: (name: string): void => this.openCard(name)
      })
    } else if (this.panel === WatchPanel.CARDS) {
      WatchCards({
        dia: this.dia(), now: this.now, battery: this.battery, cards: this.cards,
        onCard: (name: string): void => this.openCard(name),
        onChange: (cards: string[]): void => {
          this.cards = cards;
          this.save(KEY_CARDS, cards);
        }
      })
    }
  }

  /** The face and its edge panels; only these react to the panel gestures. */
  @Builder
  faceAndPanels() {
    Stack() {
      Stack() {
        WatchFace({
          face: this.face, dia: this.dia(), high: this.high(), now: this.faceNow, battery: this.battery,
          charging: this.charging
        })
        if (this.charging && this.face < FIRST_SQUARE_FACE) {
          WatchChargeBadge({ dia: this.dia(), battery: this.battery })
        }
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
    return this.launcherOpen || this.settingsOpen || this.recentsOpen;
  }

  private coverTransition(): TransitionEffect {
    return TransitionEffect.OPACITY.combine(TransitionEffect.scale({ x: 0.8, y: 0.8 }));
  }

  build() {
    Stack() {
      this.faceAndPanels()
      if (this.launcherOpen) {
        WatchLauncher({
          dia: this.dia(), apps: this.apps, grid: this.grid,
          onLaunch: (app: WatchApp): void => this.launch(app.bundleName, app.abilityName, app.moduleName),
          onGrid: (grid: boolean): void => {
            this.getUIContext().animateTo({ duration: WatchStyle.SETTLE_MS }, () => {
              this.grid = grid;
            });
            this.save(KEY_GRID, grid);
          },
          onClose: (): void => this.toggleLauncher(false)
        })
          .transition(this.coverTransition())
      }
      if (this.settingsOpen) {
        WatchSettings({
          dia: this.dia(), page: this.settingsPage,
          onFaces: (): void => {
            this.pickerOpen = true;
          },
          onWifi: (): void => this.toggleWifiPage(true),
          onClose: (): void => this.toggleSettings(false)
        })
          .transition(this.coverTransition())
      }
      if (this.wifiOpen) {
        WatchWifi({
          dia: this.dia(), round: this.screenProp.width === this.screenProp.height,
          onClose: (): void => this.toggleWifiPage(false)
        })
          .transition(this.coverTransition())
      }
      if (this.pickerOpen) {
        WatchFacePicker({
          dia: this.dia(), high: this.high(), now: this.now, battery: this.battery, current: this.face,
          onChoose: (face: number): void => {
            this.face = face;
            this.closeAll();
            this.save(KEY_FACE, face);
          }
        })
          .transition(this.coverTransition().animation({ duration: WatchStyle.SETTLE_MS }))
      }
      if (this.recentsOpen) {
        WatchRecents({
          dia: this.dia(), screenW: px2vp(this.screenProp.width), screenH: px2vp(this.screenProp.height),
          now: this.now, battery: this.battery, face: this.face, apps: this.apps, fromApp: this.lastFromApp,
          onClose: (): void => {
            this.recentsOpen = false;
          }
        })
          .transition(TransitionEffect.OPACITY.animation({ duration: WatchStyle.SETTLE_MS }))
      }
      if (this.lampOn) {
        // The whole screen in white: a watch has no other lamp.
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor(Color.White)
          .onClick(() => {
            this.lampOn = false;
          })
      }
    }
    .id('WatchShell')
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
  }
}
