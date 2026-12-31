import 'package:flutter/material.dart';
import '../../core/theme/app_tokens.dart';

class PrimaryButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String text;
  final bool isLoading;

  const PrimaryButton({
    super.key,
    required this.onPressed,
    required this.text,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.emerald,
        foregroundColor: const Color(0xFF042F2E),
        minimumSize: const Size.fromHeight(AppSizes.touchTarget),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      child: isLoading
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF042F2E)),
              ),
            )
          : Text(
              text,
              style: const TextStyle(
                fontFamily: 'Outfit',
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}
