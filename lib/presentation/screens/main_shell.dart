import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../state/vpn_controller.dart';
import 'home_screen.dart';
import 'security_screen.dart';
import 'servers_screen.dart';
import 'settings_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.controller});
  final VpnController controller;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = widget.controller.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(
            controller: widget.controller,
            onOpenServers: () => setState(() => _index = 1),
          ),
          ServersScreen(
            controller: widget.controller,
            onServerChosen: () => setState(() => _index = 0),
          ),
          SecurityScreen(controller: widget.controller),
          SettingsScreen(controller: widget.controller),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 1,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          backgroundColor: isDark
              ? AppColors.darkSurface
              : AppColors.lightSurface,
          indicatorColor: AppColors.primary.withValues(alpha: 0.16),
          height: 68,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.shield_outlined),
              selectedIcon: const Icon(
                Icons.shield_rounded,
                color: AppColors.primary,
              ),
              label: l10n.t('nav_home'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.public_outlined),
              selectedIcon: const Icon(
                Icons.public_rounded,
                color: AppColors.primary,
              ),
              label: l10n.t('nav_servers'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.security_outlined),
              selectedIcon: const Icon(
                Icons.security_rounded,
                color: AppColors.primary,
              ),
              label: l10n.t('nav_security'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.tune_outlined),
              selectedIcon: const Icon(
                Icons.tune_rounded,
                color: AppColors.primary,
              ),
              label: l10n.t('nav_settings'),
            ),
          ],
        ),
      ),
    );
  }
}
