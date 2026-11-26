import 'package:flutter/material.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/models/vpn_server.dart';
import 'glass_card.dart';

class ServerTile extends StatelessWidget {
  const ServerTile({
    super.key,
    required this.server,
    required this.language,
    required this.isSelected,
    required this.isFavorite,
    required this.isUserPro,
    required this.proLabel,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final VpnServer server;
  final AppLanguage language;
  final bool isSelected;
  final bool isFavorite;
  final bool isUserPro;
  final String proLabel;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  Color _pingColor(BuildContext context) {
    final ping = server.pingMs;
    if (ping == null) return Theme.of(context).disabledColor;
    if (ping <= 55) return AppColors.primary;
    if (ping <= 115) return AppColors.warning;
    return AppColors.danger;
  }

  int get _signalBars {
    final ping = server.pingMs;
    if (ping == null) return 0;
    if (ping <= 55) return 4;
    if (ping <= 95) return 3;
    if (ping <= 140) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final locked = server.isPro && !isUserPro;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        borderColor: isSelected ? AppColors.primary : null,
        child: Row(
          children: [
            // Flag badge
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(server.flag, style: const TextStyle(fontSize: 24)),
            ),
            const SizedBox(width: 12),

            // Localized Country & City + PRO badge neatly on subtitle row (no truncation!)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    server.localizedCountry(language),
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(fontSize: 15),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          server.city,
                          style: Theme.of(context).textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (server.isPro) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            gradient: AppColors.premiumGradient,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            proLabel,
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1F1600),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(width: 6),

            // Ping + signal bars
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _SignalBars(bars: _signalBars, color: _pingColor(context)),
                const SizedBox(height: 4),
                Text(
                  server.pingMs == null ? '— ms' : '${server.pingMs} ms',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _pingColor(context),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 4),

            // Favorite star
            IconButton(
              onPressed: onToggleFavorite,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              visualDensity: VisualDensity.compact,
              icon: Icon(
                isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 20,
                color: isFavorite
                    ? AppColors.premium
                    : Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
            if (locked)
              const Icon(Icons.lock_rounded, size: 18, color: AppColors.premium)
            else if (isSelected)
              const Icon(
                Icons.check_circle_rounded,
                size: 20,
                color: AppColors.primary,
              ),
          ],
        ),
      ),
    );
  }
}

class _SignalBars extends StatelessWidget {
  const _SignalBars({required this.bars, required this.color});
  final int bars;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(4, (i) {
        final active = i < bars;
        return Container(
          width: 3.5,
          height: 5.0 + (i * 3.0),
          margin: const EdgeInsets.only(left: 2),
          decoration: BoxDecoration(
            color: active ? color : Theme.of(context).dividerColor,
            borderRadius: BorderRadius.circular(2),
          ),
        );
      }),
    );
  }
}
