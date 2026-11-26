import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

/// Represents a complete WireGuard tunnel configuration (.conf).
class WireGuardConfig {
  const WireGuardConfig({
    required this.privateKey,
    required this.address,
    required this.dns,
    required this.peerPublicKey,
    required this.endpoint,
    this.allowedIps = '0.0.0.0/0, ::/0',
    this.persistentKeepalive = 25,
    this.mtu = 1420,
    this.presharedKey,
  });

  final String privateKey;
  final String address;
  final String dns;
  final String peerPublicKey;
  final String endpoint;
  final String allowedIps;
  final int persistentKeepalive;
  final int mtu;
  final String? presharedKey;

  /// Generates a deterministic 32-byte base64 keypair seed for demo/dev tunnels.
  /// In production, replace with X25519 keygen via native WireGuardKit / wg-android.
  static String generateDemoPrivateKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    // Clamp scalar for Curve25519 compatibility
    bytes[0] &= 248;
    bytes[31] &= 127;
    bytes[31] |= 64;
    return base64Encode(bytes);
  }

  /// Derives a short fingerprint for UI display without exposing the private key.
  String get keyFingerprint {
    final digest = sha256.convert(utf8.encode(peerPublicKey)).toString();
    return digest.substring(0, 16).toUpperCase();
  }

  /// Serializes to standard wg-quick INI format used by Android & iOS WireGuard backends.
  String toWgQuickConfig({bool redactPrivateKey = false}) {
    final priv = redactPrivateKey
        ? '••••••••••••••••••••••••••••••••••••••••••••'
        : privateKey;
    final buffer = StringBuffer()
      ..writeln('[Interface]')
      ..writeln('PrivateKey = $priv')
      ..writeln('Address = $address')
      ..writeln('DNS = $dns')
      ..writeln('MTU = $mtu')
      ..writeln()
      ..writeln('[Peer]')
      ..writeln('PublicKey = $peerPublicKey');
    if (presharedKey != null && presharedKey!.isNotEmpty) {
      buffer.writeln('PresharedKey = $presharedKey');
    }
    buffer
      ..writeln('Endpoint = $endpoint')
      ..writeln('AllowedIPs = $allowedIps')
      ..writeln('PersistentKeepalive = $persistentKeepalive');
    return buffer.toString().trim();
  }

  /// Parses and validates a WireGuard `.conf` string. Returns null if invalid.
  static WireGuardConfig? tryParse(String raw) {
    final lines = raw.split(RegExp(r'\r?\n'));
    String? section;
    final iface = <String, String>{};
    final peer = <String, String>{};

    for (final rawLine in lines) {
      final line = rawLine.split('#').first.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('[') && line.endsWith(']')) {
        section = line.substring(1, line.length - 1).trim().toLowerCase();
        continue;
      }
      final idx = line.indexOf('=');
      if (idx <= 0) continue;
      final key = line.substring(0, idx).trim().toLowerCase();
      final value = line.substring(idx + 1).trim();
      if (section == 'interface') {
        iface[key] = value;
      } else if (section == 'peer') {
        peer[key] = value;
      }
    }

    final priv = iface['privatekey'];
    final addr = iface['address'];
    final pub = peer['publickey'];
    final ep = peer['endpoint'];

    if (priv == null ||
        priv.isEmpty ||
        pub == null ||
        pub.isEmpty ||
        ep == null ||
        ep.isEmpty) {
      return null;
    }

    return WireGuardConfig(
      privateKey: priv,
      address: addr ?? '10.66.66.2/32',
      dns: iface['dns'] ?? '1.1.1.1, 1.0.0.1',
      peerPublicKey: pub,
      endpoint: ep,
      allowedIps: peer['allowedips'] ?? '0.0.0.0/0, ::/0',
      persistentKeepalive:
          int.tryParse(peer['persistentkeepalive'] ?? '') ?? 25,
      mtu: int.tryParse(iface['mtu'] ?? '') ?? 1420,
      presharedKey: peer['presharedkey'],
    );
  }
}
