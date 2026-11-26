import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../state/vpn_controller.dart';
import '../widgets/glass_card.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key, required this.controller});
  final VpnController controller;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  bool _redeeming = false;
  final TextEditingController _keyController = TextEditingController();
  final FocusNode _keyFocus = FocusNode();

  @override
  void dispose() {
    _keyController.dispose();
    _keyFocus.dispose();
    super.dispose();
  }

  void _onActivatePressed() {
    if (_keyController.text.trim().isEmpty) {
      _keyFocus.requestFocus();
      return;
    }
    _redeemKey();
  }

  Future<void> _redeemKey() async {
    final code = _keyController.text.trim();
    if (code.isEmpty || _redeeming) return;
    setState(() => _redeeming = true);
    final ok = await widget.controller.redeemProKey(code);
    if (!mounted) return;
    setState(() => _redeeming = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.controller.l10n.t(ok ? 'pro_active' : 'invalid_key'),
        ),
        backgroundColor: ok ? AppColors.primaryDark : AppColors.danger,
      ),
    );
    if (ok) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.controller.l10n;
    final isPro = widget.controller.settings.isPro;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('pro_title'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: AppColors.premiumGradient,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.workspace_premium_rounded,
                  size: 42,
                  color: Color(0xFF1F1600),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.t('pro_title'),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF1F1600),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.t('pro_subtitle'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1F1600).withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Features list
          for (final key in ['pro_feat_1', 'pro_feat_3'])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.t(key),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 16),

          // Telegram Admin Bot Activation Key Redemption
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.vpn_key_rounded,
                      color: AppColors.premium,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.t('pro_key_title'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _keyController,
                  focusNode: _keyFocus,
                  enabled: !isPro,
                  textCapitalization: TextCapitalization.characters,
                  onSubmitted: (_) => _redeemKey(),
                  decoration: const InputDecoration(
                    hintText: 'AEGIS-XXXXXXXX-XXXXXXXX',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          SizedBox(
            height: 54,
            child: FilledButton(
              onPressed: isPro || _redeeming ? null : _onActivatePressed,
              child: _redeeming
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      isPro ? l10n.t('pro_active') : l10n.t('activate_pro'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
