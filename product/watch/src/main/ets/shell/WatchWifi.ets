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

import wifiManager from '@ohos.wifiManager';
import { ArcList, ArcListAttribute, ArcListItem, ArcListItemAttribute, LengthMetrics } from '@kit.ArkUI';
import { LogDomain, LogHelper } from '@ohos/basicutils';
import { WatchRow, WatchTitle } from './WatchParts';
import { WatchStyle, takeCrown } from './WatchStyle';

const TAG = 'WatchWifi';
const log: LogHelper = LogHelper.getLogHelper(LogDomain.HOME, TAG);

const RESCAN_MS = 15000;
const CONNECT_TIMEOUT_MS = 25000;
const PSK_MIN = 8;
const PSK_MAX = 64;
const WEP_MIN = 5;
const COLUMNS = 6;
/** What fits a round panel: the square inside the circle. */
const ROUND_SCALE = 0.72;

/** Every printable ASCII character, 30 keys to a page: a phone keyboard has keys of 3 mm here. */
const PAGES: string[] = [
  'abcdefghijklmnopqrstuvwxyz-_.@',
  'ABCDEFGHIJKLMNOPQRSTUVWXYZ-_.@',
  '1234567890!?#$%&*+=/():;,\'"<>~',
  '[]\\^`{|}'
];
const PAGE_LOWER = 0;
const PAGE_UPPER = 1;
const PAGE_DIGITS = 2;
const PAGE_MORE = 3;

interface WatchNetwork {
  ssid: string;
  security: wifiManager.WifiSecurityType;
  level: number;
  /** Id of the saved configuration, -1 when there is none */
  netId: number;
  connected: boolean;
}

/** One key. A component: @Builder parameters do not refresh. */
@Component
struct WatchKey {
  @Prop label: string = '';
  @Prop enabledKey: boolean = true;
  @Prop accent: boolean = false;
  @Prop textSize: number = 16;
  press: () => void = () => {
  };

  build() {
    // The touch area is the whole cell: on keys this small a tap between two of them must count
    Column() {
      Text(this.label)
        .fontSize(this.textSize)
        .fontColor(this.accent ? '#05070D' : WatchStyle.TEXT)
        .textAlign(TextAlign.Center)
        .maxLines(1)
        .width('100%')
        .height('100%')
        .borderRadius(6)
        .opacity(this.enabledKey ? 1 : 0.4)
        .backgroundColor(this.accent ? WatchStyle.ACCENT : WatchStyle.TILE)
    }
    .height('100%')
    .layoutWeight(1)
    .padding(1)
    .onClick(() => {
      if (this.enabledKey) {
        this.press();
      }
    })
  }
}

/** WLAN: the networks in range, and a password pad large enough for a watch. */
@Component
export struct WatchWifi {
  @Prop dia: number = 233;
  @Prop round: boolean = true;
  @State networks: WatchNetwork[] = [];
  @State active: boolean = false;
  @State status: string = '';
  @State asking: string = '';
  @State typed: string = '';
  @State page: number = PAGE_LOWER;
  onClose: () => void = () => {
  };
  private target: WatchNetwork | undefined = undefined;
  private connecting: string = '';
  private scroller: Scroller = new Scroller();
  private rescanTimer: number = -1;
  private connectTimer: number = -1;

  private onScan = (): void => this.reload();
  private onState = (): void => {
    this.scan();
    this.reload();
  };
  private onLink = (connected: number): void => {
    if (connected === 1 && this.connecting.length > 0) {
      this.connecting = '';
      clearTimeout(this.connectTimer);
    }
    this.reload();
  };

  aboutToAppear(): void {
    try {
      wifiManager.on('wifiScanStateChange', this.onScan);
      wifiManager.on('wifiStateChange', this.onState);
      wifiManager.on('wifiConnectionChange', this.onLink);
    } catch (e) {
      log.showError(`listen failed: ${e?.code} ${e?.message}`);
    }
    this.reload();
    this.scan();
    this.rescanTimer = setInterval(() => this.scan(), RESCAN_MS);
  }

  aboutToDisappear(): void {
    clearInterval(this.rescanTimer);
    clearTimeout(this.connectTimer);
    try {
      wifiManager.off('wifiScanStateChange', this.onScan);
      wifiManager.off('wifiStateChange', this.onState);
      wifiManager.off('wifiConnectionChange', this.onLink);
    } catch (e) {
      log.showError(`unlisten failed: ${e?.code} ${e?.message}`);
    }
  }

  private scan(): void {
    if (this.asking.length > 0 || !wifiManager.isWifiActive()) {
      return;
    }
    try {
      wifiManager.startScan();
    } catch (e) {
      log.showError(`scan failed: ${e?.code} ${e?.message}`);
    }
  }

  private saved(): Map<string, number> {
    const ids: Map<string, number> = new Map();
    try {
      wifiManager.getDeviceConfigs().forEach((c: wifiManager.WifiDeviceConfig) => {
        ids.set(c.ssid, c.netId ?? -1);
      });
    } catch (e) {
      log.showError(`read saved networks failed: ${e?.code} ${e?.message}`);
    }
    return ids;
  }

  private linkedSsid(): string {
    try {
      const info: wifiManager.WifiLinkedInfo = wifiManager.getLinkedInfoSync();
      return info.connState === wifiManager.ConnState.CONNECTED ? info.ssid : '';
    } catch (e) {
      // Thrown whenever there is no connection
      return '';
    }
  }

  private setActive(on: boolean): void {
    try {
      if (on) {
        wifiManager.enableWifi();
      } else {
        wifiManager.disableWifi();
      }
      this.active = on;
    } catch (e) {
      log.showError(`switch failed: ${e?.code} ${e?.message}`);
    }
  }

  private reload(): void {
    this.active = wifiManager.isWifiActive();
    if (!wifiManager.isWifiActive()) {
      this.networks = [];
      this.status = 'WLAN is off';
      return;
    }
    const found: Map<string, WatchNetwork> = new Map();
    const linked: string = this.linkedSsid();
    try {
      const ids: Map<string, number> = this.saved();
      wifiManager.getScanInfoList().forEach((s: wifiManager.WifiScanInfo) => {
        // One row per name: a network can have several access points
        const known: WatchNetwork | undefined = found.get(s.ssid);
        if (s.ssid.length === 0 || (known !== undefined && known.level >= s.rssi)) {
          return;
        }
        found.set(s.ssid, {
          ssid: s.ssid, security: s.securityType, level: s.rssi, netId: ids.get(s.ssid) ?? -1,
          connected: s.ssid === linked
        });
      });
    } catch (e) {
      log.showError(`read networks failed: ${e?.code} ${e?.message}`);
    }
    this.networks = Array.from(found.values()).sort((a: WatchNetwork, b: WatchNetwork) =>
      a.connected !== b.connected ? (a.connected ? -1 : 1) : b.level - a.level);
    if (this.connecting.length === 0 && !this.status.startsWith('Could not')) {
      this.status = this.networks.length === 0 ? 'Searching…' : '';
    } else if (linked.length > 0) {
      this.status = '';
    }
  }

  private isSecured(n: WatchNetwork): boolean {
    return n.security !== wifiManager.WifiSecurityType.WIFI_SEC_TYPE_OPEN;
  }

  private canType(n: WatchNetwork): boolean {
    return n.security === wifiManager.WifiSecurityType.WIFI_SEC_TYPE_PSK ||
      n.security === wifiManager.WifiSecurityType.WIFI_SEC_TYPE_SAE ||
      n.security === wifiManager.WifiSecurityType.WIFI_SEC_TYPE_WEP;
  }

  private minLength(): number {
    return this.target?.security === wifiManager.WifiSecurityType.WIFI_SEC_TYPE_WEP ? WEP_MIN : PSK_MIN;
  }

  private pick(n: WatchNetwork): void {
    if (n.connected) {
      return;
    }
    if (n.netId >= 0) {
      this.connect(n, () => wifiManager.connectToNetwork(n.netId));
    } else if (!this.isSecured(n)) {
      this.connectNew(n, '');
    } else if (this.canType(n)) {
      this.ask(n);
    } else {
      this.status = 'Could not connect: this security type is not supported here';
    }
  }

  private ask(n: WatchNetwork): void {
    this.target = n;
    this.typed = '';
    this.page = PAGE_LOWER;
    this.asking = n.ssid;
  }

  private stopAsking(): void {
    this.asking = '';
    this.typed = '';
    this.target = undefined;
  }

  /** Drops a saved network, for example one with a wrong password. */
  private forget(n: WatchNetwork): void {
    if (n.netId < 0) {
      return;
    }
    try {
      wifiManager.removeDevice(n.netId);
      this.status = '';
    } catch (e) {
      log.showError(`forget failed: ${e?.code} ${e?.message}`);
    }
    this.reload();
  }

  private connectNew(n: WatchNetwork, password: string): void {
    const config: wifiManager.WifiDeviceConfig = {
      ssid: n.ssid, preSharedKey: password, isHiddenSsid: false, securityType: n.security
    };
    this.connect(n, () => wifiManager.connectToDevice(config));
  }

  private connect(n: WatchNetwork, start: () => void): void {
    this.connecting = n.ssid;
    this.status = `Connecting to ${n.ssid}…`;
    clearTimeout(this.connectTimer);
    this.connectTimer = setTimeout(() => this.failed(), CONNECT_TIMEOUT_MS);
    try {
      start();
    } catch (e) {
      // Never log the configuration: it holds the password
      log.showError(`connect failed: ${e?.code} ${e?.message}`);
      this.failed();
    }
  }

  private failed(): void {
    clearTimeout(this.connectTimer);
    if (this.connecting.length === 0) {
      return;
    }
    const ssid: string = this.connecting;
    this.connecting = '';
    this.reload();
    if (this.linkedSsid() !== ssid) {
      this.status = 'Could not connect. Hold the name to forget it, then try again.';
    }
  }

  private submit(): void {
    const n: WatchNetwork | undefined = this.target;
    const password: string = this.typed;
    this.stopAsking();
    if (n !== undefined) {
      this.connectNew(n, password);
    }
  }

  private type(c: string): void {
    if (this.typed.length < PSK_MAX) {
      this.typed += c;
    }
  }

  /** The keys of a page, padded so that the last row keeps its key width. */
  private rows(): string[][] {
    const keys: string[] = PAGES[this.page].split('');
    const rows: string[][] = [];
    for (let i = 0; i < PAGES[PAGE_LOWER].length; i += COLUMNS) {
      const row: string[] = keys.slice(i, i + COLUMNS);
      while (row.length < COLUMNS) {
        row.push('');
      }
      rows.push(row);
    }
    return rows;
  }

  private subText(n: WatchNetwork): string {
    if (n.connected) {
      return 'Connected';
    }
    return n.netId >= 0 ? 'Saved' : (this.isSecured(n) ? 'Secured' : 'Open');
  }

  @Builder
  passwordPad() {
    Column() {
      Text(this.asking).fontSize(this.dia * 0.05).fontColor(WatchStyle.TEXT_DIM).maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis }).width('70%').textAlign(TextAlign.Center)
      Text(this.typed.length > 0 ? this.typed : 'Password')
        .id('WatchWifiTyped')
        .fontSize(this.dia * 0.07)
        .fontColor(this.typed.length > 0 ? WatchStyle.TEXT : WatchStyle.TEXT_DIM)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .ellipsisMode(EllipsisMode.START)
        .width('84%')
        .textAlign(TextAlign.Center)
        .layoutWeight(1)

      ForEach(this.rows(), (row: string[], r: number) => {
        Row() {
          ForEach(row, (c: string, i: number) => {
            if (c.length > 0) {
              WatchKey({ label: c, textSize: this.dia * 0.08, press: (): void => this.type(c) })
            } else {
              Blank().layoutWeight(1)
            }
          }, (c: string, i: number) => `${this.page}/${r}/${i}`)
        }
        .width('100%')
        .height('13.5%')
      }, (row: string[], r: number) => `${this.page}/${r}`)

      Row() {
        WatchKey({
          label: '⇧', textSize: this.dia * 0.07, accent: this.page === PAGE_UPPER,
          press: (): void => {
            this.page = this.page === PAGE_LOWER ? PAGE_UPPER : PAGE_LOWER;
          }
        })
        WatchKey({
          label: this.page === PAGE_DIGITS ? '[ ]' : (this.page === PAGE_MORE ? 'abc' : '123'),
          textSize: this.dia * 0.06,
          press: (): void => {
            this.page = this.page === PAGE_DIGITS ? PAGE_MORE : (this.page === PAGE_MORE ? PAGE_LOWER : PAGE_DIGITS);
          }
        })
        WatchKey({ label: '␣', textSize: this.dia * 0.07, press: (): void => this.type(' ') })
        WatchKey({
          label: '⌫', textSize: this.dia * 0.07, enabledKey: this.typed.length > 0,
          press: (): void => {
            this.typed = this.typed.substring(0, this.typed.length - 1);
          }
        })
        WatchKey({
          label: 'OK', textSize: this.dia * 0.06, accent: true, enabledKey: this.typed.length >= this.minLength(),
          press: (): void => this.submit()
        })
      }
      .width('100%')
      .height('14.5%')
    }
    .width(this.round ? `${ROUND_SCALE * 100}%` : '100%')
    .height(this.round ? `${ROUND_SCALE * 100}%` : '100%')
    .padding(this.round ? 0 : 2)
  }

  @Builder
  networkList() {
    ArcList({ scroller: this.scroller, initialIndex: 1 }) {
      ArcListItem() {
        WatchTitle({ text: 'WLAN', sub: this.status, dia: this.dia })
      }
      ArcListItem() {
        WatchRow({
          symbol: $r('sys.symbol.wifi'), title: 'WLAN', on: this.active, hasSwitch: true, dia: this.dia,
          switched: (on: boolean): void => this.setActive(on)
        })
      }
      ForEach(this.networks, (n: WatchNetwork) => {
        ArcListItem() {
          WatchRow({
            symbol: this.isSecured(n) ? $r('sys.symbol.lock_fill') : $r('sys.symbol.wifi'), title: n.ssid,
            sub: this.subText(n), dia: this.dia, tint: n.connected ? WatchStyle.TILE_ON : WatchStyle.GREY,
            press: (): void => this.pick(n), hold: (): void => this.forget(n)
          })
        }
      }, (n: WatchNetwork) => `${n.ssid}/${n.connected}/${n.netId}`)
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .space(LengthMetrics.vp(4))
    .id('WatchWifiList')
    .focusable(true)
    .onAppear(() => takeCrown(this.getUIContext(), 'WatchWifiList'))
  }

  build() {
    Stack() {
      if (this.asking.length > 0) {
        this.passwordPad()
      } else {
        this.networkList()
      }
    }
    .width('100%')
    .height('100%')
    .linearGradient({ angle: 180, colors: [[WatchStyle.PAGE_TOP, 0], [WatchStyle.PAGE_BOTTOM, 1]] })
    // Both directions are taken so that no sideways swipe ends as a click on a row.
    .priorityGesture(PanGesture({ direction: PanDirection.Horizontal, distance: 20 })
      .onActionEnd((e: GestureEvent) => {
        if (e.offsetX > this.dia * WatchStyle.CLOSE_THRESHOLD) {
          if (this.asking.length > 0) {
            this.stopAsking();
          } else {
            this.onClose();
          }
        }
      }))
  }
}
