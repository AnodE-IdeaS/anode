import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hiddify/features/rocket/rocket_server_parser.dart';
import 'package:hiddify/features/rocket/rocket_serverless.dart';

void main() {
  test('builds Direct Serverless sing-box JSON for all presets with clean DoH and Iran routing', () {
    for (final preset in ServerlessPreset.values) {
      final raw = buildServerlessDirectConfig(preset: preset, iranDirect: true);
      final map = jsonDecode(raw) as Map<String, dynamic>;
      expect(map['dns'], isA<Map>());
      expect(raw, contains(kServerlessCleanEdgeIp));
      expect(raw, contains('fui-geosite-ir'));
      expect(raw, contains(preset.routeFragMode));

      final servers = parseRocketServers(raw);
      expect(servers, hasLength(1));
      expect(servers.first.tag, preset.nodeTag);
      expect(servers.first.detail, startsWith('SERVERLESS / '));
    }
  });

  test('wraps Panel subscription via Serverless Relay with optional CDN edge fronting and fallback node', () {
    const panelSub = '''
    {
      "outbounds": [
        {"type": "selector", "tag": "proxy", "outbounds": ["vless-ws", "anytls-raw"]},
        {
          "type": "vless",
          "tag": "vless-ws",
          "server": "panel.example.com",
          "server_port": 443,
          "transport": {"type": "ws", "path": "/ws", "headers": {"Host": "panel.example.com"}},
          "tls": {"enabled": true, "server_name": "panel.example.com"}
        },
        {
          "type": "anytls",
          "tag": "anytls-raw",
          "server": "203.0.113.5",
          "server_port": 8443,
          "tls": {"enabled": true, "server_name": "sni.example.com"}
        }
      ]
    }
    ''';

    final wrapped = wrapConfigWithServerlessRelay(panelSub, cleanEdgeIp: kServerlessCleanEdgeIp);
    expect(wrapped, isNotNull);

    final decoded = jsonDecode(wrapped!) as Map<String, dynamic>;
    final outbounds = (decoded['outbounds'] as List).cast<Map<String, dynamic>>();

    final vless = outbounds.firstWhere((o) => o['tag'] == 'vless-ws');
    expect(vless['server'], kServerlessCleanEdgeIp);
    expect((vless['tls'] as Map)['server_name'], 'panel.example.com');
    expect((vless['tls'] as Map)['fragment'], 'segment');
    expect((vless['tls_fragment'] as Map)['enabled'], isTrue);

    final anytls = outbounds.firstWhere((o) => o['tag'] == 'anytls-raw');
    expect(anytls['server'], '203.0.113.5');
    expect((anytls['tls'] as Map)['fragment'], 'segment');

    final selector = outbounds.firstWhere((o) => o['tag'] == 'proxy');
    expect(selector['outbounds'], contains('Serverless · Direct Internet'));

    final servers = parseRocketServers(wrapped);
    expect(servers.map((s) => s.tag), containsAll(['vless-ws', 'anytls-raw', 'Serverless · Direct Internet']));
    expect(servers.firstWhere((s) => s.tag == 'vless-ws').detail, 'VLESS / WS · FRAG');
    expect(servers.firstWhere((s) => s.tag == 'Serverless · Direct Internet').detail, 'SERVERLESS / FRAG');
  });

  test('returns null when wrapping non-JSON config', () {
    expect(wrapConfigWithServerlessRelay('vless://plain-uri'), isNull);
  });

  test('exposes native aether:// Cloudflare MASQUE presets and parses Paqet, SSH, MASQUE & Hy2 WebRTC', () {
    expect(MasquePreset.http3.link, startsWith('aether://?protocol=masque&transport=h3'));
    expect(MasquePreset.http2.link, startsWith('aether://?protocol=masque&transport=h2'));
    expect(MasquePreset.masqueWg.link, startsWith('aether://?protocol=wg-over-masque'));
    expect(MasquePreset.masqueInMasque.link, startsWith('aether://?protocol=mim'));

    const sample = '''
    {
      "outbounds": [
        {"type": "socks", "tag": "Paqet · IranRelay", "server": "127.0.0.1", "server_port": 1080, "version": "5"},
        {"type": "ssh", "tag": "DE-SSH", "server": "vpn.example.com", "server_port": 2222, "udp_over_tcp": {"enabled": true}},
        {"type": "hysteria2", "tag": "Hy2-WebRTC", "server": "hy.example.com", "server_port": 443, "obfs": {"type": "webrtc"}}
      ],
      "endpoints": [
        {"type": "warp", "tag": "CF-MASQUE", "mode": "masque"},
        {"type": "masque-client", "tag": "MQ-H2", "server": "162.159.192.1", "server_port": 443, "version": 2}
      ]
    }
    ''';

    final servers = parseRocketServers(sample);
    expect(servers.firstWhere((s) => s.tag == 'Paqet · IranRelay').detail, 'PAQET / KCP');
    expect(servers.firstWhere((s) => s.tag == 'DE-SSH').detail, 'SSH / TCP · UoT');
    expect(servers.firstWhere((s) => s.tag == 'Hy2-WebRTC').detail, 'HYSTERIA2 / QUIC · WEBRTC');
    expect(servers.firstWhere((s) => s.tag == 'CF-MASQUE').detail, 'WARP / MASQUE');
    expect(servers.firstWhere((s) => s.tag == 'MQ-H2').detail, 'MASQUE / H2');
  });
}
