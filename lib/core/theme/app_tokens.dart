import 'package:flutter/material.dart';

/// Canonical LocaLLM design tokens aligned with `design-system/locallm/tokens.json`.
/// Dark-first obsidian + emerald + harvest-amber palette tuned for WCAG AA (>=4.5:1)
/// contrast and outdoor sunlight readability on mobile screens.
class AppColors {
  AppColors._();

  // Dark Obsidian Surfaces
  static const Color bgCanvas = Color(0xFF0A0A0C);
  static const Color bgSurface = Color(0xFF111317);
  static const Color bgElevated = Color(0xFF171A20);
  static const Color bgOverlay = Color(0xFF1E222A);

  // Borders & Dividers
  static const Color borderSubtle = Color(0xFF232833);
  static const Color borderStrong = Color(0xFF333B48);

  // Brand Accents
  static const Color emerald = Color(0xFF10B981);
  static const Color emeraldStrong = Color(0xFF15803D);
  static const Color emeraldSoft = Color(0xFF0D2B22);
  static const Color amber = Color(0xFFF59E0B);
  static const Color amberStrong = Color(0xFFD97706);
  static const Color amberSoft = Color(0xFF2B210B);

  // Semantic Status
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF38BDF8);

  // Dark Mode Text Hierarchy (all >= 4.5:1 against bgCanvas/bgSurface)
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFFCBD5E1);
  static const Color textMuted = Color(0xFF94A3B8);

  // Light Mode Tokens (from design-system/locallm/tokens.json)
  static const Color lightBg = Color(0xFFF0FDF4);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightTextPrimary = Color(0xFF14532D);
  static const Color lightTextMuted = Color(0xFF475569);
  static const Color lightBorder = Color(0xFFBBF7D0);
}

class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

class AppRadius {
  AppRadius._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double pill = 999;
}

class AppSizes {
  AppSizes._();

  static const double touchTarget = 48;
  static const double iconSm = 16;
  static const double iconMd = 20;
  static const double iconLg = 24;
  static const double iconXl = 32;
  static const double maxContentWidth = 720;
}

class AppDurations {
  AppDurations._();

  static const Duration fast = Duration(milliseconds: 120);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 300);
}

/// Consistent vector icon & semantic accent mapping for LocaLLM's 6 modules
/// (replaces inconsistent platform-dependent emojis for structural UI).
class AppModuleMeta {
  final String id;
  final String name;
  final String tag;
  final String description;
  final String insightsLabel;
  final IconData icon;
  final Color color;
  final String starterPrompt;

  const AppModuleMeta({
    required this.id,
    required this.name,
    required this.tag,
    required this.description,
    required this.insightsLabel,
    required this.icon,
    required this.color,
    required this.starterPrompt,
  });

  static const List<AppModuleMeta> all = [
    AppModuleMeta(
      id: 'krishibot',
      name: 'KrishiBot',
      tag: 'Agriculture',
      description: 'Crop disease diagnostics, pesticide dosing, and irrigation schedules.',
      insightsLabel: 'Crop Logs',
      icon: Icons.agriculture_rounded,
      color: Color(0xFF10B981),
      starterPrompt: 'Suggest pesticide or fertilizer for Yellow Rust in wheat crop',
    ),
    AppModuleMeta(
      id: 'localbook',
      name: 'LocalBook',
      tag: 'Finance Ledger',
      description: 'Track farm income, expenses, and net cash flow online or offline.',
      insightsLabel: 'Cash Flow',
      icon: Icons.account_balance_wallet_rounded,
      color: Color(0xFFF59E0B),
      starterPrompt: 'Add an expense of 1200 rupees for field irrigation',
    ),
    AppModuleMeta(
      id: 'salesbuddy',
      name: 'SalesBuddy',
      tag: 'Sales & Stock',
      description: 'Log retail sales, track stock levels, and queue offline sync.',
      insightsLabel: 'Inventory',
      icon: Icons.inventory_2_rounded,
      color: Color(0xFF38BDF8),
      starterPrompt: 'Sold 5 bags of organic fertilizer at 350 rupees',
    ),
    AppModuleMeta(
      id: 'medguide',
      name: 'MedGuide',
      tag: 'First Aid',
      description: 'Instant offline first-aid steps for burns, cuts, heat stroke, and splashes.',
      insightsLabel: 'First-Aid Guide',
      icon: Icons.medical_services_rounded,
      color: Color(0xFFFB7185),
      starterPrompt: 'First aid steps for heat stroke dizziness',
    ),
    AppModuleMeta(
      id: 'tutorbot',
      name: 'TutorBot',
      tag: 'Academics',
      description: 'Clear explanations for math formulas, physics, and science Q&A.',
      insightsLabel: 'Study Notes',
      icon: Icons.school_rounded,
      color: Color(0xFFA78BFA),
      starterPrompt: 'Explain photosynthesis with the chemical equation',
    ),
    AppModuleMeta(
      id: 'langbridge',
      name: 'LangBridge',
      tag: 'Translation',
      description: 'Translate advisories, receipts, and messages across Indian languages.',
      insightsLabel: 'Translations',
      icon: Icons.translate_rounded,
      color: Color(0xFF2DD4BF),
      starterPrompt: 'Translate "Please irrigate the paddy field today evening" into Hindi',
    ),
  ];

  static AppModuleMeta byId(String id) {
    return all.firstWhere((m) => m.id == id, orElse: () => all.first);
  }
}
