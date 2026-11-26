import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/models/vpn_server.dart';
import '../state/vpn_controller.dart';
import '../widgets/glass_card.dart';
import '../widgets/server_tile.dart';
import 'subscription_screen.dart';

enum _RegionFilter { all, favorites, europe, americas, asia }

class ServersScreen extends StatefulWidget {
  const ServersScreen({
    super.key,
    required this.controller,
    required this.onServerChosen,
  });

  final VpnController controller;
  final VoidCallback onServerChosen;

  @override
  State<ServersScreen> createState() => _ServersScreenState();
}

class _ServersScreenState extends State<ServersScreen> {
  String _query = '';
  _RegionFilter _filter = _RegionFilter.all;

  List<VpnServer> get _filteredServers {
    final favs = widget.controller.settings.favoriteServerIds;
    return widget.controller.servers
        .where((server) {
          final matchesFilter = switch (_filter) {
            _RegionFilter.all => true,
            _RegionFilter.favorites => favs.contains(server.id),
            _RegionFilter.europe => server.region == ServerRegion.europe,
            _RegionFilter.americas => server.region == ServerRegion.americas,
            _RegionFilter.asia => server.region == ServerRegion.asia,
          };
          if (!matchesFilter) return false;
          if (_query.trim().isEmpty) return true;
          final q = _query.trim().toLowerCase();
          return server.country.toLowerCase().contains(q) ||
              server
                  .localizedCountry(widget.controller.settings.language)
                  .toLowerCase()
                  .contains(q) ||
              server.city.toLowerCase().contains(q) ||
              server.countryCode.toLowerCase().contains(q);
        })
        .toList(growable: false);
  }

  Future<void> _handleSelect(VpnServer server) async {
    final ok = await widget.controller.selectServer(server);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.controller.l10n.t('pro_required')),
          action: SnackBarAction(
            label: widget.controller.l10n.t('pro_badge'),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      SubscriptionScreen(controller: widget.controller),
                ),
              );
            },
          ),
        ),
      );
      return;
    }
    widget.onServerChosen();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.controller.l10n;
    final list = _filteredServers;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Text(
                      l10n.t('nav_servers'),
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: widget.controller.isRefreshingPing
                          ? null
                          : widget.controller.refreshServerPings,
                      icon: widget.controller.isRefreshingPing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(l10n.t('refresh_ping')),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Search Bar
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: l10n.t('search_servers'),
                    prefixIcon: const Icon(Icons.search_rounded),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
                const SizedBox(height: 12),

                // Smart Fastest Server Card
                GlassCard(
                  onTap: () async {
                    await widget.controller.selectFastestServer();
                    if (mounted) widget.onServerChosen();
                  },
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  borderColor: AppColors.primary.withValues(alpha: 0.4),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: AppColors.connectedGradient,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.flash_on_rounded,
                          color: Color(0xFF042016),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.t('smart_location'),
                              style: Theme.of(
                                context,
                              ).textTheme.titleMedium?.copyWith(fontSize: 15),
                            ),
                            Text(
                              l10n.t('fastest_auto'),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Region Filter Chips
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _FilterChip(
                        label: l10n.t('all_regions'),
                        selected: _filter == _RegionFilter.all,
                        onTap: () =>
                            setState(() => _filter = _RegionFilter.all),
                      ),
                      _FilterChip(
                        label: l10n.t('favorites'),
                        selected: _filter == _RegionFilter.favorites,
                        onTap: () =>
                            setState(() => _filter = _RegionFilter.favorites),
                      ),
                      _FilterChip(
                        label: l10n.t('europe'),
                        selected: _filter == _RegionFilter.europe,
                        onTap: () =>
                            setState(() => _filter = _RegionFilter.europe),
                      ),
                      _FilterChip(
                        label: l10n.t('americas'),
                        selected: _filter == _RegionFilter.americas,
                        onTap: () =>
                            setState(() => _filter = _RegionFilter.americas),
                      ),
                      _FilterChip(
                        label: l10n.t('asia'),
                        selected: _filter == _RegionFilter.asia,
                        onTap: () =>
                            setState(() => _filter = _RegionFilter.asia),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Server List
          Expanded(
            child: widget.controller.servers.isEmpty
                ? _ServersEmptyState(controller: widget.controller)
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    physics: const BouncingScrollPhysics(),
                    itemCount: list.length,
                    itemBuilder: (context, index) {
                      final server = list[index];
                      final isSelected =
                          widget.controller.selectedServer?.id == server.id;
                      final isFavorite = widget
                          .controller
                          .settings
                          .favoriteServerIds
                          .contains(server.id);
                      return ServerTile(
                        server: server,
                        language: widget.controller.settings.language,
                        isSelected: isSelected,
                        isFavorite: isFavorite,
                        isUserPro: widget.controller.settings.isPro,
                        proLabel: l10n.t('pro_badge'),
                        onTap: () => _handleSelect(server),
                        onToggleFavorite: () =>
                            widget.controller.toggleFavorite(server.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ServersEmptyState extends StatelessWidget {
  const _ServersEmptyState({required this.controller});
  final VpnController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = controller.l10n;
    if (controller.isLoadingServers) {
      return const Center(child: CircularProgressIndicator());
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              controller.serversLoadFailed
                  ? Icons.cloud_off_rounded
                  : Icons.dns_outlined,
              size: 40,
              color: AppColors.warning,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.t(
                controller.serversLoadFailed
                    ? 'servers_load_failed'
                    : 'servers_empty',
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: controller.reloadServers,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l10n.t('retry')),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary
                : Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : Theme.of(context).dividerColor,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected
                  ? const Color(0xFF042016)
                  : Theme.of(context).textTheme.bodyMedium?.color,
            ),
          ),
        ),
      ),
    );
  }
}
