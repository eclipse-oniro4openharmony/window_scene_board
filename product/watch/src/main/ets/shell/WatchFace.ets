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
import { WatchBlockFace, WatchFrameFace } from './WatchSquareFaces';
import { WatchStyle, clockText, shortDateText, twoDigits } from './WatchStyle';

export const WATCH_FACE_NAMES: string[] = ['Classic', 'Digital', 'Orbit', 'Meridian', 'Block', 'Frame'];
/** One word on what a face is good at, shown below its name. */
export const WATCH_FACE_NOTES: string[] = ['Hands', 'Large digits', 'Rings', 'Hands and battery', 'Fills the screen',
  'Hands, square'];
/** The faces from here on fill a square screen and are not offered on a round one. */
export const FIRST_SQUARE_FACE: number = 4;

/** The faces for this screen, by their number. */
export function facesFor(square: boolean): number[] {
  return WATCH_FACE_NAMES.map((_: string, i: number) => i).filter((i: number) => square || i < FIRST_SQUARE_FACE);
}

/** A hand from the centre to 12 o'clock, turned by `angle`. A component: @Builder parameters do not refresh. */
@Component
struct WatchHand {
  @Prop angle: number;
  @Prop dia: number;
  thickness: number = 0;
  reach: number = 0;
  tint: string = WatchStyle.TEXT;

  build() {
    Stack() {
      Column()
        .width(this.dia * this.thickness)
        .height(this.dia * this.reach)
        .borderRadius(this.dia * this.thickness / 2)
        .backgroundColor(this.tint)
        .position({ x: this.dia * (1 - this.thickness) / 2, y: this.dia * (0.5 - this.reach) })
    }
    .width(this.dia)
    .height(this.dia)
    .rotate({ angle: this.angle })
  }
}

@Component
struct WatchRing {
  @Prop value: number;
  @Prop dia: number;
  total: number = 60;
  ringSize: number = 1;
  tint: string = WatchStyle.ACCENT;

  build() {
    WatchArc({
      value: this.value, total: this.total, dia: this.dia * this.ringSize, thick: this.dia * 0.045, tint: this.tint
    })
  }
}

/** Lies on every face while the watch is on its charger. */
@Component
export struct WatchChargeBadge {
  @Prop dia: number = 233;
  @Prop battery: number = 100;

  build() {
    Row({ space: this.dia * 0.01 }) {
      SymbolGlyph($r('sys.symbol.bolt_fill')).fontSize(this.dia * 0.07).fontColor([WatchStyle.GREEN])
      Text(`${this.battery}%`).fontSize(this.dia * 0.065).fontWeight(FontWeight.Medium).fontColor(WatchStyle.GREEN)
    }
    .padding({ left: this.dia * 0.035, right: this.dia * 0.045, top: this.dia * 0.012, bottom: this.dia * 0.012 })
    .borderRadius(this.dia * 0.06)
    .backgroundColor('#E6000000')
    .offset({ y: this.dia * 0.35 })
    .transition(TransitionEffect.OPACITY.animation({ duration: 300 }))
    .hitTestBehavior(HitTestMode.Transparent)
  }
}

/** One of the built-in watch faces: a round one of `dia` vp, or a square one of `dia` by `high`. */
@Component
export struct WatchFace {
  @Prop face: number = 0;
  @Prop dia: number = 233;
  @Prop high: number = 233;
  @Prop now: Date = new Date();
  @Prop battery: number = 100;
  @Prop charging: boolean = false;

  @Builder
  ticks() {
    ForEach([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], (i: number) => {
      Column()
        .width(3)
        .height(i % 3 === 0 ? this.dia * 0.06 : this.dia * 0.03)
        .borderRadius(1.5)
        .backgroundColor(i % 3 === 0 ? WatchStyle.ACCENT : '#8D99AE')
        .position({ x: this.dia / 2 - 1.5, y: this.dia * 0.02 })
        .rotate({ angle: i * 30, centerX: '50%', centerY: this.dia * 0.48 })
    }, (i: number) => i.toString())
  }

  @Builder
  classic() {
    this.ticks()
    Text(shortDateText(this.now))
      .fontSize(this.dia * 0.06)
      .fontColor(WatchStyle.TEXT_DIM)
      .offset({ y: this.dia * 0.2 })
    WatchHand({
      angle: (this.now.getHours() % 12 + this.now.getMinutes() / 60) * 30, dia: this.dia, thickness: 0.032, reach: 0.25
    })
    WatchHand({
      angle: (this.now.getMinutes() + this.now.getSeconds() / 60) * 6, dia: this.dia, thickness: 0.022, reach: 0.37
    })
    WatchHand({
      angle: this.now.getSeconds() * 6, dia: this.dia, thickness: 0.008, reach: 0.41, tint: WatchStyle.ACCENT
    })
    Circle().width(this.dia * 0.055).height(this.dia * 0.055).fill(WatchStyle.ACCENT)
  }

  @Builder
  digital() {
    Column() {
      Text(shortDateText(this.now)).fontSize(this.dia * 0.07).fontColor(WatchStyle.ACCENT)
      Text(clockText(this.now))
        .fontSize(this.dia * 0.27)
        .fontWeight(FontWeight.Bold)
        .fontColor(WatchStyle.TEXT)
      Text(`Battery ${this.battery}%`).fontSize(this.dia * 0.06).fontColor(WatchStyle.TEXT_DIM)
    }
    WatchArc({
      value: this.now.getSeconds(), total: 60, dia: this.dia * 0.96, thick: this.dia * 0.018, tint: WatchStyle.ACCENT
    })
  }

  @Builder
  orbit() {
    WatchRing({
      value: this.now.getHours() % 12 * 60 + this.now.getMinutes(), total: 720, dia: this.dia, ringSize: 0.92,
      tint: '#FB8500'
    })
    WatchRing({
      value: this.now.getMinutes() * 60 + this.now.getSeconds(), total: 3600, dia: this.dia, ringSize: 0.78,
      tint: '#219EBC'
    })
    WatchRing({ value: this.now.getSeconds(), dia: this.dia, ringSize: 0.64, tint: '#8ECAE6' })
    Column() {
      Text(twoDigits(this.now.getHours())).fontSize(this.dia * 0.16).fontWeight(FontWeight.Bold)
        .fontColor(WatchStyle.TEXT)
      Text(twoDigits(this.now.getMinutes())).fontSize(this.dia * 0.16).fontColor(WatchStyle.TEXT_DIM)
    }
  }

  /** A light face: 60 fine ticks, the date on the right and the battery as a small dial at the bottom. */
  @Builder
  meridian() {
    Circle().width('100%').height('100%').fill('#F3EDE2')
    Progress({ value: 60, total: 60, type: ProgressType.ScaleRing })
      .width(this.dia * 0.97).height(this.dia * 0.97).color('#8A8175')
      .style({ strokeWidth: this.dia * 0.025, scaleCount: 60, scaleWidth: 1 })
    ForEach([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], (i: number) => {
      Column()
        .width(this.dia * 0.018)
        .height(this.dia * 0.075)
        .backgroundColor('#26323F')
        .position({ x: this.dia * 0.491, y: this.dia * 0.02 })
        .rotate({ angle: i * 30, centerX: '50%', centerY: this.dia * 0.48 })
    }, (i: number) => i.toString())
    Text(this.now.getDate().toString())
      .fontSize(this.dia * 0.075).fontWeight(FontWeight.Medium).fontColor('#26323F')
      .width(this.dia * 0.13).height(this.dia * 0.1).textAlign(TextAlign.Center)
      .borderRadius(this.dia * 0.02).backgroundColor('#DCD3C3')
      .offset({ x: this.dia * 0.27 })
    Stack() {
      WatchArc({
        value: this.battery, dia: this.dia * 0.2, thick: this.dia * 0.014, tint: '#2B7A78', track: '#33000000'
      })
      Text(this.battery.toString()).fontSize(this.dia * 0.06).fontColor('#26323F')
    }
    .offset({ y: this.dia * 0.2 })
    WatchHand({
      angle: (this.now.getHours() % 12 + this.now.getMinutes() / 60) * 30, dia: this.dia, thickness: 0.04, reach: 0.25,
      tint: '#26323F'
    })
    WatchHand({
      angle: (this.now.getMinutes() + this.now.getSeconds() / 60) * 6, dia: this.dia, thickness: 0.028, reach: 0.38,
      tint: '#26323F'
    })
    WatchHand({
      angle: this.now.getSeconds() * 6, dia: this.dia, thickness: 0.008, reach: 0.42, tint: '#2B7A78'
    })
    Circle().width(this.dia * 0.05).height(this.dia * 0.05).fill('#2B7A78')
  }

  build() {
    Stack() {
      if (this.face < FIRST_SQUARE_FACE) {
        Circle().width('100%').height('100%').fill(WatchStyle.FACE)
      }
      if (this.face === 4) {
        WatchBlockFace({
          wide: this.dia, high: this.high, now: this.now, battery: this.battery, charging: this.charging
        })
      } else if (this.face === 5) {
        WatchFrameFace({
          wide: this.dia, high: this.high, now: this.now, battery: this.battery, charging: this.charging
        })
      } else if (this.face === 1) {
        this.digital()
      } else if (this.face === 2) {
        this.orbit()
      } else if (this.face === 3) {
        this.meridian()
      } else {
        this.classic()
      }
    }
    .width(this.dia)
    .height(this.face < FIRST_SQUARE_FACE ? this.dia : this.high)
  }
}
