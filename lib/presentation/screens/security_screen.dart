import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/models/app_settings.dart';
import '../state/vpn_controller.dart';
import '../widgets/glass_card.dart';

class SecurityScreen extends StatelessWidget {
  const SecurityScreen({super.key, required this.controller});

  final VpnController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = controller.l10n;
    final wgConfig = controller.activeWireGuardConfig;
    final isConnected = controller.isConnected;
    final isAdBlock = controller.settings.dnsPreset == DnsPreset.adguard;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        physics: const BouncingScrollPhysics(),
        children: [
          Text(
            l10n.t('security_center'),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),

          // Cryptographic Telemetry Card
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_user_rounded,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.t('native_engine'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _KeyValueRow(
                  label: l10n.t('encryption'),
                  value: l10n.t('encryption_val'),
                ),
                const Divider(height: 20),
                _KeyValueRow(
                  label: l10n.t('dns_server'),
                  value:
                      '${controller.settings.dnsPreset.name} (${controller.settings.dnsPreset.addresses.split(',').first})',
                ),
                const Divider(height: 20),
                _KeyValueRow(
                  label: l10n.t('mtu_size'),
                  value: wgConfig == null ? '—' : '${wgConfig.mtu} bytes',
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Consumer-friendly Privacy & Shield Status Card (no raw server IP/keys exposed)
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.shield_rounded, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Text(
                      l10n.t('sec_protection'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _ShieldStatusRow(
                  icon: Icons.visibility_off_rounded,
                  title: 'Zero-Logs Policy',
                  active: true,
                ),
                const Divider(height: 18),
                _ShieldStatusRow(
                  icon: Icons.public_off_rounded,
                  title: l10n.t('virtual_ip'),
                  active: isConnected,
                ),
                const Divider(height: 18),
                // Android kill switch is an OS setting the app cannot read, so it is not listed there.
                if (!Platform.isAndroid) ...[
                  _ShieldStatusRow(
                    icon: Icons.gpp_good_rounded,
                    title: l10n.t('kill_switch'),
                    active: controller.settings.killSwitch,
                  ),
                  const Divider(height: 18),
                ],
                _ShieldStatusRow(
                  icon: Icons.block_rounded,
                  title: 'AdGuard DNS Shield',
                  active: isAdBlock,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyValueRow extends StatelessWidget {
  const _KeyValueRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _ShieldStatusRow extends StatelessWidget {
  const _ShieldStatusRow({
    required this.icon,
    required this.title,
    required this.active,
  });

  final IconData icon;
  final String title;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : AppColors.warning;
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        Icon(
          active
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          size: 18,
          color: color,
        ),
      ],
    );
  }
}
