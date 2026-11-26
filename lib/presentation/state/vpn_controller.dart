import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../../core/l10n/app_localizations.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/vpn_server.dart';
import '../../domain/models/vpn_status.dart';
import '../../domain/models/wireguard_config.dart';
import '../../domain/repositories/vpn_repository.dart';
import '../../data/repositories/vpn_repository_impl.dart';
import '../../data/services/settings_storage.dart';
import '../../data/services/vpn_api_service.dart';
import '../../data/services/vpn_channel_service.dart';

class VpnController extends ChangeNotifier {
  VpnController({
    VpnRepository? repository,
    SettingsStorage? storage,
    VpnChannelService? channelService,
    VpnApiService? apiService,
  }) : _repository = repository ?? VpnRepositoryImpl(),
       _storage = storage ?? SettingsStorage(),
       _channel = channelService ?? VpnChannelService(),
       _apiService = apiService ?? VpnApiService();

  final VpnRepository _repository;
  final SettingsStorage _storage;
  final VpnChannelService _channel;
  final VpnApiService _apiService;

  static const int maxHistoryPoints = 24;

  VpnConnectionState _connectionState = VpnConnectionState.disconnected;
  AppSettings _settings = const AppSettings();
  List<VpnServer> _servers = const [];
  VpnServer? _selectedServer;
  VpnStats _stats = const VpnStats();
  String? _publicIp;
  bool _isLoading = true;
  bool _isLoadingServers = false;
  bool _serversLoadFailed = false;
  bool _isRefreshingPing = false;
  String? _lastErrorKey;
  String? _sessionPrivateKey;
  String? _provisionedAddress;

  final List<TrafficSample> _trafficHistory = _emptyHistory();

  Timer? _telemetryTimer;
  StreamSubscription<VpnConnectionState>? _nativeSub;
  VpnConnectionState? _lastNativeState;
  int _lastNativeRx = 0;
  int _lastNativeTx = 0;

  // Getters
  VpnConnectionState get connectionState => _connectionState;
  bool get isConnected => _connectionState == VpnConnectionState.connected;
  bool get isConnecting => _connectionState == VpnConnectionState.connecting;
  bool get isDisconnecting =>
      _connectionState == VpnConnectionState.disconnecting;
  AppSettings get settings => _settings;
  AppLocalizations get l10n => AppLocalizations(_settings.language);
  List<VpnServer> get servers => _servers;
  VpnServer? get selectedServer => _selectedServer;
  VpnStats get stats => _stats;
  List<TrafficSample> get trafficHistory => List.unmodifiable(_trafficHistory);

  /// Tunnel address while connected, otherwise the measured public IP ('—' if unknown).
  String get displayIp {
    if (isConnected) {
      return activeWireGuardConfig?.address.split('/').first ?? '—';
    }
    return _publicIp ?? '—';
  }

  String? get realPublicIp => _publicIp;
  bool get isLoading => _isLoading;
  bool get isLoadingServers => _isLoadingServers;
  bool get serversLoadFailed => _serversLoadFailed;
  bool get isRefreshingPing => _isRefreshingPing;

  /// l10n key explaining the last connection failure, null when none.
  String? get lastErrorKey => _lastErrorKey;

  /// Real config only: a user-imported .conf, or the peer provisioned by the API.
  WireGuardConfig? get activeWireGuardConfig {
    final custom = _settings.customWireGuardConf;
    if (custom != null) {
      final parsed = WireGuardConfig.tryParse(custom);
      if (parsed != null) return parsed;
    }
    final server = _selectedServer;
    final privateKey = _sessionPrivateKey;
    final address = _provisionedAddress;
    if (server == null || privateKey == null || address == null) return null;
    return WireGuardConfig(
      privateKey: privateKey,
      address: address,
      dns: _settings.dnsPreset.addresses,
      peerPublicKey: server.publicKey,
      endpoint: server.endpoint,
    );
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    try {
      _settings = await _storage.loadSettings();
      final savedPeer = await _storage.loadProvisionedPeer();
      if (savedPeer != null) {
        _sessionPrivateKey = savedPeer.privateKey;
        _provisionedAddress = savedPeer.address;
      }
      await _loadServers();

      _nativeSub = _channel.stateStream().listen(_onNativeState);

      unawaited(_fetchPublicIpQuietly());
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _onNativeState(VpnConnectionState nativeState) {
    final previousNative = _lastNativeState;
    _lastNativeState = nativeState;
    if (nativeState == _connectionState) return;
    // iOS reports a failed start as native connecting -> disconnected.
    if (previousNative == VpnConnectionState.connecting &&
        _connectionState == VpnConnectionState.connecting &&
        nativeState == VpnConnectionState.disconnected) {
      _fail('err_tunnel');
      return;
    }
    _connectionState = nativeState;
    if (nativeState == VpnConnectionState.connected) {
      _lastErrorKey = null;
      _startTelemetry();
    } else if (nativeState == VpnConnectionState.disconnected ||
        nativeState == VpnConnectionState.error) {
      _stopTelemetry();
      if (nativeState == VpnConnectionState.error) _lastErrorKey = 'err_tunnel';
    }
    notifyListeners();
  }

  Future<void> _loadServers() async {
    _isLoadingServers = true;
    notifyListeners();
    try {
      _servers = await _repository.fetchServers(
        apiBaseUrl: _settings.apiBaseUrl,
      );
      _serversLoadFailed = false;
    } on Exception {
      _servers = const [];
      _serversLoadFailed = true;
    }

    final savedServerId =
        _selectedServer?.id ?? await _storage.loadSelectedServerId();
    _selectedServer =
        _servers.where((s) => s.id == savedServerId).firstOrNull ??
        _servers.firstOrNull;
    _isLoadingServers = false;
    notifyListeners();

    if (_servers.isNotEmpty) unawaited(refreshServerPings());
  }

  /// Retry after the server list failed to load.
  Future<void> reloadServers() async {
    if (_isLoadingServers) return;
    await _loadServers();
  }

  Future<void> _fetchPublicIpQuietly() async {
    _publicIp = await _repository.fetchPublicIp();
    notifyListeners();
  }

  Future<void> toggleConnection() async {
    if (isConnected || isConnecting) {
      await disconnect();
    } else {
      await connect();
    }
  }

  Future<void> connect() async {
    final server = _selectedServer;
    if (server == null && _settings.customWireGuardConf == null) {
      _fail('err_no_server');
      return;
    }

    _lastErrorKey = null;
    _connectionState = VpnConnectionState.connecting;
    notifyListeners();

    if (_settings.customWireGuardConf == null && _provisionedAddress == null) {
      final ok = await _provisionPeer();
      if (!ok) {
        _fail('err_provision');
        return;
      }
    }

    final config = activeWireGuardConfig;
    if (config == null) {
      _fail('err_provision');
      return;
    }

    if (!await _channel.requestPermission()) {
      _fail('err_permission');
      return;
    }

    final started = await _channel.connect(
      config: config,
      serverName: server?.displayName ?? 'Custom',
      killSwitch: _settings.killSwitch,
      bypassedApps: _settings.bypassedApps,
    );
    if (!started) {
      _fail('err_tunnel');
      return;
    }
    // "connected" comes only from the native state stream (Android GoBackend /
    // iOS NEVPNStatus), never assumed here.
  }

  Future<bool> _provisionPeer() async {
    final deviceId = await _storage.getOrCreateDeviceId();
    final provisioned = await _apiService.registerPeer(
      apiBaseUrl: _settings.apiBaseUrl,
      deviceId: deviceId,
    );
    if (provisioned == null) return false;
    _sessionPrivateKey = provisioned.privateKey;
    _provisionedAddress = provisioned.address;
    await _storage.saveProvisionedPeer(
      privateKey: provisioned.privateKey,
      address: provisioned.address,
    );
    return true;
  }

  void _fail(String errorKey) {
    _lastErrorKey = errorKey;
    _connectionState = VpnConnectionState.error;
    _stopTelemetry();
    notifyListeners();
  }

  Future<void> disconnect() async {
    _connectionState = VpnConnectionState.disconnecting;
    notifyListeners();

    await _channel.disconnect();

    _stopTelemetry();
    _connectionState = VpnConnectionState.disconnected;
    notifyListeners();
  }

  Future<bool> selectServer(VpnServer server) async {
    if (server.isPro && !_settings.isPro) {
      return false;
    }
    final wasConnected = isConnected;
    _selectedServer = server;
    await _storage.saveSelectedServerId(server.id);
    // Clear custom config override when user explicitly picks a managed server
    if (_settings.customWireGuardConf != null) {
      _settings = _settings.copyWith(clearCustomConf: true);
      await _storage.saveSettings(_settings);
    }
    notifyListeners();

    if (wasConnected) {
      await disconnect();
      await connect();
    }
    return true;
  }

  /// Picks the eligible server with the lowest measured ping.
  Future<void> selectFastestServer() async {
    bool eligible(VpnServer s) => !s.isPro || _settings.isPro;
    if (!_servers.any((s) => eligible(s) && s.pingMs != null)) {
      await refreshServerPings();
    }
    final measured =
        _servers.where((s) => eligible(s) && s.pingMs != null).toList()
          ..sort((a, b) => a.pingMs!.compareTo(b.pingMs!));
    final pick = measured.firstOrNull ?? _servers.where(eligible).firstOrNull;
    if (pick != null) await selectServer(pick);
  }

  Future<void> refreshServerPings() async {
    if (_isRefreshingPing || _servers.isEmpty) return;
    _isRefreshingPing = true;
    notifyListeners();
    try {
      _servers = await _repository.refreshPings(_servers);
      final selectedId = _selectedServer?.id;
      if (selectedId != null) {
        _selectedServer =
            _servers.where((s) => s.id == selectedId).firstOrNull ??
            _selectedServer;
      }
    } finally {
      _isRefreshingPing = false;
      notifyListeners();
    }
  }

  Future<void> toggleFavorite(String serverId) async {
    final favs = List<String>.from(_settings.favoriteServerIds);
    if (favs.contains(serverId)) {
      favs.remove(serverId);
    } else {
      favs.add(serverId);
    }
    await _updateSettings(_settings.copyWith(favoriteServerIds: favs));
  }

  Future<bool> applyCustomWireGuardConfig(String rawConf) async {
    final parsed = WireGuardConfig.tryParse(rawConf);
    if (parsed == null) return false;
    await _updateSettings(
      _settings.copyWith(customWireGuardConf: rawConf.trim()),
    );
    if (isConnected) {
      await disconnect();
    }
    await connect();
    return true;
  }

  // Settings mutators
  Future<void> setKillSwitch(bool value) =>
      _updateSettings(_settings.copyWith(killSwitch: value));

  Future<void> setDnsPreset(DnsPreset preset) =>
      _updateSettings(_settings.copyWith(dnsPreset: preset));

  Future<void> setLanguage(AppLanguage language) =>
      _updateSettings(_settings.copyWith(language: language));

  Future<void> setDarkMode(bool darkMode) =>
      _updateSettings(_settings.copyWith(darkMode: darkMode));

  /// Pro is granted only by a key issued from the admin panel.
  Future<bool> redeemProKey(String key) async {
    final ok = await _apiService.redeemProKey(
      apiBaseUrl: _settings.apiBaseUrl,
      key: key,
    );
    if (ok) {
      await _updateSettings(_settings.copyWith(isPro: true));
    }
    return ok;
  }

  Future<bool> openSystemVpnSettings() => _channel.openSystemVpnSettings();

  Future<List<InstalledAppInfo>> fetchInstalledApps() =>
      _channel.getInstalledApps();

  Future<void> toggleBypassedApp(String packageName) async {
    final apps = List<String>.from(_settings.bypassedApps);
    if (apps.contains(packageName)) {
      apps.remove(packageName);
    } else {
      apps.add(packageName);
    }
    await _updateSettings(_settings.copyWith(bypassedApps: apps));
  }

  Future<void> _updateSettings(AppSettings next) async {
    _settings = next;
    notifyListeners();
    await _storage.saveSettings(next);
  }

  /// Speeds and totals come only from native tunnel byte counters; when the
  /// platform reports none, the graph stays at zero instead of inventing data.
  void _startTelemetry() {
    _telemetryTimer?.cancel();
    _stats = const VpnStats();
    _lastNativeRx = 0;
    _lastNativeTx = 0;
    _resetTrafficHistory();
    _telemetryTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final native = await _channel.getNativeTrafficStats();
      if (_telemetryTimer == null) return; // stopped while awaiting
      final rx = native?['rxBytes'] ?? _lastNativeRx;
      final tx = native?['txBytes'] ?? _lastNativeTx;
      final dlBps = max(0, rx - _lastNativeRx).toDouble();
      final ulBps = max(0, tx - _lastNativeTx).toDouble();
      _lastNativeRx = rx;
      _lastNativeTx = tx;

      _stats = _stats.copyWith(
        downloadBps: dlBps,
        uploadBps: ulBps,
        totalDownloadBytes: rx,
        totalUploadBytes: tx,
        connectedDuration:
            _stats.connectedDuration + const Duration(seconds: 1),
      );

      _trafficHistory
        ..removeAt(0)
        ..add(TrafficSample(downloadBps: dlBps, uploadBps: ulBps));
      notifyListeners();
    });
  }

  void _stopTelemetry() {
    _telemetryTimer?.cancel();
    _telemetryTimer = null;
    _stats = const VpnStats();
    _resetTrafficHistory();
  }

  void _resetTrafficHistory() {
    _trafficHistory
      ..clear()
      ..addAll(_emptyHistory());
  }

  static List<TrafficSample> _emptyHistory() => List<TrafficSample>.filled(
    maxHistoryPoints,
    const TrafficSample(downloadBps: 0, uploadBps: 0),
    growable: true,
  );

  @override
  void dispose() {
    _stopTelemetry();
    _nativeSub?.cancel();
    super.dispose();
  }
}
