AnodE **6.2.1** is synced with upstream Hiddify `main` (`v6.2.1+`) with an upgraded Shadowrocket-style interface and streamlined support for all F-UI protocols.

### What's new in 6.2.1
- **Synced with Hiddify `v6.2.1` / `main`:** brings in Flutter 3.50.3, `hiddify-core v6.2.1`, live Connections inspector, Network check, improved routing/DNS/kill-switch/iOS stability, and updated home-screen widgets and app shortcuts.
- **Complete Shadowrocket Home UI:** every subscription now opens with all of its proxy inbounds right in front, with a live search bar (filter by name, country, or protocol), expand/collapse all, sort by ping, per-subscription ping, node count badge, and rich node details (with single-proxy Share/QR).
- **Pre-connect proxy selection:** choose any individual proxy (or Auto) in any subscription **before** connecting; the chosen server appears immediately in the top connect card and is reliably applied by the engine on connect, reconnect, or profile switch (handling `§ N` core tag numbering cleanly).
- **Streamlined F-UI protocols:** full parsing, badges, and details for **Sudoku** (HTTP mask modes `ws`/`stream`/`poll`/`auto`, table type, AEAD, path root), **Mieru** (TCP/UDP, port ranges, multiplexing, TCP fragment), **TrustTunnel** (HTTP/2 & HTTP/3 QUIC), **CottenDNS / MasterDnsVPN** (`masterdns`), **Soar**, **DNSTT**, **Aether**, **SSTP**, and **IKEv2**.

| Platform | File |
|---|---|
| Android | `AnodE-Android-arm64.apk` (most phones), `-arm7`, `-x86_64`, `-universal` |
| Windows | `AnodE-Windows-Setup-x64.exe`, `AnodE-Windows-Portable-x64.zip` |
| macOS | `AnodE-MacOS.dmg` (the first time, right-click the app and choose Open) |
| Linux | `AnodE-Linux-x64.AppImage`, `.deb`, `.rpm`, and the same for arm64 |
| iOS | `AnodE-iOS-unsigned.ipa` (sign it with TrollStore, AltStore/SideStore, Sideloadly or a signing service; the VPN needs a paid developer account) |
| LG TV (webOS) | `AnodE-webOS-TV.ipk` (AnodE TV: the remote of AnodE on the router; install it with Developer Mode) |
| OpenWrt | `anode-openwrt-install.sh`; or `luci-app-anode_*_all.ipk` together with hiddify-core |

OpenWrt, one line:

```sh
sh -c "$(wget -qO- https://github.com/rahaanet2025/anode/releases/latest/download/anode-openwrt-install.sh)"
```

`SHA256SUMS` lists every file. AnodE is built on Hiddify (GPL-3.0 with the Hiddify terms); the README lists what changed.
