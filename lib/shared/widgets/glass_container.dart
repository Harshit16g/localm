import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/theme/app_tokens.dart';

/// Performance-friendly surface container.
///
/// Defaults to crisp tonal elevation (`useBlur: false`) to avoid expensive
/// per-card GPU `BackdropFilter` offscreen passes on budget mobile devices.
class GlassContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final BorderRadius? customBorderRadius;
  final Color? color;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;
  final bool useBlur;

  const GlassContainer({
    super.key,
    required this.child,
    this.borderRadius = AppRadius.xl,
    this.customBorderRadius,
    this.color,
    this.border,
    this.boxShadow,
    this.useBlur = false,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = customBorderRadius ?? BorderRadius.circular(borderRadius);
    final inner = Container(
      decoration: BoxDecoration(
        color: color ?? AppColors.bgSurface.withValues(alpha: 0.94),
        borderRadius: effectiveRadius,
        border: border ?? Border.all(color: AppColors.borderSubtle),
        boxShadow: boxShadow,
      ),
      child: child,
    );

    if (!useBlur) {
      return ClipRRect(borderRadius: effectiveRadius, child: inner);
    }

    return ClipRRect(
      borderRadius: effectiveRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: inner,
      ),
    );
  }
}
