import 'package:flutter/material.dart';
import '../../core/theme/app_tokens.dart';

enum AuthButtonStyle {
  glass,
  solid,
}

/// Accessible >=48dp action button with native ripple feedback and clear disabled state.
class AuthButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final bool isLoading;
  final AuthButtonStyle style;
  final Color? solidColor;
  final Color? solidTextColor;

  const AuthButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.isLoading = false,
    this.style = AuthButtonStyle.glass,
    this.solidColor,
    this.solidTextColor,
  });

  @override
  Widget build(BuildContext context) {
    final bool isEnabled = onPressed != null && !isLoading;
    final bool isSolid = style == AuthButtonStyle.solid;

    final Color bg = isSolid
        ? (solidColor ?? AppColors.emerald)
        : AppColors.bgElevated;
    final Color fg = isSolid
        ? (solidTextColor ?? const Color(0xFF042F2E))
        : AppColors.textPrimary;

    return Semantics(
      button: true,
      enabled: isEnabled,
      child: AnimatedOpacity(
        duration: AppDurations.fast,
        opacity: isEnabled ? 1.0 : 0.55,
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadius.md),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: isEnabled ? onPressed : null,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Container(
              constraints: const BoxConstraints(minHeight: AppSizes.touchTarget + 2),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: isSolid ? null : Border.all(color: AppColors.borderStrong),
              ),
              child: Center(
                child: isLoading
                    ? SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          valueColor: AlwaysStoppedAnimation<Color>(fg),
                        ),
                      )
                    : DefaultTextStyle.merge(
                        style: TextStyle(
                          fontFamily: 'Outfit',
                          color: fg,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                        child: IconTheme.merge(
                          data: IconThemeData(color: fg, size: AppSizes.iconMd),
                          child: child,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
