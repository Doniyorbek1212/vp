import '../../core/l10n/app_localizations.dart';

enum DnsPreset {
  cloudflare('Cloudflare', '1.1.1.1, 1.0.0.1', 'Fastest privacy DNS'),
  adguard('AdGuard DNS', '94.140.14.14, 94.140.15.15', 'Blocks ads & trackers'),
  quad9('Quad9', '9.9.9.9, 149.112.112.112', 'Malware & phishing shield'),
  google('Google DNS', '8.8.8.8, 8.8.4.4', 'Global Anycast DNS');

  const DnsPreset(this.name, this.addresses, this.subtitle);
  final String name;
  final String addresses;
  final String subtitle;

  static DnsPreset fromName(String value) {
    return DnsPreset.values.firstWhere(
      (p) => p.name == value,
      orElse: () => DnsPreset.cloudflare,
    );
  }
}

class AppSettings {
  const AppSettings({
    this.killSwitch = true,
    this.autoConnect = false,
    this.dnsPreset = DnsPreset.adguard,
    this.language = AppLanguage.uz,
    this.darkMode = true,
    this.isPro = false,
    this.apiBaseUrl = 'https://vpn.temdon.uz',
    this.bypassedApps = const <String>[],
    this.favoriteServerIds = const <String>[],
    this.customWireGuardConf,
  });

  final bool killSwitch;
  final bool autoConnect;
  final DnsPreset dnsPreset;
  final AppLanguage language;
  final bool darkMode;
  final bool isPro;
  final String apiBaseUrl; // Empty = Demo/Mock mode, Non-empty = Live REST API
  final List<String> bypassedApps;
  final List<String> favoriteServerIds;
  final String? customWireGuardConf;

  bool get isLiveApiMode => apiBaseUrl.trim().isNotEmpty;

  AppSettings copyWith({
    bool? killSwitch,
    bool? autoConnect,
    DnsPreset? dnsPreset,
    AppLanguage? language,
    bool? darkMode,
    bool? isPro,
    String? apiBaseUrl,
    List<String>? bypassedApps,
    List<String>? favoriteServerIds,
    String? customWireGuardConf,
    bool clearCustomConf = false,
  }) {
    return AppSettings(
      killSwitch: killSwitch ?? this.killSwitch,
      autoConnect: autoConnect ?? this.autoConnect,
      dnsPreset: dnsPreset ?? this.dnsPreset,
      language: language ?? this.language,
      darkMode: darkMode ?? this.darkMode,
      isPro: isPro ?? this.isPro,
      apiBaseUrl: apiBaseUrl ?? this.apiBaseUrl,
      bypassedApps: bypassedApps ?? this.bypassedApps,
      favoriteServerIds: favoriteServerIds ?? this.favoriteServerIds,
      customWireGuardConf: clearCustomConf
          ? null
          : (customWireGuardConf ?? this.customWireGuardConf),
    );
  }
}
