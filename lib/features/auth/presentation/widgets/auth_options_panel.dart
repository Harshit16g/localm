import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:localm/core/theme/app_tokens.dart';
import 'package:localm/features/auth/presentation/screens/login_screen.dart';
import 'package:localm/features/auth/presentation/screens/signup_screen.dart';
import 'package:localm/shared/widgets/auth_button.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/events/auth_event.dart';
import '../bloc/states/auth_state.dart';

class AuthOptionsPanel extends StatelessWidget {
  const AuthOptionsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.bgSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl + 4)),
          border: Border(top: BorderSide(color: AppColors.borderSubtle)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.lg,
            ),
            child: BlocBuilder<AuthBloc, AuthState>(
              builder: (context, state) {
                return ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AuthButton(
                        onPressed: () => context
                            .read<AuthBloc>()
                            .add(AuthSignInEvent(AuthSignInType.google)),
                        isLoading: state.isLoading && state.signInType == AuthSignInType.google,
                        style: AuthButtonStyle.solid,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.login_rounded),
                            SizedBox(width: AppSpacing.sm),
                            Text('Continue with Google'),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AuthButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const SignUpScreen()),
                        ),
                        child: const Text('Create Account'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AuthButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                        ),
                        child: const Text('Log in with Email'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
