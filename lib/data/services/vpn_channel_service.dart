import 'dart:async';
import 'package:flutter/services.dart';
import '../../domain/models/vpn_status.dart';
import '../../domain/models/wireguard_config.dart';

class InstalledAppInfo {
  const InstalledAppInfo({required this.name, required this.packageId});
  final String name;
  final String packageId;
}

/// Bridges Flutter with Native Android (`VpnService` + WireGuard GoBackend) and
/// Native iOS (`NETunnelProviderManager` + `PacketTunnelProvider`).
class VpnChannelService {
  static const MethodChannel _methodChannel = MethodChannel('com.aegisvpn/vpn');
  static const EventChannel _stateEventChannel = EventChannel(
    'com.aegisvpn/vpn_state',
  );

  Stream<VpnConnectionState>? _nativeStateStream;
  bool _nativeAvailable = true;

  bool get isNativeAvailable => _nativeAvailable;

  /// Requests OS-level VPN permission (Android VpnService.prepare / iOS NEVPNManager).
  Future<bool> requestPermission() async {
    try {
      final granted = await _methodChannel.invokeMethod<bool>('prepare');
      _nativeAvailable = true;
      return granted ?? false;
    } on MissingPluginException {
      _nativeAvailable = false;
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Opens the OS VPN settings (Android: Always-on VPN / block connections without VPN).
  Future<bool> openSystemVpnSettings() async {
    try {
      return await _methodChannel.invokeMethod<bool>('openVpnSettings') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Starts the WireGuard tunnel with the provided wg-quick config and options.
  Future<bool> connect({
    required WireGuardConfig config,
    required String serverName,
    required bool killSwitch,
    required List<String> bypassedApps,
  }) async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('connect', {
        'wgQuickConfig': config.toWgQuickConfig(),
        'serverName': serverName,
        'endpoint': config.endpoint,
        'address': config.address,
        'dns': config.dns,
        'mtu': config.mtu,
        'killSwitch': killSwitch,
        'bypassedApps': bypassedApps,
      });
      _nativeAvailable = true;
      return result ?? false;
    } on MissingPluginException {
      // No native tunnel on this platform: never pretend to be connected.
      _nativeAvailable = false;
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Stops the active WireGuard tunnel.
  Future<void> disconnect() async {
    try {
      await _methodChannel.invokeMethod<void>('disconnect');
    } on MissingPluginException {
      _nativeAvailable = false;
    }
  }

  /// Queries live byte counters from native tunnel if available.
  Future<Map<String, int>?> getNativeTrafficStats() async {
    try {
      final res = await _methodChannel.invokeMapMethod<String, dynamic>(
        'getStats',
      );
      if (res == null) return null;
      return {
        'rxBytes': (res['rxBytes'] as num?)?.toInt() ?? 0,
        'txBytes': (res['txBytes'] as num?)?.toInt() ?? 0,
      };
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Fetches real installed user apps from Android PackageManager for Split Tunneling.
  Future<List<InstalledAppInfo>> getInstalledApps() async {
    try {
      final list = await _methodChannel.invokeListMethod<dynamic>(
        'getInstalledApps',
      );
      if (list == null || list.isEmpty) return const [];
      return list
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (m) => InstalledAppInfo(
              name: (m['name'] ?? '').toString(),
              packageId: (m['packageId'] ?? '').toString(),
            ),
          )
          .where((a) => a.name.isNotEmpty && a.packageId.isNotEmpty)
          .toList(growable: false);
    } on MissingPluginException {
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// Listens to OS-level VPN state changes pushed from Android/iOS.
  Stream<VpnConnectionState> stateStream() {
    _nativeStateStream ??= _stateEventChannel
        .receiveBroadcastStream()
        .map((event) {
          return switch (event.toString().toLowerCase()) {
            'connected' => VpnConnectionState.connected,
            'connecting' => VpnConnectionState.connecting,
            'disconnecting' => VpnConnectionState.disconnecting,
            'error' => VpnConnectionState.error,
            _ => VpnConnectionState.disconnected,
          };
        })
        .handleError((_) {
          _nativeAvailable = false;
        });
    return _nativeStateStream!;
  }
}
