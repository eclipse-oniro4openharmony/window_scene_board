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

import { WatchStyle, clockText, shortDateText, twoDigits } from './WatchStyle';

export const WATCH_FACE_NAMES: string[] = ['Classic', 'Digital', 'Orbit'];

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
    Progress({ value: this.value, total: this.total, type: ProgressType.Ring })
      .width(this.dia * this.ringSize)
      .height(this.dia * this.ringSize)
      .color(this.tint)
      .backgroundColor('#1FFFFFFF')
      .style({ strokeWidth: this.dia * 0.045 })
  }
}

/** One of the built-in watch faces, drawn for a round screen of `dia` vp. */
@Component
export struct WatchFace {
  @Prop face: number = 0;
  @Prop dia: number = 233;
  @Prop now: Date = new Date();
  @Prop battery: number = 100;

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
    Progress({ value: this.now.getSeconds(), total: 60, type: ProgressType.Ring })
      .width(this.dia * 0.96)
      .height(this.dia * 0.96)
      .color(WatchStyle.ACCENT)
      .backgroundColor('#1FFFFFFF')
      .style({ strokeWidth: this.dia * 0.018 })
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

  build() {
    Stack() {
      Circle().width('100%').height('100%').fill(WatchStyle.FACE)
      if (this.face === 1) {
        this.digital()
      } else if (this.face === 2) {
        this.orbit()
      } else {
        this.classic()
      }
    }
    .width(this.dia)
    .height(this.dia)
  }
}
