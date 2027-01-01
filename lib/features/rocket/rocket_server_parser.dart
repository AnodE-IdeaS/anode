import 'dart:convert';

/// A server of a profile, read from the profile's config (the sing-box JSON the core built from
/// the subscription): enough to list every proxy inbound in front while disconnected, show its
/// protocol/transport details, and reach it for a connectivity test.
class RocketServer {
  const RocketServer({
    required this.tag,
    required this.type,
    this.transport,
    this.host,
    this.port,
    this.extras = const {},
  });

  /// The tag the core knows the server by; select it with this.
  final String tag;

  /// The sing-box type: vless, hysteria2, mieru, sudoku, trusttunnel, soar, masterdns, ...
  final String type;

  /// The transport, lower case, where the protocol has a choice of them: tcp, ws, grpc, xhttp,
  /// udp (mieru), quic (TrustTunnel/Naive), stream/poll/ws/auto (Sudoku), dns (Soar/CottenDNS),
  /// ...; null when it has none.
  final String? transport;

  /// Server host, or tunnel domain for DNS-tunnel protocols (Soar, CottenDNS, DNSTT).
  final String? host;
  final int? port;

  /// Protocol-specific details shown in the node detail sheet (e.g. Sudoku table/mask, Mieru
  /// multiplexing/TCP fragment, DNS tunnel resolvers).
  final Map<String, String> extras;

  /// DNS-tunnel protocol (Soar, CottenDNS/MasterDnsVPN, DNSTT).
  bool get dnsTunnel => _dnsTypes.contains(type) || transport == 'dns';

  /// Runs over UDP or DNS only: a plain TCP connect ping says nothing about it.
  bool get udpOnly => dnsTunnel || _udpTypes.contains(type) || transport == 'udp' || transport == 'quic';

  /// The name without its flag and without the core's `§...` markers.
  String get name {
    var name = stripCoreSuffix(tag);
    final flag = this.flag;
    if (flag != null) name = name.replaceFirst(flag, '');
    name = name.trim();
    return name.isEmpty ? tag : name;
  }

  /// The country flag the name starts with, if any (two regional indicator letters).
  String? get flag {
    final runes = tag.trimLeft().runes.take(2).toList();
    bool indicator(int r) => r >= 0x1F1E6 && r <= 0x1F1FF;
    if (runes.length == 2 && indicator(runes[0]) && indicator(runes[1])) return String.fromCharCodes(runes);
    return null;
  }

  /// SHADOWSOCKS, VLESS, HYSTERIA2, SUDOKU, MIERU, TRUSTTUNNEL, SOAR, COTTENDNS, ...
  String get protocolLabel => _protocolNames[type] ?? type.toUpperCase();

  String get transportLabel {
    final t = transport;
    if (t != null) return _transportNames[t] ?? t.toUpperCase();
    if (_dnsTypes.contains(type)) return 'DNS';
    if (_quicTypes.contains(type)) return 'QUIC';
    if (_udpTypes.contains(type)) return 'UDP';
    return 'TCP';
  }

  /// `VLESS / WS`, `SUDOKU / WS`, `MIERU / TCP · FRAG`, `PAQET / KCP`, `MASQUE / H3`, `SSH / UoT`, ...
  String get detail {
    if (type == 'direct') {
      final mode = extras['Mode'] ?? 'FRAG';
      return 'SERVERLESS / $mode';
    }
    if (type == 'socks' && tag.toLowerCase().contains('paqet')) {
      return 'PAQET / KCP';
    }
    final base = '$protocolLabel / $transportLabel';
    if (type == 'mieru' && extras['TCP Fragment'] == 'On') return '$base · FRAG';
    if (type == 'vless' && extras['Security'] == 'REALITY') return '$base · REALITY';
    if (type == 'hysteria2' && extras['Obfs'] == 'WebRTC') return '$base · WEBRTC';
    if (type == 'ssh' && extras['UoT'] == 'On') return '$base · UoT';
    if (extras['TLS Fragment'] != null) return '$base · FRAG';
    return base;
  }

  /// Whether this server matches a search query on the Home screen.
  bool matchesQuery(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return name.toLowerCase().contains(q) ||
        tag.toLowerCase().contains(q) ||
        type.toLowerCase().contains(q) ||
        protocolLabel.toLowerCase().contains(q) ||
        transportLabel.toLowerCase().contains(q) ||
        (host?.toLowerCase().contains(q) ?? false);
  }
}

/// Removes the core's numbering suffix (`name § 0` -> `name`).
String stripCoreSuffix(String tag) {
  final marker = tag.indexOf('§');
  return (marker > 0 ? tag.substring(0, marker) : tag).trim();
}

/// True when two tags refer to the same proxy, whether or not the core appended `§ N`.
bool rocketTagMatches(String a, String b) => a == b || stripCoreSuffix(a) == stripCoreSuffix(b);

const _notServers = {
  'block',
  'selector',
  'urltest',
  'custom',
  'dns',
  'direct',
  'balancer',
  'fallback',
  'bond',
  'bridge',
  'hinvalid',
  'hlazy',
  'ikev2-server',
  'masque-server',
  'openvpn-server',
  'sstp-server',
  'tunnel_server',
};
const _builtInTags = {'direct', 'bypass', 'block', 'select', 'lowest', 'balance', 'dns-out'};
const _dnsTypes = {'soar', 'masterdns', 'cottendns', 'dnstt', 'slipstream'};
const _quicTypes = {'hysteria', 'hysteria2', 'tuic', 'juicity', 'shadowquic', 'masque', 'masque-client'};
const _udpTypes = {..._quicTypes, 'wireguard', 'wireguard_legacy', 'awg', 'warp', 'ikev2-client'};

const _protocolNames = {
  'shadowsocks': 'SHADOWSOCKS',
  'shadowsocksr': 'SHADOWSOCKSR',
  'vless': 'VLESS',
  'vmess': 'VMESS',
  'trojan': 'TROJAN',
  'hysteria': 'HYSTERIA',
  'hysteria2': 'HYSTERIA2',
  'tuic': 'TUIC',
  'naive': 'NAIVE',
  'anytls': 'ANYTLS',
  'mieru': 'MIERU',
  'sudoku': 'SUDOKU',
  'trusttunnel': 'TRUSTTUNNEL',
  'soar': 'SOAR',
  'masterdns': 'COTTENDNS',
  'cottendns': 'COTTENDNS',
  'dnstt': 'DNSTT',
  'slipstream': 'SLIPSTREAM',
  'call': 'AETHER',
  'aether': 'AETHER',
  'gooserelay': 'GOOSERELAY',
  'wireguard': 'WIREGUARD',
  'wireguard_legacy': 'WIREGUARD',
  'awg': 'AMNEZIAWG',
  'warp': 'WARP',
  'ssh': 'SSH',
  'http': 'HTTP',
  'socks': 'SOCKS5',
  'shadowtls': 'SHADOWTLS',
  'juicity': 'JUICITY',
  'snell': 'SNELL',
  'shadowquic': 'SHADOWQUIC',
  'masque': 'MASQUE',
  'masque-client': 'MASQUE',
  'tor': 'TOR',
  'psiphon': 'PSIPHON',
  'openvpn': 'OPENVPN',
  'openvpn-client': 'OPENVPN',
  'openconnect': 'OPENCONNECT',
  'sstp-client': 'SSTP',
  'ikev2-client': 'IKEV2',
  'tailscale': 'TAILSCALE',
  'tailcat': 'TAILCAT',
};

const _transportNames = {
  'tcp': 'TCP',
  'udp': 'UDP',
  'udp_encapsulation': 'UDP',
  'ws': 'WS',
  'grpc': 'gRPC',
  'http': 'HTTP',
  'h2': 'H2',
  'httpupgrade': 'HTTPUpgrade',
  'xhttp': 'XHTTP',
  'quic': 'QUIC',
  'kcp': 'mKCP',
  'mkcp': 'mKCP',
  'dns': 'DNS',
  'stream': 'STREAM',
  'poll': 'POLL',
  'auto': 'AUTO',
  'legacy': 'HTTP',
};

int? _int(Object? value) => switch (value) {
  int v => v,
  num v => v.toInt(),
  String v => int.tryParse(v),
  _ => null,
};

int? _firstPortOfRange(Object? value) {
  if (value is! String) return null;
  final m = RegExp(r'(\d+)').firstMatch(value);
  return m == null ? null : int.tryParse(m.group(1)!);
}

String? _firstString(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value.trim();
  if (value is List) {
    for (final item in value) {
      if (item is String && item.trim().isNotEmpty) return item.trim();
    }
  }
  return null;
}

String _joinStrings(Object? value) {
  if (value is String) return value.trim();
  if (value is List) return value.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).join(', ');
  return '';
}

String? _transportOf(Map<dynamic, dynamic> out) {
  final type = out['type'];
  switch (type) {
    case 'vless' || 'vmess' || 'trojan':
      final transport = out['transport'];
      final t = (transport is Map ? transport['type'] as String? : null)?.toLowerCase() ?? '';
      return t.isEmpty || t == 'raw' ? 'tcp' : t;
    case 'sudoku':
      final mask = out['http_mask'];
      if (mask is Map) {
        if (mask['enabled'] == false) return 'tcp';
        final mode = (mask['mode'] as String? ?? '').trim().toLowerCase();
        if (mode.isNotEmpty) return mode;
        if (mask['enabled'] == true) return 'auto';
      }
      if (out['disable_http_mask'] == true) return 'tcp';
      final topMode = (out['http_mask_mode'] as String? ?? '').trim().toLowerCase();
      if (topMode.isNotEmpty) return topMode;
      return 'tcp';
    case 'mieru':
      final bindings = out['portBindings'];
      final protocol = bindings is List && bindings.isNotEmpty && bindings.first is Map
          ? (bindings.first as Map)['protocol'] as String?
          : out['protocol'] as String? ?? out['transport'] as String?;
      return (protocol ?? 'tcp').toLowerCase();
    case 'trusttunnel' || 'naive':
      return out['quic'] == true ? 'quic' : 'h2';
    case 'soar' || 'masterdns' || 'cottendns' || 'dnstt' || 'slipstream':
      return 'dns';
    case 'ikev2-client':
      final t = (out['transport'] as String? ?? '').trim().toLowerCase();
      return t.isEmpty ? 'udp' : t;
    case 'masque-client' || 'masque':
      final v = _int(out['version']);
      if (v == 2) return 'h2';
      if (v == 3) return 'h3';
      final p = (out['protocol'] as String? ?? '').trim().toLowerCase();
      return p.isEmpty ? 'quic' : p;
    case 'warp':
      final mode = (out['mode'] as String? ?? '').trim().toLowerCase();
      if (mode == 'masque' || out['masque'] is Map) return 'masque';
      if (mode == 'auto') return 'auto';
      if (mode == 'awg' || out['awg'] is Map) return 'awg';
      return 'udp';
  }
  return null;
}

(String?, int?) _addressOf(Map<dynamic, dynamic> out) {
  var host = (out['server'] ?? out['host']) as String?;
  var port = _int(out['server_port']) ?? _firstPortOfRange(out['port_range']);
  final bindings = out['portBindings'];
  if (port == null && bindings is List && bindings.isNotEmpty && bindings.first is Map) {
    final first = bindings.first as Map;
    port = _int(first['port']) ?? _firstPortOfRange(first['portRange'] ?? first['port_range']);
  }
  final peers = out['peers'];
  if ((host == null || port == null) && peers is List && peers.isNotEmpty && peers.first is Map) {
    final peer = peers.first as Map;
    host ??= (peer['address'] ?? peer['server']) as String?;
    port ??= _int(peer['port'] ?? peer['server_port']);
  }
  // DNS tunnels (Soar, CottenDNS/MasterDnsVPN, DNSTT) use domain(s) instead of server/port.
  host ??= _firstString(out['domain']) ?? _firstString(out['domains']);
  return (host, port);
}

Map<String, String> _extrasOf(Map<dynamic, dynamic> out) {
  final extras = <String, String>{};
  final type = out['type'];
  switch (type) {
    case 'sudoku':
      final table = out['table_type'] as String?;
      if (table != null && table.isNotEmpty) extras['Table'] = table;
      final aead = out['aead_method'] as String?;
      if (aead != null && aead.isNotEmpty) extras['Cipher'] = aead;
      final mask = out['http_mask'];
      if (mask is Map) {
        final enabled = mask['enabled'] != false;
        final mode = (mask['mode'] as String? ?? '').trim();
        extras['HTTP Mask'] = enabled ? (mode.isNotEmpty ? mode : 'auto') : 'off';
        final pathRoot = (mask['path_root'] as String? ?? '').trim();
        if (pathRoot.isNotEmpty) extras['Path Root'] = pathRoot;
      } else if (out['http_mask_mode'] is String && (out['http_mask_mode'] as String).isNotEmpty) {
        extras['HTTP Mask'] = out['http_mask_mode'] as String;
      }
      if (out['enable_pure_downlink'] == true) extras['Downlink'] = 'Pure';
    case 'mieru':
      final mux = out['multiplexing'] as String?;
      if (mux != null && mux.isNotEmpty) extras['Multiplex'] = mux;
      final bindings = out['portBindings'];
      if (bindings is List && bindings.isNotEmpty && bindings.first is Map) {
        final range = (bindings.first as Map)['portRange'] as String?;
        if (range != null && range.isNotEmpty) extras['Port Range'] = range;
      }
      final frag = out['tcp_fragment'];
      if (frag is Map && frag['enabled'] == true) {
        extras['TCP Fragment'] = 'On';
      }
    case 'soar' || 'masterdns' || 'cottendns' || 'dnstt' || 'slipstream':
      final domains = _joinStrings(out['domains'] ?? out['domain']);
      if (domains.isNotEmpty) extras['Domain'] = domains;
      final resolvers = _joinStrings(out['resolvers']);
      if (resolvers.isNotEmpty) extras['Resolvers'] = resolvers;
    case 'vless' || 'vmess' || 'trojan':
      final tls = out['tls'];
      if (tls is Map) {
        if (tls['reality'] is Map && (tls['reality'] as Map)['enabled'] == true) {
          extras['Security'] = 'REALITY';
        } else if (tls['enabled'] == true) {
          extras['Security'] = 'TLS';
        }
        final sni = tls['server_name'] as String?;
        if (sni != null && sni.isNotEmpty) extras['SNI'] = sni;
        final frag = tls['fragment'];
        if (frag == true || (frag is String && frag.isNotEmpty)) {
          extras['TLS Fragment'] = frag is String ? frag : 'segment';
        }
      }
    case 'hysteria2':
      final obfs = out['obfs'];
      if (obfs is Map) {
        final obfsType = (obfs['type'] as String? ?? '').trim().toLowerCase();
        if (obfsType == 'webrtc') {
          extras['Obfs'] = 'WebRTC';
        } else if (obfsType.isNotEmpty) {
          extras['Obfs'] = obfsType;
        }
      }
    case 'ssh':
      final uot = out['udp_over_tcp'];
      if (uot == true || (uot is Map && uot['enabled'] == true)) {
        extras['UoT'] = 'On';
      }
    case 'socks':
      if ((out['tag'] as String? ?? '').toLowerCase().contains('paqet')) {
        extras['Tunnel'] = 'Paqet Raw-TCP KCP';
      }
    case 'direct':
      final frag = out['tls_fragment'];
      if (frag is Map && frag['enabled'] == true) {
        final size = (frag['size'] as String? ?? '').trim();
        final method = (frag['method'] as String? ?? 'tlsHello').trim();
        extras['Mode'] = method == 'range' ? 'RECORD' : 'FRAG';
        extras['TLS Fragment'] = size.isNotEmpty ? size : 'On';
      } else {
        extras['Mode'] = 'DIRECT';
      }
  }
  final dialFrag = out['tls_fragment'];
  if (type != 'direct' && dialFrag is Map && dialFrag['enabled'] == true) {
    final size = (dialFrag['size'] as String? ?? '').trim();
    extras.putIfAbsent('TLS Fragment', () => size.isNotEmpty ? size : 'On');
  }
  return extras;
}

bool _isServerlessDirectNode(Map<dynamic, dynamic> out, String tag, String type) {
  if (type != 'direct' || _builtInTags.contains(tag)) return false;
  if (tag.toLowerCase().startsWith('serverless')) return true;
  final frag = out['tls_fragment'];
  return frag is Map && frag['enabled'] == true;
}

/// The servers of a profile's [config], in its order; none when it can not be read.
List<RocketServer> parseRocketServers(String config) {
  final Object? json;
  try {
    json = jsonDecode(config);
  } on FormatException {
    return const [];
  }
  if (json is! Map) return const [];
  final servers = <RocketServer>[];
  for (final key in const ['outbounds', 'endpoints']) {
    final list = json[key];
    if (list is! List) continue;
    for (final out in list) {
      if (out is! Map) continue;
      final tag = out['tag'] as String? ?? '';
      final type = (out['type'] as String? ?? '').toLowerCase();
      final serverlessDirect = _isServerlessDirectNode(out, tag, type);
      if (tag.isEmpty || (!serverlessDirect && _notServers.contains(type)) || _builtInTags.contains(tag) || tag.contains('§hide§')) {
        continue;
      }
      final (host, port) = _addressOf(out);
      servers.add(
        RocketServer(
          tag: tag,
          type: type,
          transport: _transportOf(out),
          host: host,
          port: port,
          extras: _extrasOf(out),
        ),
      );
    }
  }
  return servers;
}
