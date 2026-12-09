import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final AuthService _authService = AuthService();

  bool _isLoading = false;
  int _remainingSeconds = 0;

  Timer? _timer;
  String? _message;
  bool _isError = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // Resend cooldown
  void _startCooldown() {
    _timer?.cancel();

    setState(() {
      _remainingSeconds = 30;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        _remainingSeconds--;
      });

      if (_remainingSeconds <= 0) {
        timer.cancel();
      }
    });
  }

  // Display status message
  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    setState(() {
      _message = message;
      _isError = isError;
    });
  }

  // Check email verification
  Future<void> _checkVerification() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      _message = null;
    });

    try {
      final verified = await _authService.checkEmailVerified();

      if (verified) {
        await _authService.getIdToken(forceRefresh: true);

        // AuthGate automatically opens Dashboard.
      } else {
        _showMessage(
          'Your email is not verified yet. '
          'Please check your inbox.',
          isError: true,
        );
      }
    } on FirebaseAuthException catch (error) {
      _showMessage(_authService.getErrorMessage(error), isError: true);
    } catch (error) {
      _showMessage('Unable to check verification. Try again.', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Resend verification email
  Future<void> _resendEmail() async {
    if (_isLoading || _remainingSeconds > 0) {
      return;
    }

    setState(() {
      _isLoading = true;
      _message = null;
    });

    try {
      await _authService.sendEmailVerification();

      if (!mounted) return;

      _showMessage('Verification email sent successfully.');

      _startCooldown();
    } on FirebaseAuthException catch (error) {
      _showMessage(_authService.getErrorMessage(error), isError: true);
    } catch (error) {
      _showMessage('Unable to resend email. Try again.', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Logout and return to login
  Future<void> _logout() async {
    try {
      await _authService.logout();
    } catch (error) {
      _showMessage('Unable to sign out. Please try again.', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _authService.currentUser;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Email icon
                  Center(
                    child: Container(
                      width: 110,
                      height: 110,
                      decoration: const BoxDecoration(
                        color: AppTheme.softAccent,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.mark_email_read_outlined,
                        color: AppTheme.primary,
                        size: 60,
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  const Text(
                    'Verify Your Email',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    "We've sent a verification link "
                    "to your email address.",
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 12),

                  Text(
                    user?.email ?? '',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Instructions
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _buildInstruction(
                            Icons.mail_outline,
                            'Open your email inbox.',
                          ),

                          const Divider(height: 24),

                          _buildInstruction(
                            Icons.link,
                            'Click the verification link.',
                          ),

                          const Divider(height: 24),

                          _buildInstruction(
                            Icons.check_circle_outline,
                            'Return here and confirm.',
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    "Can't find the email? "
                    "Check your spam or junk folder.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Success or error message
                  if (_message != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _isError
                            ? const Color(0xFFFEF2F2)
                            : const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _message!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _isError ? AppTheme.error : AppTheme.success,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),
                  ],

                  // Check verification button
                  ElevatedButton(
                    onPressed: _isLoading ? null : _checkVerification,
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text("I've Verified My Email"),
                  ),

                  const SizedBox(height: 12),

                  // Resend email button
                  OutlinedButton(
                    onPressed: _isLoading || _remainingSeconds > 0
                        ? null
                        : _resendEmail,
                    child: Text(
                      _remainingSeconds > 0
                          ? 'Resend in $_remainingSeconds s'
                          : 'Resend Verification Email',
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Back to login
                  TextButton.icon(
                    onPressed: _isLoading ? null : _logout,
                    icon: const Icon(Icons.logout),
                    label: const Text('Back to Login'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInstruction(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.primary),

        const SizedBox(width: 12),

        Expanded(child: Text(text)),
      ],
    );
  }
}
