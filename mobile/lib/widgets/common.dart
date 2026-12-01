import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// Network image on a white tile (product photos have white backgrounds) with loading + error states.
class NetImage extends StatelessWidget {
  final String url;
  final double? width, height;
  final double radius;
  final EdgeInsets padding;
  const NetImage(this.url, {super.key, this.width, this.height, this.radius = 12, this.padding = const EdgeInsets.all(6)});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: width,
        height: height,
        color: Colors.white,
        padding: padding,
        child: url.isEmpty
            ? const Icon(Icons.water_drop_outlined, color: AppColors.amberDeep)
            : Image.network(
                url,
                fit: BoxFit.contain,
                loadingBuilder: (c, child, p) => p == null
                    ? child
                    : const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                errorBuilder: (c, e, s) => const Center(child: Icon(Icons.image_not_supported_outlined, color: Colors.grey)),
              ),
      ),
    );
  }
}

/// Fades + slides a child in; `index` staggers list items.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 350 + (index.clamp(0, 10) * 50)),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: child),
      ),
      child: child,
    );
  }
}

class StatusBadge extends StatelessWidget {
  final String status;
  const StatusBadge(this.status, {super.key});

  static Color colorFor(String s) => switch (s) {
    'placed' || 'open' => AppColors.info,
    'confirmed' => AppColors.purple,
    'shipped' || 'assigned' || 'pending' => AppColors.warning,
    'delivered' || 'completed' || 'approved' => AppColors.success,
    'cancelled' || 'rejected' => AppColors.danger,
    _ => Colors.grey,
  };

  @override
  Widget build(BuildContext context) {
    final c = colorFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            statusLabels[status] ?? status,
            style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class QtyStepper extends StatelessWidget {
  final int value, min, max;
  final ValueChanged<int> onChanged;
  const QtyStepper({super.key, required this.value, required this.onChanged, this.min = 1, this.max = 9999});

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, int next, bool disabled) => InkWell(
      onTap: disabled ? null : () => onChanged(next),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: context.colors.primary.withValues(alpha: disabled ? 0.06 : 0.18),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: disabled ? context.muted : context.accentText),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn(Icons.remove, value - 1, value <= min),
        SizedBox(
          width: 40,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
        ),
        btn(Icons.add, value + 1, value >= max),
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, this.subtitle, this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: FadeSlideIn(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(color: context.colors.primary.withValues(alpha: 0.14), shape: BoxShape.circle),
                child: Icon(icon, size: 42, color: context.accentText),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(
                  subtitle!,
                  style: TextStyle(color: context.muted),
                  textAlign: TextAlign.center,
                ),
              ],
              if (action != null) ...[const SizedBox(height: 20), action!],
            ],
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

class SummaryRow extends StatelessWidget {
  final String label, value;
  final bool bold;
  final Color? color;
  const SummaryRow(this.label, this.value, {super.key, this.bold = false, this.color});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: bold ? null : context.muted, fontWeight: bold ? FontWeight.w800 : FontWeight.w400),
          ),
        ),
        Text(
          value,
          style: TextStyle(color: color, fontWeight: bold ? FontWeight.w900 : FontWeight.w600, fontSize: bold ? 17 : 14),
        ),
      ],
    ),
  );
}

/// Rounded card with padding.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? borderColor;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.borderColor});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? context.cardColor,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: borderColor ?? context.colors.outline, width: borderColor != null ? 1.6 : 1),
    ),
    child: child,
  );
}

/// Amber gradient hero banner.
class AmberBanner extends StatelessWidget {
  final String eyebrow, title, subtitle;
  final IconData icon;
  final bool dealer;
  const AmberBanner({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.dealer = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dealer ? const [Color(0xFFFF7043), Color(0xFFFFB300)] : const [Color(0xFFFFC107), Color(0xFFFF8F00)],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow,
                  style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: const TextStyle(color: Colors.black, fontSize: 19, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                Text(subtitle, style: const TextStyle(color: Colors.black87, fontSize: 12)),
              ],
            ),
          ),
          Icon(icon, size: 58, color: Colors.black.withValues(alpha: 0.18)),
        ],
      ),
    );
  }
}
