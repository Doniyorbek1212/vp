import '../../core/l10n/app_localizations.dart';

enum ServerRegion { europe, americas, asia }

class VpnServer {
  const VpnServer({
    required this.id,
    required this.country,
    required this.city,
    required this.countryCode,
    required this.flag,
    required this.region,
    required this.endpoint,
    required this.publicKey,
    required this.virtualIp,
    this.pingMs,
    this.isPro = false,
    this.supportsP2p = true,
    this.supportsStreaming = true,
  });

  final String id;
  final String country;
  final String city;
  final String countryCode;
  final String flag;
  final ServerRegion region;
  final String endpoint; // e.g. 185.232.21.14:51820
  final String publicKey;
  final String virtualIp;

  /// Latency measured from this device; null until measured or when unreachable.
  final int? pingMs;
  final bool isPro;
  final bool supportsP2p;
  final bool supportsStreaming;

  String localizedCountry(AppLanguage lang) {
    if (lang == AppLanguage.en) return country;
    return _countryTranslations[lang.code]?[countryCode] ?? country;
  }

  String localizedDisplayName(AppLanguage lang) =>
      '${localizedCountry(lang)} — $city';

  String get displayName => '$country — $city';

  VpnServer withPing(int? pingMs) {
    return VpnServer(
      id: id,
      country: country,
      city: city,
      countryCode: countryCode,
      flag: flag,
      region: region,
      endpoint: endpoint,
      publicKey: publicKey,
      virtualIp: virtualIp,
      pingMs: pingMs,
      isPro: isPro,
      supportsP2p: supportsP2p,
      supportsStreaming: supportsStreaming,
    );
  }

  factory VpnServer.fromJson(Map<String, dynamic> json) {
    final regionStr = (json['region'] as String? ?? 'europe').toLowerCase();
    final region = switch (regionStr) {
      'americas' => ServerRegion.americas,
      'asia' => ServerRegion.asia,
      _ => ServerRegion.europe,
    };
    return VpnServer(
      id: json['id'] as String,
      country: json['country'] as String,
      city: json['city'] as String,
      countryCode: json['countryCode'] as String? ?? 'US',
      flag: json['flag'] as String? ?? '🌐',
      region: region,
      endpoint: json['endpoint'] as String,
      publicKey: json['publicKey'] as String,
      virtualIp: json['virtualIp'] as String? ?? '',
      // Server-side pingMs/loadPercent are static numbers, not measurements; ignored on purpose.
      isPro: json['isPro'] as bool? ?? false,
      supportsP2p: json['supportsP2p'] as bool? ?? true,
      supportsStreaming: json['supportsStreaming'] as bool? ?? true,
    );
  }

  static const Map<String, Map<String, String>> _countryTranslations = {
    'uz': {
      'DE': 'Germaniya',
      'NL': 'Niderlandiya',
      'FI': 'Finlyandiya',
      'CH': 'Shveytsariya',
      'GB': 'Buyuk Britaniya',
      'SE': 'Shvetsiya',
      'FR': 'Fransiya',
      'ES': 'Ispaniya',
      'IT': 'Italiya',
      'PL': 'Polsha',
      'AT': 'Avstriya',
      'NO': 'Norvegiya',
      'CZ': 'Chexiya',
      'TR': 'Turkiya',
      'US': 'AQSH',
      'CA': 'Kanada',
      'BR': 'Braziliya',
      'MX': 'Meksika',
      'AE': 'BAA (Dubay)',
      'SG': 'Singapur',
      'JP': 'Yaponiya',
      'KR': 'Janubiy Koreya',
      'HK': 'Gonkong',
      'IN': 'Hindiston',
      'KZ': 'Qozog‘iston',
      'AU': 'Avstraliya',
    },
    'ru': {
      'DE': 'Германия',
      'NL': 'Нидерланды',
      'FI': 'Финляндия',
      'CH': 'Швейцария',
      'GB': 'Великобритания',
      'SE': 'Швеция',
      'FR': 'Франция',
      'ES': 'Испания',
      'IT': 'Италия',
      'PL': 'Польша',
      'AT': 'Австрия',
      'NO': 'Норвегия',
      'CZ': 'Чехия',
      'TR': 'Турция',
      'US': 'США',
      'CA': 'Канада',
      'BR': 'Бразилия',
      'MX': 'Мексика',
      'AE': 'ОАЭ (Дубай)',
      'SG': 'Сингапур',
      'JP': 'Япония',
      'KR': 'Южная Корея',
      'HK': 'Гонконг',
      'IN': 'Индия',
      'KZ': 'Казахстан',
      'AU': 'Австралия',
    },
  };
}
