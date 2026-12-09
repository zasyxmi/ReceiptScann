
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;


static final GoogleSignIn _googleSignIn =
    GoogleSignIn.instance;

static Future<void>? _googleInitialization;

static Future<void> initializeGoogleSignIn() {
  return _googleInitialization ??=
      _googleSignIn.initialize(
        serverClientId: '269411945269-ol4t1sg5fmji9h00ql4opjj91ik7gonl.apps.googleusercontent.com',
      );
}

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Monitor authentication state
  Stream<User?> get authStateChanges =>
      _auth.authStateChanges();

  // Register new user
  Future<UserCredential> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final credential =
        await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    await credential.user?.updateDisplayName(
      fullName.trim(),
    );

    return credential;
  }

  // Login using email and password
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    return await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  // Send email verification
  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;

    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  // Check email verification status
  Future<bool> checkEmailVerified() async {
    await _auth.currentUser?.reload();

    return _auth.currentUser?.emailVerified ?? false;
  }

  // Reset password
  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(
      email: email.trim(),
    );
  }

  // Get Firebase ID token for backend API
  Future<String?> getIdToken({
    bool forceRefresh = false,
  }) async {
    return await _auth.currentUser?.getIdToken(
      forceRefresh,
    );
  }

// Login using Google account
Future<UserCredential> loginWithGoogle() async {
  await initializeGoogleSignIn();

  final GoogleSignInAccount googleUser =
      await _googleSignIn.authenticate();

  final GoogleSignInAuthentication googleAuth =
      googleUser.authentication;

  final idToken = googleAuth.idToken;

  if (idToken == null) {
    throw FirebaseAuthException(
      code: 'google-sign-in-failed',
      message: 'Google authentication token not found.',
    );
  }

  final credential = GoogleAuthProvider.credential(
    idToken: idToken,
  );

  return await _auth.signInWithCredential(
    credential,
  );
}

  // Logout
 Future<void> logout() async {
  try {
    await initializeGoogleSignIn();
    await _googleSignIn.signOut();
  } finally {
    await _auth.signOut();
  }
}

  // Authentication error messages
  String getErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';

      case 'email-already-in-use':
        return 'This email is already registered.';

      case 'weak-password':
        return 'Please use a stronger password.';

      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password.';

      case 'user-disabled':
        return 'Your account has been suspended.';

      case 'network-request-failed':
        return 'Please check your internet connection.';

      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';

      case 'operation-not-allowed':
        return 'This sign-in method is not enabled.';

      default:
        return 'Authentication failed. Please try again.';
    }
  }
}
