import 'dart:io';
import '../../domain/models/vpn_server.dart';
import '../../domain/repositories/vpn_repository.dart';
import '../services/vpn_api_service.dart';

class VpnRepositoryImpl implements VpnRepository {
  VpnRepositoryImpl({VpnApiService? apiService})
    : _apiService = apiService ?? VpnApiService();

  final VpnApiService _apiService;

  static const _pingTimeout = Duration(milliseconds: 1500);
  static const _pingPort = 443;
  // ECONNREFUSED on Linux/Android, Darwin, Windows.
  static const _connectionRefusedCodes = {111, 61, 10061};

  @override
  Future<List<VpnServer>> fetchServers({String? apiBaseUrl}) async {
    final base = apiBaseUrl?.trim() ?? '';
    if (base.isEmpty) return const [];
    return _apiService.fetchServersFromApi(base);
  }

  /// Measures TCP round-trip to each server host. A refused connection (RST)
  /// still returns after one round-trip, so it counts as a measurement;
  /// only a timeout means "unknown".
  @override
  Future<List<VpnServer>> refreshPings(List<VpnServer> current) {
    return Future.wait(
      current.map((server) async {
        final host = server.endpoint.split(':').first;
        final sw = Stopwatch()..start();
        try {
          final socket = await Socket.connect(
            host,
            _pingPort,
            timeout: _pingTimeout,
          );
          socket.destroy();
        } on SocketException catch (e) {
          if (!_connectionRefusedCodes.contains(e.osError?.errorCode)) {
            return server.withPing(null); // timeout, DNS failure, unreachable
          }
        }
        return server.withPing(sw.elapsedMilliseconds);
      }),
    );
  }

  @override
  Future<String?> fetchPublicIp() => _apiService.fetchPublicIp();
}
