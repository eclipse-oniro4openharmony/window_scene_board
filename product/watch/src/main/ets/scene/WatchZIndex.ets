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
import { SpecificPanelZOrder } from '@ohos/windowscene';

/** The layers of the screen, bottom to top. The values are the ones the window manager expects. */
export enum WatchZIndex {
  BOTTOM = -1,
  DESKTOP = 2,
  SCENE_PANEL = 100,
  FLOATING_SCENE_PANEL = 900,
  MULTI_SCREEN = 930,
  ABOVE_SCENE_PANEL = 950,
  DYNAMIC = 951,
  PIP = 990,
  ABOVE_SYSTEMUI = 1000,
  DIALOG_DEFAULT = 1902,
  KEYBOARD_BELOW_KEYGUARD = 1903,
  SPECIAL_SCENE_PANEL = 2100,
  WALLET = 2150,
  VOICE = 2190,
  KEYBOARD_VOICE = 2191,
  FLOAT_NAVIGATION = 2195,
  MEDIA_CONTROL = 2203,
  ABOVE_KEYGUARD = 3000,
  DIALOG_UPPER = 3901,
  KEYBOARD_ABOVE_KEYGUARD = 3903,
  VOLUME = 4000,
  VOLUME_PANEL = 4100,
  GESTURE_BACK = 4102,
  SYSTEM_TOAST = 7000,
  SCREENSHOT = 8000,
  SCREEN_CONTROL = 9997,
  TOP = 9999,
  MAGNIFICATION = 10000,
  MAGNIFICATION_MENU = 10001
}

/** The panels that hold windows which are not app windows: toasts, floating windows, screenshots. */
export const WATCH_PANELS: Map<SpecificPanelZOrder, WatchZIndex> = new Map([
  [SpecificPanelZOrder.ABOVE_SCENE_PANEL, WatchZIndex.ABOVE_SCENE_PANEL],
  [SpecificPanelZOrder.ABOVE_SYSTEMUI, WatchZIndex.ABOVE_SYSTEMUI],
  [SpecificPanelZOrder.VOICE_INTERACTION, WatchZIndex.VOICE],
  [SpecificPanelZOrder.ABOVE_KEYGUARD, WatchZIndex.ABOVE_KEYGUARD],
  [SpecificPanelZOrder.VOLUME, WatchZIndex.VOLUME],
  [SpecificPanelZOrder.SYSTEM_TOAST, WatchZIndex.SYSTEM_TOAST],
  [SpecificPanelZOrder.SCREENSHOT, WatchZIndex.SCREENSHOT],
  [SpecificPanelZOrder.SCREEN_CONTROL, WatchZIndex.SCREEN_CONTROL],
  [SpecificPanelZOrder.MAGNIFICATION, WatchZIndex.MAGNIFICATION],
  [SpecificPanelZOrder.MAGNIFICATION_MENU, WatchZIndex.MAGNIFICATION_MENU]
]);
