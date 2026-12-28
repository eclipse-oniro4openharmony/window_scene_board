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
import wifiManager from '@ohos.wifiManager';
import { ArcList, ArcListAttribute, ArcListItem, ArcListItemAttribute, ArcSwiper, ArcSwiperAttribute,
  LengthMetrics } from '@kit.ArkUI';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { WatchBatteryCard, WatchCalendarCard, WatchMediaCard, WatchStopwatchCard } from './WatchCardViews';
import { WatchNotification } from './WatchModel';
import { WatchPill, WatchRoundButton } from './WatchParts';
import { WatchStyle, clockText, dateText, takeCrown } from './WatchStyle';

const TAG = 'WatchPanels';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.HOME, TAG);
const WIFI_CHECK_MS = 4000;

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
    .padding({ top: this.dia * 0.02, bottom: this.dia * 0.02 })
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
  onOpen: (item: WatchNotification) => void = () => {
  };

  build() {
    Column() {
      WatchHeader({ dia: this.dia, now: this.now })
      if (this.items.length === 0) {
        Column({ space: this.dia * 0.05 }) {
          SymbolGlyph($r('sys.symbol.ellipsis_message_fill')).fontSize(this.dia * 0.2).fontColor(['#B3FFFFFF'])
          Text('No notifications').fontSize(this.dia * 0.075).fontColor(WatchStyle.TEXT)
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .margin({ bottom: this.dia * 0.16 })
      } else {
        ArcList() {
          ForEach(this.items, (n: WatchNotification) => {
            ArcListItem() {
              Column({ space: 2 }) {
                Text(n.title).fontSize(this.dia * 0.072).fontWeight(FontWeight.Medium).fontColor(WatchStyle.TEXT)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(n.text).fontSize(this.dia * 0.06).fontColor(WatchStyle.TEXT_DIM).textAlign(TextAlign.Start)
                  .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .width(this.dia * 0.9)
              .padding(this.dia * 0.06)
              .borderRadius(this.dia * 0.12)
              .backgroundColor(WatchStyle.TILE)
              .onClick(() => this.onOpen(n))
            }
          }, (n: WatchNotification) => `${n.key}${n.title}${n.text}`)
          ArcListItem() {
            WatchPill({
              dia: this.dia, label: 'Clear all', symbol: $r('sys.symbol.trash_fill'),
              press: (): void => this.onClear()
            })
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

/** Swipe down from the face. */
@Component
export struct WatchQuickSettings {
  @Prop dia: number = 233;
  @Prop battery: number = 100;
  @StorageProp('watchCharging') charging: boolean = false;
  @State wifiOn: boolean = false;
  @State silent: boolean = false;
  onSettings: () => void = () => {
  };
  onLamp: () => void = () => {
  };
  private wifiTimer: number = -1;

  /** Shows what the system reports: enabling can fail, for example without a WLAN device. */
  private readWifi = (): void => {
    this.wifiOn = wifiManager.isWifiActive();
  };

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

  aboutToDisappear(): void {
    clearTimeout(this.wifiTimer);
    try {
      wifiManager.off('wifiStateChange', this.readWifi);
    } catch (e) {
      log.showError(`wifi listener failed: ${e?.code} ${e?.message}`);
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

  build() {
    Column({ space: this.dia * 0.025 }) {
      Row({ space: 4 }) {
        SymbolGlyph(this.charging ? $r('sys.symbol.battery_bolt') : $r('sys.symbol.battery_100percent'))
          .fontSize(this.dia * 0.07)
          .fontColor([this.charging ? WatchStyle.GREEN : WatchStyle.TEXT_DIM])
        Text(`${this.battery}%`)
          .fontSize(this.dia * WatchStyle.SMALL)
          .fontColor(this.charging ? WatchStyle.GREEN : WatchStyle.TEXT_DIM)
      }
      Row() {
        WatchRoundButton({
          symbol: $r('sys.symbol.wifi'), name: 'WLAN', on: this.wifiOn, dia: this.dia,
          press: (): void => this.toggleWifi()
        })
        WatchRoundButton({
          symbol: $r('sys.symbol.bell_slash_fill'), name: 'Silent', on: this.silent, dia: this.dia,
          press: (): void => {
            this.toggleSilent();
          }
        })
      }
      Row() {
        WatchRoundButton({
          symbol: $r('sys.symbol.flashlight_on_fill'), name: 'Light', dia: this.dia,
          press: (): void => this.onLamp()
        })
        WatchRoundButton({
          symbol: $r('sys.symbol.gearshape_fill'), name: 'Settings', dia: this.dia,
          press: (): void => this.onSettings()
        })
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }
}

/** Swipe right from the face: a stack of cards about today. */
@Component
export struct WatchToday {
  /** A card was tapped; the name is one of WATCH_CARDS. */
  onCard: (name: string) => void = () => {
  };
  @Prop dia: number = 233;
  @Prop now: Date = new Date();
  @Prop battery: number = 100;

  @Styles
  card() {
    .width(this.dia * 0.93)
    .borderRadius(this.dia * 0.14)
    .padding({ top: this.dia * 0.05, bottom: this.dia * 0.05 })
  }

  build() {
    Column() {
      WatchHeader({ dia: this.dia, now: this.now })
      ArcList() {
        ArcListItem() {
          Column() {
            WatchMediaCard({ dia: this.dia })
          }
          .card()
          .linearGradient({ angle: 110, colors: [['#7A2348', 0], ['#2C2A8F', 1]] })
          .onClick(() => this.onCard('Media'))
        }
        ArcListItem() {
          Column() {
            WatchCalendarCard({ dia: this.dia, now: this.now })
          }
          .card()
          .linearGradient({ angle: 160, colors: [['#1D4E89', 0], ['#12263F', 1]] })
          .onClick(() => this.onCard('Calendar'))
        }
        ArcListItem() {
          Column() {
            WatchBatteryCard({ dia: this.dia, battery: this.battery })
          }
          .card()
          .linearGradient({ angle: 160, colors: [['#1F5F4A', 0], ['#10302A', 1]] })
          .onClick(() => this.onCard('Battery'))
        }
      }
      .id('WatchTodayList')
      .focusable(true)
      .onAppear(() => takeCrown(this.getUIContext(), 'WatchTodayList'))
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .space(LengthMetrics.vp(6))
    }
    .width('100%')
    .height('100%')
    .linearGradient({ angle: 180, colors: [['#CC0B0F2A', 0], ['#CC1A0F2E', 1]] })
  }
}

/** The cards that can stand on the card page. */
export const WATCH_CARDS: string[] = ['Stopwatch', 'Media', 'Calendar', 'Battery'];

/** Swipe left from the face: one large card to a page. Hold a card to take it off, the last page adds one. */
@Component
export struct WatchCards {
  @Prop dia: number = 233;
  @Prop now: Date = new Date();
  @Prop battery: number = 100;
  @Prop cards: string[] = [];
  @State editing: string = '';
  @State adding: boolean = false;
  @State generation: number = 0;
  private index: number = 0;
  onChange: (cards: string[]) => void = () => {
  };
  onCard: (name: string) => void = () => {
  };

  private rest(): string[] {
    return WATCH_CARDS.filter((c: string) => !this.cards.includes(c));
  }

  @Styles
  frame() {
    .width(this.dia * 0.74)
    .height(this.dia * 0.74)
    .borderRadius(this.dia * 0.12)
    .backgroundColor(WatchStyle.TILE)
  }

  @Builder
  page(name: string) {
    Stack() {
      if (name === 'Stopwatch') {
        WatchStopwatchCard({ dia: this.dia })
      } else if (name === 'Media') {
        WatchMediaCard({ dia: this.dia })
      } else if (name === 'Calendar') {
        WatchCalendarCard({ dia: this.dia, now: this.now })
      } else {
        WatchBatteryCard({ dia: this.dia, battery: this.battery })
      }
      if (this.editing === name) {
        Column({ space: this.dia * 0.05 }) {
          WatchPill({
            dia: this.dia, label: 'Remove', symbol: $r('sys.symbol.trash_fill'),
            press: (): void => {
              this.editing = '';
              this.index = Math.max(0, this.cards.indexOf(name) - 1);
              this.onChange(this.cards.filter((c: string) => c !== name));
              this.generation++;
            }
          })
          WatchPill({
            dia: this.dia, label: 'Keep',
            press: (): void => {
              this.editing = '';
            }
          })
        }
        .frame()
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#E6101014')
      }
    }
    .frame()
    .onClick(() => {
      if (this.editing !== name) {
        this.onCard(name);
      }
    })
    .gesture(LongPressGesture({ duration: 600 }).onAction(() => {
      this.editing = name;
    }))
  }

  @Builder
  addPage() {
    Stack() {
      if (this.adding) {
        Column({ space: this.dia * 0.025 }) {
          ForEach(this.rest(), (c: string) => {
            WatchPill({
              dia: this.dia, label: c,
              press: (): void => {
                this.adding = false;
                this.onChange(this.cards.concat([c]));
              }
            })
          }, (c: string) => c)
        }
      } else {
        SymbolGlyph($r('sys.symbol.plus')).fontSize(this.dia * 0.12).fontColor([WatchStyle.TEXT])
      }
    }
    .frame()
    .onClick(() => {
      this.adding = !this.adding;
    })
  }

  build() {
    Column() {
      Text(clockText(this.now)).fontSize(this.dia * 0.07).fontWeight(FontWeight.Bold).fontColor(WatchStyle.TEXT)
        .margin({ top: this.dia * 0.02 })
      // The swiper shows an empty page when one of its pages goes away, so removing a card makes a new swiper.
      ForEach([this.generation], () => {
        ArcSwiper() {
          ForEach(this.cards, (c: string) => {
            Column() {
              this.page(c)
            }
            .width('100%').height('100%').justifyContent(FlexAlign.Center)
          }, (c: string) => c)
          if (this.rest().length > 0) {
            Column() {
              this.addPage()
            }
            .width('100%').height('100%').justifyContent(FlexAlign.Center)
          }
        }
        .index(this.index)
        .onChange((index: number) => {
          this.index = index;
        })
        .vertical(true)
        .id('WatchCardsSwiper')
        .focusable(true)
        .onAppear(() => takeCrown(this.getUIContext(), 'WatchCardsSwiper'))
        .width('100%')
        .layoutWeight(1)
      }, (generation: number) => generation.toString())
    }
    .width('100%')
    .height('100%')
  }
}
