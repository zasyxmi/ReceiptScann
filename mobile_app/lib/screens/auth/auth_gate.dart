
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'splash_screen.dart';
import 'login_screen.dart';
import 'verify_email_screen.dart';

import '../user/dashboard_screen.dart';
import '../../services/user_service.dart';
import '../../services/auth_service.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.userChanges(),

      builder: (context, snapshot) {

        // Wait for Firebase authentication
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const SplashScreen();
        }

        // Handle authentication errors
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(
              child: Text(
                'Unable to check authentication status.',
              ),
            ),
          );
        }

        final user = snapshot.data;

        // User not logged in
        if (user == null) {
          return const LoginScreen();
        }

        // Email not verified
        if (!user.emailVerified) {
          return const VerifyEmailScreen();
        }

        // Check user profile
        return ProfileGate(
          key: ValueKey(user.uid),
          user: user,
        );
      },
    );
  }
}

class ProfileGate extends StatefulWidget {
  final User user;

  const ProfileGate({
    super.key,
    required this.user,
  });

  @override
  State<ProfileGate> createState() =>
      _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {

  late Future<void> _profileSetup;

  @override
  void initState() {
    super.initState();
    _profileSetup = _ensureProfile();
  }

  // Ensure user profile exists in Firestore
  Future<void> _ensureProfile() async {
    await UserService().createProfile(
      fullName:
          widget.user.displayName ?? 'ReceiptScann User',
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _profileSetup,

      builder: (context, snapshot) {

        // Loading profile
        if (snapshot.connectionState !=
            ConnectionState.done) {
          return const SplashScreen();
        }

        // Backend connection error
        if (snapshot.hasError) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),

                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    children: [
                      const Icon(
                        Icons.cloud_off_outlined,
                        size: 70,
                      ),

                      const SizedBox(height: 20),

                      const Text(
                        'Unable to connect to ReceiptScann.',
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 20),

                      ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _profileSetup =
                                _ensureProfile();
                          });
                        },
                        child: const Text('Retry'),
                      ),

                      TextButton(
                        onPressed: () async {
                          try {
                            await AuthService().logout();
                          } catch (_) {
                            if (!context.mounted) return;

                            ScaffoldMessenger.of(context)
                                .showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Unable to complete sign out.',
                                ),
                              ),
                            );
                          }
                        },
                        child: const Text('Back to Login'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        // Profile ready
        return const DashboardScreen();
      },
    );
  }
}
