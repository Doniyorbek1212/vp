import 'package:flutter/material.dart';

/// Design tokens for AegisVPN — obsidian cyber-luxury dark theme & crisp light theme.
abstract final class AppColors {
  // Brand & Accents
  static const Color primary = Color(0xFF00E5A3); // Emerald Neon (Connected)
  static const Color primaryDark = Color(0xFF00B882);
  static const Color accent = Color(
    0xFF3B82F6,
  ); // Electric Blue (Connecting / Info)
  static const Color accentCyan = Color(0xFF22D3EE);
  static const Color warning = Color(
    0xFFF59E0B,
  ); // Amber (Moderate ping / warning)
  static const Color danger = Color(
    0xFFEF4444,
  ); // Coral Red (Disconnected alert / kill switch)
  static const Color premium = Color(0xFFFBBF24); // Gold (Pro badge)

  // Dark Surface Palette
  static const Color darkBg = Color(0xFF090D16);
  static const Color darkSurface = Color(0xFF111827);
  static const Color darkSurfaceElevated = Color(0xFF192235);
  static const Color darkBorder = Color(0xFF243047);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  // Light Surface Palette
  static const Color lightBg = Color(0xFFF1F5F9);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFF8FAFC);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF64748B);

  // Gradients
  static const LinearGradient connectedGradient = LinearGradient(
    colors: [Color(0xFF00E5A3), Color(0xFF00B4D8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient connectingGradient = LinearGradient(
    colors: [Color(0xFF3B82F6), Color(0xFF22D3EE)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient disconnectedGradient = LinearGradient(
    colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient premiumGradient = LinearGradient(
    colors: [Color(0xFFF59E0B), Color(0xFFFBBF24), Color(0xFFFB923C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
