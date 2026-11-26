import '../models/vpn_server.dart';

abstract class VpnRepository {
  /// Throws when the API is unreachable or returns an error.
  Future<List<VpnServer>> fetchServers({String? apiBaseUrl});
  Future<List<VpnServer>> refreshPings(List<VpnServer> current);

  /// Null when the public IP could not be determined.
  Future<String?> fetchPublicIp();
}
