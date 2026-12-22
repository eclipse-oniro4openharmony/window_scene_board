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
import { ArcList, ArcListAttribute, ArcListItem, ArcListItemAttribute, ArcScrollBar, LengthMetrics } from '@kit.ArkUI';
import { WatchApp } from './WatchModel';
import { WatchStyle, takeCrown } from './WatchStyle';

/** The app list: rows shrink towards the edge of the round screen, the crown scrolls it. */
@Component
export struct WatchLauncher {
  @Prop dia: number = 233;
  @Prop apps: WatchApp[] = [];
  onLaunch: (app: WatchApp) => void = () => {
  };
  private scroller: Scroller = new Scroller();

  build() {
    Stack() {
      ArcList({ scroller: this.scroller }) {
        ForEach(this.apps, (app: WatchApp) => {
          ArcListItem() {
            Row({ space: this.dia * 0.04 }) {
              Image(app.icon)
                .width(this.dia * WatchStyle.ICON)
                .height(this.dia * WatchStyle.ICON)
                .borderRadius(this.dia * WatchStyle.ICON / 2)
              Text(app.label)
                .fontSize(this.dia * 0.08)
                .fontColor(WatchStyle.TEXT)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .textAlign(TextAlign.Start)
                .layoutWeight(1)
            }
            .width(this.dia * WatchStyle.ROW_WIDTH)
            .height(this.dia * WatchStyle.ROW_HEIGHT)
            .borderRadius(this.dia * WatchStyle.ROW_HEIGHT / 2)
            .padding({ left: this.dia * 0.03, right: this.dia * 0.08 })
            .backgroundColor(WatchStyle.TILE)
          }
          .onClick(() => this.onLaunch(app))
        }, (app: WatchApp) => `${app.bundleName}/${app.abilityName}`)
      }
      .id('WatchLauncherList')
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .space(LengthMetrics.vp(4))
      .focusable(true)
      .onAppear(() => takeCrown(this.getUIContext(), 'WatchLauncherList'))

      ArcScrollBar({ scroller: this.scroller, state: BarState.Auto })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(WatchStyle.SCRIM)
  }
}
