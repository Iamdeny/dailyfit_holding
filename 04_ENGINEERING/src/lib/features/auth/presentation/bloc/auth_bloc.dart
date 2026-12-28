import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/auth_repository_impl.dart';
import '../../domain/auth_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository authRepository;

  AuthBloc(this.authRepository) : super(AuthInitial()) {
    on<SignInRequested>(_onSignIn);
    on<SignUpRequested>(_onSignUp);
    on<SignOutRequested>(_onSignOut);
    on<AuthOtpRequested>(_onOtpRequested);
  }

  Future<void> _onOtpRequested(
      AuthOtpRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final devCode =
          await (authRepository as AuthRepositoryImpl).requestOtp(event.phone);
      emit(AuthOtpSent(phone: event.phone, devCode: devCode));
    } catch (e) {
      emit(AuthFailure(e.toString().replaceAll('Exception: ', '')));
    }
  }

  Future<void> _onSignIn(SignInRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final user = await authRepository.signIn(
          email: event.email, password: event.password);
      if (user != null) {
        emit(Authenticated(user));
      } else {
        emit(AuthFailure('Неверный код подтверждения'));
      }
    } catch (e) {
      emit(AuthFailure(e.toString().replaceAll('Exception: ', '')));
    }
  }

  Future<void> _onSignUp(SignUpRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final user = await authRepository.signUp(
          email: event.email, password: event.password);
      if (user != null) {
        emit(Authenticated(user));
      } else {
        emit(AuthFailure('Ошибка при регистрации'));
      }
    } catch (e) {
      emit(AuthFailure(e.toString().replaceAll('Exception: ', '')));
    }
  }

  Future<void> _onSignOut(
      SignOutRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    await authRepository.signOut();
    emit(Unauthenticated());
  }
}
