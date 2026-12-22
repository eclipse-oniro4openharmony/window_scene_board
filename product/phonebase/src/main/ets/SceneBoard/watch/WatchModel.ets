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

import bundleManager from '@ohos.bundle.bundleManager';
import bundleResourceManager from '@ohos.bundle.bundleResourceManager';
import commonEventManager from '@ohos.commonEventManager';
import notificationManager from '@ohos.notificationManager';
import notificationSubscribe from '@ohos.notificationSubscribe';
import { LogDomain, LogHelper } from '@ohos/basicutils';

const TAG = 'WatchModel';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.HOME, TAG);

export interface WatchApp {
  bundleName: string;
  moduleName: string;
  abilityName: string;
  label: string;
  icon: string;
}

export interface WatchNotification {
  key: string;
  title: string;
  text: string;
}

/** Most system bundles are dialogs and phone apps with an icon; these are the ones worth showing on a watch. */
const SYSTEM_APPS: string[] = ['com.ohos.calculator', 'com.ohos.camera', 'com.ohos.note', 'com.ohos.photos',
  'com.huawei.ohos.superbrightflashlight', 'ohos.samples.distributedmusicplayer', 'org.oniroproject.oniro_appstore'];
/** Input methods are not launched from the app list. */
const HIDDEN_BUNDLES: string[] = ['com.example.kikakeyboard', 'dev.patrickgold.florisboard'];

/** Installed apps, refreshed when a package comes or goes. */
export class WatchAppModel {
  private subscriber: commonEventManager.CommonEventSubscriber | undefined = undefined;

  async load(): Promise<WatchApp[]> {
    try {
      const all = await bundleResourceManager.getAllLauncherAbilityResourceInfo(
        bundleResourceManager.ResourceFlag.GET_RESOURCE_INFO_ALL);
      const system: Set<string> = new Set<string>();
      (await bundleManager.getAllApplicationInfo(bundleManager.ApplicationFlag.GET_APPLICATION_INFO_DEFAULT))
        .forEach((a: bundleManager.ApplicationInfo) => {
          if (a.systemApp) {
            system.add(a.name);
          }
        });
      const seen: Set<string> = new Set<string>();
      const apps: WatchApp[] = [];
      all.forEach((i: bundleResourceManager.LauncherAbilityResourceInfo) => {
        const shown: boolean = system.has(i.bundleName) || i.bundleName.startsWith('com.ohos.') ? SYSTEM_APPS.includes(i.bundleName) :
          !HIDDEN_BUNDLES.includes(i.bundleName);
        if (shown && !seen.has(i.bundleName)) {
          seen.add(i.bundleName);
          apps.push({
            bundleName: i.bundleName,
            moduleName: i.moduleName,
            abilityName: i.abilityName,
            label: i.label,
            icon: i.icon
          });
        }
      });
      return apps.sort((a: WatchApp, b: WatchApp) => a.label.localeCompare(b.label));
    } catch (e) {
      log.showError(`load apps failed: ${e?.code} ${e?.message}`);
      return [];
    }
  }

  async watch(changed: () => void): Promise<void> {
    try {
      this.subscriber = await commonEventManager.createSubscriber({
        events: [
          commonEventManager.Support.COMMON_EVENT_PACKAGE_ADDED,
          commonEventManager.Support.COMMON_EVENT_PACKAGE_REMOVED,
          commonEventManager.Support.COMMON_EVENT_PACKAGE_CHANGED
        ]
      });
      commonEventManager.subscribe(this.subscriber, () => changed());
    } catch (e) {
      log.showError(`watch packages failed: ${e?.code} ${e?.message}`);
    }
  }
}

/** Active notifications, newest first. */
export class WatchNotificationModel {
  async load(): Promise<WatchNotification[]> {
    try {
      const all = await notificationManager.getAllActiveNotifications();
      const list: WatchNotification[] = [];
      all.sort((a, b) => (b.deliveryTime ?? 0) - (a.deliveryTime ?? 0)).forEach((n) => {
        const c = n.content;
        const title: string = c?.normal?.title ?? c?.longText?.title ?? c?.multiLine?.title ?? c?.picture?.title ?? '';
        const text: string = c?.normal?.text ?? c?.longText?.text ?? c?.multiLine?.text ?? c?.picture?.text ?? '';
        if (title.length > 0 || text.length > 0) {
          list.push({ key: n.hashCode ?? `${n.creatorUid}_${n.id}`, title: title, text: text });
        }
      });
      return list;
    } catch (e) {
      log.showError(`load notifications failed: ${e?.code} ${e?.message}`);
      return [];
    }
  }

  async watch(changed: () => void): Promise<void> {
    try {
      await notificationSubscribe.subscribe({
        onConsume: () => changed(),
        onCancel: () => changed()
      });
    } catch (e) {
      log.showError(`watch notifications failed: ${e?.code} ${e?.message}`);
    }
  }

  async clear(): Promise<void> {
    try {
      await notificationSubscribe.removeAll();
    } catch (e) {
      log.showError(`clear notifications failed: ${e?.code} ${e?.message}`);
    }
  }
}
