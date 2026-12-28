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
import { BaseViewController } from '@ohos/frameworkcommon';
import { viewMgrPolicy } from '@ohos/frameworkwrapper';
import { GestureType, scbGestureManager, SCBSceneSessionManager, ScenePanelState } from '@ohos/windowscene';
import { watchScenes } from './WatchSceneModel';

const TAG = 'WatchBack';
/** Width of the strip along the left edge that listens for the back swipe. The app below it gets no taps there. */
export const BACK_WIDTH = 10;
const BACK_DISTANCE = 36;

/**
 * The back swipe: from the left edge towards the middle. It listens over an app only, since the same swipe opens a
 * panel on the face.
 */
@Component
export struct WatchBack {
  persistentId: number = 0;
  @StorageLink('scenePanelState') @Watch('updateTouchable') scenePanelState: ScenePanelState = ScenePanelState.HOME;
  @State pull: number = 0;
  private swipeEnabled: boolean = true;
  private controller: BaseViewController = new BaseViewController(TAG);

  aboutToAppear(): void {
    viewMgrPolicy.registerViewController(TAG, this.controller);
    this.controller.updateId(this.persistentId);
    this.controller.show();
    scbGestureManager.registerGestureEnabledCallback(GestureType.BACK, (enabled: boolean) => {
      this.swipeEnabled = enabled;
      this.updateTouchable();
    });
    this.updateTouchable();
  }

  aboutToDisappear(): void {
    scbGestureManager.unRegisterGestureEnabledCallback(GestureType.BACK);
  }

  private updateTouchable(): void {
    SCBSceneSessionManager.getInstance().getSystemSceneSessionWithId(this.persistentId)?.setSessionTouchable(
      this.swipeEnabled && this.scenePanelState !== ScenePanelState.HOME);
  }

  private release(): void {
    this.getUIContext().animateTo({ duration: 150, curve: Curve.EaseOut }, () => {
      this.pull = 0;
    });
  }

  build() {
    Stack({ alignContent: Alignment.Start }) {
      // A dark lip that follows the finger, to show that the swipe is taken.
      Column()
        .width(this.pull * 0.4)
        .height(110)
        .backgroundColor('#CC2B2B2E')
        .borderRadius({ topRight: 55, bottomRight: 55 })
        .hitTestBehavior(HitTestMode.None)
      Column()
        .width(BACK_WIDTH)
        .height('100%')
        .gesture(PanGesture({ direction: PanDirection.Horizontal, distance: 6 })
          .onActionUpdate((e: GestureEvent) => {
            this.pull = Math.max(0, Math.min(BACK_DISTANCE * 1.5, e.offsetX));
          })
          .onActionEnd((e: GestureEvent) => {
            this.release();
            if (e.offsetX > BACK_DISTANCE) {
              watchScenes.back();
            }
          })
          .onActionCancel(() => this.release()))
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
