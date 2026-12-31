import 'package:flutter/material.dart';
import '../widgets/auth_options_panel.dart';

/// Lightweight auth entry screen using static branding artwork instead of a
/// looping MP4 decoder, eliminating unnecessary decoder RAM and battery drain.
class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0C),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.35),
                radius: 1.1,
                colors: [
                  const Color(0xFF10B981).withValues(alpha: 0.14),
                  const Color(0xFFF59E0B).withValues(alpha: 0.06),
                  const Color(0xFF0A0A0C),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: const Alignment(0, -0.45),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.asset(
                      'assets/images/locallm-logo.png',
                      width: 112,
                      height: 112,
                      cacheWidth: 336,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'LocaLLM',
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Fast Offline-First AI for Farmers & Local Commerce',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: Colors.white54,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const AuthOptionsPanel(),
        ],
      ),
    );
  }
}
