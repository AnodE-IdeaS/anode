### Downloads

| Platform | File |
|---|---|
| Android | `AnodE-Android-arm64.apk` (most phones), `-arm7`, `-x86_64`, `-universal` |
| Windows | `AnodE-Windows-Setup-x64.exe`, `AnodE-Windows-Portable-x64.zip` |
| macOS | `AnodE-MacOS.dmg`, `AnodE-MacOS.pkg` (the first time, right-click the app and choose Open) |
| Linux | `AnodE-Linux-x64.AppImage`, `.deb`, `.rpm`, and the same for `arm64` |
| iOS | `AnodE-iOS-unsigned.ipa` (sign it with TrollStore, AltStore/SideStore, Sideloadly, ESign, or a signing service; the VPN extension needs a paid Apple developer account) |
| LG TV (webOS) | `AnodE-webOS-TV.ipk` (AnodE TV: the remote of AnodE on the router; install it with Developer Mode) |
| OpenWrt | `anode-openwrt-install.sh`; or `luci-app-anode_*_all.ipk` together with `hiddify-core` |

OpenWrt one-line installer:

```sh
sh -c "$(wget -qO- https://github.com/rahaanet2025/anode/releases/latest/download/anode-openwrt-install.sh)"
```

`SHA256SUMS` lists every package checksum. AnodE is built on Hiddify (GPL-3.0 with the Hiddify terms); see [README.md](https://github.com/rahaanet2025/anode/blob/main/README.md) ([فارسی](https://github.com/rahaanet2025/anode/blob/main/README.fa.md)) for the full changelog and detailed comparison with Hiddify.
