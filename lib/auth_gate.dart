import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/services/guest_mode_service.dart';
import 'features/auth/presentation/screens/auth_screen.dart';
import 'features/shell/presentation/screens/main_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final guestMode = context.watch<GuestModeService>();

    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = snapshot.data?.session ?? Supabase.instance.client.auth.currentSession;
        if (session != null || guestMode.isGuest) {
          return const MainScreen();
        }
        return const AuthScreen();
      },
    );
  }
}
