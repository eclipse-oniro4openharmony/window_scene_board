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
import { SceneConstants } from '@ohos/commonconstants';
import {
  SCBSceneSessionManager,
  SCBScreenProperty,
  SCBSpecificSceneSessionList,
  SCBSpecificSession
} from '@ohos/windowscene';
import { SCBBaseSpecificScenePanelViewModel } from '@ohos/windowscene/Index';
import { WatchSpecificScene } from './WatchSpecificScene';
import { WATCH_PANELS } from './WatchZIndex';

class WatchSpecificPanelModel extends SCBBaseSpecificScenePanelViewModel {
  public getZIndex(): number {
    return WATCH_PANELS.get(this.zorder) ?? 0;
  }
}

/** One layer of windows that are not app windows. */
@Component
export struct WatchSpecificPanel {
  @Link screenProperty: SCBScreenProperty;
  zorder: number = 0;
  private model: WatchSpecificPanelModel = new WatchSpecificPanelModel(this.screenProperty);
  @State sessions: SCBSpecificSceneSessionList = this.model.specificSceneSessionList;
  @State panelZIndex: number = 0;
  private updateZIndex = (): void => {
    this.panelZIndex = SCBSceneSessionManager.getInstance().getZIndexByPanelZOrder(this.zorder) ??
      this.model.getZIndex();
  };

  aboutToAppear(): void {
    this.model.init(this.zorder);
    this.updateZIndex();
    SCBSceneSessionManager.getInstance().registerSpecificZIndexChangeCallback(this.updateZIndex, this.zorder,
      this.screenProperty.screenId);
  }

  aboutToDisappear(): void {
    this.model.release();
    SCBSceneSessionManager.getInstance().unregisterSpecificZIndexChangeCallback(this.zorder,
      this.screenProperty.screenId);
  }

  build() {
    WindowScene(SceneConstants.TRANSFORM_SCENE) {
      ForEach(this.sessions, (item: SCBSpecificSession) => {
        WatchSpecificScene({
          specificSession: item,
          screenProperty: $screenProperty,
          rect: item.currRect,
          subSessionList: item.subSessionList
        })
      }, (item: SCBSpecificSession) => item.session?.persistentId.toString())
    }
    .id(`WatchSpecificPanel${this.zorder}`)
    .zIndex(this.panelZIndex)
    .position({ x: 0, y: 0 })
    .size({ width: this.screenProperty.width + 'px', height: this.screenProperty.height + 'px' })
    .hitTestBehavior(HitTestMode.None)
    .visibility(this.sessions.length > 0 ? Visibility.Visible : Visibility.Hidden)
  }
}
