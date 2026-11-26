import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/l10n/app_localizations.dart';
import '../../domain/models/app_settings.dart';

class SettingsStorage {
  static const _keyKillSwitch = 'aegis_kill_switch';
  static const _keyAutoConnect = 'aegis_auto_connect';
  static const _keyDnsPreset = 'aegis_dns_preset';
  static const _keyLanguage = 'aegis_language';
  static const _keyDarkMode = 'aegis_dark_mode';
  static const _keyIsPro = 'aegis_is_pro';
  static const _keyApiBaseUrl = 'aegis_api_base_url';
  static const _keyBypassedApps = 'aegis_bypassed_apps';
  static const _keyFavorites = 'aegis_favorites';
  static const _keyCustomWg = 'aegis_custom_wg';
  static const _keySelectedServer = 'aegis_selected_server';
  static const _keyDeviceId = 'aegis_device_id';
  static const _keyPeerPrivateKey = 'aegis_peer_priv_key';
  static const _keyPeerAddress = 'aegis_peer_address';

  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final savedApi = prefs.getString(_keyApiBaseUrl);
    return AppSettings(
      killSwitch: prefs.getBool(_keyKillSwitch) ?? true,
      autoConnect: prefs.getBool(_keyAutoConnect) ?? false,
      dnsPreset: DnsPreset.fromName(
        prefs.getString(_keyDnsPreset) ?? 'AdGuard DNS',
      ),
      language: AppLanguage.fromCode(prefs.getString(_keyLanguage) ?? 'uz'),
      darkMode: prefs.getBool(_keyDarkMode) ?? true,
      isPro: prefs.getBool(_keyIsPro) ?? false,
      apiBaseUrl: (savedApi == null || savedApi.isEmpty)
          ? 'https://vpn.temdon.uz'
          : savedApi,
      bypassedApps: prefs.getStringList(_keyBypassedApps) ?? const <String>[],
      favoriteServerIds: prefs.getStringList(_keyFavorites) ?? const <String>[],
      customWireGuardConf: prefs.getString(_keyCustomWg),
    );
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setBool(_keyKillSwitch, settings.killSwitch),
      prefs.setBool(_keyAutoConnect, settings.autoConnect),
      prefs.setString(_keyDnsPreset, settings.dnsPreset.name),
      prefs.setString(_keyLanguage, settings.language.code),
      prefs.setBool(_keyDarkMode, settings.darkMode),
      prefs.setBool(_keyIsPro, settings.isPro),
      prefs.setString(_keyApiBaseUrl, settings.apiBaseUrl),
      prefs.setStringList(_keyBypassedApps, settings.bypassedApps),
      prefs.setStringList(_keyFavorites, settings.favoriteServerIds),
      if (settings.customWireGuardConf != null)
        prefs.setString(_keyCustomWg, settings.customWireGuardConf!)
      else
        prefs.remove(_keyCustomWg),
    ]);
  }

  Future<String?> loadSelectedServerId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keySelectedServer);
  }

  Future<void> saveSelectedServerId(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySelectedServer, id);
  }

  /// The device id is the only credential for /v1/peers/register, so it must
  /// be unguessable. Legacy `aegis-<millis>` ids are replaced.
  Future<String> getOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_keyDeviceId);
    if (existing != null && isSecureDeviceId(existing)) return existing;
    final created = generateDeviceId();
    await prefs.setString(_keyDeviceId, created);
    return created;
  }

  static final _deviceIdPattern = RegExp(r'^[A-Za-z0-9_-]{32,64}$');

  static bool isSecureDeviceId(String id) => _deviceIdPattern.hasMatch(id);

  static String generateDeviceId() {
    final random = Random.secure();
    final bytes = List<int>.generate(24, (_) => random.nextInt(256));
    return base64Url.encode(
      bytes,
    ); // 32 url-safe chars, no padding for 24 bytes
  }

  Future<({String privateKey, String address})?> loadProvisionedPeer() async {
    final prefs = await SharedPreferences.getInstance();
    final priv = prefs.getString(_keyPeerPrivateKey);
    final addr = prefs.getString(_keyPeerAddress);
    if (priv != null && priv.isNotEmpty && addr != null && addr.isNotEmpty) {
      return (privateKey: priv, address: addr);
    }
    return null;
  }

  Future<void> saveProvisionedPeer({
    required String privateKey,
    required String address,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPeerPrivateKey, privateKey);
    await prefs.setString(_keyPeerAddress, address);
  }
}
