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
import brightness from '@ohos.brightness';
import deviceInfo from '@ohos.deviceInfo';
import wifiManager from '@ohos.wifiManager';
import { ArcList, ArcListAttribute, ArcListItem, ArcListItemAttribute, ArcScrollBar, LengthMetrics } from '@kit.ArkUI';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { WatchStyle, takeCrown } from './WatchStyle';

const WIFI_CHECK_MS = 4000;

const TAG = 'WatchSettings';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.HOME, TAG);
const BRIGHTNESS_MAX = 255;

/** Title and state of a row. Components, not @Builder functions: builder parameters do not refresh. */
@Component
struct WatchLabels {
  @Prop title: string;
  @Prop sub: string = '';
  @Prop dia: number;

  build() {
    Column() {
      Text(this.title).fontSize(this.dia * 0.075).fontColor(WatchStyle.TEXT).maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      if (this.sub.length > 0) {
        Text(this.sub).fontSize(this.dia * 0.055).fontColor(WatchStyle.TEXT_DIM).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}

@Component
struct WatchSliderRow {
  @Prop value: number;
  @Prop max: number;
  @Prop dia: number;
  title: string = '';
  changed: (v: number) => void = () => {
  };

  build() {
    Column() {
      Text(this.title).fontSize(this.dia * 0.06).fontColor(WatchStyle.TEXT)
      Slider({ value: this.value, min: 0, max: this.max, step: 1 })
        .selectedColor(WatchStyle.ACCENT)
        .trackColor(WatchStyle.TILE)
        .width('100%')
        .height(this.dia * 0.12)
        .onChange((v: number) => this.changed(v))
    }
    .width(this.dia * WatchStyle.ROW_WIDTH)
    .height(this.dia * WatchStyle.ROW_HEIGHT)
    .justifyContent(FlexAlign.Center)
    .padding({ left: this.dia * 0.08, right: this.dia * 0.08 })
    .borderRadius(this.dia * WatchStyle.ROW_HEIGHT / 2)
    .backgroundColor(WatchStyle.TILE)
  }
}

/** Settings for a round screen: the phone's Settings app has no layout for one. */
@Component
export struct WatchSettings {
  @Prop dia: number = 233;
  @State wifiOn: boolean = false;
  @State volume: number = 0;
  @State volumeMax: number = 15;
  @State light: number = 128;
  onFaces: () => void = () => {
  };
  private scroller: Scroller = new Scroller();
  private group: audio.AudioVolumeGroupManager | undefined = undefined;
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
      this.group = audio.getAudioManager().getVolumeManager().getVolumeGroupManagerSync(audio.DEFAULT_VOLUME_GROUP_ID);
      this.volumeMax = this.group.getMaxVolumeSync(audio.AudioVolumeType.MEDIA);
      this.volume = this.group.getVolumeSync(audio.AudioVolumeType.MEDIA);
    } catch (e) {
      log.showError(`read settings failed: ${e?.code} ${e?.message}`);
    }
  }

  private setWifi(on: boolean): void {
    try {
      if (on) {
        wifiManager.enableWifi();
      } else {
        wifiManager.disableWifi();
      }
      this.wifiOn = on;
      clearTimeout(this.wifiTimer);
      this.wifiTimer = setTimeout(this.readWifi, WIFI_CHECK_MS);
    } catch (e) {
      log.showError(`set wifi failed: ${e?.code} ${e?.message}`);
    }
  }

  private setVolume(value: number): void {
    this.volume = value;
    this.group?.setVolume(audio.AudioVolumeType.MEDIA, value).catch((e: Error) => {
      log.showError(`set volume failed: ${e?.message}`);
    });
  }

  private setLight(value: number): void {
    this.light = value;
    try {
      brightness.setValue(Math.round(value));
    } catch (e) {
      log.showError(`set brightness failed: ${e?.code} ${e?.message}`);
    }
  }

  @Builder
  symbol(icon: Resource) {
    SymbolGlyph(icon)
      .fontSize(this.dia * 0.09)
      .fontColor([WatchStyle.TEXT])
      .width(this.dia * WatchStyle.ICON)
      .height(this.dia * WatchStyle.ICON)
      .borderRadius(this.dia * WatchStyle.ICON / 2)
      .backgroundColor(WatchStyle.TILE_ON)
  }

  @Styles
  row() {
    .width(this.dia * WatchStyle.ROW_WIDTH)
    .height(this.dia * WatchStyle.ROW_HEIGHT)
    .borderRadius(this.dia * WatchStyle.ROW_HEIGHT / 2)
    .padding({ left: this.dia * 0.03, right: this.dia * 0.06 })
    .backgroundColor(WatchStyle.TILE)
  }

  build() {
    Stack() {
      ArcList({ scroller: this.scroller, initialIndex: 1 }) {
        ArcListItem() {
          Text('Settings').fontSize(this.dia * 0.1).fontWeight(FontWeight.Bold).fontColor(WatchStyle.TEXT)
            .height(this.dia * 0.16)
        }

        ArcListItem() {
          Row({ space: this.dia * 0.04 }) {
            this.symbol($r('sys.symbol.wifi'))
            WatchLabels({ title: 'WLAN', sub: this.wifiOn ? 'On' : 'Off', dia: this.dia }).layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.wifiOn })
              .selectedColor(WatchStyle.ACCENT)
              .onChange((on: boolean) => {
                if (on !== this.wifiOn) {
                  this.setWifi(on);
                }
              })
          }
          .row()
        }

        ArcListItem() {
          WatchSliderRow({
            title: 'Media volume', value: this.volume, max: this.volumeMax, dia: this.dia,
            changed: (v: number): void => this.setVolume(v)
          })
        }

        ArcListItem() {
          WatchSliderRow({
            title: 'Brightness', value: this.light, max: BRIGHTNESS_MAX, dia: this.dia,
            changed: (v: number): void => this.setLight(v)
          })
        }

        ArcListItem() {
          Row({ space: this.dia * 0.04 }) {
            this.symbol($r('sys.symbol.clock'))
            WatchLabels({ title: 'Watch face', dia: this.dia }).layoutWeight(1)
          }
          .row()
        }
        .onClick(() => this.onFaces())

        ArcListItem() {
          Row({ space: this.dia * 0.04 }) {
            this.symbol($r('sys.symbol.info_circle'))
            WatchLabels({ title: deviceInfo.marketName, sub: deviceInfo.displayVersion, dia: this.dia }).layoutWeight(1)
          }
          .row()
        }
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .space(LengthMetrics.vp(4))
      .id('WatchSettingsList')
      .focusable(true)
      .onAppear(() => takeCrown(this.getUIContext(), 'WatchSettingsList'))

      ArcScrollBar({ scroller: this.scroller, state: BarState.Auto })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(WatchStyle.SCRIM)
  }
}
