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

/**
 * A ring that fills clockwise from the top. Not Progress with ProgressType.Ring: that one paints a sweep gradient, and
 * the GPU of the Oppo Watch (Adreno 304) can hang on a thin one, which takes the whole display down.
 */
@Component
export struct WatchArc {
  @Prop value: number = 0;
  @Prop total: number = 100;
  @Prop dia: number = 60;
  @Prop thick: number = 4;
  @Prop tint: ResourceColor = Color.White;
  @Prop track: ResourceColor = '#1FFFFFFF';

  private part(): number {
    return Math.max(0, Math.min(1, this.value / this.total));
  }

  private arc(): string {
    const d: number = vp2px(this.dia);
    const r: number = (d - vp2px(this.thick)) / 2;
    const a: number = Math.min(0.9995, this.part()) * 2 * Math.PI;
    const x: number = d / 2 + r * Math.sin(a);
    const y: number = d / 2 - r * Math.cos(a);
    return `M${d / 2} ${d / 2 - r} A${r} ${r} 0 ${a > Math.PI ? 1 : 0} 1 ${x.toFixed(2)} ${y.toFixed(2)}`;
  }

  build() {
    Stack() {
      Circle({ width: this.dia - this.thick, height: this.dia - this.thick })
        .fillOpacity(0).stroke(this.track).strokeWidth(this.thick)
      if (this.part() > 0.002) {
        Path({ width: this.dia, height: this.dia }).commands(this.arc())
          .fillOpacity(0).stroke(this.tint).strokeWidth(this.thick).strokeLineCap(LineCapStyle.Round)
      }
    }
    .width(this.dia)
    .height(this.dia)
  }
}
