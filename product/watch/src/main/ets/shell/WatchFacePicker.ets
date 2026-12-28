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
import { FIRST_SQUARE_FACE, WATCH_FACE_NAMES, WATCH_FACE_NOTES, WatchFace, facesFor } from './WatchFace';
import { WatchStyle, cardScale, takeCrown, CROWN_REST_MS } from './WatchStyle';

const SETTLE_MS = 220;
/** Degrees of the crown from one face to the next. */
const CROWN_STEP = 60;

/** Hold the face to choose another one: the faces side by side, a tap takes the one in the middle. */
@Component
export struct WatchFacePicker {
  @Prop dia: number = 233;
  @Prop high: number = 233;
  @Prop now: Date = new Date();
  @Prop battery: number = 100;
  @State place: number = 0;
  current: number = 0;
  onChoose: (face: number) => void = () => {
  };
  private start: number = 0;
  private crownTimer: number = -1;
  private faces: number[] = [];

  aboutToAppear(): void {
    this.faces = facesFor(this.high !== this.dia);
    this.place = Math.max(0, this.faces.indexOf(this.current));
  }

  private index(): number {
    return Math.max(0, Math.min(this.faces.length - 1, Math.round(this.place)));
  }

  private settle(target: number): void {
    this.getUIContext().animateTo({ duration: SETTLE_MS, curve: Curve.EaseOut }, () => {
      this.place = Math.max(0, Math.min(this.faces.length - 1, target));
    });
  }

  build() {
    Stack() {
      ForEach(this.faces, (face: number, i: number) => {
        Column() {
          WatchFace({
            face: face, dia: this.dia * WatchStyle.CARD, high: this.high * WatchStyle.CARD, now: this.now,
            battery: this.battery
          })
        }
        .borderRadius(this.dia * (face < FIRST_SQUARE_FACE ? WatchStyle.CARD / 2 : 0.09))
        .clip(face >= FIRST_SQUARE_FACE)
        .shadow({ radius: this.dia * 0.09, color: '#80FFFFFF' })
        .offset({ x: (i - this.place) * this.dia * WatchStyle.CARD_STEP })
        .scale({ x: cardScale(i - this.place), y: cardScale(i - this.place) })
        .onClick(() => i === this.index() ? this.onChoose(face) : this.settle(i))
      }, (face: number) => face.toString())

      Column() {
        Text(WATCH_FACE_NAMES[this.faces[this.index()]]).fontSize(this.dia * 0.078).fontWeight(FontWeight.Bold)
          .fontColor(WatchStyle.TEXT)
        Text(WATCH_FACE_NOTES[this.faces[this.index()]]).fontSize(this.dia * 0.055).fontColor(WatchStyle.TEXT_DIM)
      }
      .position({ x: '50%', y: this.dia * 0.03 })
      .markAnchor({ x: '50%', y: 0 })
    }
    .id('WatchFacePicker')
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
    .focusable(true)
    .onAppear(() => takeCrown(this.getUIContext(), 'WatchFacePicker'))
    .onDisAppear(() => clearTimeout(this.crownTimer))
    .onDigitalCrown((e: CrownEvent) => {
      this.place = Math.max(0, Math.min(this.faces.length - 1, this.place - e.degree / CROWN_STEP));
      clearTimeout(this.crownTimer);
      this.crownTimer = setTimeout(() => this.settle(this.index()), CROWN_REST_MS);
    })
    .gesture(PanGesture({ direction: PanDirection.Horizontal, distance: 6 })
      .onActionStart(() => {
        clearTimeout(this.crownTimer);
        this.start = this.place;
      })
      .onActionUpdate((e: GestureEvent) => {
        this.place = this.start - e.offsetX / (this.dia * WatchStyle.CARD_STEP);
      })
      .onActionEnd((e: GestureEvent) => {
        // A short flick is enough for the next one.
        const step: number = Math.abs(e.offsetX) > this.dia * 0.12 ? -Math.sign(e.offsetX) : 0;
        const far: number = Math.round(this.place);
        this.settle(far === Math.round(this.start) ? far + step : far);
      })
      .onActionCancel(() => this.settle(this.index())))
  }
}
