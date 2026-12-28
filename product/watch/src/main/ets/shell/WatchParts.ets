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
import { WatchStyle } from './WatchStyle';

/** The heading of a list page. */
@Component
export struct WatchTitle {
  @Prop text: string = '';
  @Prop sub: string = '';
  @Prop dia: number = 233;

  build() {
    Column({ space: 2 }) {
      Text(this.text).fontSize(this.dia * WatchStyle.TITLE).fontWeight(FontWeight.Bold).fontColor(WatchStyle.TEXT)
        .textAlign(TextAlign.Center).maxLines(2).width(this.dia * 0.62)
      if (this.sub.length > 0) {
        Text(this.sub).fontSize(this.dia * WatchStyle.SMALL).fontColor(WatchStyle.TEXT_DIM).maxLines(3)
          .textAlign(TextAlign.Center).width(this.dia * 0.8)
      }
    }
    .constraintSize({ minHeight: this.dia * 0.2 })
    .justifyContent(FlexAlign.Center)
  }
}

/** A row of a list page: a round icon, one or two lines, and an arrow or a switch. */
@Component
export struct WatchRow {
  @Prop title: string = '';
  @Prop sub: string = '';
  @Prop dia: number = 233;
  @Prop on: boolean = false;
  @Prop tint: string = WatchStyle.TILE_ON;
  @Prop symbol: Resource | undefined = undefined;
  arrow: boolean = false;
  hasSwitch: boolean = false;
  press: () => void = () => {
  };
  hold: () => void = () => {
  };
  switched: (on: boolean) => void = () => {
  };

  build() {
    Row({ space: this.dia * 0.03 }) {
      if (this.symbol !== undefined) {
        SymbolGlyph(this.symbol)
          .fontSize(this.dia * 0.11)
          .fontColor([Color.White])
          .width(this.dia * WatchStyle.ICON)
          .height(this.dia * WatchStyle.ICON)
          .borderRadius(this.dia * WatchStyle.ICON / 2)
          .backgroundColor(this.tint)
      }
      Column() {
        // The full width: a name that is cut off would stand to the side of its row otherwise.
        Text(this.title).fontSize(this.dia * WatchStyle.LABEL).fontColor(WatchStyle.TEXT)
          .width('100%').textAlign(TextAlign.Center)
          .maxLines(this.sub.length > 0 ? 1 : 2).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.sub.length > 0) {
          Text(this.sub).fontSize(this.dia * WatchStyle.SMALL).fontColor(WatchStyle.TEXT_DIM)
            .width('100%').textAlign(TextAlign.Center)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .layoutWeight(1)

      if (this.hasSwitch) {
        Toggle({ type: ToggleType.Switch, isOn: this.on })
          .selectedColor(WatchStyle.TILE_ON)
          .onChange((on: boolean) => {
            if (on !== this.on) {
              this.switched(on);
            }
          })
      } else if (this.arrow) {
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(this.dia * 0.08).fontColor([WatchStyle.TEXT_DIM])
      }
    }
    .width(this.dia * WatchStyle.ROW_WIDTH)
    .height(this.dia * WatchStyle.ROW_HEIGHT)
    .borderRadius(this.dia * WatchStyle.ROW_HEIGHT / 2)
    .padding({ left: this.dia * 0.03, right: this.dia * (this.arrow || this.hasSwitch ? 0.05 : 0.08) })
    .backgroundColor(WatchStyle.TILE)
    .onClick(() => this.press())
    .gesture(LongPressGesture({ duration: 700 }).onAction(() => this.hold()))
  }
}

/** A wide slider: the whole pill is the track. */
@Component
export struct WatchSlider {
  @Prop value: number = 0;
  @Prop max: number = 100;
  @Prop dia: number = 233;
  title: string = '';
  low: Resource = $r('sys.symbol.speaker_wave_1_fill');
  high: Resource = $r('sys.symbol.speaker_wave_3_fill');
  changed: (value: number, done: boolean) => void = () => {
  };

  build() {
    Column({ space: this.dia * 0.02 }) {
      if (this.title.length > 0) {
        Text(this.title).fontSize(this.dia * 0.07).fontColor(WatchStyle.TEXT_DIM)
      }
      Stack() {
        Slider({ value: this.value, min: 0, max: this.max, step: 1, style: SliderStyle.NONE })
          .trackThickness(this.dia * 0.15)
          .trackBorderRadius(this.dia * 0.075)
          .selectedBorderRadius(0)
          .selectedColor(WatchStyle.TILE_ON)
          .trackColor(WatchStyle.TILE)
          .width('100%')
          .height(this.dia * 0.15)
          .onChange((v: number, mode: SliderChangeMode) =>
          this.changed(v, mode === SliderChangeMode.End || mode === SliderChangeMode.Click))
        Row() {
          SymbolGlyph(this.low).fontSize(this.dia * 0.08).fontColor([Color.White])
          Blank()
          SymbolGlyph(this.high).fontSize(this.dia * 0.08).fontColor([Color.White])
        }
        .width('100%')
        .padding({ left: this.dia * 0.06, right: this.dia * 0.06 })
        .hitTestBehavior(HitTestMode.None)
      }
      .width(this.dia * 0.88)
      .height(this.dia * 0.15)
    }
  }
}

/** A round glass button with its name below. */
@Component
export struct WatchRoundButton {
  @Prop on: boolean = false;
  @Prop dia: number = 233;
  @Prop name: string = '';
  symbol: Resource = $r('sys.symbol.gearshape_fill');
  tint: ResourceColor = WatchStyle.TILE;
  press: () => void = () => {
  };

  build() {
    Column({ space: this.dia * 0.015 }) {
      SymbolGlyph(this.symbol)
        .fontSize(this.dia * 0.12)
        .fontColor([Color.White])
        .width(this.dia * 0.24)
        .height(this.dia * 0.24)
        .borderRadius(this.dia * 0.12)
        .border({ width: 1, color: '#66FFFFFF', radius: this.dia * 0.12 })
        .backgroundColor(this.on ? WatchStyle.TILE_ON : this.tint)
      Text(this.name).fontSize(this.dia * WatchStyle.SMALL).fontColor(WatchStyle.TEXT).maxLines(1)
    }
    .width(this.dia * 0.36)
    .onClick(() => this.press())
  }
}

/** A small pill with an icon, for the action below a list or a picture. */
@Component
export struct WatchPill {
  @Prop dia: number = 233;
  @Prop label: string = '';
  @Prop symbol: Resource | undefined = undefined;
  press: () => void = () => {
  };

  build() {
    Row({ space: this.dia * 0.02 }) {
      if (this.symbol !== undefined) {
        SymbolGlyph(this.symbol).fontSize(this.dia * 0.075).fontColor([WatchStyle.TEXT])
      }
      Text(this.label).fontSize(this.dia * 0.068).fontColor(WatchStyle.TEXT)
    }
    .height(this.dia * 0.13)
    .padding({ left: this.dia * 0.045, right: this.dia * 0.045 })
    .borderRadius(this.dia * 0.065)
    .backgroundColor(WatchStyle.GREY)
    .onClick(() => this.press())
  }
}
