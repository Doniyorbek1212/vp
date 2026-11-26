# AegisVPN — Professional WireGuard Mobile App (iOS & Android)

Cross-platform Flutter VPN application engineered for **iOS** and **Android** with native WireGuard tunnel architecture, real-time throughput telemetry, Kill Switch, Split Tunneling, custom DNS, `.conf` import, and full **O'zbek / Русский / English** localization.

## Features
- **WireGuard Protocol Engine**: Standard `wg-quick` INI generation, `.conf` parser/validator, redacted config viewer, and custom `.conf` import.
- **Native Android & iOS Integration**:
  - Android: `AegisVpnService` (`android.net.VpnService`), foreground notification channel, per-app Split Tunneling (`addDisallowedApplication`), Kill Switch, and `MethodChannel` / `EventChannel` in `MainActivity.kt`.
  - iOS: `NETunnelProviderManager` bridge in `AppDelegate.swift`, `PacketTunnelProvider.swift` (`NEPacketTunnelProvider`), and `Runner.entitlements`.
- **Premium UI/UX**: Animated pulsing shield orb, live dual-line Download/Upload speed graph (`CustomPainter`), 14+ global WireGuard locations with ping/load indicators, region filters, favorites, DNS Leak Test, Dark & Light themes, and Pro subscription screen.
- **Live API only**: Servers come from the backend (`GET {apiBaseUrl}/v1/servers`, default `https://vpn.temdon.uz`). There is no offline/demo server list; if the API is unreachable the app shows an error with Retry. Ping is measured on-device; speed/traffic come only from native tunnel counters.

## Platform status
- **Android**: working WireGuard tunnel via `GoBackend`. Kill switch is the system setting *Always-on VPN → Block connections without VPN*; the app links to it.
- **iOS**: `PacketTunnel` app-extension target runs WireGuard via **WireGuardKit** (SwiftPM, `https://git.zx2c4.com/wireguard-apple`, branch `master`). Its Go part (`libwg-go.a`) is built by the `WireGuardGoBridgeiOS` external target via `ios/scripts/build_wireguard_go_bridge.sh`. Traffic counters come from the extension (`handleAppMessage` → UAPI `rx_bytes`/`tx_bytes`). Kill switch = `includeAllNetworks` (iOS 14+).

### iOS build requirements
1. macOS + Xcode 15+, and Go: `brew install go`.
2. Paid Apple Developer account (the Network Extension entitlement is not available to free teams).
3. Open `ios/Runner.xcworkspace`, let Xcode resolve packages, then set the same **Team** on the `Runner` and `PacketTunnel` targets (bundle ids `com.aegisvpn.aegisVpn` and `com.aegisvpn.aegisVpn.PacketTunnel`).
4. Run on a real device — Network Extensions do not run in the Simulator. Commit the generated `Package.resolved` to pin wireguard-apple.

## Backend (`backend/`)
```bash
cd backend && npm install
ADMIN_PASSWORD='<min 12 chars>' WG_ENDPOINT='<ip>:51820' npm start   # refuses to start without ADMIN_PASSWORD
npm test
```
Env: `ADMIN_PASSWORD` (required), `WG_ENDPOINT`, `WG_INTERFACE` (default `wg0`), `WG_PUBLIC_KEY_FILE` or `WG_PUBLIC_KEY`, `PORT`, `DATA_DIR`, `TRUST_PROXY` (default `loopback`, for nginx on the same host), `SERVER_COUNTRY`/`SERVER_CITY`/`SERVER_COUNTRY_CODE`/`SERVER_FLAG`/`SERVER_REGION` (seed for a new db only).
`data/db.json` stores peer private keys — keep it out of git and backups you don't control.

## Running the App
```bash
flutter pub get
flutter run
```

## Testing & Verification
```bash
flutter analyze
flutter test
```

## Production WireGuard Backend Integration
- **Android**: Add `implementation("com.wireguard.android:tunnel:1.0.20230706")` in `android/app/build.gradle.kts` and attach `GoBackend` inside `AegisVpnService.kt`.
- **iOS**: already wired in the Xcode project (see *iOS build requirements* above).
