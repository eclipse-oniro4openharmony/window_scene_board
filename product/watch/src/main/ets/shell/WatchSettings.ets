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
import audio from '@ohos.multimedia.audio';
import batteryInfo from '@ohos.batteryInfo';
import brightness from '@ohos.brightness';
import deviceInfo from '@ohos.deviceInfo';
import power from '@ohos.power';
import settings from '@ohos.settings';
import wifiManager from '@ohos.wifiManager';
import { ArcList, ArcListAttribute, ArcListItem, ArcListItemAttribute, ArcScrollBar, LengthMetrics } from '@kit.ArkUI';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { WatchBatteryCard } from './WatchCardViews';
import { WatchRow, WatchSlider, WatchTitle } from './WatchParts';
import { WatchStyle, takeCrown } from './WatchStyle';

const TAG = 'WatchSettings';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.HOME, TAG);
const BRIGHTNESS_MAX = 255;
const SLEEP_MS: number[] = [15000, 30000, 60000, 120000, 300000];
const SLEEP_DEFAULT = 30000;
const VOLUME_NAMES: string[] = ['Media', 'Calls and alerts', 'Alarm'];
const VOLUME_TYPES: audio.AudioVolumeType[] = [audio.AudioVolumeType.MEDIA, audio.AudioVolumeType.RINGTONE,
  audio.AudioVolumeType.ALARM];
const RESTART = 'Restart';
const POWER_OFF = 'Power off';

const EDGE_WIDTH = 0.08;

export enum WatchPage {
  MAIN,
  DISPLAY,
  SLEEP,
  SOUND,
  BATTERY,
  SYSTEM
}

/** The last time off the charger, in AppStorage under 'watchUnplugged'. */
export interface WatchUnplugged {
  /** In ms; 0 on the charger. */
  at: number;
  level: number;
}

/** Below this use the rest of the time is only a guess. */
const USED_ENOUGH = 5;
const BATTERY_READ_MS = 5000;
const HOUR_MS = 3600000;

function spanText(ms: number): string {
  const minutes = Math.floor(ms / 60000);
  const hours = Math.floor(minutes / 60);
  if (hours >= 24) {
    return `${Math.floor(hours / 24)} d ${hours % 24} h`;
  }
  return hours > 0 ? `${hours} h ${minutes % 60} min` : `${minutes} min`;
}

function healthText(): string {
  switch (batteryInfo.healthStatus) {
    case batteryInfo.BatteryHealthState.GOOD:
      return 'Good';
    case batteryInfo.BatteryHealthState.OVERHEAT:
      return 'Too hot';
    case batteryInfo.BatteryHealthState.OVERVOLTAGE:
      return 'Voltage too high';
    case batteryInfo.BatteryHealthState.COLD:
      return 'Too cold';
    case batteryInfo.BatteryHealthState.DEAD:
      return 'Worn out';
    default:
      return 'Unknown';
  }
}

function wifiText(): string {
  if (!wifiManager.isWifiActive()) {
    return 'Off';
  }
  try {
    const info: wifiManager.WifiLinkedInfo = wifiManager.getLinkedInfoSync();
    return info.connState === wifiManager.ConnState.CONNECTED ? info.ssid : 'Not connected';
  } catch (e) {
    // Thrown whenever there is no connection
    return 'Not connected';
  }
}

function readSleep(context: Context): number {
  try {
    return Number(settings.getValueSync(context, settings.display.SCREEN_OFF_TIMEOUT, SLEEP_DEFAULT.toString()));
  } catch (e) {
    log.showError(`read sleep failed: ${e?.code} ${e?.message}`);
    return SLEEP_DEFAULT;
  }
}

function sleepText(ms: number): string {
  return ms < 60000 ? `${ms / 1000} s` : `${Math.round(ms / 60000)} min`;
}

/** The first page of the settings. */
@Component
struct WatchMainPage {
  /** The row in the middle at first. */
  first: number = 1;
  @Prop dia: number = 233;
  @State wifi: string = '';
  open: (page: WatchPage) => void = () => {
  };
  onFaces: () => void = () => {
  };
  onWifi: () => void = () => {
  };
  private readWifi = (): void => {
    this.wifi = wifiText();
  };

  aboutToAppear(): void {
    this.readWifi();
    try {
      wifiManager.on('wifiStateChange', this.readWifi);
      wifiManager.on('wifiConnectionChange', this.readWifi);
    } catch (e) {
      log.showError(`listen failed: ${e?.code} ${e?.message}`);
    }
  }

  aboutToDisappear(): void {
    try {
      wifiManager.off('wifiStateChange', this.readWifi);
      wifiManager.off('wifiConnectionChange', this.readWifi);
    } catch (e) {
      log.showError(`unlisten failed: ${e?.code} ${e?.message}`);
    }
  }

  private scroller: Scroller = new Scroller();

  build() {
    Stack() {
      ArcList({ scroller: this.scroller, initialIndex: this.first }) {
        ArcListItem() {
          WatchTitle({ text: 'Settings', dia: this.dia })
        }
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.wifi'), title: 'WLAN', dia: this.dia, sub: this.wifi, arrow: true,
            press: (): void => this.onWifi()
          })
        }
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.sun_max_fill'), title: 'Display', dia: this.dia, tint: WatchStyle.GREEN, arrow: true,
            press: (): void => this.open(WatchPage.DISPLAY)
          })
        }
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.speaker_wave_2_fill'), title: 'Sound', dia: this.dia, tint: WatchStyle.VIOLET, arrow: true,
            press: (): void => this.open(WatchPage.SOUND)
          })
        }
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.watch_fill'), title: 'Watch face', dia: this.dia, tint: WatchStyle.SKY, arrow: true,
            press: (): void => this.onFaces()
          })
        }
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.battery_75percent'), title: 'Battery', dia: this.dia, tint: '#37B24D', arrow: true,
            press: (): void => this.open(WatchPage.BATTERY)
          })
        }
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.gearshape_fill'), title: 'System', dia: this.dia, tint: '#5C6370', arrow: true,
            press: (): void => this.open(WatchPage.SYSTEM)
          })
        }
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .space(LengthMetrics.vp(4))
      .id('WatchMainPageList')
      .focusable(true)
      .onAppear(() => takeCrown(this.getUIContext(), 'WatchMainPageList'))

      ArcScrollBar({ scroller: this.scroller, state: BarState.Auto })
    }
    .width('100%')
    .height('100%')
  }
}

/** Brightness and the time until the screen goes off. */
@Component
struct WatchDisplayPage {
  @Prop dia: number = 233;
  @State light: number = 128;
  @State sleep: string = '';
  @StorageLink('watchWrist') raiseToWake: boolean = true;
  open: (page: WatchPage) => void = () => {
  };

  aboutToAppear(): void {
    try {
      this.light = Number(settings.getValueSync(getContext(this), settings.display.SCREEN_BRIGHTNESS_STATUS, '128'));
    } catch (e) {
      log.showError(`read brightness failed: ${e?.code} ${e?.message}`);
    }
    this.sleep = sleepText(readSleep(getContext(this)));
  }

  private setLight(value: number): void {
    this.light = value;
    try {
      brightness.setValue(Math.max(1, Math.round(value)));
    } catch (e) {
      log.showError(`set brightness failed: ${e?.code} ${e?.message}`);
    }
  }

  private scroller: Scroller = new Scroller();

  build() {
    Stack() {
      ArcList({ scroller: this.scroller, initialIndex: 1 }) {
        ArcListItem() {
          WatchTitle({ text: 'Display', dia: this.dia })
        }
        ArcListItem() {
          WatchSlider({
            title: 'Brightness', value: this.light, max: BRIGHTNESS_MAX, dia: this.dia,
            low: $r('sys.symbol.sun_min'), high: $r('sys.symbol.sun_max_fill'),
            changed: (v: number): void => this.setLight(v)
          })
        }
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.moon_fill'), title: 'Sleep', dia: this.dia, sub: this.sleep, tint: WatchStyle.VIOLET, arrow: true,
            press: (): void => this.open(WatchPage.SLEEP)
          })
        }
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.hand_raised_fingers_spread'), title: 'Raise to wake', dia: this.dia,
            on: this.raiseToWake, tint: WatchStyle.SKY, hasSwitch: true,
            press: (): void => {
              this.raiseToWake = !this.raiseToWake;
            },
            switched: (on: boolean): void => {
              this.raiseToWake = on;
            }
          })
        }
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .space(LengthMetrics.vp(4))
      .id('WatchDisplayPageList')
      .focusable(true)
      .onAppear(() => takeCrown(this.getUIContext(), 'WatchDisplayPageList'))

      ArcScrollBar({ scroller: this.scroller, state: BarState.Auto })
    }
    .width('100%')
    .height('100%')
  }
}

/** The choices for the time until the screen goes off. */
@Component
struct WatchSleepPage {
  @Prop dia: number = 233;
  @State current: number = 0;
  done: () => void = () => {
  };

  aboutToAppear(): void {
    this.current = readSleep(getContext(this));
  }

  private choose(ms: number): void {
    try {
      settings.setValueSync(getContext(this), settings.display.SCREEN_OFF_TIMEOUT, ms.toString());
      this.current = ms;
    } catch (e) {
      log.showError(`set sleep failed: ${e?.code} ${e?.message}`);
    }
    this.done();
  }

  private scroller: Scroller = new Scroller();

  build() {
    Stack() {
      ArcList({ scroller: this.scroller, initialIndex: 1 }) {
        ArcListItem() {
          WatchTitle({ text: 'Sleep after', dia: this.dia })
        }
        ForEach(SLEEP_MS, (ms: number) => {
          ArcListItem() {
            WatchRow({
              title: sleepText(ms), sub: ms === this.current ? 'Selected' : '', dia: this.dia,
              press: (): void => this.choose(ms)
            })
          }
        }, (ms: number) => `${ms}/${ms === this.current}`)
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .space(LengthMetrics.vp(4))
      .id('WatchSleepPageList')
      .focusable(true)
      .onAppear(() => takeCrown(this.getUIContext(), 'WatchSleepPageList'))

      ArcScrollBar({ scroller: this.scroller, state: BarState.Auto })
    }
    .width('100%')
    .height('100%')
  }
}

/** One slider for each kind of sound. */
@Component
struct WatchSoundPage {
  @Prop dia: number = 233;
  @State volumes: number[] = [0, 0, 0];
  @State silent: boolean = false;
  private group: audio.AudioVolumeGroupManager | undefined = undefined;

  aboutToAppear(): void {
    try {
      const group = audio.getAudioManager().getVolumeManager().getVolumeGroupManagerSync(audio.DEFAULT_VOLUME_GROUP_ID);
      this.group = group;
      this.volumes = VOLUME_TYPES.map((type: audio.AudioVolumeType) => group.getVolumeSync(type));
      this.silent = group.getRingerModeSync() === audio.AudioRingMode.RINGER_MODE_SILENT;
    } catch (e) {
      log.showError(`read volume failed: ${e?.code} ${e?.message}`);
    }
  }

  private maxOf(i: number): number {
    try {
      return this.group?.getMaxVolumeSync(VOLUME_TYPES[i]) ?? 15;
    } catch (e) {
      return 15;
    }
  }

  private setVolume(i: number, value: number): void {
    this.volumes[i] = value;
    this.group?.setVolume(VOLUME_TYPES[i], value).catch((e: Error) => {
      log.showError(`set volume failed: ${e?.message}`);
    });
  }

  private setSilent(on: boolean): void {
    this.silent = on;
    this.group?.setRingerMode(on ? audio.AudioRingMode.RINGER_MODE_SILENT : audio.AudioRingMode.RINGER_MODE_NORMAL)
      .catch((e: Error) => {
        log.showError(`set silent failed: ${e?.message}`);
      });
  }

  private scroller: Scroller = new Scroller();

  build() {
    Stack() {
      ArcList({ scroller: this.scroller, initialIndex: 1 }) {
        ArcListItem() {
          WatchTitle({ text: 'Sound', dia: this.dia })
        }
        ForEach(VOLUME_NAMES, (name: string, i: number) => {
          ArcListItem() {
            WatchSlider({
              title: name, value: this.volumes[i], max: this.maxOf(i), dia: this.dia,
              changed: (v: number): void => this.setVolume(i, v)
            })
          }
        }, (name: string) => name)
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.bell_slash_fill'), title: 'Silent', on: this.silent, hasSwitch: true, dia: this.dia,
            tint: WatchStyle.VIOLET, switched: (on: boolean): void => this.setSilent(on)
          })
        }
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .space(LengthMetrics.vp(4))
      .id('WatchSoundPageList')
      .focusable(true)
      .onAppear(() => takeCrown(this.getUIContext(), 'WatchSoundPageList'))

      ArcScrollBar({ scroller: this.scroller, state: BarState.Auto })
    }
    .width('100%')
    .height('100%')
  }
}

/** How the battery is doing, and the settings that make it last longer. */
@Component
struct WatchBatteryPage {
  @Prop dia: number = 233;
  @State level: number = batteryInfo.batterySOC;
  @State temperature: number = 0;
  @State health: string = '';
  @State now: number = Date.now();
  @State sleep: string = '';
  @StorageProp('watchCharging') charging: boolean = false;
  @StorageProp('watchUnplugged') unplugged: WatchUnplugged = { at: 0, level: 0 };
  @StorageLink('watchWrist') raiseToWake: boolean = true;
  open: (page: WatchPage) => void = () => {
  };
  private timer: number = -1;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.sleep = sleepText(readSleep(getContext(this)));
    this.read();
    this.timer = setInterval(() => this.read(), BATTERY_READ_MS);
  }

  aboutToDisappear(): void {
    clearInterval(this.timer);
  }

  private read(): void {
    this.level = batteryInfo.batterySOC;
    this.temperature = batteryInfo.batteryTemperature / 10;
    this.health = healthText();
    this.now = Date.now();
  }

  private used(): number {
    return Math.max(0, this.unplugged.level - this.level);
  }

  private elapsed(): number {
    return Math.max(0, this.now - this.unplugged.at);
  }

  private timeTitle(): string {
    if (this.charging) {
      return this.level < 100 ? 'Charging' : 'Fully charged';
    }
    if (this.used() >= USED_ENOUGH) {
      // Whole hours: more would look more certain than it is.
      const left: number = this.elapsed() / this.used() * this.level;
      return left < HOUR_MS ? '< 1 h left' :
        `≈ ${spanText(Math.round(left / HOUR_MS) * HOUR_MS).replace(' 0 min', '')} left`;
    }
    return spanText(this.elapsed());
  }

  private timeNote(): string {
    if (this.charging) {
      return 'On the charger';
    }
    return this.used() >= USED_ENOUGH ? `${this.used()}% in ${spanText(this.elapsed())}` : 'On battery';
  }

  build() {
    Stack() {
      ArcList({ scroller: this.scroller, initialIndex: 1 }) {
        ArcListItem() {
          WatchTitle({ text: 'Battery', dia: this.dia })
        }
        ArcListItem() {
          WatchBatteryCard({ dia: this.dia, battery: this.level })
        }
        ArcListItem() {
          WatchRow({
            symbol: this.charging ? $r('sys.symbol.battery_bolt') : $r('sys.symbol.battery_75percent'),
            title: this.timeTitle(), dia: this.dia, sub: this.timeNote(), tint: '#37B24D'
          })
        }
        ArcListItem() {
          WatchRow({ title: `${this.temperature.toFixed(1)} °C`, dia: this.dia, sub: 'Temperature' })
        }
        ArcListItem() {
          WatchRow({ title: this.health, dia: this.dia, sub: 'Condition' })
        }
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.moon_fill'), title: 'Sleep', dia: this.dia, sub: this.sleep, tint: WatchStyle.VIOLET,
            arrow: true, press: (): void => this.open(WatchPage.SLEEP)
          })
        }
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.hand_raised_fingers_spread'), title: 'Raise to wake', dia: this.dia,
            on: this.raiseToWake, tint: WatchStyle.SKY, hasSwitch: true,
            press: (): void => {
              this.raiseToWake = !this.raiseToWake;
            },
            switched: (on: boolean): void => {
              this.raiseToWake = on;
            }
          })
        }
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .space(LengthMetrics.vp(4))
      .id('WatchBatteryPageList')
      .focusable(true)
      .onAppear(() => takeCrown(this.getUIContext(), 'WatchBatteryPageList'))

      ArcScrollBar({ scroller: this.scroller, state: BarState.Auto })
    }
    .width('100%')
    .height('100%')
  }
}

/** What this watch is, and the way to turn it off. */
@Component
struct WatchSystemPage {
  @Prop dia: number = 233;
  @State asked: string = '';

  /** The first tap asks, the second one does it. */
  private run(name: string): void {
    if (this.asked !== name) {
      this.asked = name;
      return;
    }
    try {
      if (name === RESTART) {
        power.reboot('reboot_by_user');
      } else {
        power.shutdown('shutdown_by_user');
      }
    } catch (e) {
      log.showError(`${name} failed: ${e?.code} ${e?.message}`);
    }
  }

  private scroller: Scroller = new Scroller();

  build() {
    Stack() {
      ArcList({ scroller: this.scroller, initialIndex: 1 }) {
        ArcListItem() {
          WatchTitle({ text: 'System', dia: this.dia })
        }
        ArcListItem() {
          WatchRow({
            title: deviceInfo.marketName, dia: this.dia, sub: 'Model'
          })
        }
        ArcListItem() {
          WatchRow({
            title: deviceInfo.displayVersion, dia: this.dia, sub: 'Version'
          })
        }
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.arrow_clockwise'), title: RESTART, dia: this.dia, tint: '#5C6370', sub: this.asked === RESTART ? 'Tap again' : '',
            press: (): void => this.run(RESTART)
          })
        }
        ArcListItem() {
          WatchRow({
            symbol: $r('sys.symbol.power'), title: POWER_OFF, dia: this.dia, tint: '#E84026', sub: this.asked === POWER_OFF ? 'Tap again' : '',
            press: (): void => this.run(POWER_OFF)
          })
        }
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .space(LengthMetrics.vp(4))
      .id('WatchSystemPageList')
      .focusable(true)
      .onAppear(() => takeCrown(this.getUIContext(), 'WatchSystemPageList'))

      ArcScrollBar({ scroller: this.scroller, state: BarState.Auto })
    }
    .width('100%')
    .height('100%')
  }
}

/** Settings for a watch: the phone's Settings app has no layout for one. */
@Component
export struct WatchSettings {
  @Prop dia: number = 233;
  @State page: WatchPage = WatchPage.MAIN;
  onFaces: () => void = () => {
  };
  onWifi: () => void = () => {
  };
  onClose: () => void = () => {
  };

  /** The row the open page belongs to, to come back to it. */
  private mainRow: number = 1;
  /** Opened right on a page, from a card: going back from it closes the settings. */
  private direct: WatchPage = WatchPage.MAIN;
  /** The page the sleep times were opened from. */
  private sleepFrom: WatchPage = WatchPage.DISPLAY;

  aboutToAppear(): void {
    this.direct = this.page;
  }

  private open(page: WatchPage): void {
    if (page === WatchPage.SLEEP) {
      this.sleepFrom = this.page;
    }
    this.getUIContext().animateTo({ duration: WatchStyle.SETTLE_MS, curve: Curve.EaseOut }, () => {
      this.page = page;
    });
  }

  private swiped(e: GestureEvent): void {
    if (e.offsetX > this.dia * WatchStyle.CLOSE_THRESHOLD) {
      this.back();
    }
  }

  private back(): void {
    if (this.page === WatchPage.MAIN || this.page === this.direct) {
      this.onClose();
    } else {
      this.open(this.page === WatchPage.SLEEP ? this.sleepFrom : WatchPage.MAIN);
    }
  }

  build() {
    Stack() {
      if (this.page === WatchPage.MAIN) {
        WatchMainPage({
          dia: this.dia, onFaces: this.onFaces, onWifi: this.onWifi,
          first: this.mainRow,
          open: (page: WatchPage): void => {
            this.mainRow = page === WatchPage.DISPLAY ? 2 : page === WatchPage.SOUND ? 3 :
              page === WatchPage.BATTERY ? 5 : 6;
            this.open(page);
          }
        })
          .transition(TransitionEffect.OPACITY)
      } else if (this.page === WatchPage.DISPLAY) {
        WatchDisplayPage({ dia: this.dia, open: (page: WatchPage): void => this.open(page) })
          .transition(TransitionEffect.OPACITY)
      } else if (this.page === WatchPage.SLEEP) {
        WatchSleepPage({ dia: this.dia, done: (): void => this.back() })
          .transition(TransitionEffect.OPACITY)
      } else if (this.page === WatchPage.SOUND) {
        WatchSoundPage({ dia: this.dia })
          .transition(TransitionEffect.OPACITY)
      } else if (this.page === WatchPage.BATTERY) {
        WatchBatteryPage({ dia: this.dia, open: (page: WatchPage): void => this.open(page) })
          .transition(TransitionEffect.OPACITY)
      } else {
        WatchSystemPage({ dia: this.dia })
          .transition(TransitionEffect.OPACITY)
      }

      // A slider takes every swipe that starts on it, so the very edge always goes back.
      Column()
        .width(this.dia * EDGE_WIDTH)
        .height('100%')
        .position({ x: 0, y: 0 })
        .gesture(PanGesture({ direction: PanDirection.Horizontal, distance: 8 })
          .onActionEnd((e: GestureEvent) => this.swiped(e)))
    }
    .width('100%')
    .height('100%')
    .linearGradient({ angle: 180, colors: [[WatchStyle.PAGE_TOP, 0], [WatchStyle.PAGE_BOTTOM, 1]] })
    // Not a priority gesture: a slider under the finger moves instead.
    .gesture(PanGesture({ direction: PanDirection.Horizontal, distance: 20 })
      .onActionEnd((e: GestureEvent) => this.swiped(e)))
  }
}
