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
import { LogDomain, LogHelper } from '@ohos/basicutils';
import PoweroffAbility from '../SystemDialog/PoweroffAbility';

const log: LogHelper = LogHelper.getLogHelper(LogDomain.SYS_UI, 'WatchPowerOff');
const REASON = 'watch_power_menu';

@Component
struct PowerButton {
  icon: Resource = $r('sys.symbol.power');
  label: Resource = $r('app.string.power_off');
  color: ResourceColor = '#E84026';
  press: () => void = () => {};

  build() {
    Column({ space: 8 }) {
      Column() {
        SymbolGlyph(this.icon).fontSize(30).fontColor([Color.White])
      }
      .width(64)
      .height(64)
      .borderRadius(32)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(this.color)
      .onClick(() => this.press())

      Text(this.label).fontSize(13).fontColor(Color.White)
    }
  }
}

/** Restart and power off. A tap beside the buttons closes the page. */
@Entry
@Component
struct PowerOffPage {
  @State shown: boolean = false;

  onPageShow(): void {
    this.shown = true;
  }

  onBackPress(): boolean {
    this.close();
    return true;
  }

  private close(): void {
    PoweroffAbility.session?.terminateSelf();
  }

  private run(action: () => void): void {
    try {
      action();
    } catch (e) {
      log.showError(`power failed: ${e?.code} ${e?.message}`);
      this.close();
    }
  }

  build() {
    Stack() {
      if (this.shown) {
        Row({ space: 24 }) {
          PowerButton({
            icon: $r('sys.symbol.arrow_clockwise'), label: $r('app.string.restart'), color: '#33FFFFFF',
            press: (): void => this.run(() => power.reboot(REASON))
          })
          PowerButton({ press: (): void => this.run(() => power.shutdown(REASON)) })
        }
        .transition(TransitionEffect.OPACITY.combine(TransitionEffect.scale({ x: 0.8, y: 0.8 }))
          .animation({ duration: 200, curve: Curve.EaseOut }))
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#E6000000')
    .onClick(() => this.close())
  }
}
