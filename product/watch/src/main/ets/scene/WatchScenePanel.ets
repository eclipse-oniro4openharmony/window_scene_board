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
  KeyboardState,
  SCBKeyboardPanelSession,
  SCBKeyboardSession,
  SCBSceneContainerSession,
  SCBSceneContainerSessionArray,
  SCBSceneSession,
  SCBScreenProperty
} from '@ohos/windowscene';
import { WatchScene } from './WatchScene';
import { watchScenes } from './WatchSceneModel';
import { WatchZIndex } from './WatchZIndex';

/** The layer of the app windows. */
@Component
export struct WatchScenePanel {
  @Link screenProperty: SCBScreenProperty;
  @Link keyboardState: KeyboardState;
  @ObjectLink keyboardSession: SCBKeyboardSession;
  @ObjectLink keyboardPanelSession: SCBKeyboardPanelSession;
  @State sessions: SCBSceneContainerSessionArray = watchScenes.sessions;

  aboutToAppear(): void {
    watchScenes.init(this.screenProperty);
  }

  aboutToDisappear(): void {
    watchScenes.release();
  }

  build() {
    WindowScene(SceneConstants.TRANSFORM_SCENE) {
      ForEach(this.sessions, (item: SCBSceneContainerSession) => {
        WatchScene({
          container: item,
          sceneSession: item.primarySession as SCBSceneSession,
          subSessionList: item.primarySession?.subSessionList,
          screenProperty: $screenProperty,
          keyboardState: $keyboardState,
          keyboardSession: this.keyboardSession,
          keyboardPanelSession: this.keyboardPanelSession
        })
      }, (item: SCBSceneContainerSession) => item.containerId.toString())
    }
    .id('WatchScenePanel')
    .zIndex(WatchZIndex.SCENE_PANEL)
    .position({ x: 0, y: 0 })
    .size({ width: this.screenProperty.width + 'px', height: this.screenProperty.height + 'px' })
    .hitTestBehavior(HitTestMode.None)
  }
}
