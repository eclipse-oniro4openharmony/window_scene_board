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
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { BaseViewController } from '@ohos/frameworkcommon';
import { viewMgrPolicy } from '@ohos/frameworkwrapper';

const TAG = 'WatchVolume';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.SYS_UI, TAG);
const SHOW_MS = 1500;

/** The volume, shown at the top for a moment when a key or an app changes it. */
@Component
export struct WatchVolume {
  persistentId: number = 0;
  @State level: number = 0;
  @State shown: boolean = false;
  private timer: number = -1;
  private manager: audio.AudioVolumeManager = audio.getAudioManager().getVolumeManager();
  private controller: BaseViewController = new BaseViewController(TAG);

  aboutToAppear(): void {
    viewMgrPolicy.registerViewController(TAG, this.controller);
    this.controller.updateId(this.persistentId);
    try {
      this.manager.on('volumeChange', (event: audio.VolumeEvent) => {
        if (event.updateUi) {
          this.show(event);
        }
      });
    } catch (e) {
      log.showError(`listen failed: ${e?.code} ${e?.message}`);
    }
  }

  private show(event: audio.VolumeEvent): void {
    try {
      const group = this.manager.getVolumeGroupManagerSync(audio.DEFAULT_VOLUME_GROUP_ID);
      this.level = event.volume / Math.max(1, group.getMaxVolumeSync(event.volumeType));
    } catch (e) {
      log.showError(`read volume failed: ${e?.code} ${e?.message}`);
      return;
    }
    clearTimeout(this.timer);
    this.shown = true;
    this.controller.show();
    this.timer = setTimeout(() => {
      this.shown = false;
      this.controller.hide();
    }, SHOW_MS);
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      if (this.shown) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.speaker_wave_2')).fontSize(18).fontColor([Color.White])
          Progress({ value: this.level * 100, total: 100, type: ProgressType.Linear })
            .width(64)
            .color(Color.White)
            .backgroundColor('#40FFFFFF')
        }
        .padding({ left: 14, right: 14 })
        .height(36)
        .borderRadius(18)
        .backgroundColor('#F0303034')
        .margin({ top: 20 })
        .transition(TransitionEffect.OPACITY.animation({ duration: 150 }))
      }
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.None)
  }
}
