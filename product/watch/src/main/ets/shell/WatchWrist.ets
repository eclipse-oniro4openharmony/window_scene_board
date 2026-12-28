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

import power from '@ohos.power';
import sensor from '@ohos.sensor';
import { LogDomain, LogHelper } from '@ohos/basicutils';

const log: LogHelper = LogHelper.getLogHelper(LogDomain.HOME, 'WatchWrist');
/** The screen goes off this soon after the arm went down. */
const LOWERED_OFF_MS = 1000;
const SYSTEM_OFF_TIME = -1;

/**
 * Lifting the arm turns the screen on. The sensor driver of the watch does the watching and reports a gesture as
 * SIGNIFICANT_MOTION: 1 when the arm was lifted, 0 when it went down again.
 */
export class WatchWrist {
  /** Asked before every wake-up: the switch in the settings, and not on the charger. */
  private allowed: () => boolean;
  private wokeUp: boolean = false;
  private shortened: boolean = false;
  private moved = (data: sensor.SignificantMotionResponse): void => {
    if (data.scalar > 0) {
      this.raised();
    } else {
      this.lowered();
    }
  };

  constructor(allowed: () => boolean) {
    this.allowed = allowed;
  }

  start(): void {
    try {
      sensor.on(sensor.SensorId.SIGNIFICANT_MOTION, this.moved);
    } catch (e) {
      log.showWarn(`no wrist gesture: ${e?.code} ${e?.message}`);
    }
  }

  stop(): void {
    try {
      sensor.off(sensor.SensorId.SIGNIFICANT_MOTION, this.moved);
    } catch (e) {
      log.showWarn(`stop: ${e?.code} ${e?.message}`);
    }
    this.screenOff();
  }

  /** To be called when the screen went off, for whatever reason. */
  screenOff(): void {
    this.wokeUp = false;
    this.keepOnAsUsual();
  }

  private raised(): void {
    try {
      this.keepOnAsUsual();
      if (this.allowed() && !power.isActive()) {
        power.wakeup('wrist');
        this.wokeUp = true;
        log.showInfo('arm lifted: screen on');
      }
    } catch (e) {
      log.showError(`wake up: ${e?.code} ${e?.message}`);
    }
  }

  /** Only what the gesture turned on goes off with it. */
  private lowered(): void {
    if (!this.wokeUp) {
      return;
    }
    try {
      // The normal timeout, only shorter: an app that keeps the screen on still does.
      power.setScreenOffTime(LOWERED_OFF_MS);
      this.shortened = true;
    } catch (e) {
      log.showError(`screen off: ${e?.code} ${e?.message}`);
    }
  }

  private keepOnAsUsual(): void {
    if (!this.shortened) {
      return;
    }
    this.shortened = false;
    try {
      power.setScreenOffTime(SYSTEM_OFF_TIME);
    } catch (e) {
      log.showError(`restore the time: ${e?.code} ${e?.message}`);
    }
  }
}
