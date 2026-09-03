import 'package:supabase_flutter/supabase_flutter.dart';
import '../domain/auth_repository.dart';
import 'auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;

  AuthRepositoryImpl(this.remoteDataSource);

  @override
  Future<User?> signUp({required String email, required String password}) async {
    final response = await remoteDataSource.signUpWithEmail(email: email, password: password);
    return response.user;
  }

  @override
  Future<User?> signIn({required String email, required String password}) async {
    final response = await remoteDataSource.signInWithEmail(email: email, password: password);
    return response.user;
  }

  @override
  Future<void> signOut() async {
    await remoteDataSource.signOut();
  }

  @override
  User? get currentUser => remoteDataSource.currentUser;
}