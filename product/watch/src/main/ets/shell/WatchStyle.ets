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
  static readonly TILE_ON: string = '#1F6FEB';
  static readonly GREY: string = '#59FFFFFF';
  static readonly GREEN: string = '#2FA84F';
  static readonly VIOLET: string = '#6C5CE7';
  static readonly SKY: string = '#1E9BD7';
  static readonly FACE: string = '#10141F';
  static readonly SCRIM: string = '#B305070D';
  static readonly PAGE_TOP: string = '#00143F';
  static readonly PAGE_BOTTOM: string = '#000818';
  static readonly ROW_WIDTH: number = 0.9;
  static readonly ROW_HEIGHT: number = 0.255;
  static readonly ICON: number = 0.2;
  static readonly TITLE: number = 0.092;
  static readonly LABEL: number = 0.083;
  static readonly SMALL: number = 0.06;
  /** Size of the pictures in the recents and in the face picker, and the way between two of them. */
  static readonly CARD: number = 0.54;
  static readonly CARD_STEP: number = 0.6;
  /** A panel stays open once it was dragged this far. */
  static readonly OPEN_THRESHOLD: number = 0.35;
  /** A swipe to the right closes the app list or the settings after this much. */
  static readonly CLOSE_THRESHOLD: number = 0.2;
  static readonly SETTLE_MS: number = 300;
  static readonly BLUR: number = 20;
}

/** A picture beside the middle one is smaller; `distance` counts pictures. */
export function cardScale(distance: number): number {
  return 1 - 0.18 * Math.min(1, Math.abs(distance));
}

const FOCUS_DELAY_MS = 50;
const FOCUS_RETRY_MS = 400;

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

export function monthName(d: Date): string {
  return MONTHS[d.getMonth()];
}

export function shortDateText(d: Date): string {
  return `${DAYS[d.getDay()].substring(0, 3)} ${d.getDate()} ${MONTHS[d.getMonth()].substring(0, 3)}`.toUpperCase();
}

/** The system ends a turn after 30 ms without a step, so one slow turn is many turns; snap only after a real rest. */
export const CROWN_REST_MS = 180;

/** The crown turns whatever has the focus, so a scrollable view asks for it once it is on screen. */
export function takeCrown(context: UIContext, id: string, again: boolean = true): void {
  setTimeout(() => {
    try {
      context.getFocusController().requestFocus(id);
    } catch (e) {
      // A page that is still sliding in may not take the focus yet.
      if (again) {
        takeCrown(context, id, false);
      } else {
        console.error(`WatchShell: focus ${id} failed: ${e?.code} ${e?.message}`);
      }
    }
  }, again ? FOCUS_DELAY_MS : FOCUS_RETRY_MS);
}
