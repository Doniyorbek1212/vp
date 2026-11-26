import 'package:aegis_vpn/app.dart';
import 'package:aegis_vpn/core/l10n/app_localizations.dart';
import 'package:aegis_vpn/core/utils/formatters.dart';
import 'package:aegis_vpn/domain/models/wireguard_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WireGuardConfig parser & serializer', () {
    test('parses valid wg-quick config and redacts private key', () {
      const sample = '''
[Interface]
PrivateKey = cGFzc3dvcmRfc2VjcmV0X2tleV8zMl9ieXRlc194eA==
Address = 10.66.66.2/32
DNS = 94.140.14.14, 1.1.1.1
MTU = 1420

[Peer]
PublicKey = xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg=
Endpoint = 185.232.21.14:51820
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
''';
      final parsed = WireGuardConfig.tryParse(sample);
      expect(parsed, isNotNull);
      expect(parsed!.endpoint, '185.232.21.14:51820');
      expect(parsed.mtu, 1420);
      expect(parsed.persistentKeepalive, 25);

      final redacted = parsed.toWgQuickConfig(redactPrivateKey: true);
      expect(redacted.contains('cGFzc3dvcmRfc2VjcmV0'), isFalse);
      expect(redacted.contains('••••'), isTrue);
    });

    test('returns null on invalid config', () {
      expect(WireGuardConfig.tryParse('not a valid wireguard config'), isNull);
    });
  });

  group('Formatters & Localization', () {
    test('formats duration, speed, and bytes cleanly', () {
      expect(
        Formatters.formatDuration(
          const Duration(hours: 1, minutes: 5, seconds: 9),
        ),
        '01:05:09',
      );
      expect(Formatters.formatSpeed(2500000), '20.0 Mbps');
      expect(Formatters.formatBytes(1024 * 1024 * 5), '5.0 MB');
    });

    test('supports uz, ru, and en translations', () {
      expect(
        const AppLocalizations(AppLanguage.uz).t('status_connected'),
        'HIMOYALANGAN',
      );
      expect(
        const AppLocalizations(AppLanguage.ru).t('status_connected'),
        'ЗАЩИЩЕНО',
      );
      expect(
        const AppLocalizations(AppLanguage.en).t('status_connected'),
        'PROTECTED',
      );
    });
  });

  testWidgets('AegisVpnApp renders dashboard and switches tabs', (
    tester,
  ) async {
    await tester.pumpWidget(const AegisVpnApp());
    await tester.pumpAndSettle();

    expect(find.text('AegisVPN'), findsOneWidget);
    expect(find.text('HIMOYALANMAGAN'), findsOneWidget);

    // Navigate to Servers tab: no network in tests, so the honest error + retry shows
    await tester.tap(find.byIcon(Icons.public_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Qayta urinish'), findsOneWidget);

    // Navigate to Settings tab
    await tester.tap(find.byIcon(Icons.tune_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Kill Switch'), findsOneWidget);
  });
}
