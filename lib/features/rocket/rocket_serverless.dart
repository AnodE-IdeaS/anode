import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hiddify/core/model/environment.dart';
import 'package:hiddify/core/model/optional_range.dart';
import 'package:hiddify/core/model/region.dart';
import 'package:hiddify/core/notification/in_app_notification_controller.dart';
import 'package:hiddify/features/connection/model/connection_status.dart';
import 'package:hiddify/features/connection/notifier/connection_notifier.dart';
import 'package:hiddify/features/profile/data/profile_data_providers.dart';
import 'package:hiddify/features/profile/model/profile_entity.dart';
import 'package:hiddify/features/profile/notifier/active_profile_notifier.dart';
import 'package:hiddify/features/profile/overview/profiles_update_dialog.dart';
import 'package:hiddify/features/rocket/rocket_ui.dart';
import 'package:hiddify/features/settings/data/config_option_repository.dart';
import 'package:hiddify/utils/platform_utils.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Clean Cloudflare anycast edge IP used for DNS-over-HTTPS bootstrap and optional CDN fronting.
const kServerlessCleanEdgeIp = '188.114.99.0';

const _iranGeositeUrl = 'https://cdn.jsdelivr.net/gh/chocolate4u/Iran-sing-box-rules@rule-set/geosite-ir.srs';
const _iranGeoipUrl = 'https://cdn.jsdelivr.net/gh/chocolate4u/Iran-sing-box-rules@rule-set/geoip-ir.srs';

/// Built-in native-Go Cloudflare MASQUE (Aether) presets powered directly by hiddify-core v6.4.0+.
enum MasquePreset {
  http3(
    profileName: 'Cloudflare MASQUE · HTTP/3',
    subtitle: 'Auto-scans Cloudflare MASQUE over HTTP/3 (QUIC) — fast, zero VPS',
    link: 'aether://?protocol=masque&transport=h3&ip=v4&scan=balanced#Cloudflare%20MASQUE%20(HTTP%2F3)',
  ),
  http2(
    profileName: 'Cloudflare MASQUE · HTTP/2 + Frag',
    subtitle: 'MASQUE over TCP HTTP/2 + TLS fragment — works when UDP/QUIC is blocked',
    link: 'aether://?protocol=masque&transport=h2&ip=v4&scan=balanced&fragment=1#Cloudflare%20MASQUE%20(HTTP%2F2)',
  ),
  masqueWg(
    profileName: 'Cloudflare MASQUE + WireGuard',
    subtitle: '2-hop WireGuard inside MASQUE over HTTP/3 with auto-scan',
    link: 'aether://?protocol=wg-over-masque&transport=h3&ip=v4&scan=balanced#Cloudflare%20MASQUE%20%2B%20WG',
  ),
  masqueInMasque(
    profileName: 'Cloudflare MASQUE + MASQUE',
    subtitle: '2-hop double MASQUE tunnel with auto-scan for strict networks',
    link: 'aether://?protocol=mim&transport=h3&ip=v4&scan=balanced#Cloudflare%20MASQUE%20%2B%20MASQUE',
  );

  const MasquePreset({required this.profileName, required this.subtitle, required this.link});

  final String profileName;
  final String subtitle;
  final String link;
}

enum ServerlessPreset {
  fragmentA(
    profileName: 'Serverless · Fragment A',
    nodeTag: 'Serverless · TLS Fragment A',
    routeFragMode: 'segment',
    size: '10-30',
    sleep: '2-8',
    method: 'tlsHello',
    range: null,
    subtitle: 'Fast TLS ClientHello split (10–30B) + clean DoH + Iran direct',
  ),
  fragmentB(
    profileName: 'Serverless · Fragment B',
    nodeTag: 'Serverless · Record Fragment B',
    routeFragMode: 'record',
    size: '32-64',
    sleep: '1-4',
    method: 'range',
    range: '1-1',
    subtitle: 'TLS record split + first-packet fragmentation + clean DoH',
  ),
  disorder(
    profileName: 'Serverless · Disorder',
    nodeTag: 'Serverless · TCP Disorder',
    routeFragMode: 'disorder',
    size: '6-24',
    sleep: '1-5',
    method: 'tlsHello',
    range: null,
    subtitle: 'Out-of-order TLS ClientHello desync for strict DPI networks',
  );

  const ServerlessPreset({
    required this.profileName,
    required this.nodeTag,
    required this.routeFragMode,
    required this.size,
    required this.sleep,
    required this.method,
    required this.range,
    required this.subtitle,
  });

  final String profileName;
  final String nodeTag;
  final String routeFragMode;
  final String size;
  final String sleep;
  final String method;
  final String? range;
  final String subtitle;
}

/// Builds a lightweight, native-Go sing-box JSON profile for direct access to the free internet
/// without any VPS (zero extra binaries, zero idle RAM).
String buildServerlessDirectConfig({
  required ServerlessPreset preset,
  bool iranDirect = true,
  String edgeIp = kServerlessCleanEdgeIp,
}) {
  final bootstrapIp = edgeIp.trim().isEmpty ? kServerlessCleanEdgeIp : edgeIp.trim();
  final dnsServers = <Map<String, dynamic>>[
    {
      'tag': 'cf-doh',
      'type': 'https',
      'server': bootstrapIp,
      'server_port': 443,
      'path': '/dns-query',
      'tls': {
        'enabled': true,
        'server_name': 'cloudflare-dns.com',
        'fragment': preset.routeFragMode,
      },
    },
    {
      'tag': 'local-dns',
      'type': 'local',
    },
  ];

  final dnsRules = <Map<String, dynamic>>[];
  final ruleSets = <Map<String, dynamic>>[];
  final routeRules = <Map<String, dynamic>>[
    {'action': 'sniff'},
    {'protocol': 'dns', 'action': 'hijack-dns'},
    // Force browsers off QUIC onto fragmented TCP/TLS.
    {'network': 'udp', 'port': 443, 'action': 'reject'},
  ];

  if (iranDirect) {
    ruleSets.addAll([
      {
        'type': 'remote',
        'tag': 'fui-geosite-ir',
        'format': 'binary',
        'url': _iranGeositeUrl,
        'update_interval': '1d',
      },
      {
        'type': 'remote',
        'tag': 'fui-geoip-ir',
        'format': 'binary',
        'url': _iranGeoipUrl,
        'update_interval': '1d',
      },
    ]);
    dnsRules.add({
      'rule_set': ['fui-geosite-ir'],
      'server': 'local-dns',
    });
    routeRules.add({
      'rule_set': ['fui-geosite-ir', 'fui-geoip-ir'],
      'action': 'route',
      'outbound': 'direct',
    });
  }

  final routeOpt = <String, dynamic>{
    'action': 'route-options',
    'tls_fragment': preset.routeFragMode,
    if (preset.routeFragMode != 'record') 'tls_fragment_fallback_delay': '500ms',
  };
  routeRules.add(routeOpt);

  final dialerFrag = <String, dynamic>{
    'enabled': true,
    'size': preset.size,
    'sleep': preset.sleep,
    'method': preset.method,
    if (preset.range != null) 'range': preset.range,
  };

  final cfg = <String, dynamic>{
    'log': {'level': 'warn'},
    'dns': {
      'servers': dnsServers,
      'rules': dnsRules,
      'final': 'cf-doh',
      'independent_cache': true,
    },
    'outbounds': [
      {
        'type': 'direct',
        'tag': preset.nodeTag,
        'tls_fragment': dialerFrag,
      },
      {
        'type': 'direct',
        'tag': 'direct',
      },
      {
        'type': 'selector',
        'tag': 'proxy',
        'outbounds': [preset.nodeTag],
        'default': preset.nodeTag,
      },
    ],
    'route': {
      if (ruleSets.isNotEmpty) 'rule_set': ruleSets,
      'rules': routeRules,
      'final': 'proxy',
      'auto_detect_interface': true,
    },
  };

  return const JsonEncoder.withIndent('  ').convert(cfg);
}

const _cdnFrontableTransports = {'ws', 'httpupgrade', 'xhttp', 'grpc', 'http'};
const _tcpProxyTypes = {
  'vless',
  'vmess',
  'trojan',
  'anytls',
  'shadowsocks',
  'shadowtls',
  'naive',
  'trusttunnel',
  'sudoku',
  'mieru',
  'http',
  'socks',
  'ssh',
};

/// Wraps an existing AnodE Panel sing-box JSON profile so its inbounds dial through native Go
/// TLS fragmentation (and optional clean CDN edge IP fronting for CDN transports) to reach a
/// blocked Panel / server past DPI, while appending a Direct Serverless fallback node.
///
/// Returns null if [rawConfig] is not a JSON sing-box profile with an `outbounds` list.
String? wrapConfigWithServerlessRelay(
  String rawConfig, {
  String fragMode = 'segment',
  String? cleanEdgeIp,
  bool includeDirectFallback = true,
}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(rawConfig);
  } on FormatException {
    return null;
  }
  if (decoded is! Map<String, dynamic>) return null;
  final rawOutbounds = decoded['outbounds'];
  if (rawOutbounds is! List) return null;

  final cfg = jsonDecode(jsonEncode(decoded)) as Map<String, dynamic>;
  final outbounds = (cfg['outbounds'] as List).cast<dynamic>();
  final edge = (cleanEdgeIp ?? '').trim();
  const fallbackTag = 'Serverless · Direct Internet';
  var hasFallback = false;

  for (final item in outbounds) {
    if (item is! Map<String, dynamic>) continue;
    final tag = item['tag'] as String? ?? '';
    final type = (item['type'] as String? ?? '').toLowerCase();
    if (tag == fallbackTag) hasFallback = true;

    if (_tcpProxyTypes.contains(type)) {
      item['tls_fragment'] ??= {
        'enabled': true,
        'size': '10-30',
        'sleep': '2-8',
        'method': 'tlsHello',
      };
      final tls = item['tls'];
      if (tls is Map<String, dynamic> && tls['enabled'] == true) {
        tls['fragment'] ??= fragMode;
        if (fragMode != 'record') {
          tls['fragment_fallback_delay'] ??= '500ms';
        }
        if (edge.isNotEmpty) {
          final tr = item['transport'];
          final trType = tr is Map ? (tr['type'] as String? ?? '').toLowerCase() : '';
          if (_cdnFrontableTransports.contains(trType)) {
            final server = item['server'] as String? ?? '';
            if (server.isNotEmpty) {
              tls['server_name'] ??= server;
              item['server'] = edge;
            }
          }
        }
      }
    }

    if (includeDirectFallback && type == 'selector') {
      final list = item['outbounds'];
      if (list is List && !list.contains(fallbackTag)) {
        list.add(fallbackTag);
      }
    }
  }

  if (includeDirectFallback && !hasFallback) {
    outbounds.add({
      'type': 'direct',
      'tag': fallbackTag,
      'tls_fragment': {
        'enabled': true,
        'size': '10-30',
        'sleep': '2-8',
        'method': 'tlsHello',
      },
    });
  }

  return const JsonEncoder.withIndent('  ').convert(cfg);
}

/// Opens the Serverless & Panel Rescue bottom sheet:
/// 1) Direct Serverless -> Free Internet (zero VPS)
/// 2) Reach Blocked AnodE Panel & Inbounds via Serverless -> Free Internet
/// 3) 1-tap Global Anti-DPI (TLS Fragment + native Go SNI Spoof)
Future<void> showRocketServerlessSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _RocketServerlessSheet(),
  );
}

class _RocketServerlessSheet extends ConsumerStatefulWidget {
  const _RocketServerlessSheet();

  @override
  ConsumerState<_RocketServerlessSheet> createState() => _RocketServerlessSheetState();
}

class _RocketServerlessSheetState extends ConsumerState<_RocketServerlessSheet> {
  final _edgeCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _edgeCtrl.dispose();
    super.dispose();
  }

  void _connectIfDisconnected(ConnectionStatus? status, ConnectionNotifier notifier) {
    if (status == null || status is Disconnected) {
      unawaited(notifier.toggleConnection());
    }
  }

  Future<void> _addMasquePreset(MasquePreset preset) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(profileRepositoryProvider).requireValue;
      final res = await repo.addLocal(preset.link, userOverride: UserOverride(name: preset.profileName)).run();
      if (!mounted) return;
      final notify = ref.read(inAppNotificationControllerProvider);
      final connStatus = ref.read(connectionNotifierProvider).value;
      final connNotifier = ref.read(connectionNotifierProvider.notifier);
      res.match(
        (err) => notify.showErrorToast('Failed to add MASQUE profile: $err'),
        (_) {
          notify.showSuccessToast('${preset.profileName} active — connecting…');
          Navigator.of(context).pop();
          _connectIfDisconnected(connStatus, connNotifier);
        },
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addDirectPreset(ServerlessPreset preset) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final iranDirect = ref.read(ConfigOptions.region) != Region.other;
      final content = buildServerlessDirectConfig(preset: preset, iranDirect: iranDirect);
      final repo = ref.read(profileRepositoryProvider).requireValue;
      final res = await repo.addLocal(content, userOverride: UserOverride(name: preset.profileName)).run();
      if (!mounted) return;
      final notify = ref.read(inAppNotificationControllerProvider);
      final connStatus = ref.read(connectionNotifierProvider).value;
      final connNotifier = ref.read(connectionNotifierProvider.notifier);
      res.match(
        (err) => notify.showErrorToast('Failed to add Serverless profile: $err'),
        (_) {
          notify.showSuccessToast('${preset.profileName} active — connecting…');
          Navigator.of(context).pop();
          _connectIfDisconnected(connStatus, connNotifier);
        },
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _wrapActiveProfile() async {
    if (_busy) return;
    final active = ref.read(activeProfileProvider).value;
    final notify = ref.read(inAppNotificationControllerProvider);
    if (active == null) {
      notify.showInfoToast('Select an AnodE Panel profile first');
      return;
    }
    setState(() => _busy = true);
    try {
      final file = ref.read(profilePathResolverProvider).file(active.id);
      if (!file.existsSync()) {
        notify.showErrorToast('Active profile config not found');
        return;
      }
      final raw = await file.readAsString();
      final wrapped = wrapConfigWithServerlessRelay(
        raw,
        cleanEdgeIp: _edgeCtrl.text.trim().isEmpty ? null : _edgeCtrl.text.trim(),
      );
      if (wrapped == null) {
        notify.showErrorToast('Active profile is not a sing-box JSON config');
        return;
      }
      final name = active.name.contains('via Serverless') ? active.name : '${active.name} · via Serverless';
      final repo = ref.read(profileRepositoryProvider).requireValue;
      final res = await repo.addLocal(wrapped, userOverride: UserOverride(name: name)).run();
      if (!mounted) return;
      final connStatus = ref.read(connectionNotifierProvider).value;
      final connNotifier = ref.read(connectionNotifierProvider.notifier);
      res.match(
        (err) => notify.showErrorToast('Failed to wrap profile: $err'),
        (_) {
          notify.showSuccessToast('$name active — connecting to Panel via Serverless…');
          Navigator.of(context).pop();
          _connectIfDisconnected(connStatus, connNotifier);
        },
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _applyGlobalAntiDpi({required bool enable, required bool withSpoof}) async {
    await ref.read(ConfigOptions.enableTlsFragment.notifier).update(enable);
    if (enable) {
      await ref.read(ConfigOptions.fragmentPackets.notifier).update('sni');
      await ref.read(ConfigOptions.tlsFragmentSize.notifier).update(const OptionalRange(min: 10, max: 30));
      await ref.read(ConfigOptions.tlsFragmentSleep.notifier).update(const OptionalRange(min: 2, max: 8));
      await ref.read(ConfigOptions.enableTlsMixedSniCase.notifier).update(true);
    }
    final fakeTtlPossible = PlatformUtils.isAndroid || PlatformUtils.isLinux;
    final embedPossible = PlatformUtils.isIOS;
    final rawPossible = PlatformUtils.isDesktop && Release.read() != Release.appStore;
    if (enable && withSpoof && (fakeTtlPossible || embedPossible || rawPossible)) {
      await ref
          .read(ConfigOptions.tlsSpoofMethod.notifier)
          .update(
            fakeTtlPossible
                ? ConfigOptions.tlsSpoofFakeTtl
                : embedPossible
                ? ConfigOptions.tlsSpoofEmbed
                : 'wrong-sequence',
          );
      final curSni = ref.read(ConfigOptions.tlsSpoofSni).trim();
      if (curSni.isEmpty) {
        await ref.read(ConfigOptions.tlsSpoofSni.notifier).update('auth.vercel.com');
      }
    } else if (!enable || !withSpoof) {
      await ref.read(ConfigOptions.tlsSpoofSni.notifier).update('');
    }
    if (!mounted) return;
    ref
        .read(inAppNotificationControllerProvider)
        .showSuccessToast(
          !enable
              ? 'Global Anti-DPI turned off'
              : withSpoof
              ? 'TLS Fragment + SNI Spoof enabled'
              : 'TLS Fragment enabled for all Panel inbounds',
        );
  }

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(activeProfileProvider).value;
    final fragOn = ref.watch(ConfigOptions.enableTlsFragment);
    final spoofSni = ref.watch(ConfigOptions.tlsSpoofSni).trim();
    final spoofSupported =
        PlatformUtils.isAndroid ||
        PlatformUtils.isLinux ||
        PlatformUtils.isIOS ||
        (PlatformUtils.isDesktop && Release.read() != Release.appStore);
    final muted = Rocket.muted(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const Text('Cloudflare MASQUE, Serverless & Rescue', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'Native Go engines in hiddify-core v6.4.0: zero-VPS Cloudflare MASQUE (Aether H3/H2), Serverless Panel Rescue, and Direct TLS Fragmentation.',
            style: TextStyle(color: muted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          RocketGroup(
            header: '1 · Cloudflare MASQUE / Aether (No VPS, Better Than WARP)',
            children: [
              for (final preset in MasquePreset.values)
                RocketRow(
                  icon: Icons.cloud_done_outlined,
                  title: preset.profileName,
                  subtitle: preset.subtitle,
                  onTap: _busy ? null : () => _addMasquePreset(preset),
                ),
            ],
          ),
          RocketGroup(
            header: '2 · Reach Blocked Panel & Inbounds via Serverless',
            children: [
              RocketRow(
                icon: Icons.shield_outlined,
                title: 'Wrap active profile via Serverless',
                subtitle: active == null
                    ? 'Select an AnodE Panel subscription first'
                    : 'Chains "${active.name}" inbounds with TLS fragment (+ Direct fallback)',
                onTap: _busy ? null : _wrapActiveProfile,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: TextField(
                  controller: _edgeCtrl,
                  decoration: const InputDecoration(
                    isDense: true,
                    labelText: 'Optional clean CDN Edge IP (for Cloudflare-fronted domains)',
                    hintText: kServerlessCleanEdgeIp,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              RocketRow(
                icon: Icons.content_cut_rounded,
                title: fragOn && spoofSni.isEmpty ? 'Global Anti-DPI Relay: TLS Fragment (On)' : 'Enable Global TLS Fragment',
                subtitle: 'Applies SNI-only 10–30B TLS split + mixed SNI case to every Panel inbound',
                onTap: () => _applyGlobalAntiDpi(enable: !(fragOn && spoofSni.isEmpty), withSpoof: false),
              ),
              if (spoofSupported)
                RocketRow(
                  icon: Icons.theater_comedy_rounded,
                  title: fragOn && spoofSni.isNotEmpty
                      ? 'Global Fragment + SNI Spoof: $spoofSni (On)'
                      : 'Enable TLS Fragment + SNI Spoof',
                  subtitle: PlatformUtils.isAndroid || PlatformUtils.isLinux
                      ? 'Native Go fake-ttl SNI spoof (no root needed)'
                      : PlatformUtils.isIOS
                      ? 'Native Go embedded SNI spoof (no root needed)'
                      : 'Native Go wrong-sequence SNI spoof (requires admin/VPN mode)',
                  onTap: () => _applyGlobalAntiDpi(enable: !(fragOn && spoofSni.isNotEmpty), withSpoof: true),
                ),
              RocketRow(
                icon: Icons.sync_rounded,
                title: 'Update blocked subscriptions now',
                subtitle: 'Connect to Cloudflare MASQUE or Serverless Direct first if your Panel is blocked',
                onTap: () {
                  Navigator.of(context).pop();
                  startProfilesUpdate(ref);
                },
              ),
            ],
          ),
          RocketGroup(
            header: '3 · Direct Serverless → Free Internet (No VPS)',
            children: [
              for (final preset in ServerlessPreset.values)
                RocketRow(
                  icon: Icons.bolt_rounded,
                  title: preset.profileName,
                  subtitle: preset.subtitle,
                  onTap: _busy ? null : () => _addDirectPreset(preset),
                ),
            ],
          ),
          if (kDebugMode) const SizedBox(height: 4),
        ],
      ),
    );
  }
}
