import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/vpn_status.dart';
import '../state/vpn_controller.dart';
import '../widgets/connection_orb.dart';
import '../widgets/glass_card.dart';
import '../widgets/speed_graph_card.dart';
import 'subscription_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onOpenServers,
  });

  final VpnController controller;
  final VoidCallback onOpenServers;

  @override
  Widget build(BuildContext context) {
    final l10n = controller.l10n;
    final state = controller.connectionState;
    final server = controller.selectedServer;
    final stats = controller.stats;

    final String statusText = switch (state) {
      VpnConnectionState.connected => l10n.t('status_connected'),
      VpnConnectionState.connecting => l10n.t('status_connecting'),
      VpnConnectionState.disconnecting => l10n.t('status_disconnecting'),
      VpnConnectionState.error => l10n.t('status_error'),
      VpnConnectionState.disconnected => l10n.t('status_disconnected'),
    };

    final Color statusColor = switch (state) {
      VpnConnectionState.connected => AppColors.primary,
      VpnConnectionState.connecting ||
      VpnConnectionState.disconnecting => AppColors.accent,
      VpnConnectionState.error => AppColors.danger,
      VpnConnectionState.disconnected => AppColors.warning,
    };

    final String orbSubtitle = controller.isConnected
        ? l10n.t('tap_to_disconnect')
        : l10n.t('tap_to_connect');

    return SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Top Brand Header
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Image.asset(
                        'assets/icon/app_icon.png',
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.t('app_name'),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        Text(
                          'WireGuard • UDP 51820',
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              SubscriptionScreen(controller: controller),
                        ),
                      ),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          gradient: controller.settings.isPro
                              ? AppColors.connectedGradient
                              : AppColors.premiumGradient,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              controller.settings.isPro
                                  ? Icons.verified_rounded
                                  : Icons.workspace_premium_rounded,
                              size: 16,
                              color: const Color(0xFF1F1600),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              l10n.t('pro_badge'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF1F1600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // Status Pill & Session Timer
                Center(
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: statusColor.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                                color: statusColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (state == VpnConnectionState.error &&
                          controller.lastErrorKey != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          l10n.t(controller.lastErrorKey!),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.danger),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        Formatters.formatDuration(stats.connectedDuration),
                        style: Theme.of(context).textTheme.headlineLarge
                            ?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              letterSpacing: 1.5,
                            ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 6),

                // Central Animated Shield Orb
                Center(
                  child: ConnectionOrb(
                    state: state,
                    subtitle: orbSubtitle,
                    onPressed: controller.toggleConnection,
                  ),
                ),

                const SizedBox(height: 10),

                // Quick Selected Server Card
                GlassCard(
                  onTap: onOpenServers,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  borderColor: controller.isConnected
                      ? AppColors.primary.withValues(alpha: 0.45)
                      : null,
                  child: Row(
                    children: [
                      Text(
                        server?.flag ?? '🌐',
                        style: const TextStyle(fontSize: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              server?.localizedCountry(
                                    controller.settings.language,
                                  ) ??
                                  l10n.t('smart_location'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              server == null
                                  ? l10n.t(
                                      controller.serversLoadFailed
                                          ? 'servers_load_failed'
                                          : 'fastest_auto',
                                    )
                                  : server.pingMs == null
                                  ? server.city
                                  : '${server.city} • ${server.pingMs} ms',
                              style: Theme.of(context).textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          l10n.t('change_server'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // IP & Protocol Info Row
                Row(
                  children: [
                    Expanded(
                      child: GlassCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  controller.isConnected
                                      ? Icons.lock_rounded
                                      : Icons.public_rounded,
                                  size: 16,
                                  color: controller.isConnected
                                      ? AppColors.primary
                                      : AppColors.warning,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  controller.isConnected
                                      ? l10n.t('virtual_ip')
                                      : l10n.t('real_ip'),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                controller.displayIp,
                                maxLines: 1,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      fontSize: 14,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GlassCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.bolt_rounded,
                                  size: 16,
                                  color: AppColors.accentCyan,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  l10n.t('protocol'),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'WireGuard®',
                              style: Theme.of(
                                context,
                              ).textTheme.titleMedium?.copyWith(fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Live Throughput Graph Card
                SpeedGraphCard(
                  stats: stats,
                  history: controller.trafficHistory,
                  title: l10n.t('live_throughput'),
                  downloadLabel: l10n.t('download'),
                  uploadLabel: l10n.t('upload'),
                  totalLabel: l10n.t('total_traffic'),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
