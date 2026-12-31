import 'package:flutter/material.dart';
import '../events/auth_event.dart';

@immutable
class AuthState {
  final bool isLoading;
  final String? errorMessage;
  final String? infoMessage;
  final AuthSignInType? signInType;
  final bool authSucceeded;

  const AuthState({
    this.isLoading = false,
    this.errorMessage,
    this.infoMessage,
    this.signInType,
    this.authSucceeded = false,
  });

  AuthState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
    AuthSignInType? signInType,
    bool clearSignInType = false,
    bool? authSucceeded,
  }) {
    return AuthState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
      signInType: clearSignInType ? null : (signInType ?? this.signInType),
      authSucceeded: authSucceeded ?? false,
    );
  }
}
