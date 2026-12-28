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
 * Blacks out what a round panel cannot show. A real watch hides the corners behind its bezel; the emulator window
 * and a square development screen do not.
 */
@Component
export struct WatchRoundMask {
  @Prop screenWidth: number = 0;
  @Prop screenHeight: number = 0;

  private commands(): string {
    const w: number = this.screenWidth;
    const h: number = this.screenHeight;
    const r: number = Math.min(w, h) / 2;
    return `M0 0 H${w} V${h} H0 Z M${w / 2 - r} ${h / 2} a${r} ${r} 0 1 0 ${2 * r} 0 a${r} ${r} 0 1 0 ${-2 * r} 0 Z`;
  }

  build() {
    // The inner circle runs against the outer rectangle, so the non-zero fill rule leaves it open.
    Path()
      .width(`${this.screenWidth}px`)
      .height(`${this.screenHeight}px`)
      .commands(this.commands())
      .fill(Color.Black)
      .hitTestBehavior(HitTestMode.None)
      .focusable(false)
  }
}
