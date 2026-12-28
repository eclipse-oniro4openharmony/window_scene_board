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
import { LogDomain, LogHelper } from '@ohos/basicutils';
import {
  DisplayMgr,
  SCBKeyboardManager,
  SCBRootSceneSession,
  SCBSceneSession,
  SCBSceneSessionManager,
  SCBScreenSession,
  SCBScreenSessionArray,
  SCBScreenSessionManager,
  SCBSpecificSession,
  SCBSystemSceneSession
} from '@ohos/windowscene';
import { ArkUIAdapter } from '@ohos/systemuicommon/src/main/ets/utils/ArkUIAdapter';
import { WatchScreen } from '../scene/WatchScreen';

const TAG = 'WatchEntryView';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.HOME, TAG);

/** The root of the window tree: one screen, which holds every window. */
@Entry
@Component
struct EntryView {
  @State screens: SCBScreenSessionArray = new SCBScreenSessionArray();
  private root: SCBRootSceneSession = SCBSceneSessionManager.getInstance().getRootSceneSession();

  aboutToAppear(): void {
    ArkUIAdapter.uiContext = this.getUIContext();
    SCBScreenSessionManager.getInstance().setScreenSessionList(this.screens);
    SCBScreenSessionManager.getInstance().registerScreenConnectionListener({
      onScreenConnect: (screen: SCBScreenSession): void => this.connect(screen),
      onScreenDisconnect: (id: number, group: number): void => this.disconnect(id, group)
    });
    SCBSceneSessionManager.getInstance().registerRequestFocusCallback(
      (session: SCBSceneSession | SCBSpecificSession | SCBSystemSceneSession): void => {
        focusControl.requestFocus(`session${session.session.persistentId}`);
      });
  }

  onPageShow(): void {
    // The windows are recovered from here, once the page can show them.
    SCBSceneSessionManager.getInstance().setStartRecovery(true);
  }

  private connect(screen: SCBScreenSession): void {
    const id: number = screen.session.screenId;
    const sessions: SCBSceneSessionManager = SCBSceneSessionManager.getInstance();
    log.showWarn(`screen ${id} connected`);
    if (this.screens.some((item: SCBScreenSession) => item.session.screenId === id)) {
      return;
    }
    this.screens.push(screen);
    if (sessions.mainScreenId === -1) {
      sessions.mainScreenId = id;
      sessions.initSystemSceneList(id);
    }
    if (id === sessions.mainScreenId) {
      DisplayMgr.init(screen);
      SCBKeyboardManager.getInstance().onMainScreenConnected(screen.scbScreenProperty, screen.isExpandStatus);
    }
    sessions.onScreenConnect(screen);
  }

  private disconnect(id: number, group: number): void {
    log.showWarn(`screen ${id} disconnected`);
    const index: number = this.screens.findIndex((item: SCBScreenSession) => item.session.screenId === id);
    if (index !== -1) {
      this.screens.splice(index, 1);
    }
    SCBSceneSessionManager.getInstance().onScreenDisconnect(id, group);
  }

  build() {
    RootScene(this.root.session) {
      ForEach(this.screens, (item: SCBScreenSession) => {
        WatchScreen({ screenSession: item })
      }, (item: SCBScreenSession) => item.session.screenId.toString())
    }
  }
}
