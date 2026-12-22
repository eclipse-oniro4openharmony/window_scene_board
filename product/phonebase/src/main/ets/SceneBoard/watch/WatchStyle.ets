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

/** Colours and proportions shared by the watch shell. Lengths are fractions of the screen diameter. */
export class WatchStyle {
  static readonly ACCENT: string = '#FFB703';
  static readonly TEXT: string = '#EDF2F4';
  static readonly TEXT_DIM: string = '#A9B4C2';
  static readonly TILE: string = '#33FFFFFF';
  static readonly TILE_ON: string = '#2A6FDB';
  static readonly FACE: string = '#10141F';
  static readonly SCRIM: string = '#B305070D';
  static readonly ROW_WIDTH: number = 0.92;
  static readonly ROW_HEIGHT: number = 0.23;
  static readonly ICON: number = 0.17;
  /** A panel stays open once it was dragged this far. */
  static readonly OPEN_THRESHOLD: number = 0.35;
  /** A swipe to the right closes the app list or the settings after this much. */
  static readonly CLOSE_THRESHOLD: number = 0.2;
  static readonly SETTLE_MS: number = 300;
  static readonly BLUR: number = 20;
}

const FOCUS_DELAY_MS = 50;

export function twoDigits(n: number): string {
  return n.toString().padStart(2, '0');
}

export function clockText(d: Date): string {
  return `${twoDigits(d.getHours())}:${twoDigits(d.getMinutes())}`;
}

const DAYS: string[] = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const MONTHS: string[] = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September',
  'October', 'November', 'December'];

export function dateText(d: Date): string {
  return `${DAYS[d.getDay()]} ${d.getDate()} ${MONTHS[d.getMonth()]}`;
}

export function shortDateText(d: Date): string {
  return `${DAYS[d.getDay()].substring(0, 3)} ${d.getDate()} ${MONTHS[d.getMonth()].substring(0, 3)}`.toUpperCase();
}

/** The crown turns whatever has the focus, so a scrollable view asks for it once it is on screen. */
export function takeCrown(context: UIContext, id: string): void {
  setTimeout(() => {
    try {
      context.getFocusController().requestFocus(id);
    } catch (e) {
      console.error(`WatchShell: focus ${id} failed: ${e?.code} ${e?.message}`);
    }
  }, FOCUS_DELAY_MS);
}
