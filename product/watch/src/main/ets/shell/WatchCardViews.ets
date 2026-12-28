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
import { WatchArc } from './WatchArc';
import avSession from '@ohos.multimedia.avsession';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { StartAbilityUtil } from '@ohos/windowscene';
import { WatchStyle, monthName } from './WatchStyle';

/** The remote for the music of the phone: what the card opens while nothing plays. */
const MUSIC_APP: string = 'org.oniroproject.music';
/** A session is announced before the system lists it: look again after these times. */
const LOOK_AGAIN_MS: number[] = [0, 400, 1500];
const TAG = 'WatchCardViews';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.HOME, TAG);

/** The month at a glance. */
@Component
export struct WatchCalendarCard {
  @Prop dia: number = 233;
  @Prop now: Date = new Date();

  private cells(): string[] {
    const first = new Date(this.now.getFullYear(), this.now.getMonth(), 1);
    const count = new Date(this.now.getFullYear(), this.now.getMonth() + 1, 0).getDate();
    const cells: string[] = [];
    for (let i = 0; i < (first.getDay() + 6) % 7; i++) {
      cells.push('');
    }
    for (let d = 1; d <= count; d++) {
      cells.push(d.toString());
    }
    return cells;
  }

  build() {
    Column({ space: this.dia * 0.01 }) {
      Text(monthName(this.now)).fontSize(this.dia * 0.065).fontWeight(FontWeight.Bold).fontColor(WatchStyle.TEXT)
      Grid() {
        ForEach(['M', 'T', 'W', 'T', 'F', 'S', 'S'], (d: string) => {
          GridItem() {
            Text(d).fontSize(this.dia * 0.045).fontColor(WatchStyle.TEXT_DIM)
          }
        }, (d: string, i: number) => `${d}${i}`)
        ForEach(this.cells(), (d: string) => {
          GridItem() {
            Text(d)
              .fontSize(this.dia * 0.048)
              .fontColor(WatchStyle.TEXT)
              .textAlign(TextAlign.Center)
              .width(this.dia * 0.07)
              .height(this.dia * 0.07)
              .borderRadius(this.dia * 0.035)
              .backgroundColor(d === this.now.getDate().toString() ? WatchStyle.TILE_ON : Color.Transparent)
          }
        }, (d: string, i: number) => `${d}_${i}_${this.now.getDate()}`)
      }
      .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr')
      .width(this.dia * 0.62)
      .height(this.dia * 0.5)
    }
  }
}

/** What plays now, with the buttons for it. */
@Component
export struct WatchMediaCard {
  @Prop dia: number = 233;
  @State title: string = 'Not playing';
  @State playing: boolean = false;
  private controller: avSession.AVSessionController | undefined = undefined;
  private sessionId: string = '';
  private timers: number[] = [];
  private loading: boolean = false;
  private again: boolean = false;
  private gone: boolean = false;
  /** Several events come at once, and a session takes only one controller: one after the other. */
  private reload = (): void => {
    this.again = true;
    if (!this.loading) {
      this.loading = true;
      this.loadAll().finally(() => {
        this.loading = false;
      });
    }
  };
  private follow = (): void => {
    this.timers.forEach((t: number) => clearTimeout(t));
    this.timers = LOOK_AGAIN_MS.map((ms: number) => setTimeout(this.reload, ms));
  };

  aboutToAppear(): void {
    this.reload();
    try {
      avSession.on('topSessionChange', this.follow);
      avSession.on('sessionCreate', this.follow);
      avSession.on('sessionDestroy', this.follow);
    } catch (e) {
      log.showError(`listen failed: ${e?.code} ${e?.message}`);
    }
  }

  aboutToDisappear(): void {
    try {
      avSession.off('topSessionChange', this.follow);
      avSession.off('sessionCreate', this.follow);
      avSession.off('sessionDestroy', this.follow);
    } catch (e) {
      log.showError(`unlisten failed: ${e?.code} ${e?.message}`);
    }
    this.gone = true;
    this.timers.forEach((t: number) => clearTimeout(t));
    this.release();
  }

  private async release(): Promise<void> {
    const old = this.controller;
    this.controller = undefined;
    this.sessionId = '';
    try {
      await old?.destroy();
    } catch (e) {
      log.showWarn(`release failed: ${e?.code} ${e?.message}`);
    }
  }

  private async loadAll(): Promise<void> {
    while (this.again) {
      this.again = false;
      try {
        await this.load();
      } catch (e) {
        log.showWarn(`read media failed: ${e?.code} ${e?.message}`);
      }
    }
  }

  private async load(): Promise<void> {
    const all = await avSession.getAllSessionDescriptors();
    const top = all.find((s) => s.isTopSession) ?? all[0];
    if (top !== undefined && top.sessionId === this.sessionId && !this.gone) {
      return;
    }
    await this.release();
    if (top === undefined || this.gone) {
      this.title = 'Not playing';
      this.playing = false;
      return;
    }
    const controller: avSession.AVSessionController = await avSession.createController(top.sessionId);
    this.controller = controller;
    this.sessionId = top.sessionId;
    controller.on('metadataChange', 'all', (data: avSession.AVMetadata) => {
      this.title = data.title || this.title;
    });
    controller.on('playbackStateChange', 'all', (state: avSession.AVPlaybackState) => {
      this.playing = state.state === avSession.PlaybackState.PLAYBACK_STATE_PLAY;
    });
    // A new session has neither yet; then the events above bring them.
    this.title = 'Music';
    this.playing = false;
    this.title = (await controller.getAVMetadata()).title || this.title;
    this.playing = (await controller.getAVPlaybackState()).state === avSession.PlaybackState.PLAYBACK_STATE_PLAY;
    if (this.gone) {
      await this.release();
    }
  }

  private open(): void {
    StartAbilityUtil.startLauncherAbility('MainAbility', MUSIC_APP, 'entry');
  }

  private send(command: avSession.AVControlCommandType): void {
    if (this.controller === undefined) {
      this.open();
      return;
    }
    this.controller.sendControlCommand({ command: command }).catch((e: Error) => {
      log.showWarn(`${command} failed: ${e?.message}`);
    });
  }

  @Builder
  button(symbol: Resource, size: number, press: () => void) {
    SymbolGlyph(symbol)
      .fontSize(this.dia * size * 0.5)
      .fontColor([Color.White])
      .width(this.dia * size)
      .height(this.dia * size)
      .borderRadius(this.dia * size / 2)
      .backgroundColor(WatchStyle.TILE)
      .onClick(() => press())
  }

  build() {
    Column({ space: this.dia * 0.05 }) {
      Text(this.title).fontSize(this.dia * 0.075).fontWeight(FontWeight.Medium).fontColor(WatchStyle.TEXT).maxLines(1)
        .textOverflow({ overflow: this.playing ? TextOverflow.MARQUEE : TextOverflow.Ellipsis })
        .wordBreak(WordBreak.BREAK_ALL)
        .width(this.dia * 0.6).textAlign(TextAlign.Center)
      Row({ space: this.dia * 0.06 }) {
        this.button($r('sys.symbol.backward_end_fill'), 0.15, () => this.send('playPrevious'))
        if (this.playing) {
          this.button($r('sys.symbol.pause_fill'), 0.21, () => this.send('pause'))
        } else {
          this.button($r('sys.symbol.play_fill'), 0.21, () => this.send('play'))
        }
        this.button($r('sys.symbol.forward_end_fill'), 0.15, () => this.send('playNext'))
      }
    }
  }
}

@Component
export struct WatchBatteryCard {
  @Prop dia: number = 233;
  @Prop battery: number = 100;
  @StorageProp('watchCharging') charging: boolean = false;

  build() {
    Stack() {
      WatchArc({
        value: this.battery, dia: this.dia * 0.46, thick: this.dia * 0.045,
        tint: this.battery > 20 ? '#37B24D' : '#E84026'
      })
      Column() {
        Text(`${this.battery}%`).fontSize(this.dia * 0.12).fontWeight(FontWeight.Bold).fontColor(WatchStyle.TEXT)
        Text(!this.charging ? 'Battery' : this.battery < 100 ? 'Charging' : 'Charged')
          .fontSize(this.dia * 0.055)
          .fontColor(this.charging ? WatchStyle.GREEN : WatchStyle.TEXT_DIM)
      }
    }
  }
}

/** Time of the stopwatch. It outlives the page, which goes away with every swipe. */
class WatchStopwatch {
  startedAt: number = 0;
  elapsed: number = 0;
  running: boolean = false;

  read(): number {
    return this.running ? Date.now() - this.startedAt : this.elapsed;
  }

  toggle(): void {
    this.elapsed = this.read();
    this.startedAt = Date.now() - this.elapsed;
    this.running = !this.running;
  }

  reset(): void {
    this.elapsed = 0;
    this.startedAt = Date.now();
  }
}

const stopwatch: WatchStopwatch = new WatchStopwatch();

@Component
export struct WatchStopwatchCard {
  @Prop dia: number = 233;
  @State elapsed: number = stopwatch.read();
  @State running: boolean = stopwatch.running;
  private timer: number = -1;

  aboutToAppear(): void {
    this.follow();
  }

  aboutToDisappear(): void {
    clearInterval(this.timer);
  }

  private follow(): void {
    clearInterval(this.timer);
    this.running = stopwatch.running;
    this.elapsed = stopwatch.read();
    if (this.running) {
      this.timer = setInterval(() => {
        this.elapsed = stopwatch.read();
      }, 100);
    }
  }

  private text(): string {
    const s = Math.floor(this.elapsed / 1000);
    const two = (n: number): string => n.toString().padStart(2, '0');
    return `${two(Math.floor(s / 60))}:${two(s % 60)}.${Math.floor(this.elapsed / 100) % 10}`;
  }

  build() {
    Column({ space: this.dia * 0.045 }) {
      Text('Stopwatch').fontSize(this.dia * 0.06).fontColor(WatchStyle.TEXT_DIM)
      Text(this.text()).fontSize(this.dia * 0.15).fontWeight(FontWeight.Bold).fontColor(WatchStyle.TEXT)
      Row({ space: this.dia * 0.04 }) {
        Button(this.running ? 'Stop' : 'Start').fontSize(this.dia * 0.06).backgroundColor(WatchStyle.TILE_ON)
          .width(this.dia * 0.28).height(this.dia * 0.15).padding(0)
          .onClick(() => {
            stopwatch.toggle();
            this.follow();
          })
        Button('Reset').fontSize(this.dia * 0.06).backgroundColor(WatchStyle.TILE).enabled(!this.running)
          .width(this.dia * 0.28).height(this.dia * 0.15).padding(0)
          .onClick(() => {
            stopwatch.reset();
            this.follow();
          })
      }
    }
  }
}
