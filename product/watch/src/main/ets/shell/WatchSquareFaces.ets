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

import { WatchArc } from './WatchArc';
import { WatchStyle, shortDateText, twoDigits } from './WatchStyle';

/**
 * Faces for a screen that is not round. Everything follows its outline, a square with soft corners: the point at an
 * angle is where |x/a|^N + |y/b|^N = 1.
 */
const OUTLINE_POWER: number = 8;
/** Points between two seconds, so that the corners stay soft. */
const SMOOTH: number = 4;

/** The point `deg` clockwise from 12 o'clock on the outline, `inset` vp inside the edge; in px, for a Path. */
function onOutline(deg: number, w: number, h: number, inset: number): string {
  const a: number = w / 2 - inset;
  const b: number = h / 2 - inset;
  const s: number = Math.sin(deg * Math.PI / 180);
  const c: number = Math.cos(deg * Math.PI / 180);
  const r: number = Math.pow(Math.pow(Math.abs(s) / a, OUTLINE_POWER) + Math.pow(Math.abs(c) / b, OUTLINE_POWER),
    -1 / OUTLINE_POWER);
  return `${vp2px(w / 2 + r * s).toFixed(1)} ${vp2px(h / 2 - r * c).toFixed(1)}`;
}

/** The outline from 12 o'clock to `seconds`. */
function trackPath(seconds: number, w: number, h: number, inset: number): string {
  let path: string = `M${onOutline(0, w, h, inset)}`;
  for (let i = 1; i <= seconds * SMOOTH; i++) {
    path += ` L${onOutline(i * 6 / SMOOTH, w, h, inset)}`;
  }
  return path;
}

/** Ticks from the outline inwards, for the seconds that `wanted` picks. */
function tickPath(w: number, h: number, inset: number, reach: number, wanted: (second: number) => boolean): string {
  let path: string = '';
  for (let i = 0; i < 60; i++) {
    if (wanted(i)) {
      path += `M${onOutline(i * 6, w, h, inset)} L${onOutline(i * 6, w, h, inset + reach)} `;
    }
  }
  return path;
}

@Component
struct OutlinePath {
  @Prop path: string;
  @Prop wide: number;
  @Prop high: number;
  thickness: number = 1;
  tint: string = WatchStyle.ACCENT;

  build() {
    Path()
      .width(this.wide)
      .height(this.high)
      .commands(this.path)
      .fill(Color.Transparent)
      .stroke(this.tint)
      .strokeWidth(this.thickness)
      .strokeLineCap(LineCapStyle.Round)
      .strokeLineJoin(LineJoinStyle.Round)
      .hitTestBehavior(HitTestMode.Transparent)
  }
}

@Component
struct BatteryRing {
  @Prop battery: number;
  @Prop charging: boolean;
  @Prop unit: number;

  build() {
    Stack() {
      WatchArc({
        value: this.battery, dia: this.unit * 33, thick: this.unit * 3.2,
        tint: this.charging || this.battery > 20 ? WatchStyle.GREEN : '#E5484D', track: '#26FFFFFF'
      })
      if (this.charging) {
        SymbolGlyph($r('sys.symbol.bolt_fill')).fontSize(this.unit * 15).fontColor([WatchStyle.GREEN])
      } else {
        Text(this.battery.toString()).fontSize(this.unit * 12).fontWeight(FontWeight.Medium)
          .fontColor(WatchStyle.TEXT)
      }
    }
  }
}

/** A component of its own: a builder that takes plain values would never draw the next minute. */
@Component
struct BlockDigits {
  @Prop text: string;
  @Prop tint: string;
  @Prop unit: number;

  build() {
    Text(this.text)
      .fontSize(this.unit * 86)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.tint)
      .fontFeature('"tnum" on')
      .lineHeight(this.unit * 76)
      .height(this.unit * 76)
  }
}

/** Hours over minutes as large as the screen allows; the seconds run around the edge. */
@Component
export struct WatchBlockFace {
  @Prop wide: number;
  @Prop high: number;
  @Prop now: Date;
  @Prop battery: number;
  @Prop charging: boolean = false;

  private unit(): number {
    return this.wide / 160;
  }

  build() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor(Color.Black)
      OutlinePath({
        path: trackPath(60, this.wide, this.high, this.unit() * 4), wide: this.wide, high: this.high,
        thickness: this.unit() * 3, tint: '#262B38'
      })
      OutlinePath({
        path: trackPath(this.now.getSeconds(), this.wide, this.high, this.unit() * 4), wide: this.wide,
        high: this.high, thickness: this.unit() * 3
      })
      Row({ space: this.unit() * 7 }) {
        Column() {
          BlockDigits({ text: twoDigits(this.now.getHours()), tint: WatchStyle.TEXT, unit: this.unit() })
          BlockDigits({ text: twoDigits(this.now.getMinutes()), tint: WatchStyle.ACCENT, unit: this.unit() })
        }
        .offset({ y: this.unit() * 7 })

        Column({ space: this.unit() * 12 }) {
          Column() {
            Text(shortDateText(this.now).substring(0, 3)).fontSize(this.unit() * 13).fontWeight(FontWeight.Medium)
              .fontColor(WatchStyle.ACCENT)
            Text(this.now.getDate().toString()).fontSize(this.unit() * 25).fontWeight(FontWeight.Medium)
              .fontColor(WatchStyle.TEXT)
          }

          BatteryRing({ battery: this.battery, charging: this.charging, unit: this.unit() })
        }
      }
    }
    .width(this.wide)
    .height(this.high)
  }
}

/** Hands over a square dial. */
@Component
export struct WatchFrameFace {
  @Prop wide: number;
  @Prop high: number;
  @Prop now: Date;
  @Prop battery: number;
  @Prop charging: boolean = false;

  private unit(): number {
    return this.wide / 160;
  }

  private hourAngle(): number {
    return (this.now.getHours() % 12 + this.now.getMinutes() / 60) * 30;
  }

  build() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor(Color.Black)
      OutlinePath({
        path: tickPath(this.wide, this.high, this.unit() * 4, this.unit() * 5, (i: number) => i % 5 !== 0),
        wide: this.wide, high: this.high, thickness: this.unit() * 1.2, tint: '#5C6675'
      })
      OutlinePath({
        path: tickPath(this.wide, this.high, this.unit() * 5, this.unit() * 10, (i: number) => i % 5 === 0),
        wide: this.wide, high: this.high, thickness: this.unit() * 3, tint: WatchStyle.TEXT
      })
      ForEach([12, 3, 6, 9], (n: number) => {
        Text(n.toString())
          .fontSize(this.unit() * 25)
          .fontWeight(FontWeight.Medium)
          .fontColor(WatchStyle.TEXT)
          .offset({
            x: n === 3 ? this.wide / 2 - this.unit() * 28 : n === 9 ? this.unit() * 28 - this.wide / 2 : 0,
            y: n === 6 ? this.high / 2 - this.unit() * 33 : n === 12 ? this.unit() * 33 - this.high / 2 : 0
          })
      }, (n: number) => n.toString())
      Text(shortDateText(this.now)).fontSize(this.unit() * 11).fontColor(WatchStyle.TEXT_DIM)
        .offset({ y: -this.unit() * 28 })
      Row({ space: this.unit() * 2 }) {
        if (this.charging) {
          SymbolGlyph($r('sys.symbol.bolt_fill')).fontSize(this.unit() * 11).fontColor([WatchStyle.GREEN])
        }
        Text(`${this.battery}%`).fontSize(this.unit() * 11)
          .fontColor(this.charging ? WatchStyle.GREEN : WatchStyle.TEXT_DIM)
      }
      .offset({ y: this.unit() * 28 })
      FrameHand({ angle: this.hourAngle(), unit: this.unit(), thickness: 7, reach: 42 })
      FrameHand({
        angle: (this.now.getMinutes() + this.now.getSeconds() / 60) * 6, unit: this.unit(), thickness: 5, reach: 62
      })
      FrameHand({
        angle: this.now.getSeconds() * 6, unit: this.unit(), thickness: 1.6, reach: 70, tail: 14,
        tint: WatchStyle.ACCENT
      })
      Circle().width(this.unit() * 9).height(this.unit() * 9).fill(WatchStyle.ACCENT)
      Circle().width(this.unit() * 3).height(this.unit() * 3).fill(Color.Black)
    }
    .width(this.wide)
    .height(this.high)
  }
}

@Component
struct FrameHand {
  @Prop angle: number;
  @Prop unit: number;
  thickness: number = 1;
  reach: number = 1;
  tail: number = 0;
  tint: string = WatchStyle.TEXT;

  build() {
    Column() {
      Column()
        .width(this.unit * this.thickness)
        .height(this.unit * (this.reach + this.tail))
        .borderRadius(this.unit * this.thickness / 2)
        .backgroundColor(this.tint)
    }
    .height(this.unit * this.reach * 2)
    .rotate({ angle: this.angle })
  }
}
