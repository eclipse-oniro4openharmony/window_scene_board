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
  SCBScreenProperty,
  SCBSessionRect,
  SCBSpecificSceneSessionList,
  SCBSpecificSession,
  SCBWindowShadowConfig
} from '@ohos/windowscene';
import { WindowAnimationUtils } from '@ohos/windowscene/Index';
import { WatchSubWindows } from './WatchSubWindows';

const TAG = 'WatchSpecificScene';
const log = LogHelper.getLogHelper(LogDomain.WINDOW, TAG);

/** A window that is not an app's main window: a sub window, a dialog, a toast or a floating window. */
@Component
export struct WatchSpecificScene {
  @ObjectLink specificSession: SCBSpecificSession;
  @Link screenProperty: SCBScreenProperty;
  @ObjectLink rect: SCBSessionRect;
  @ObjectLink subSessionList: SCBSpecificSceneSessionList;
  private subWindows: WatchSubWindows = new WatchSubWindows();

  aboutToAppear(): void {
    const session: SCBSpecificSession = this.specificSession;
    log.showInfo(`aboutToAppear ${session.session.persistentId} type ${session.session.type}`);
    this.subWindows.init(session.session.persistentId, this.subSessionList, this.screenProperty.screenId);
    session.addRefCount();
    session.registerSessionRectChangeCallback((rect: sceneSessionManager.SessionRect,
      reason: sceneSessionManager.SessionSizeChangeReason) => this.onRectChange(rect, reason));
    session.registerSessionTouchableChangeCallback((touchable: boolean) => {
      this.specificSession?.setTouchable(touchable);
    });
    session.registerSessionCustomAnimationPlayingCallback((playing: boolean) => {
      this.specificSession.isCustomAnimationPlaying = playing;
    });
    session.registerSessionForceHideCallback((hide: boolean) => {
      this.specificSession.visibility = !hide;
    });
    session.registerCreateSubSessionCallback((parent: SCBSpecificSession, sub: sceneSessionManager.SceneSession) => {
      this.subWindows.addSub(sub);
    });
    session.setSpecialWindowEffectConfig();
    session.registerSetWindowCornerRadiusCallback((radius: number) => {
      this.specificSession.specialBoarderRadius = radius;
    });
    session.session?.on('bufferAvailableChange', (available: boolean) => {
      if (!this.specificSession) {
        return;
      }
      this.specificSession.isBufferAvailable = available;
      if (available) {
        this.specificSession.setSpecialWindowEffectConfig();
        this.specificSession.setIsSystemBarPropertyApplied();
      }
    });
    session.registerGetZIndexCallback(() => 0);
    session.registerSetWindowShadowsCallback((shadow: SCBWindowShadowConfig) => {
      const old: SCBWindowShadowConfig = this.specificSession.shadowConfig;
      const next: SCBWindowShadowConfig = new SCBWindowShadowConfig();
      next.radius = shadow?.radius ?? old.radius;
      next.color = shadow?.color ?? old.color;
      next.offsetX = shadow?.offsetX ?? old.offsetX;
      next.offsetY = shadow?.offsetY ?? old.offsetY;
      this.specificSession.shadowConfig = next;
    });
    session.registerUpdateMaximizeRectCallback(() => {
      this.specificSession?.currRect.setRectNum(0, 0, this.screenProperty.width, this.screenProperty.height);
    });
  }

  aboutToDisappear(): void {
    log.showInfo(`aboutToDisappear ${this.specificSession?.session?.persistentId}`);
    this.specificSession?.decRefCount();
    this.specificSession?.unRegisterAll();
  }

  private onRectChange(rect: sceneSessionManager.SessionRect,
    reason: sceneSessionManager.SessionSizeChangeReason): void {
    const next: SCBSessionRect | undefined = this.specificSession?.currRect.copy();
    if (next === undefined) {
      return;
    }
    if (reason === sceneSessionManager.SessionSizeChangeReason.MOVE) {
      next.setPosNum(rect.posX_, rect.posY_);
    } else if (reason === sceneSessionManager.SessionSizeChangeReason.RESIZE) {
      next.setSizeNum(rect.width_, rect.height_);
    } else {
      next.setRectNum(rect.posX_, rect.posY_, rect.width_, rect.height_);
    }
    this.rect?.setRect(next.left, next.top, next.width, next.height);
  }

  build() {
    if (this.specificSession?.isActive || this.specificSession?.isCustomAnimationPlaying) {
      WindowScene(this.specificSession?.session.persistentId)
        .zIndex(0)
        .position({ x: this.rect?.left.getPxStr(), y: this.rect?.top.getPxStr() })
        .size({ width: this.rect?.width.getPxSizeStr(), height: this.rect?.height.getPxSizeStr() })
        .id(`session${this.specificSession?.session.persistentId}`)
        .visibility(this.specificSession?.visibility ? Visibility.Visible : Visibility.Hidden)
        .focusable(this.specificSession?.isFocusable)
        .hitTestBehavior(this.specificSession?.isTouchable ? HitTestMode.Default : HitTestMode.None)
        .borderRadius(this.specificSession?.specialBoarderRadius)
        .clip(this.specificSession?.specialBoarderRadius > 0)
        .shadow({
          radius: this.specificSession?.shadowConfig.radius, color: this.specificSession?.shadowConfig.color,
          offsetX: this.specificSession?.shadowConfig.offsetX, offsetY: this.specificSession?.shadowConfig.offsetY
        })
        .transition(WindowAnimationUtils.getInstance().getTransitionEffect(this.specificSession, this.rect))
        .opacity(this.specificSession?.opacity)

      ForEach(this.subSessionList, (item: SCBSpecificSession) => {
        if (item !== null) {
          WatchSpecificScene({
            specificSession: item,
            screenProperty: $screenProperty,
            rect: item.currRect,
            subSessionList: item.subSessionList
          })
        }
      }, (item: SCBSpecificSession) => item.session.persistentId.toString())
    }
  }
}
