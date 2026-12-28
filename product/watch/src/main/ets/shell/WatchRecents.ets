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
import image from '@ohos.multimedia.image';
import sceneSessionManager from '@ohos.sceneSessionManager';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { SCBSceneContainerSession } from '@ohos/windowscene';
import { watchScenes } from '../scene/WatchSceneModel';
import { WatchFace } from './WatchFace';
import { WatchApp } from './WatchModel';
import { WatchStyle, cardScale, takeCrown, CROWN_REST_MS } from './WatchStyle';

const TAG = 'WatchRecents';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.HOME, TAG);
const SETTLE_MS = 220;
/** Degrees of the crown from one app to the next. */
const CROWN_STEP = 60;

class WatchRecent {
  id: number = 0;
  name: string = 'Watch face';
  session: SCBSceneContainerSession | undefined = undefined;
  picture: image.PixelMap | undefined = undefined;
  icon: string = '';
}

/** The apps in use, side by side. A tap opens one, a swipe up or the bin closes it. */
@Component
export struct WatchRecents {
  @Prop dia: number = 233;
  @Prop screenW: number = 233;
  @Prop screenH: number = 233;
  @Prop now: Date = new Date();
  @Prop battery: number = 100;
  @Prop face: number = 0;
  @State items: WatchRecent[] = [];
  @State place: number = 0;
  @State lift: number = 0;
  apps: WatchApp[] = [];
  /** The user came from an app, not from the face. */
  fromApp: boolean = false;
  onClose: () => void = () => {
  };
  private start: number = 0;
  private crownTimer: number = -1;
  private sideways: boolean = true;

  aboutToAppear(): void {
    const items: WatchRecent[] = watchScenes.recents().map((session: SCBSceneContainerSession) => this.recentOf(session));
    items.splice(this.fromApp ? 1 : 0, 0, new WatchRecent());
    this.items = items;
  }

  private recentOf(session: SCBSceneContainerSession): WatchRecent {
    const item: WatchRecent = new WatchRecent();
    const bundle: string = session.getBundleName();
    item.id = session.getPersistentId();
    item.session = session;
    const ability: string = session.primarySession?.sceneInfo.abilityName ?? '';
    const app: WatchApp | undefined =
      this.apps.find((a: WatchApp) => a.bundleName === bundle && a.abilityName === ability) ??
      this.apps.find((a: WatchApp) => a.bundleName === bundle);
    item.icon = app?.icon ?? '';
    item.name = app?.label ??
      (session.primarySession?.sceneInfo.label || bundle);
    try {
      item.picture = sceneSessionManager.getSessionSnapshotPixelMapSync(item.id, 1);
    } catch (e) {
      log.showWarn(`no picture of ${bundle}: ${e?.code} ${e?.message}`);
    }
    return item;
  }

  private index(): number {
    return Math.max(0, Math.min(this.items.length - 1, Math.round(this.place)));
  }

  private settle(target: number): void {
    this.getUIContext().animateTo({ duration: SETTLE_MS, curve: Curve.EaseOut }, () => {
      this.place = Math.max(0, Math.min(this.items.length - 1, target));
      this.lift = 0;
    });
  }

  private open(i: number): void {
    const item: WatchRecent = this.items[i];
    if (item.session !== undefined) {
      watchScenes.open(item.session);
    }
    this.onClose();
  }

  private remove(i: number): void {
    const item: WatchRecent = this.items[i];
    if (item?.session === undefined) {
      this.settle(this.index());
      return;
    }
    watchScenes.close(item.session, false);
    this.getUIContext().animateTo({ duration: SETTLE_MS, curve: Curve.EaseOut }, () => {
      this.items.splice(i, 1);
      this.place = Math.min(this.place, this.items.length - 1);
      this.lift = 0;
    });
  }

  @Builder
  picture(item: WatchRecent) {
    Stack() {
      if (item.session === undefined) {
        WatchFace({
          face: this.face, dia: this.dia * WatchStyle.CARD, high: this.screenH * WatchStyle.CARD, now: this.now,
          battery: this.battery
        })
      } else {
        // An app that has not been on screen since the last start has an empty picture; its icon shows through.
        Image(item.icon).width(this.dia * 0.2).height(this.dia * 0.2).borderRadius(this.dia * 0.1)
        Image(item.picture).width('100%').height('100%').objectFit(ImageFit.Cover)
      }
    }
    .width(this.screenW * WatchStyle.CARD)
    .height(this.screenH * WatchStyle.CARD)
    .borderRadius(this.screenW === this.screenH ? this.dia * WatchStyle.CARD / 2 : this.dia * 0.09)
    .clip(true)
    .backgroundColor('#1C1C1F')
    .shadow({ radius: this.dia * 0.09, color: '#80FFFFFF' })
  }

  build() {
    Stack() {
      ForEach(this.items, (item: WatchRecent, i: number) => {
        Column() {
          this.picture(item)
        }
        .offset({
          x: (i - this.place) * this.dia * WatchStyle.CARD_STEP,
          y: i === this.index() ? this.lift : 0
        })
        .scale({ x: cardScale(i - this.place), y: cardScale(i - this.place) })
        .onClick(() => i === this.index() ? this.open(i) : this.settle(i))
      }, (item: WatchRecent) => item.id.toString())

      Text(this.items[this.index()]?.name ?? '')
        .fontSize(this.dia * 0.078)
        .fontWeight(FontWeight.Bold)
        .fontColor(WatchStyle.TEXT)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: this.dia * 0.56 })
        .position({ x: '50%', y: this.dia * 0.04 })
        .markAnchor({ x: '50%', y: 0 })

      if (this.items[this.index()]?.session !== undefined) {
        SymbolGlyph($r('sys.symbol.trash_fill'))
          .fontSize(this.dia * 0.08)
          .fontColor([Color.White])
          .width(this.dia * 0.15)
          .height(this.dia * 0.15)
          .borderRadius(this.dia * 0.075)
          .border({ width: 1, color: '#66FFFFFF', radius: this.dia * 0.075 })
          .backgroundColor(WatchStyle.TILE)
          .position({ x: '50%', y: '97%' })
          .markAnchor({ x: '50%', y: '100%' })
          .onClick(() => this.remove(this.index()))
      }
    }
    .id('WatchRecents')
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
    .focusable(true)
    .onAppear(() => takeCrown(this.getUIContext(), 'WatchRecents'))
    .onDisAppear(() => clearTimeout(this.crownTimer))
    .onDigitalCrown((e: CrownEvent) => {
      this.place = Math.max(0, Math.min(this.items.length - 1, this.place - e.degree / CROWN_STEP));
      clearTimeout(this.crownTimer);
      this.crownTimer = setTimeout(() => this.settle(this.index()), CROWN_REST_MS);
    })
    .gesture(PanGesture({ distance: 6 })
      .onActionStart((e: GestureEvent) => {
        clearTimeout(this.crownTimer);
        this.start = this.place;
        this.sideways = Math.abs(e.offsetX) >= Math.abs(e.offsetY);
      })
      .onActionUpdate((e: GestureEvent) => {
        if (this.sideways) {
          this.place = this.start - e.offsetX / (this.dia * WatchStyle.CARD_STEP);
        } else {
          this.lift = Math.min(0, e.offsetY);
        }
      })
      .onActionEnd((e: GestureEvent) => {
        if (!this.sideways && e.offsetY < -this.dia * 0.2) {
          this.remove(this.index());
        } else {
          // A short flick is enough for the next one.
          const step: number = this.sideways && Math.abs(e.offsetX) > this.dia * 0.12 ? -Math.sign(e.offsetX) : 0;
          const far: number = Math.round(this.place);
          this.settle(far === Math.round(this.start) ? far + step : far);
        }
      })
      .onActionCancel(() => this.settle(this.index())))
  }
}
