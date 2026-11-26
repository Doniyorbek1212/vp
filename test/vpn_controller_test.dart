import 'dart:async';
import 'dart:convert';

import 'package:aegis_vpn/data/services/settings_storage.dart';
import 'package:aegis_vpn/data/services/vpn_api_service.dart';
import 'package:aegis_vpn/data/services/vpn_channel_service.dart';
import 'package:aegis_vpn/domain/models/vpn_server.dart';
import 'package:aegis_vpn/domain/models/vpn_status.dart';
import 'package:aegis_vpn/domain/models/wireguard_config.dart';
import 'package:aegis_vpn/domain/repositories/vpn_repository.dart';
import 'package:aegis_vpn/presentation/state/vpn_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _server = VpnServer(
  id: 'main-vps',
  country: 'Germany',
  city: 'Frankfurt',
  countryCode: 'DE',
  flag: '🇩🇪',
  region: ServerRegion.europe,
  endpoint: '203.0.113.10:51820',
  publicKey: 'xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg=',
  virtualIp: '10.66.66.1',
);

class FakeRepository implements VpnRepository {
  FakeRepository({this.servers = const [_server], this.fail = false});
  final List<VpnServer> servers;
  final bool fail;

  @override
  Future<List<VpnServer>> fetchServers({String? apiBaseUrl}) async {
    if (fail) throw Exception('offline');
    return servers;
  }

  @override
  Future<List<VpnServer>> refreshPings(List<VpnServer> current) async =>
      current;

  @override
  Future<String?> fetchPublicIp() async => null;
}

class FakeChannel extends VpnChannelService {
  final states = StreamController<VpnConnectionState>.broadcast();
  WireGuardConfig? connectedWith;
  bool connectResult = true;

  @override
  Stream<VpnConnectionState> stateStream() => states.stream;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> connect({
    required WireGuardConfig config,
    required String serverName,
    required bool killSwitch,
    required List<String> bypassedApps,
  }) async {
    connectedWith = config;
    return connectResult;
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<Map<String, int>?> getNativeTrafficStats() async => null;
}

VpnApiService apiReturning(int status, Map<String, Object?> body) {
  return VpnApiService(
    client: MockClient((_) async => http.Response(jsonEncode(body), status)),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'server list failure leaves an empty list and a retryable error',
    () async {
      final controller = VpnController(
        repository: FakeRepository(fail: true),
        channelService: FakeChannel(),
        apiService: apiReturning(500, {}),
      );
      await controller.initialize();

      expect(controller.servers, isEmpty);
      expect(controller.serversLoadFailed, isTrue);
      expect(controller.selectedServer, isNull);

      await controller.connect();
      expect(controller.connectionState, VpnConnectionState.error);
      expect(controller.lastErrorKey, 'err_no_server');
    },
  );

  test(
    'connect fails with err_provision and never starts a tunnel when registration fails',
    () async {
      final channel = FakeChannel();
      final controller = VpnController(
        repository: FakeRepository(),
        channelService: channel,
        apiService: apiReturning(500, {'ok': false}),
      );
      await controller.initialize();

      await controller.connect();

      expect(controller.connectionState, VpnConnectionState.error);
      expect(controller.lastErrorKey, 'err_provision');
      expect(channel.connectedWith, isNull);
      expect(controller.activeWireGuardConfig, isNull);
    },
  );

  test(
    'connect uses the provisioned peer and waits for native "connected"',
    () async {
      final channel = FakeChannel();
      final controller = VpnController(
        repository: FakeRepository(),
        channelService: channel,
        apiService: apiReturning(200, {
          'ok': true,
          'privateKey': 'cGFzc3dvcmRfc2VjcmV0X2tleV8zMl9ieXRlc194eA==',
          'address': '10.66.66.7/32',
        }),
      );
      await controller.initialize();

      await controller.connect();
      expect(channel.connectedWith?.address, '10.66.66.7/32');
      expect(channel.connectedWith?.peerPublicKey, _server.publicKey);
      expect(controller.connectionState, VpnConnectionState.connecting);

      channel.states.add(VpnConnectionState.connected);
      await Future<void>.delayed(Duration.zero);
      expect(controller.isConnected, isTrue);
      expect(controller.displayIp, '10.66.66.7');
      controller.dispose();
    },
  );

  test(
    'native connecting -> disconnected during connect is reported as a tunnel error',
    () async {
      final channel = FakeChannel();
      final controller = VpnController(
        repository: FakeRepository(),
        channelService: channel,
        apiService: apiReturning(200, {
          'ok': true,
          'privateKey': 'cGFzc3dvcmRfc2VjcmV0X2tleV8zMl9ieXRlc194eA==',
          'address': '10.66.66.7/32',
        }),
      );
      await controller.initialize();
      await controller.connect();

      channel.states
        ..add(VpnConnectionState.connecting)
        ..add(VpnConnectionState.disconnected);
      await Future<void>.delayed(Duration.zero);

      expect(controller.connectionState, VpnConnectionState.error);
      expect(controller.lastErrorKey, 'err_tunnel');
    },
  );

  test(
    'real channel without native plugin never reports a started tunnel',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final started = await VpnChannelService().connect(
        config: const WireGuardConfig(
          privateKey: 'k',
          address: '10.0.0.2/32',
          dns: '1.1.1.1',
          peerPublicKey: 'p',
          endpoint: '203.0.113.10:51820',
        ),
        serverName: 'x',
        killSwitch: true,
        bypassedApps: const [],
      );
      expect(started, isFalse);
    },
  );

  test('the leaked built-in Pro key is no longer accepted offline', () async {
    final api = VpnApiService(
      client: MockClient((_) async => http.Response('{"ok":false}', 404)),
    );
    expect(
      await api.redeemProKey(apiBaseUrl: '', key: 'AEGIS-PRO-2026'),
      isFalse,
    );
    expect(
      await api.redeemProKey(
        apiBaseUrl: 'https://api.test',
        key: 'AEGIS-PRO-2026',
      ),
      isFalse,
    );
  });

  test(
    'device id is random, url-safe and replaces legacy timestamp ids',
    () async {
      SharedPreferences.setMockInitialValues({
        'aegis_device_id': 'aegis-1730000000000',
      });
      final storage = SettingsStorage();

      final id = await storage.getOrCreateDeviceId();

      expect(id, isNot('aegis-1730000000000'));
      expect(SettingsStorage.isSecureDeviceId(id), isTrue);
      expect(await storage.getOrCreateDeviceId(), id);
      expect(
        SettingsStorage.generateDeviceId(),
        isNot(SettingsStorage.generateDeviceId()),
      );
    },
  );

  test('server JSON ping/load are ignored until measured on device', () {
    final server = VpnServer.fromJson({
      'id': 'a',
      'country': 'Germany',
      'city': 'Berlin',
      'endpoint': '203.0.113.10:51820',
      'publicKey': 'k',
      'pingMs': 5,
      'loadPercent': 1,
    });
    expect(server.pingMs, isNull);
    expect(server.withPing(42).pingMs, 42);
  });
}
