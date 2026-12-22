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
import power from '@ohos.power';
import wifiManager from '@ohos.wifiManager';
import audio from '@ohos.multimedia.audio';
import { ArcList, ArcListAttribute, ArcListItem, ArcListItemAttribute, ArcSwiper, ArcSwiperAttribute,
  LengthMetrics } from '@kit.ArkUI';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { WatchNotification } from './WatchModel';
import { WatchStyle, clockText, dateText, takeCrown } from './WatchStyle';

const WIFI_CHECK_MS = 4000;

const TAG = 'WatchPanels';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.HOME, TAG);

@Component
struct WatchHeader {
  @Prop dia: number;
  @Prop now: Date;

  build() {
    Column() {
      Text(clockText(this.now)).fontSize(this.dia * 0.1).fontWeight(FontWeight.Bold).fontColor(WatchStyle.TEXT)
      Text(dateText(this.now)).fontSize(this.dia * 0.055).fontColor(WatchStyle.TEXT_DIM)
    }
    .width('100%')
    .padding({ top: this.dia * 0.04 })
  }
}

/** Swipe up from the face. */
@Component
export struct WatchNotifications {
  @Prop dia: number = 233;
  @Prop now: Date = new Date();
  @Prop items: WatchNotification[] = [];
  onClear: () => void = () => {
  };

  build() {
    Column() {
      WatchHeader({ dia: this.dia, now: this.now })
      if (this.items.length === 0) {
        Text('No notifications')
          .fontSize(this.dia * 0.08)
          .fontColor(WatchStyle.TEXT)
          .layoutWeight(1)
          .margin({ bottom: this.dia * 0.2 })
      } else {
        ArcList() {
          ForEach(this.items, (n: WatchNotification) => {
            ArcListItem() {
              Column({ space: 2 }) {
                Text(n.title).fontSize(this.dia * 0.07).fontWeight(FontWeight.Medium).fontColor(WatchStyle.TEXT)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(n.text).fontSize(this.dia * 0.06).fontColor(WatchStyle.TEXT_DIM)
                  .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .width(this.dia * 0.84)
              .padding(this.dia * 0.05)
              .borderRadius(this.dia * 0.1)
              .backgroundColor(WatchStyle.TILE)
            }
          }, (n: WatchNotification) => `${n.key}${n.title}${n.text}`)
          ArcListItem() {
            Button('Clear all').fontSize(this.dia * 0.065).backgroundColor(WatchStyle.TILE)
              .fontColor(WatchStyle.ACCENT).onClick(() => this.onClear())
          }
        }
        .id('WatchNotificationList')
        .focusable(true)
        .onAppear(() => takeCrown(this.getUIContext(), 'WatchNotificationList'))
        .width('100%')
        .layoutWeight(1)
        .space(LengthMetrics.vp(4))
      }
    }
    .width('100%')
    .height('100%')
  }
}

/** A round quick settings button. A component: @Builder parameters do not refresh. */
@Component
struct WatchTile {
  @Prop on: boolean = false;
  @Prop dia: number;
  symbol: Resource = $r('sys.symbol.gearshape');
  label: string = '';
  action: () => void = () => {
  };

  build() {
    Column({ space: this.dia * 0.015 }) {
      SymbolGlyph(this.symbol)
        .fontSize(this.dia * 0.12)
        .fontColor([WatchStyle.TEXT])
        .width(this.dia * 0.23)
        .height(this.dia * 0.23)
        .borderRadius(this.dia * 0.115)
        .backgroundColor(this.on ? WatchStyle.TILE_ON : WatchStyle.TILE)
      Text(this.label).fontSize(this.dia * 0.055).fontColor(WatchStyle.TEXT)
    }
    .width(this.dia * 0.3)
    .onClick(() => this.action())
  }
}

/** Swipe down from the face. */
@Component
export struct WatchQuickSettings {
  @Prop dia: number = 233;
  @State wifiOn: boolean = false;
  @State silent: boolean = false;
  @State powerPage: boolean = false;
  onSettings: () => void = () => {
  };
  private wifiTimer: number = -1;

  /** Shows what the system reports: enabling can fail, for example without a WLAN device. */
  private readWifi = (): void => {
    this.wifiOn = wifiManager.isWifiActive();
  };

  aboutToDisappear(): void {
    clearTimeout(this.wifiTimer);
    try {
      wifiManager.off('wifiStateChange', this.readWifi);
    } catch (e) {
      log.showError(`wifi listener failed: ${e?.code} ${e?.message}`);
    }
  }

  aboutToAppear(): void {
    try {
      this.readWifi();
      wifiManager.on('wifiStateChange', this.readWifi);
      this.silent = audio.getAudioManager().getVolumeManager().getVolumeGroupManagerSync(audio.DEFAULT_VOLUME_GROUP_ID)
        .getRingerModeSync() === audio.AudioRingMode.RINGER_MODE_SILENT;
    } catch (e) {
      log.showError(`read quick settings failed: ${e?.code} ${e?.message}`);
    }
  }

  private toggleWifi(): void {
    try {
      if (this.wifiOn) {
        wifiManager.disableWifi();
      } else {
        wifiManager.enableWifi();
      }
      this.wifiOn = !this.wifiOn;
      clearTimeout(this.wifiTimer);
      this.wifiTimer = setTimeout(this.readWifi, WIFI_CHECK_MS);
    } catch (e) {
      log.showError(`toggle wifi failed: ${e?.code} ${e?.message}`);
    }
  }

  private async toggleSilent(): Promise<void> {
    try {
      const group = await audio.getAudioManager().getVolumeManager().getVolumeGroupManager(
        audio.DEFAULT_VOLUME_GROUP_ID);
      await group.setRingerMode(this.silent ? audio.AudioRingMode.RINGER_MODE_NORMAL :
        audio.AudioRingMode.RINGER_MODE_SILENT);
      this.silent = !this.silent;
    } catch (e) {
      log.showError(`toggle silent failed: ${e?.code} ${e?.message}`);
    }
  }

  private powerAction(reboot: boolean): void {
    try {
      if (reboot) {
        power.reboot('reboot_by_user');
      } else {
        power.shutdown('shutdown_by_user');
      }
    } catch (e) {
      log.showError(`power action failed: ${e?.code} ${e?.message}`);
    }
  }

  build() {
    Column({ space: this.dia * 0.05 }) {
      if (this.powerPage) {
        Row({ space: this.dia * 0.06 }) {
          WatchTile({
            symbol: $r('sys.symbol.arrow_clockwise'), label: 'Restart', dia: this.dia,
            action: (): void => this.powerAction(true)
          })
          WatchTile({
            symbol: $r('sys.symbol.power'), label: 'Power off', dia: this.dia,
            action: (): void => this.powerAction(false)
          })
        }
        Button('Back').fontSize(this.dia * 0.065).backgroundColor(WatchStyle.TILE).fontColor(WatchStyle.TEXT)
          .onClick(() => {
            this.powerPage = false;
          })
      } else {
        Row({ space: this.dia * 0.06 }) {
          WatchTile({
            symbol: $r('sys.symbol.wifi'), label: 'WLAN', on: this.wifiOn, dia: this.dia,
            action: (): void => this.toggleWifi()
          })
          WatchTile({
            symbol: $r('sys.symbol.bell_slash'), label: 'Silent', on: this.silent, dia: this.dia,
            action: (): void => {
              this.toggleSilent();
            }
          })
        }
        Row({ space: this.dia * 0.06 }) {
          WatchTile({
            symbol: $r('sys.symbol.gearshape'), label: 'Settings', dia: this.dia,
            action: (): void => this.onSettings()
          })
          WatchTile({
            symbol: $r('sys.symbol.power'), label: 'Power', dia: this.dia,
            action: (): void => {
              this.powerPage = true;
            }
          })
        }
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }
}

/** Swipe right from the face: the month at a glance. */
@Component
export struct WatchToday {
  @Prop dia: number = 233;
  @Prop now: Date = new Date();
  @Prop battery: number = 100;

  private cells(): string[] {
    const first = new Date(this.now.getFullYear(), this.now.getMonth(), 1);
    const count = new Date(this.now.getFullYear(), this.now.getMonth() + 1, 0).getDate();
    const cells: string[] = [];
    for (let i = 0; i < (first.getDay() + 6) % 7; i++) {
      cells.push('');
    }
    for (let d = 1; d <= count; d++) {
      cells.push(d.toString());
    }
    return cells;
  }

  build() {
    Column({ space: this.dia * 0.02 }) {
      WatchHeader({ dia: this.dia, now: this.now })
      Grid() {
        ForEach(['M', 'T', 'W', 'T', 'F', 'S', 'S'], (d: string) => {
          GridItem() {
            Text(d).fontSize(this.dia * 0.05).fontColor(WatchStyle.ACCENT)
          }
        }, (d: string, i: number) => `${d}${i}`)
        ForEach(this.cells(), (d: string) => {
          GridItem() {
            Text(d)
              .fontSize(this.dia * 0.05)
              .fontColor(WatchStyle.TEXT)
              .textAlign(TextAlign.Center)
              .width(this.dia * 0.075)
              .height(this.dia * 0.075)
              .borderRadius(this.dia * 0.0375)
              .backgroundColor(d === this.now.getDate().toString() ? WatchStyle.TILE_ON : Color.Transparent)
          }
        }, (d: string, i: number) => `${d}_${i}_${this.now.getDate()}`)
      }
      .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr')
      .rowsGap(this.dia * 0.005)
      .width(this.dia * 0.68)
      .height(this.dia * 0.56)

      Text(`Battery ${this.battery}%`).fontSize(this.dia * 0.055).fontColor(WatchStyle.TEXT_DIM)
    }
    .width('100%')
    .height('100%')
  }
}

/** Swipe left from the face: a stopwatch card and a battery card. */
@Component
export struct WatchCards {
  @Prop dia: number = 233;
  @Prop battery: number = 100;
  @State elapsed: number = 0;
  @State running: boolean = false;
  private startedAt: number = 0;
  private timer: number = -1;

  aboutToDisappear(): void {
    clearInterval(this.timer);
  }

  private toggle(): void {
    if (this.running) {
      clearInterval(this.timer);
    } else {
      this.startedAt = Date.now() - this.elapsed;
      this.timer = setInterval(() => {
        this.elapsed = Date.now() - this.startedAt;
      }, 100);
    }
    this.running = !this.running;
  }

  private text(): string {
    const s = Math.floor(this.elapsed / 1000);
    const two = (n: number): string => n.toString().padStart(2, '0');
    return `${two(Math.floor(s / 60))}:${two(s % 60)}.${Math.floor(this.elapsed / 100) % 10}`;
  }

  build() {
    Stack() {
      ArcSwiper() {
        Column({ space: this.dia * 0.06 }) {
          Text('Stopwatch').fontSize(this.dia * 0.07).fontColor(WatchStyle.ACCENT)
          Text(this.text()).fontSize(this.dia * 0.17).fontWeight(FontWeight.Bold).fontColor(WatchStyle.TEXT)
          Row({ space: this.dia * 0.05 }) {
            Button(this.running ? 'Stop' : 'Start').fontSize(this.dia * 0.065).backgroundColor(WatchStyle.TILE_ON)
              .onClick(() => this.toggle())
            Button('Reset').fontSize(this.dia * 0.065).backgroundColor(WatchStyle.TILE).enabled(!this.running)
              .onClick(() => {
                this.elapsed = 0;
              })
          }
        }
        .width('100%').height('100%').justifyContent(FlexAlign.Center)

        Stack() {
          Progress({ value: this.battery, total: 100, type: ProgressType.Ring })
            .width(this.dia * 0.6).height(this.dia * 0.6).color('#37B24D').backgroundColor('#1FFFFFFF')
            .style({ strokeWidth: this.dia * 0.05 })
          Column() {
            Text(`${this.battery}%`).fontSize(this.dia * 0.15).fontWeight(FontWeight.Bold).fontColor(WatchStyle.TEXT)
            Text('Battery').fontSize(this.dia * 0.06).fontColor(WatchStyle.TEXT_DIM)
          }
        }
        .width('100%').height('100%')
      }
      .vertical(true)
      .id('WatchCardsSwiper')
      .focusable(true)
      .onAppear(() => takeCrown(this.getUIContext(), 'WatchCardsSwiper'))
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }
}
