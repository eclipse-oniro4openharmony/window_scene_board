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
import { WatchPill } from './WatchParts';
import { WatchStyle, takeCrown } from './WatchStyle';

/** The app list: rows that shrink towards the edge. The crown scrolls it. */
@Component
struct WatchAppList {
  @Prop dia: number = 233;
  @Prop apps: WatchApp[] = [];
  onLaunch: (app: WatchApp) => void = () => {
  };
  onGrid: () => void = () => {
  };
  private scroller: Scroller = new Scroller();

  build() {
    Stack() {
      ArcList({ scroller: this.scroller }) {
        ForEach(this.apps, (app: WatchApp) => {
          ArcListItem() {
            Row({ space: this.dia * 0.03 }) {
              Image(app.icon)
                .width(this.dia * WatchStyle.ICON)
                .height(this.dia * WatchStyle.ICON)
                .borderRadius(this.dia * WatchStyle.ICON / 2)
              Text(app.label)
                .fontSize(this.dia * 0.088)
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

        ArcListItem() {
          WatchPill({
            dia: this.dia, label: 'Grid', symbol: $r('sys.symbol.circle_grid_2x2'),
            press: (): void => this.onGrid()
          })
        }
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
  }
}

class WatchCell {
  x: number = 0;
  y: number = 0;

  constructor(x: number, y: number) {
    this.x = x;
    this.y = y;
  }
}

/** The way between two icons and their size, as fractions of the screen. */
const STEP = 0.28;
const ICON = 0.23;
const DIRECTIONS: number[][] = [[1, 0], [0, 1], [-1, 1], [-1, 0], [0, -1], [1, -1]];

/** Honeycomb places around the middle, ring by ring, as fractions of the screen. */
function honeycomb(count: number): WatchCell[] {
  const cells: WatchCell[] = [];
  const add = (q: number, r: number): void => {
    if (cells.length < count) {
      cells.push(new WatchCell((q + r / 2) * STEP, r * STEP * Math.sqrt(3) / 2));
    }
  };
  add(0, 0);
  for (let ring = 1; cells.length < count; ring++) {
    let q: number = 0;
    let r: number = -ring;
    for (const d of DIRECTIONS) {
      for (let i = 0; i < ring; i++) {
        add(q, r);
        q += d[0];
        r += d[1];
      }
    }
  }
  return cells;
}

/** The app grid: a honeycomb of icons that is pushed around with the finger and shrinks towards the edge. */
@Component
struct WatchAppGrid {
  @Prop dia: number = 233;
  @Prop @Watch('arrange') apps: WatchApp[] = [];
  @State x: number = 0;
  @State y: number = 0;
  onLaunch: (app: WatchApp) => void = () => {
  };
  onList: () => void = () => {
  };
  private startX: number = 0;
  private startY: number = 0;
  private cells: WatchCell[] = [];
  private reach: number = 0;

  aboutToAppear(): void {
    this.arrange();
  }

  private arrange(): void {
    this.cells = honeycomb(this.apps.length);
    this.cells.forEach((c: WatchCell) => {
      this.reach = Math.max(this.reach, Math.sqrt(c.x * c.x + c.y * c.y));
    });
  }

  /** An icon is full size in the middle and gone at the edge of the screen. */
  private scaleOf(i: number): number {
    if (i >= this.cells.length) {
      return 0;
    }
    const x: number = this.cells[i].x + this.x;
    const y: number = this.cells[i].y + this.y;
    const far: number = Math.sqrt(x * x + y * y) / 0.62;
    return Math.max(0, 1 - far * far * far);
  }

  private limit(v: number): number {
    return Math.max(-this.reach, Math.min(this.reach, v));
  }

  build() {
    Stack() {
      ForEach(this.apps, (app: WatchApp, i: number) => {
        Image(app.icon)
          .width(this.dia * ICON)
          .height(this.dia * ICON)
          .borderRadius(this.dia * ICON / 2)
          .offset({ x: ((this.cells[i]?.x ?? 0) + this.x) * this.dia, y: ((this.cells[i]?.y ?? 0) + this.y) * this.dia })
          .scale({ x: this.scaleOf(i), y: this.scaleOf(i) })
          .onClick(() => this.onLaunch(app))
      }, (app: WatchApp) => `${app.bundleName}/${app.abilityName}`)

      Column() {
        WatchPill({
          dia: this.dia, label: 'List', symbol: $r('sys.symbol.list_bullet'),
          press: (): void => this.onList()
        })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.End)
      .padding({ bottom: this.dia * 0.05 })
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .id('WatchLauncherGrid')
    .width('100%')
    .height('100%')
    .focusable(true)
    .onAppear(() => takeCrown(this.getUIContext(), 'WatchLauncherGrid'))
    .onDigitalCrown((e: CrownEvent) => {
      this.y = this.limit(this.y + e.degree / 360);
    })
    .gesture(PanGesture({ distance: 8 })
      .onActionStart(() => {
        this.startX = this.x;
        this.startY = this.y;
      })
      .onActionUpdate((e: GestureEvent) => {
        this.x = this.limit(this.startX + e.offsetX / this.dia);
        this.y = this.limit(this.startY + e.offsetY / this.dia);
      }))
  }
}

/** What the crown opens: the apps, as a list or as a grid. */
@Component
export struct WatchLauncher {
  @Prop dia: number = 233;
  @Prop apps: WatchApp[] = [];
  @Prop grid: boolean = false;
  onLaunch: (app: WatchApp) => void = () => {
  };
  onGrid: (grid: boolean) => void = () => {
  };
  onClose: () => void = () => {
  };

  build() {
    Stack() {
      if (this.grid) {
        // The grid moves sideways itself, so only the crown closes it.
        WatchAppGrid({ dia: this.dia, apps: this.apps, onLaunch: this.onLaunch, onList: (): void => this.onGrid(false) })
          .transition(TransitionEffect.OPACITY)
      } else {
        WatchAppList({ dia: this.dia, apps: this.apps, onLaunch: this.onLaunch, onGrid: (): void => this.onGrid(true) })
          .transition(TransitionEffect.OPACITY)
          // Both directions are taken so that no sideways swipe ends as a click on a row.
          .priorityGesture(PanGesture({ direction: PanDirection.Horizontal, distance: 20 })
            .onActionEnd((e: GestureEvent) => {
              if (e.offsetX > this.dia * WatchStyle.CLOSE_THRESHOLD) {
                this.onClose();
              }
            }))
      }
    }
    .width('100%')
    .height('100%')
    .radialGradient({
      center: ['50%', '50%'],
      radius: this.dia * 0.56,
      colors: [['#33000000', 0], ['#66000000', 0.6], ['#FF000000', 1]]
    })
  }
}
