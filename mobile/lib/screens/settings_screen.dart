import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme.dart';
import '../widgets/common.dart';

/// Appearance settings: Dark / Light / System (saved on the device).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    const options = [
      (ThemeMode.dark, 'Dark', 'Charcoal with amber accents', Icons.dark_mode_rounded),
      (ThemeMode.light, 'Light', 'Warm white with amber accents', Icons.light_mode_rounded),
      (ThemeMode.system, 'System default', 'Follow your phone\'s setting', Icons.brightness_auto_rounded),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          const SectionTitle('Appearance'),
          // Quick switch
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined)),
              ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined)),
              ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto_outlined)),
            ],
            selected: {theme.mode},
            onSelectionChanged: (s) => theme.setMode(s.first),
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith(
                (st) => st.contains(WidgetState.selected) ? AppColors.amber : null,
              ),
              foregroundColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? Colors.black : null),
            ),
          ),
          const SizedBox(height: 16),
          // Detailed cards with a live preview swatch
          for (final (mode, title, sub, icon) in options)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => theme.setMode(mode),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.mode == mode ? AppColors.amber.withValues(alpha: 0.12) : context.cardColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: theme.mode == mode ? AppColors.amber : context.colors.outline,
                      width: theme.mode == mode ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      _Swatch(mode),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(icon, size: 18, color: context.accentText),
                                const SizedBox(width: 6),
                                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(sub, style: TextStyle(color: context.muted, fontSize: 12)),
                          ],
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: theme.mode == mode
                            ? const Icon(Icons.check_circle_rounded, key: ValueKey('on'), color: AppColors.amber)
                            : Icon(Icons.circle_outlined, key: const ValueKey('off'), color: context.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SectionTitle('About'),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('AquaPure 1.0.0', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('Flutter · Firebase · Razorpay (test) · OpenStreetMap', style: TextStyle(color: context.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Small preview of how the theme looks.
class _Swatch extends StatelessWidget {
  final ThemeMode mode;
  const _Swatch(this.mode);

  @override
  Widget build(BuildContext context) {
    Widget half(Color bg, Color card) => Expanded(
      child: Container(
        color: bg,
        padding: const EdgeInsets.all(5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 6,
              width: 18,
              decoration: BoxDecoration(color: AppColors.amber, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Container(
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(4)),
              ),
            ),
          ],
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 56,
        height: 56,
        child: Row(
          children: switch (mode) {
            ThemeMode.dark => [half(AppColors.darkBg, AppColors.darkCard)],
            ThemeMode.light => [half(AppColors.lightBg, Colors.white)],
            ThemeMode.system => [half(AppColors.lightBg, Colors.white), half(AppColors.darkBg, AppColors.darkCard)],
          },
        ),
      ),
    );
  }
}
