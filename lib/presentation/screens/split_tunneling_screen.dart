import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/vpn_channel_service.dart';
import '../state/vpn_controller.dart';
import '../widgets/glass_card.dart';

class SplitTunnelingScreen extends StatefulWidget {
  const SplitTunnelingScreen({super.key, required this.controller});
  final VpnController controller;

  @override
  State<SplitTunnelingScreen> createState() => _SplitTunnelingScreenState();
}

class _SplitTunnelingScreenState extends State<SplitTunnelingScreen> {
  static const List<InstalledAppInfo> _fallbackApps = [
    InstalledAppInfo(name: 'Payme', packageId: 'uz.dida.payme'),
    InstalledAppInfo(
      name: 'Click Up',
      packageId: 'air.com.ssdsoftwaresolutions.clickuz',
    ),
    InstalledAppInfo(name: 'Uzum Bank', packageId: 'uz.uzum.bank'),
    InstalledAppInfo(name: 'Yandex Go', packageId: 'ru.yandex.taxi'),
    InstalledAppInfo(name: 'Telegram', packageId: 'org.telegram.messenger'),
    InstalledAppInfo(name: 'YouTube', packageId: 'com.google.android.youtube'),
    InstalledAppInfo(name: 'Chrome', packageId: 'com.android.chrome'),
    InstalledAppInfo(name: 'Spotify', packageId: 'com.spotify.music'),
  ];

  List<InstalledAppInfo> _apps = _fallbackApps;
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  Future<void> _loadApps() async {
    final nativeApps = await widget.controller.fetchInstalledApps();
    if (!mounted) return;
    setState(() {
      if (nativeApps.isNotEmpty) {
        _apps = nativeApps;
      }
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final l10n = widget.controller.l10n;
        final bypassed = widget.controller.settings.bypassedApps;
        final filtered = _apps
            .where((app) {
              if (_query.trim().isEmpty) return true;
              final q = _query.trim().toLowerCase();
              return app.name.toLowerCase().contains(q) ||
                  app.packageId.toLowerCase().contains(q);
            })
            .toList(growable: false);

        return Scaffold(
          appBar: AppBar(title: Text(l10n.t('split_tunneling'))),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText:
                        '${l10n.t('split_tunneling')} (${_apps.length})...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              if (_loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final app = filtered[index];
                    final isBypassed = bypassed.contains(app.packageId);

                    return GlassCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      borderColor: isBypassed
                          ? AppColors.primary.withValues(alpha: 0.45)
                          : null,
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              app.name.isNotEmpty
                                  ? app.name[0].toUpperCase()
                                  : 'A',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  app.name,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontSize: 15),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  app.packageId,
                                  style: Theme.of(context).textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: isBypassed,
                            onChanged: (_) => widget.controller
                                .toggleBypassedApp(app.packageId),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
