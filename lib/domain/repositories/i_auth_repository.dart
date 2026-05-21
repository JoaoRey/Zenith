import '../entities/app_user.dart';

/// Contract for authentication operations.
abstract class IAuthRepository {
  /// Stream of the currently authenticated user (null when signed out).
  Stream<AppUser?> get authStateChanges;

  /// The currently signed-in user, or null.
  AppUser? get currentUser;

  /// Create a new account with email, password and display name.
  Future<AppUser> register({
    required String email,
    required String password,
    required String displayName,
  });

  /// Sign in with email and password.
  Future<AppUser> signIn({
    required String email,
    required String password,
  });

  /// Sign out the current user.
  Future<void> signOut();

  /// Send a password-reset email.
  Future<void> sendPasswordResetEmail(String email);

  /// Sign in using a Google account.
  Future<AppUser?> signInWithGoogle();
}
