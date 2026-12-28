abstract class AuthEvent {}

class SignInRequested extends AuthEvent {
  final String email;
  final String password;
  SignInRequested({required this.email, required this.password});
}

class SignUpRequested extends AuthEvent {
  final String email;
  final String password;
  SignUpRequested({required this.email, required this.password});
}

class SignOutRequested extends AuthEvent {}

// Алиасы для обратной совместимости
typedef AuthSignInRequested = SignInRequested;
typedef AuthSignUpRequested = SignUpRequested;
typedef AuthSignOutRequested = SignOutRequested;

class AuthOtpRequested extends AuthEvent {
  final String phone;
  AuthOtpRequested(this.phone);
}
