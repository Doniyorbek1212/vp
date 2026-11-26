import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/models/app_settings.dart';
import '../state/vpn_controller.dart';
import '../widgets/glass_card.dart';
import 'split_tunneling_screen.dart';
import 'subscription_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});
  final VpnController controller;

  Future<void> _pickLanguage(BuildContext context) async {
    final l10n = controller.l10n;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('language'),
                  style: Theme.of(
                    ctx,
                  ).textTheme.headlineMedium?.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 12),
                for (final lang in AppLanguage.values)
                  ListTile(
                    leading: Text(
                      lang.flag,
                      style: const TextStyle(fontSize: 24),
                    ),
                    title: Text(lang.label),
                    trailing: controller.settings.language == lang
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.primary,
                          )
                        : null,
                    onTap: () {
                      controller.setLanguage(lang);
                      Navigator.of(ctx).pop();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickDns(BuildContext context) async {
    final l10n = controller.l10n;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('dns_server'),
                  style: Theme.of(
                    ctx,
                  ).textTheme.headlineMedium?.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 12),
                for (final preset in DnsPreset.values)
                  ListTile(
                    title: Text(preset.name),
                    subtitle: Text('${preset.addresses} • ${preset.subtitle}'),
                    trailing: controller.settings.dnsPreset == preset
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.primary,
                          )
                        : null,
                    onTap: () {
                      controller.setDnsPreset(preset);
                      Navigator.of(ctx).pop();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = controller.l10n;
    final settings = controller.settings;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        physics: const BouncingScrollPhysics(),
        children: [
          Text(
            l10n.t('settings_title'),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),

          // Pro Upgrade Banner
          GlassCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SubscriptionScreen(controller: controller),
              ),
            ),
            gradient: settings.isPro
                ? AppColors.connectedGradient
                : AppColors.premiumGradient,
            borderColor: Colors.transparent,
            child: Row(
              children: [
                Icon(
                  settings.isPro
                      ? Icons.verified_rounded
                      : Icons.workspace_premium_rounded,
                  size: 34,
                  color: const Color(0xFF1F1600),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        settings.isPro
                            ? l10n.t('pro_active')
                            : l10n.t('upgrade_pro'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1F1600),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.t('upgrade_desc'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(
                            0xFF1F1600,
                          ).withValues(alpha: 0.78),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF1F1600),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),
          _SectionLabel(l10n.t('sec_protection')),
          const SizedBox(height: 10),

          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                // Android has no app-level kill switch API; only the system
                // "Always-on VPN + Block connections without VPN" setting does it.
                if (Platform.isAndroid)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.gpp_good_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(l10n.t('kill_switch')),
                    subtitle: Text(l10n.t('kill_switch_android_desc')),
                    trailing: const Icon(Icons.open_in_new_rounded),
                    onTap: controller.openSystemVpnSettings,
                  )
                else
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(
                      Icons.gpp_good_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(l10n.t('kill_switch')),
                    subtitle: Text(l10n.t('kill_switch_desc')),
                    value: settings.killSwitch,
                    onChanged: controller.setKillSwitch,
                  ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.call_split_rounded,
                    color: AppColors.accent,
                  ),
                  title: Text(l10n.t('split_tunneling')),
                  subtitle: Text(
                    settings.bypassedApps.isEmpty
                        ? l10n.t('split_tunneling_desc')
                        : '${settings.bypassedApps.length} ${l10n.t('split_apps_count')}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          SplitTunnelingScreen(controller: controller),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.dns_rounded,
                    color: AppColors.warning,
                  ),
                  title: Text(l10n.t('dns_server')),
                  subtitle: Text(
                    '${settings.dnsPreset.name} (${settings.dnsPreset.addresses})',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _pickDns(context),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),
          _SectionLabel(l10n.t('sec_general')),
          const SizedBox(height: 10),

          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Text(
                    settings.language.flag,
                    style: const TextStyle(fontSize: 22),
                  ),
                  title: Text(l10n.t('language')),
                  subtitle: Text(settings.language.label),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _pickLanguage(context),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.dark_mode_rounded),
                  title: Text(l10n.t('dark_mode')),
                  value: settings.darkMode,
                  onChanged: controller.setDarkMode,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
      ),
    );
  }
}
