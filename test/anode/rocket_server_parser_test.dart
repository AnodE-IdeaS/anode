import 'package:flutter_test/flutter_test.dart';
import 'package:hiddify/features/rocket/rocket_server_parser.dart';

const _config = '''
{
  "outbounds": [
    {"type": "selector", "tag": "select", "outbounds": ["a"]},
    {"type": "urltest", "tag": "lowest", "outbounds": ["a"]},
    {"type": "balancer", "tag": "bal", "outbounds": ["a"]},
    {"type": "hinvalid", "tag": "bad-entry"},
    {"type": "vless", "tag": "\u{1F1E9}\u{1F1EA} Germany § 0", "server": "de.example.com", "server_port": 443,
     "transport": {"type": "ws", "path": "/"}, "tls": {"enabled": true, "reality": {"enabled": true}, "server_name": "cdn.example.com"}},
    {"type": "vless", "tag": "plain", "server": "1.2.3.4", "server_port": 8443},
    {"type": "hysteria2", "tag": "hy2", "server": "hy.example.com", "server_port": 8443},
    {"type": "sudoku", "tag": "\u{1F1F3}\u{1F1F1} Sudoku WS", "server": "su.example.com", "server_port": 443,
     "aead_method": "chacha20-poly1305", "table_type": "prefer_ascii",
     "http_mask": {"enabled": true, "mode": "ws", "path_root": "/mask"}},
    {"type": "sudoku", "tag": "Sudoku Raw", "server": "su2.example.com", "server_port": 8443,
     "http_mask": {"enabled": false}},
    {"type": "mieru", "tag": "mieru-27459", "server": "m.example.com",
     "portBindings": [{"port": 27459, "protocol": "UDP"}]},
    {"type": "mieru", "tag": "mieru-frag", "server": "m2.example.com", "multiplexing": "HIGH",
     "portBindings": [{"portRange": "20000-20100", "protocol": "TCP"}],
     "tcp_fragment": {"enabled": true, "min_len": 16, "max_len": 64}},
    {"type": "trusttunnel", "tag": "tt", "server": "t.example.com", "server_port": 443, "quic": true},
    {"type": "soar", "tag": "soar-53", "domain": "t.example.com", "resolvers": ["1.1.1.1", "8.8.8.8"]},
    {"type": "masterdns", "tag": "cotten-53", "domains": ["c.example.com"], "resolvers": ["auto"]},
    {"type": "dnstt", "tag": "dnstt-53", "domain": "d.example.com", "resolvers": ["8.8.8.8"]},
    {"type": "shadowsocks", "tag": "hidden §hide§", "server": "x", "server_port": 1},
    {"type": "direct", "tag": "direct"},
    {"type": "dns", "tag": "dns-out"}
  ],
  "endpoints": [
    {"type": "wireguard", "tag": "wg", "peers": [{"address": "w.example.com", "port": 51820}]},
    {"type": "sstp-client", "tag": "sstp", "server": "s.example.com", "server_port": 443},
    {"type": "sstp-server", "tag": "sstp-in"}
  ]
}
''';

void main() {
  final servers = parseRocketServers(_config);

  test('lists all proxy servers and leaves out groups, built-ins, invalid and server entries', () {
    expect(servers.map((s) => s.tag).toList(), [
      '\u{1F1E9}\u{1F1EA} Germany § 0',
      'plain',
      'hy2',
      '\u{1F1F3}\u{1F1F1} Sudoku WS',
      'Sudoku Raw',
      'mieru-27459',
      'mieru-frag',
      'tt',
      'soar-53',
      'cotten-53',
      'dnstt-53',
      'wg',
      'sstp',
    ]);
  });

  test('reads flags, names, REALITY and protocols', () {
    final de = servers.first;
    expect(de.flag, '\u{1F1E9}\u{1F1EA}');
    expect(de.name, 'Germany');
    expect(de.detail, 'VLESS / WS · REALITY');
    expect(de.host, 'de.example.com');
    expect(de.port, 443);
    expect(servers[1].detail, 'VLESS / TCP');
    expect(servers[1].flag, isNull);
  });

  test('parses Sudoku v0.5.2 HTTP mask and table metadata', () {
    final su = servers.firstWhere((s) => s.tag.contains('Sudoku WS'));
    expect(su.flag, '\u{1F1F3}\u{1F1F1}');
    expect(su.name, 'Sudoku WS');
    expect(su.detail, 'SUDOKU / WS');
    expect(su.udpOnly, isFalse);
    expect(su.extras['Table'], 'prefer_ascii');
    expect(su.extras['HTTP Mask'], 'ws');
    expect(su.extras['Path Root'], '/mask');

    final raw = servers.firstWhere((s) => s.tag == 'Sudoku Raw');
    expect(raw.detail, 'SUDOKU / TCP');
    expect(raw.extras['HTTP Mask'], 'off');
  });

  test('parses Mieru portRange and TCP fragment options', () {
    final mieruUdp = servers.firstWhere((s) => s.tag == 'mieru-27459');
    expect(mieruUdp.port, 27459);
    expect(mieruUdp.detail, 'MIERU / UDP');
    expect(mieruUdp.udpOnly, isTrue);

    final mieruFrag = servers.firstWhere((s) => s.tag == 'mieru-frag');
    expect(mieruFrag.port, 20000);
    expect(mieruFrag.detail, 'MIERU / TCP · FRAG');
    expect(mieruFrag.udpOnly, isFalse);
    expect(mieruFrag.extras['Multiplex'], 'HIGH');
    expect(mieruFrag.extras['Port Range'], '20000-20100');
    expect(mieruFrag.extras['TCP Fragment'], 'On');
  });

  test('parses TrustTunnel, Soar, CottenDNS (masterdns), DNSTT, WireGuard and SSTP', () {
    expect(servers.firstWhere((s) => s.tag == 'tt').detail, 'TRUSTTUNNEL / QUIC');

    final soar = servers.firstWhere((s) => s.tag == 'soar-53');
    expect(soar.detail, 'SOAR / DNS');
    expect(soar.dnsTunnel, isTrue);
    expect(soar.udpOnly, isTrue);
    expect(soar.host, 't.example.com');
    expect(soar.extras['Resolvers'], '1.1.1.1, 8.8.8.8');

    final cotten = servers.firstWhere((s) => s.tag == 'cotten-53');
    expect(cotten.detail, 'COTTENDNS / DNS');
    expect(cotten.dnsTunnel, isTrue);
    expect(cotten.host, 'c.example.com');

    final dnstt = servers.firstWhere((s) => s.tag == 'dnstt-53');
    expect(dnstt.detail, 'DNSTT / DNS');
    expect(dnstt.dnsTunnel, isTrue);

    final wg = servers.firstWhere((s) => s.tag == 'wg');
    expect((wg.host, wg.port), ('w.example.com', 51820));
    expect(wg.udpOnly, isTrue);

    final sstp = servers.firstWhere((s) => s.tag == 'sstp');
    expect(sstp.detail, 'SSTP / TCP');
    expect(sstp.udpOnly, isFalse);
  });

  test('matches tags with or without core numbering and supports search queries', () {
    expect(rocketTagMatches('Germany', 'Germany § 0'), isTrue);
    expect(rocketTagMatches('Germany § 1', 'Germany § 1'), isTrue);
    expect(rocketTagMatches('Germany', 'France'), isFalse);

    final su = servers.firstWhere((s) => s.tag.contains('Sudoku WS'));
    expect(su.matchesQuery('sudoku'), isTrue);
    expect(su.matchesQuery('ws'), isTrue);
    expect(su.matchesQuery('mieru'), isFalse);
  });

  test('a config that is not JSON has no servers', () {
    expect(parseRocketServers('vless://not-json'), isEmpty);
    expect(parseRocketServers('[]'), isEmpty);
  });
}
