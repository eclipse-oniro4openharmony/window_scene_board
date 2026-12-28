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
import sceneSessionManager from '@ohos.sceneSessionManager';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import {
  ACTIVE_STATUS_MAP,
  FocusChangeReason,
  SCBSceneSession,
  SCBSceneSessionManager,
  SCBSpecificSceneSessionList,
  SCBSpecificSession,
  SCBWindowRaiseReason
} from '@ohos/windowscene';

const TAG = 'WatchSubWindows';
const log = LogHelper.getLogHelper(LogDomain.WINDOW, TAG);

/** Keeps the sub windows and dialogs of one window in their order. */
export class WatchSubWindows {
  private parentId: number = 0;
  private screenId: number = 0;
  private list: SCBSpecificSceneSessionList = new SCBSpecificSceneSessionList();

  init(parentId: number, list: SCBSpecificSceneSessionList, screenId: number): void {
    this.parentId = parentId;
    this.list = list;
    this.screenId = screenId;
  }

  addSub(session: sceneSessionManager.SceneSession): void {
    if (this.canAdd(session)) {
      this.insert(new SCBSpecificSession(session, {
        stateChangeCallback: this.onSubState,
        raiseToTopCallback: this.onRaise,
        raiseAboveTargetCallback: this.onRaiseAbove,
        zLevelChangeCallback: this.onZLevel
      }));
    }
  }

  addDialog(session: sceneSessionManager.SceneSession): void {
    if (this.canAdd(session)) {
      this.insert(new SCBSpecificSession(session, this.onDialogState));
    }
  }

  private canAdd(session: sceneSessionManager.SceneSession): boolean {
    return session?.parentId === this.parentId && this.indexOf(session.persistentId) === -1;
  }

  private indexOf(id: number): number {
    return this.list.findIndex((item: SCBSpecificSession) => item.session?.persistentId === id);
  }

  private insert(session: SCBSpecificSession): number {
    const index: number = SCBSceneSessionManager.getInstance().insertToTopByModalType(session, this.list);
    SCBSceneSessionManager.getInstance().refreshZOrder();
    log.showInfo(`window ${session.session.persistentId} of ${this.parentId} at ${index}`);
    return index;
  }

  private setState(id: number, state: sceneSessionManager.SessionState, toTop: boolean): void {
    let index: number = this.indexOf(id);
    const active: boolean | undefined = ACTIVE_STATUS_MAP.get(state);
    if (index === -1 || active === undefined) {
      return;
    }
    if (state === sceneSessionManager.SessionState.STATE_DISCONNECT) {
      this.list.splice(index, 1);
      SCBSceneSessionManager.getInstance().refreshZOrder();
      return;
    }
    if (active && toTop) {
      const session: SCBSpecificSession = this.list[index];
      this.list.splice(index, 1);
      index = SCBSceneSessionManager.getInstance().insertToTopByModalType(session, this.list);
    }
    this.list[index].isActive = active;
    this.list[index].sessionData.sessionState = state;
  }

  private onSubState = (parentId: number, id: number, state: sceneSessionManager.SessionState): void =>
    this.setState(id, state, true);

  private onDialogState = (parentId: number, id: number, state: sceneSessionManager.SessionState): void =>
    this.setState(id, state, false);

  private onRaise = (parentId: number, id: number, raiseParent: boolean,
    reason: FocusChangeReason = FocusChangeReason.DEFAULT): void => {
    const index: number = this.indexOf(id);
    if (index === -1 || index === this.list.length - 1) {
      return;
    }
    const session: SCBSpecificSession = this.list[index];
    this.list.splice(index, 1);
    const sessions: SCBSceneSessionManager = SCBSceneSessionManager.getInstance();
    sessions.insertToTopByModalType(session, this.list);
    const focused = sessions.getFocusedSession(this.screenId);
    if (focused?.session.persistentId === parentId || focused?.session.parentId === parentId) {
      sessions.requestFocus(id, true, reason);
    }
    if (raiseParent) {
      const main = sessions.findMainSessionById(parentId);
      if (main instanceof SCBSceneSession) {
        sessions.requestToTop(main.sceneInfo.screenId, main.session.persistentId,
          SCBWindowRaiseReason.SUBSESSION_RAISE_UP);
      }
    }
    sessions.refreshZOrder();
  };

  private onRaiseAbove = (parentId: number, id: number, targetId: number): void => {
    const index: number = this.indexOf(id);
    if (index === -1 || id === targetId || this.indexOf(targetId) === -1) {
      return;
    }
    const session: SCBSpecificSession = this.list[index];
    this.list.splice(index, 1);
    this.list.splice(this.indexOf(targetId) + 1, 0, session);
    SCBSceneSessionManager.getInstance().refreshZOrder();
  };

  private onZLevel = (parentId: number, id: number, zLevel: number): void => {
    const index: number = this.indexOf(id);
    if (index !== -1) {
      const session: SCBSpecificSession = this.list[index];
      this.list.splice(index, 1);
      this.insert(session);
    }
  };
}
