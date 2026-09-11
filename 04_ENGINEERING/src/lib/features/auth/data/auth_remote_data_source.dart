import 'package:supabase_flutter/supabase_flutter.dart';

abstract class AuthRemoteDataSource {
  Future<AuthResponse> signUpWithEmail(
      {required String email, required String password});
  Future<AuthResponse> signInWithEmail(
      {required String email, required String password});
  Future<void> signOut();
  User? get currentUser;
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final SupabaseClient supabaseClient;

  AuthRemoteDataSourceImpl(this.supabaseClient);

  @override
  Future<AuthResponse> signUpWithEmail(
      {required String email, required String password}) async {
    return await supabaseClient.auth.signUp(email: email, password: password);
  }

  @override
  Future<AuthResponse> signInWithEmail(
      {required String email, required String password}) async {
    return await supabaseClient.auth
        .signInWithPassword(email: email, password: password);
  }

  @override
  Future<void> signOut() async {
    await supabaseClient.auth.signOut();
  }

  @override
  User? get currentUser => supabaseClient.auth.currentUser;
}
