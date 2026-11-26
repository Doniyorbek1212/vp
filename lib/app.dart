import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'presentation/screens/main_shell.dart';
import 'presentation/state/vpn_controller.dart';

class AegisVpnApp extends StatefulWidget {
  const AegisVpnApp({super.key, this.controller});
  final VpnController? controller;

  @override
  State<AegisVpnApp> createState() => _AegisVpnAppState();
}

class _AegisVpnAppState extends State<AegisVpnApp> {
  late final VpnController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? VpnController();
    _controller.initialize();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'AegisVPN',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: _controller.settings.darkMode
              ? ThemeMode.dark
              : ThemeMode.light,
          home: _controller.isLoading
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : MainShell(controller: _controller),
        );
      },
    );
  }
}
