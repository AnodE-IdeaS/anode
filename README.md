<p align="right"><a href="README.fa.md">فارسی</a> · <b>English</b> · <a href="https://t.me/AnodE_IdeaS">Telegram</a></p>

# AnodE

**AnodE is a cross-platform proxy client** for **Android, iOS, macOS, Windows, Linux, OpenWrt routers, and LG TVs (webOS)**, redesigned with a **Shadowrocket-style interface** and **Karing-style subscription usage**.

It is a fork of [Hiddify](https://github.com/hiddify/hiddify-app) powered by **hiddify-core / sing-box**, so it speaks every protocol Hiddify and [AnodE Panel](https://github.com/AnodE-IdeaS/anode-panel) *(formerly F-UI)* support — including **Sudoku**, **Mieru**, **TrustTunnel**, **CottenDNS**, **Soar**, **VLESS Reality / XHTTP**, **Hysteria2**, **TUIC**, **AnyTLS**, **DNSTT**, **Aether**, **SSTP**, **IKEv2**, and **WireGuard / WARP / MASQUE**. Every proxy inbound inside every subscription sits right in front on the Home screen, ready to inspect, ping, and choose **before** you connect.

- [Credits](#credits)
- [AnodE vs Hiddify — what is different?](#anode-vs-hiddify--what-is-different)
- [Download and install](#download-and-install)
- [Supported protocols](#supported-protocols)
- [Changelog](#changelog)
- [For developers](#for-developers)

---

## Credits

AnodE is built on the work of the open-source community. Thank you to:

| Project | Author | What AnodE uses | Licence |
|---|---|---|---|
| [Hiddify](https://github.com/hiddify/hiddify-app) and [hiddify-core](https://github.com/hiddify/hiddify-core) | **Hiddify** | The proxy engine, platform VPN/TUN services, routing, DNS, widgets, and app foundation. AnodE is Hiddify `6.4.0` (`main` `d2aa7ad7`) with a redesigned Shadowrocket UI, prominent Cloudflare MASQUE / Serverless Rescue, Windows startup fix, and router/TV companions. | GPL-3.0 (with Hiddify terms) |
| [sing-box](https://github.com/SagerNet/sing-box) | SagerNet | The underlying universal proxy core inside `hiddify-core` | GPL-3.0 |
| [AnodE Panel](https://github.com/AnodE-IdeaS/anode-panel) | AnodE IdeaS | Companion server panel *(formerly F-UI)*; AnodE streamlines parsing, badges, and ping handling for every protocol shipped in AnodE Panel (**Sudoku**, **Mieru**, **TrustTunnel**, **CottenDNS**, **Soar**) | GPL-3.0 |
| [mieru](https://github.com/enfein/mieru), [sing-trusttunnel](https://github.com/hiddify/sing-trusttunnel), [CottenDNS](https://github.com/WhiteDNS/CottenDNS), [Soar](https://github.com/getlantern/soar) | enfein, xchacha20-poly1305 / Hiddify, WhiteDNS, Lantern | Modern anti-censorship protocols supported end-to-end between F-UI and AnodE | GPL-3.0 / MIT / Apache-2.0 |
| [Flutter](https://flutter.dev) | Google | Cross-platform UI framework for Android, iOS, Windows, macOS, and Linux | BSD-3-Clause |
| [OpenWrt LuCI](https://github.com/openwrt/luci) | OpenWrt | Web interface framework for `luci-app-anode` on OpenWrt routers | Apache-2.0 |

AnodE is non-commercial (no sales, no ads) and is not affiliated with or endorsed by Hiddify, Shadowrocket, or Karing. Please report issues with AnodE in this repository rather than upstream.

---

## AnodE vs Hiddify — what is different?

AnodE keeps **everything under the hood from Hiddify** — the `hiddify-core` / `sing-box` engine, routing rules, DNS settings, TLS tricks, WARP & Psiphon chains, kill switch, per-app routing, deep links, system tray, home-screen widgets, and app shortcuts — while replacing the daily workflow and adding privacy, router, and TV capabilities.

### 1. Shadowrocket 4-tab layout with every proxy in front

In stock Hiddify, the Home screen shows a single large connect button and active profile card; seeing or switching individual servers requires opening a separate **Proxies** page, which is only populated while connected.

AnodE replaces the navigation with **four consistent tabs on every screen size** (mobile, tablet, and desktop):

- **Home:** the connect switch (showing the chosen proxy both before and during connection), **Global Routing** (`Rule` or `Proxy`), **Connectivity Test**, a live **search & sort toolbar** (filter by server name, country, or protocol; expand/collapse all; sort by ping), and **every subscription unfolded by default** with all of its proxy inbounds right in front. Each row displays its country flag, server name, clear protocol/transport badge (for example `SUDOKU / WS`, `MIERU / TCP · FRAG`, `TRUSTTUNNEL / QUIC`, `COTTENDNS / DNS`, `SOAR / DNS`), latency, and an info button opening a rich **Node Details** sheet (with single-proxy **Share / QR**, **Test**, and **Connect / Use**).
- **Config:** manage all subscriptions and single-link profiles, add from clipboard / QR / URL / file, edit, refresh, or reorder.
- **Data:** live session runtime, connection counter, total traffic, real-time speed, engine memory, subscription usage bar, plus quick access to **Live Connections**, **Logs**, **Connection Health**, **Network Check**, **Leak Test**, and the engine's proxy groups.
- **Settings:** Hiddify's complete settings (routing, DNS, TLS tricks, chains, kill switch, per-app split tunneling, device info, appearance, and updates).

### 2. Pick any proxy before connecting (no waiting)

In Hiddify, you normally press Connect first and wait for the engine to pick a server before you can switch nodes.

In AnodE, you can tap **any individual proxy** inside **any subscription** — or choose **Auto (Lowest Ping)** — **while still disconnected**:

- The selected row highlights immediately with a subtle tint and Shadowrocket orange indicator dot, and appears right inside the top Connect card.
- When you flip the switch (or reconnect, or switch profiles), `rocketProxySyncProvider` tells the core to use that exact outbound immediately — automatically matching both exact tags and `hiddify-core`'s `§ N` renumbered tags.

### 3. Karing-style subscription usage & offline pings

- **Usage at a glance:** directly under each subscription header on Home (and mirrored in the Data tab), AnodE shows node count, upload, download, total quota, remaining days / expiry date, a color-coded progress bar, and one-tap **per-subscription ping** and **refresh** buttons.
- **Pings without connecting:** while disconnected, **Connectivity Test** measures a direct TCP handshake to every server in the list (and cleanly labels UDP-only and DNS-tunnel nodes such as `UDP` or `DNS` instead of showing bogus timeouts). While connected, it runs `hiddify-core`'s real URL test through the active tunnel.

### 4. Streamlined F-UI protocol experience

AnodE is tuned to work out of the box with [AnodE Panel](https://github.com/AnodE-IdeaS/anode-panel) *(formerly F-UI)* subscriptions (sing-box JSON and share links):

- **Sudoku:** parses `http_mask` modes (`WS`, `STREAM`, `POLL`, `AUTO`, `TCP`), `table_type`, `aead_method`, `path_root`, `enable_pure_downlink`, and custom byte tables.
- **Mieru:** parses `portBindings` (TCP/UDP), `portRange` (running offline TCP ping against the start port), `multiplexing`, and `tcp_fragment` (`MIERU / TCP · FRAG`).
- **TrustTunnel:** distinguishes HTTP/3 (`TRUSTTUNNEL / QUIC`) and HTTP/2 (`TRUSTTUNNEL / H2`) and displays domain/SNI details.
- **CottenDNS / MasterDnsVPN & Soar:** parses `masterdns` and `soar` links and JSON outbounds with clear `DNS` badges and tunnel-domain metadata.
- **Internal outbound filtering:** automatically hides non-server sing-box entries (`balancer`, `fallback`, `hinvalid`, `hlazy`, `*-server`) so your server list stays clean.

### 5. OpenWrt router & LG webOS TV support

Hiddify targets phones and desktops. AnodE extends the same experience to your home network:

- **OpenWrt (`luci-app-anode`):** a one-line installer sets up `hiddify-core` and a native **LuCI → Services → AnodE** page on OpenWrt 21.02+ routers with subscription management, usage display, **Router mode** (whole LAN) or **Proxy mode** (port `12334`), automatic fastest-server selection, and logs.
- **AnodE TV (`AnodE-webOS-TV.ipk`):** because LG webOS does not provide a VPN API to apps, AnodE TV acts as a native remote control for AnodE running on your OpenWrt router — letting you connect/disconnect, switch Router/Proxy mode, restart the core, and check subscription usage from your couch.

### 6. Independent identity, privacy & iOS sideloading

- **Side-by-side install:** AnodE uses its own app name, icon (generated from a single source in `tool/anode/icon.webp.b64`), and Android package ID (`app.anode.client`), so it installs cleanly alongside Hiddify without replacing it.
- **Zero traffic to Hiddify's servers:** no Telegram channel pop-ups, crash reports are saved or shared locally (never uploaded to Hiddify's backend), and update checks read only from this repository's GitHub Releases.
- **Sideloading-friendly iOS IPA:** dynamic provisioning-profile App Group discovery and dynamic Packet Tunnel bundle-ID lookup prevent launch crashes when you re-sign `AnodE-iOS-unsigned.ipa` with your own certificate or signing tool.

### 7. Clean patch-overlay repository

Upstream Hiddify files remain untouched in git. Every AnodE modification is isolated in `lib/features/rocket/`, `openwrt/`, `webos/`, and declarative patch lists (`tool/anode/patches.json` and `tool/anode/patches-ios.json`), so pulling new upstream Hiddify releases stays predictable and verifiable.

### Side-by-side comparison

| Area | Hiddify (upstream) | AnodE |
|---|---|---|
| **Navigation & layout** | Adaptive layout (Home, Proxies, Connections, Settings, Logs, About) | Consistent 4-tab Shadowrocket layout (**Home**, **Config**, **Data**, **Settings**) on every platform |
| **Proxy list visibility** | Proxies live on a separate tab populated after connecting | Every subscription starts **unfolded on Home** with all proxies visible immediately |
| **Choosing a proxy** | Connect first, then switch proxy | Tap **any proxy** (or **Auto**) in any subscription **before connecting** |
| **Search, sort & details** | Proxy filter inside the Proxies page while connected | Live Home search (name/country/protocol), expand/collapse all, sort by ping, and Node Details with single-proxy **Share / QR** — online or offline |
| **Offline latency test** | URL test requires an active connection | Direct TCP ping while disconnected (marking `UDP`/`DNS` cleanly); real core URL test while connected |
| **Subscription usage** | Shown inside profile card / details | Karing-style usage bar, node count, upload/download/total, expiry, per-sub ping & refresh on every subscription |
| **F-UI protocol UI** | Supported in core; generic labels in UI | Dedicated badges & metadata for **Sudoku**, **Mieru** (incl. TCP fragment & port range), **TrustTunnel**, **CottenDNS**, **Soar**, **DNSTT**, **Aether**, **SSTP**, **IKEv2** |
| **Router & LG TV** | Not included | Built-in **OpenWrt LuCI** package + **AnodE TV** (LG webOS 4+ remote) |
| **App ID & coexistence** | `app.hiddify.com` | `app.anode.client` — installs side-by-side with Hiddify |
| **Telemetry & prompts** | Telegram channel prompt, upstream update & crash endpoints | Nothing sent to Hiddify's servers; no Telegram prompt; local-only crash export; updates from `AnodE-IdeaS/anode` |
| **iOS unsigned IPA** | Fixed bundle/App Group identifiers | Dynamic App Group & Packet Tunnel bundle-ID resolution for painless re-signing |
| **Engine, routing & features** | `hiddify-core` / `sing-box`, routing, DNS, TLS tricks, chains, kill switch, widgets | **100% preserved** and kept synced with upstream Hiddify `main` |

---

## Download and install

Get the latest builds from the [Releases page](https://github.com/AnodE-IdeaS/anode/releases/latest) (all packages are verified in `SHA256SUMS`).

| Platform | File | Notes |
|---|---|---|
| **Android 7+** (phones, tablets, Android TV / Google TV) | `AnodE-Android-arm64.apk` (most devices), `-arm7`, `-x86_64`, `-universal` | Signed with a permanent release keystore so future updates install directly over older versions. |
| **Windows 10 / 11** | `AnodE-Windows-Setup-x64.exe` or `AnodE-Windows-Portable-x64.zip` | Not EV code-signed. If SmartScreen warns, choose **More info** → **Run anyway**. |
| **macOS 13+** | `AnodE-MacOS.dmg` / `AnodE-MacOS.pkg` | Ad-hoc signed. On first launch, right-click the app and choose **Open**. |
| **Linux (x64 & arm64)** | `.AppImage`, `.deb`, `.rpm` | Choose `x64` for standard PCs or `arm64` for ARM boards/laptops. |
| **iOS / iPadOS** | `AnodE-iOS-unsigned.ipa` | Sign it yourself with TrollStore, AltStore/SideStore, Sideloadly, ESign, or a signing service. Network Extensions (VPN) require a paid Apple Developer certificate; free Apple IDs cannot sign the VPN extension. |
| **OpenWrt 21.02+** (any CPU) | `anode-openwrt-install.sh` or `luci-app-anode_*_all.ipk` | Installs `hiddify-core` and a LuCI management page. See below. |
| **LG TV (webOS 4+)** | `AnodE-webOS-TV.ipk` | **AnodE TV**: remote control for AnodE on your OpenWrt router. See below. |

### OpenWrt

Run this one-line installer over SSH on your router:

```sh
sh -c "$(wget -qO- https://github.com/AnodE-IdeaS/anode/releases/latest/download/anode-openwrt-install.sh)"
```

Then open **LuCI → Services → AnodE**, paste your subscription URL, and connect. In **Router mode**, the entire LAN behind the router is tunneled; in **Proxy mode**, only traffic sent to port `12334` is tunneled. The router automatically picks the fastest server in the subscription.

### LG TVs (webOS)

webOS provides no system VPN API for apps, so no TV app can tunnel an LG TV on its own. Instead, run AnodE on your OpenWrt router in **Router mode** (which covers the TV automatically) and install **AnodE TV** as its remote control:

- Connect and disconnect the router VPN
- Switch between **Router** and **Proxy** modes
- Restart the engine
- View subscription upload, download, total quota, and expiry

AnodE TV talks to your router's local LuCI web API using your router's LuCI username and password. Install it via LG's [Developer Mode](https://webostv.developer.lge.com/develop/getting-started/developer-mode-app) app (`ares-install AnodE-webOS-TV.ipk`) or Homebrew Channel on rooted TVs. Android TV and Google TV devices can install the standard Android APK directly.

---

## Supported protocols

Powered by `hiddify-core` (`v6.2.2.b3` / `sing-box`), AnodE speaks every protocol shipped in both **Hiddify** and **AnodE Panel**:

| Category | Protocols |
|---|---|
| **F-UI & anti-censorship** | **Sudoku** (HTTP mask: `ws` / `stream` / `poll` / `auto` / `tcp`, custom byte tables, AEAD), **Mieru** (TCP/UDP, port ranges, multiplexing, TCP fragment), **TrustTunnel** (HTTP/2 over TCP & HTTP/3 over QUIC), **CottenDNS / MasterDnsVPN** (`masterdns` DNS tunnel), **Soar** (Ed25519 DNS tunnel), **DNSTT**, **Aether** |
| **Modern proxies** | **VLESS** (Reality, XTLS Vision, WS, gRPC, HTTPUpgrade, XHTTP), **VMess**, **Trojan**, **Shadowsocks** (incl. 2022), **ShadowTLS**, **Hysteria**, **Hysteria2**, **TUIC**, **Juicity**, **ShadowQUIC**, **NaïveProxy** (H2 / QUIC), **AnyTLS**, **Snell** |
| **VPN & other tunnels** | **WireGuard**, **AmneziaWG**, **WARP**, **MASQUE**, **SSTP**, **IKEv2**, **OpenVPN**, **OpenConnect**, **SSH**, **Tor**, **Psiphon**, **Tailscale**, **HTTP**, **SOCKS** |
| **Import formats** | Subscriptions (**sing-box JSON**, **Clash / Clash.Meta YAML**, **Xray JSON**, **base64** link lists) and single links (`vless://`, `vmess://`, `trojan://`, `ss://`, `hy2://`, `tuic://`, `mierus://`, `tt://`, `masterdns://`, `soar://`, `wg://`, `.ovpn`, `.conf`, `.zip`) |

---

## Changelog

Every release updates both this file and [README.fa.md](README.fa.md); CI automatically enforces matching changelog entries and publishes them to the GitHub Release notes.

### v6.4.0 (2027-01-01)

Synced to stable **Hiddify `v6.4.0`** (`main` `d2aa7ad7`, permanent **`hiddify-core v6.4.0`** release), fixed the Windows auto-start bug when the option is turned off, added **1-tap Cloudflare MASQUE (Aether HTTP/3 + HTTP/2)** and prominent Home-screen **Serverless Direct / Panel-via-Serverless** controls, and completed a full stability audit.

**AnodE fixes & features:**
- **Fixed Windows auto-start bug (launching on boot even when turned off):**
  - Root cause: Inno Setup previously installed a Startup-folder shortcut (`{userstartup}\AnodE.lnk`), while the in-app **Start at login** toggle only cleared `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` — leaving the `.lnk` shortcut behind so Windows kept booting AnodE.
  - `AutoStartNotifier` now inspects and removes **both** `HKCU\...\Run` (quoted and legacy unquoted keys) and `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\AnodE.lnk`; the Windows installer now writes `HKCU\...\Run` directly and cleans up any legacy Startup-folder shortcut on upgrade; MSIX `enable_at_startup` is set to `false`.
- **Prominent Home-screen Serverless & Cloudflare MASQUE entry (1-tap connect):**
  - Added a dedicated **Serverless & Cloudflare MASQUE** row right inside the top Home Control Card (and in the empty-state prompt & Config tab) — impossible to miss.
  - **1 · Cloudflare MASQUE / Aether (No VPS, faster & more resilient than WireGuard WARP):** 1-tap connect presets powered by `hiddify-core v6.4.0`'s native Go `aether://` engine (**MASQUE HTTP/3 Auto-Scan**, **MASQUE HTTP/2 + TLS Fragment** for UDP-blocked networks, **MASQUE + WireGuard 2-Hop**, and **MASQUE + MASQUE 2-Hop**), with zero Rust/quiche bloat.
  - **2 · Reach Blocked Panel / Proxy Server via Serverless → Free Internet:** 1-tap wrap & connect your active AnodE Panel profile with native Go TLS fragmentation (+ optional clean Cloudflare Edge IP `188.114.99.0` + Direct Serverless fallback), plus 1-tap Global SNI-only TLS Fragment & SNI Spoofing (now also rootless on **iOS** via `embed`, Android/Linux via `fake-ttl`, and Desktop via `wrong-sequence`).
  - **3 · Direct Serverless → Free Internet (No VPS):** 1-tap activate & connect for **Fragment A**, **Fragment B**, and **TCP Disorder**.
- **AnodE Panel `v1.7.3.0` protocol badges & code audit fixes (`rocket_server_parser.dart`, `rocket_serverless.dart`, `rocket_home_page.dart`):**
  - Added dedicated badges & metadata for **Paqet (`PAQET / KCP`)**, **Proxy-Only SSH (`SSH / TCP`, `SSH / TCP · UoT`)**, **Cloudflare MASQUE (`WARP / MASQUE`, `MASQUE / H2`, `MASQUE / H3`)**, and **Hysteria2 WebRTC obfs (`HYSTERIA2 / QUIC · WEBRTC`)**.
  - Fixed potential post-dispose `ref.read` in `RocketServerlessSheet` when auto-connecting after sheet pop, guarded empty `protocolLabel` avatar rendering in `RocketHomePage`, and pinned CI to immutable **`hiddify-core v6.4.0`**.

**Key upstream Hiddify `v6.3.0` – `v6.4.0` highlights:**
- **GFW-knocker Xray-core anti-filter work ported to `sing-box`:** `ghost`, `tcp-reset`, `fakehost2`, `sniSpoof`, `tcpReset` finalmasks, **Xray-core `26.12.31`**, **Hysteria2 `obfs: webrtc`**, and **`tsudoku` mask**.
- **SNI Spoofing on iOS & faster TLS fragmentation:** rootless `embed` SNI spoofing on iOS, cutting the ClientHello only up to the SNI (`sni` mode) with a delay limit.
- **Cloudflare WARP / MASQUE upgrades:** Cloudflare data-center (colo) selector for WARP/MASQUE scans, HTTP/2 fallback & handshake retry, and full Aether wizard.
- **Routing, proxies & platforms:** per-rule custom DNS server, strict proxy filters (by TLS & server port, drop duplicate proxies, limit working proxies), field-by-field proxy error details, Soar Telegram & site fixes on filtered networks, Android device-fit core memory limit, Windows pinned taskbar status colors, LinkedIn service check, and FilterNet `v3.0.2` / VayDNS `v0.4.0`.

### v6.2.3 (2026-12-30)

Synced to upstream **Hiddify `v6.2.2.b6` + `main`** (`5f18f436`, Flutter `3.50.3`) with the matching latest **`hiddify-core`**, and added lightweight, zero-bloat **Serverless & Panel Rescue** workflows powered 100% by `hiddify-core`'s compiled Go engine (no extra binaries, no second proxy core, zero idle RAM).

**AnodE Serverless & Panel Rescue additions:**
- **Two-way Serverless & Panel Rescue sheet (`RocketServerlessSheet`, accessible from both Home toolbar ⚡ and Config tab):**
  - **1 · Reach Blocked AnodE Panel & Inbounds via Serverless → Free Internet:**
    - **Wrap Active Profile via Serverless:** takes your active AnodE Panel sing-box subscription, applies native Go TLS fragmentation (`tls.fragment` + dialer `tls_fragment` 10–30B / 2–8ms) to every proxy inbound, supports an optional **clean CDN Edge IP** (e.g. `188.114.99.0`) for zero-MITM fronting of Cloudflare-fronted WS/XHTTP/HTTPUpgrade/gRPC domains (preserving original SNI & `Host`), and appends a `Serverless · Direct Internet` fallback node into the same profile.
    - **1-Tap Global Anti-DPI Relay:** toggles `hiddify-core`'s native Go TLS Fragmentation (`10–30B`, `2–8ms`, mixed SNI case) and native Go **SNI Spoofing** (`fake-ttl` rootless on Android/Linux, `wrong-sequence` on Windows/macOS; added `auth.vercel.com` and `mci.ir` to quick SNI presets) across all subscriptions.
    - **Blocked Subscription Rescue:** connect to Direct Serverless first, then refresh blocked AnodE Panel subscriptions right through the local fragmented tunnel.
  - **2 · Direct Serverless → Free Internet (No VPS Needed):**
    - One-tap creation of lightweight native sing-box Serverless profiles (**Fragment A · Fast**, **Fragment B · Record**, **Disorder · Aggressive**) with clean Cloudflare DoH bootstrap (`188.114.99.0`), QUIC rejection, and Iran direct routing.
- **Enhanced Shadowrocket server badges (`rocket_server_parser.dart` + unit tests):** displays Serverless Direct outbounds cleanly in the Home list (`SERVERLESS / FRAG`, `SERVERLESS / RECORD`, `SERVERLESS / DIRECT`) and adds `· FRAG` badges on Serverless-relayed Panel inbounds (`VLESS / WS · FRAG`, etc.).

**Key upstream Hiddify `v6.2.2.b4` – `v6.2.2.b6` & `main` highlights (51 commits since `v6.2.2.b3`):**
- **DNS tunnels & stability:** fixed opening sites through **Soar** and other DNS tunnels, auto-reconnecting cleanly after internet outages without freezing, keeping start/stop instant even with thousands of proxies, and accepting `subscription-userinfo` headers without total or expiry.
- **iOS reliability & battery:** fixed QUIC uploads filling iOS Packet Tunnel memory, stopped idle WARP / nearly-full VPN battery drain, fixed iOS On-Demand starting the core from the last request and preserving On-Demand across cleanup.
- **Proxies, chains & profiles:** per-hop proxy filters for Unblocker and Extra Security, choosing a specific profile for a profile's own chain, remembering working proxies across profiles with automatic speed-check badges, web-page SSO sign-in for VPN servers, multi-link paste/import, and offering to delete dead subscriptions.
- **Desktop, Android & UI:** Android immediate stop persistence and 4×2 home-widget buttons, Linux Wayland OpenGL ES fix, in-app `.deb` update installer, clean quit without crashing on Linux/Windows, offering an alternate local proxy port on conflict, exit time-zone hint in Leak Test, and keeping dialogs open on screen rotation.

### v6.2.2 (2026-12-29)

Synced to upstream **Hiddify v6.2.2.b3** (`7c147de1`, Flutter `3.50.3`) and the matching **2026-12-28 `hiddify-core`** build so every protocol stays in full sync with **AnodE Panel v1.7.2.0** (including Sudoku's bounded `recvqueue` multiplex fix), plus a complete IPC-based fix for the iOS `"background core is not started yet!"` connection error.

**AnodE changes:**
- **Complete fix for iOS `"background core is not started yet!"` on sideloaded / re-signed IPAs:**
  - `VPNManager.connect` now passes Runner's `grpc/client.crt` and `UseMtls` directly to `HiddifyPacketTunnel` via `startVPNTunnel(options:)`, and `ExtensionProvider.startTunnel` installs and explicitly trusts it via `HiddifyCore.addGrpcClientPublicKey` — so mTLS handshakes succeed even when a signing service gives Runner and `HiddifyPacketTunnel` different or missing App Groups.
  - `PacketTunnelProvider.handleAppMessage` now serves the live in-memory `HiddifyCore.getServerPublicKey()` (`grpc_cert`) and tunnel diagnostics (`grpc_diag`) directly over `NETunnelProviderSession` IPC.
  - `CoreInterfaceMobile.setupBackground` fetches the live server certificate over IPC (falling back to `grpc/server.pem`), verifies `HelloClient.sayHello` with retries before declaring `CoreStarted`, falls back automatically if the tunnel started without mTLS, and reports exact tunnel diagnostics instead of hiding errors.
  - On iOS, `HiddifyCoreService.start` syncs `changeHiddifySettings` directly over `bgClient` and sends `configContent` inline in `StartRequest` so profiles and Iran routing rules work even without a shared App Group container, and surfaces the underlying gRPC detail on `StatusCode.unavailable`.
- **Synchronized `hiddify-core` & AnodE Panel protocols:** configured CI (`CORE_URL` override while keeping `CHANNEL=prod`) to pull the matching 2026-12-28 `hiddify-core` binaries across all 6 OS targets, keeping **Sudoku** (4 MB bounded multiplex `recvqueue` + 5s stall eviction + WebSocket REALITY fix), **TrustTunnel**, **Mieru**, **CottenDNS**, and **Soar** in full sync with **AnodE Panel v1.7.2.0**.

**Key upstream Hiddify v6.2.2.b3 highlights (98 commits since v6.2.1):**
- **Protocols & core:** updated `hiddify-core` with Sudoku multiplex memory-limit & crash fixes, AnyTLS default ALPN (`h2`/`http/1.1`/`h3`), uTLS case-insensitive fingerprints, XHTTP split download server fix, OpenConnect (AnyConnect) interactive login + OTP + trusted-certificate persistence, manual **Aether** setup, `zedsecure://` IKEv2 & `ssh://` link import, WARP over MASQUE QUIC connection-ID toggle, custom path & non-TLS behind HTTPS proxy, Decoy222 dial mode, and improved balancer server scoring & failover.
- **Routing, checks & filters:** pre-connect **Route Tester** (by site, IP, app, port, network), **Perplexity**, **AWS**, and **Telegram** service checks, proxy filter for exit in server's country, per-profile extra security / Unblocker selection, option to use only remote DNS, unified Keep-Top & proxy filter dialog, searchable proxy picker in routing rules, and option to block unmatched traffic.
- **Platform & UI fixes:** fixed swapped upload/download labels in Persian, iOS live widget state/ping/server updates while app is closed, iOS OOM crash report prompt, Windows portable launch without VC++ runtime, Linux AppImage auto-start & kill-switch LAN sharing notice, macOS/desktop kill-switch & disconnect race fixes, and non-fatal handling of individual broken links inside subscriptions.

### v6.2.1 (2026-12-27)

Synced to upstream **Hiddify v6.2.1** (`main` commit `7d2f0607`, Flutter `3.50.3`, `hiddify-core v6.2.1`), overhauled the Shadowrocket UI for instant pre-connect proxy selection, and streamlined full support for all updated F-UI protocols.

**AnodE changes:**
- **Complete Shadowrocket Home UI:** every subscription now opens unfolded by default with all proxy inbounds visible immediately; added a live search bar (filter by server name, country, or protocol), expand/collapse all toggle, sort by ping, per-subscription node count badge, per-subscription ping & refresh buttons, subtle selected-row tint with the Shadowrocket orange dot, and a richer **Node Details** sheet featuring single-proxy **Share / QR**, **Test**, and **Connect / Use**.
- **Reliable pre-connect proxy selection:** choose any individual proxy — or offline **Auto (Lowest Ping)** — in any subscription before connecting; the selected server displays immediately in the top connect card, and `rocketProxySyncProvider` applies it reliably across initial connect, reconnect, and profile switches (matching both exact tags and core-renumbered `§ N` tags).
- **Streamlined F-UI protocol support (`rocket_server_parser.dart` + unit tests):** added dedicated parsing, `PROTOCOL / TRANSPORT` badges, detail fields, and offline ping classification for **Sudoku** (`http_mask` modes `WS`/`STREAM`/`POLL`/`AUTO`/`TCP`, `table_type`, `aead_method`, `path_root`, `enable_pure_downlink`), **Mieru** (`portBindings` TCP/UDP, `portRange` start-port TCP ping, `multiplexing`, `tcp_fragment` → `MIERU / TCP · FRAG`), **TrustTunnel** (`QUIC` / `H2`), **CottenDNS / MasterDnsVPN** (`masterdns`, `DNS` badge), **Soar** (`DNS` badge), **DNSTT**, **Aether**, **SSTP**, **IKEv2**, **Naive (QUIC/H2)**, and **MASQUE**, while filtering internal/non-server outbounds (`balancer`, `fallback`, `hinvalid`, `hlazy`, `*-server`).
- **Data tab additions:** added direct access to **Live Connections** and **Network Check** alongside runtime, traffic, speed, engine memory, Logs, Connection health, Leak test, and Proxy groups.
- **iOS sideloading & background core fix:** fixed `"background core is not started yet!"` on re-signed iOS IPAs by reading concrete App Groups directly from embedded Mach-O code-signature entitlements (`0xfade7171`) + re-signed bundle IDs (handling wildcard `group.*` profiles and TrollStore), refreshing `_bgChannel` with the Packet Tunnel's `grpc/server.pem` before `start()`, updating stale VPN profile tunnel IDs, and reporting a clear error if an IPA was signed without an App Group entitlement.
- **Desktop taskbar / system-tray icons:** updated `tool/anode/icons.py` to generate crisp, tightly-cropped AnodE `"A"` emblem tray icons for all `v6.2.1` connection modes (`VPN`, `System Proxy`, `Proxy`, `Router`, and `Disconnected`) instead of falling back to Hiddify's legacy signal-bars tray icon.
- **CI, patches & documentation automation:** updated all 55 upstream patches for `v6.2.1+` (including Android `PlatformInterfaceWrapper.kt` compatibility for `hiddify-core v6.2.1`), upgraded workflows to Flutter `3.50.3` / `flutter-action v2.24.0` with a Windows `unzip` shim, switched Apple builds to `macos-latest`, added bilingual English & Persian READMEs with a full AnodE-vs-Hiddify guide, and added `tool/anode/changelog.py` to enforce changelog updates and sync GitHub Release notes automatically.

**Upstream Hiddify v6.0.0 – v6.2.1 highlights:**
- **Core & protocols:** upgraded `hiddify-core` to **v6.2.1** (newer `sing-box` with **SSTP**, **IKEv2**, **ShadowQUIC**, **Juicity**, **Aether** modes, **Tailscale** routing, **Psiphon Multi-CDN** & persistent exit IP, **WARP → Psiphon** chain, ECH parameters in WARP URIs, and rootless `fake-ttl` SNI spoofing).
- **Diagnostics & routing:** added **Live Connections** with route test, **Network Check** (what the network allows without VPN), **Leak Test** (DNS, WebRTC, `ipleak.net`) and per-proxy/global **Services Check**, **Highest speed** real transfer-speed goal, profile proxy filters (include/exclude by name, protocol, country; mark invalid/duplicate/insecure), custom `route-exclude-address`, Linux Flatpak/AppImage routing and `nftables` Auto redirect, Windows IP-forwarding conflict detection, and per-subscription `block-quic`.
- **Widgets, shortcuts & platform polish:** 4-size Android/iOS home-screen widgets that connect/disconnect without opening the app, iOS Control Center connect toggle, Connect/Disconnect app shortcuts, desktop QR scanning from screen/clipboard/image files, multi-file `.ovpn`/`.conf`/`.zip` import, encrypted/disguised configs, Device Info page (User-Agent, HWID, encryption key), and kill-switch hardening (blocks while connecting and after crashes, Apple `includeAllNetworks`).
- **Stability & memory:** eliminated 512 KB per-open-connection retention, capped `app.log` under 1 MiB, stopped scanning all installed Android packages on launch, improved crash report collection and core hang reports, and fixed hot-reload/widget/macOS TUN DNS edge cases.

### v6.0.1 (2026-12-09)

- **Rebranded to AnodE:** renamed project from Parvaz to **AnodE** (`app.anode.client`), introduced the single-source icon pipeline (`tool/anode/icons.py` from `tool/anode/icon.webp.b64`), translation renamer (`tool/anode/rename.py`), and declarative upstream patch overlay (`tool/anode/patches.py`, `patches.json`, `patches-ios.json`).
- **AnodE TV (LG webOS):** added `webos/` app and service (`AnodE-webOS-TV.ipk`) to control AnodE on an OpenWrt router from LG webOS 4+ TVs.
- **OpenWrt package:** added `luci-app-anode` and the one-line `anode-openwrt-install.sh` installer for OpenWrt 21.02+ routers.
- **Permanent Android signing:** configured CI to sign release APKs using repository keystore secrets (`ANDROID_SIGNING_*`) so updates install seamlessly in place.
- **iOS sideloading fixes:** shipped full-size 1024px Icon Composer artwork and added dynamic provisioning-profile App Group discovery (`FilePath.swift`) plus dynamic Packet Tunnel bundle-ID lookup (`VPNManager.swift`) so re-signed IPAs launch cleanly without crashing.

### v6.0.0 (2026-12-09)

Initial fork of **Hiddify v6.0.0** (initially named Parvaz):

- Built the **Shadowrocket-style 4-tab UI** (`Home`, `Config`, `Data`, `Settings`) in `lib/features/rocket/`.
- Added **Karing-style subscription usage** (upload, download, total, expiry, progress bar) and **offline TCP connectivity testing**.
- Removed upstream Hiddify server communication (no Telegram channel prompt, local-only crash export, update checks pointed at this repository).
- Set up the multi-platform GitHub Actions build and release workflow (`.github/workflows/anode.yml`).

---

## For developers

Upstream Hiddify files stay untouched in git so future merges from `hiddify/hiddify-app` stay clean. All AnodE additions and build automation live in dedicated paths:

| Path | Purpose |
|---|---|
| `lib/features/rocket/` | AnodE's Shadowrocket-style UI (`Home`, `Config`, `Data`), pre-connect proxy sync, and F-UI protocol parser |
| `test/anode/` | Unit tests for protocol parsing, badges, and ping classification |
| `openwrt/` | OpenWrt `luci-app-anode` package and `anode-openwrt-install.sh` |
| `webos/` | AnodE TV app and webOS service for LG TVs |
| `tool/anode/apply.sh` | Applies `icons.py`, `rename.py`, and `patches.py` over the upstream tree before building |
| `tool/anode/patches.json`, `patches-ios.json` | Exact upstream edits; any non-matching patch stops the build |
| `tool/anode/changelog.py` | Verifies English & Persian changelog entries + RTL tag balance, and generates bilingual GitHub Release notes |
| `.github/workflows/anode.yml` | Builds all 7 platforms on pushes to `dev`/`main` and publishes releases on `main` or `v*` tags |
| `.github/workflows/docs-check.yml` | Fast verification of `README.md` / `README.fa.md` changelogs & RTL tags, syncing GitHub Release notes on `main` |

Before building or testing locally, apply the AnodE overlay and check the changelogs:

```bash
bash tool/anode/apply.sh
python3 tool/anode/changelog.py check
```

To keep one Android signing key across CI releases, configure four repository secrets: `ANDROID_SIGNING_KEY` (base64 of the `.jks`), `ANDROID_SIGNING_STORE_PASSWORD`, `ANDROID_SIGNING_KEY_PASSWORD`, and `ANDROID_SIGNING_KEY_ALIAS`. Without them, CI falls back to an ephemeral debug key (requiring an uninstall before updating).

**Licence:** GPL-3.0 with the Hiddify terms — see [LICENSE.md](LICENSE.md) (unchanged from upstream).
