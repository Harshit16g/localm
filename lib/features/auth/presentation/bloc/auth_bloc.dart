import 'dart:async';
import 'package:bloc/bloc.dart';
import '../../domain/repositories/auth_repository.dart';
import 'events/auth_event.dart';
import 'states/auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepository;

  AuthBloc(this._authRepository) : super(const AuthState()) {
    on<AuthSignInEvent>(_onSignIn);
    on<AuthSignUpRequested>(_onSignUpRequested);
    on<AuthLoginRequested>(_onLoginRequested);
  }

  String _cleanError(Object error) {
    final msg = error.toString();
    return msg.startsWith('Exception: ') ? msg.substring(11) : msg;
  }

  FutureOr<void> _onSignIn(AuthSignInEvent event, Emitter<AuthState> emit) async {
    emit(state.copyWith(
      isLoading: true,
      clearError: true,
      clearInfo: true,
      signInType: event.type,
    ));
    try {
      if (event.type == AuthSignInType.google) {
        final response = await _authRepository.signInWithGoogle();
        if (response.user == null) {
          emit(state.copyWith(
            isLoading: false,
            errorMessage: 'Sign in failed. Please try again.',
            clearSignInType: true,
          ));
        } else {
          emit(state.copyWith(
            isLoading: false,
            clearSignInType: true,
            authSucceeded: response.session != null,
          ));
        }
      }
    } catch (e) {
      emit(state.copyWith(
        isLoading: false,
        errorMessage: _cleanError(e),
        clearSignInType: true,
      ));
    }
  }

  FutureOr<void> _onSignUpRequested(AuthSignUpRequested event, Emitter<AuthState> emit) async {
    emit(state.copyWith(
      isLoading: true,
      clearError: true,
      clearInfo: true,
      signInType: AuthSignInType.email,
    ));
    try {
      final response = await _authRepository.signUp(
        email: event.email,
        password: event.password,
      );
      final hasSession = response.session != null;
      emit(state.copyWith(
        isLoading: false,
        clearSignInType: true,
        authSucceeded: hasSession,
        infoMessage: hasSession
            ? null
            : 'Account created! Check your inbox to confirm your email, then log in.',
      ));
    } catch (e) {
      emit(state.copyWith(
        isLoading: false,
        errorMessage: _cleanError(e),
        clearSignInType: true,
      ));
    }
  }

  FutureOr<void> _onLoginRequested(AuthLoginRequested event, Emitter<AuthState> emit) async {
    emit(state.copyWith(
      isLoading: true,
      clearError: true,
      clearInfo: true,
      signInType: AuthSignInType.email,
    ));
    try {
      final response = await _authRepository.signInWithEmail(
        email: event.email,
        password: event.password,
      );
      if (response.user == null) {
        emit(state.copyWith(
          isLoading: false,
          errorMessage: 'Login failed. Please check your credentials.',
          clearSignInType: true,
        ));
      } else {
        emit(state.copyWith(
          isLoading: false,
          clearSignInType: true,
          authSucceeded: response.session != null,
        ));
      }
    } catch (e) {
      emit(state.copyWith(
        isLoading: false,
        errorMessage: _cleanError(e),
        clearSignInType: true,
      ));
    }
  }
}
