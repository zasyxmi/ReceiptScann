import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  final AuthService _authService = AuthService();

  bool _isLoading = false;
  bool _isSuccess = false;

  String? _message;

  int _remainingSeconds = 0;
  Timer? _timer;

  @override
  void dispose() {
    _emailController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  // 30-second cooldown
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

  // Display generic success message
  void _showSuccess() {
    if (!mounted) return;

    setState(() {
      _isSuccess = true;
      _message =
          'If an account exists with this email, '
          'a password reset link will be sent. '
          'Please check your inbox.';
    });

    _startCooldown();
  }

  // Send password reset email
  Future<void> _resetPassword() async {
    if (_isLoading || _remainingSeconds > 0) {
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _message = null;
      _isSuccess = false;
    });

    try {
      await _authService.resetPassword(_emailController.text.trim());

      _showSuccess();
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;

      // Avoid revealing registered email addresses
      if (error.code == 'user-not-found') {
        _showSuccess();
      } else {
        setState(() {
          _isSuccess = false;
          _message = _authService.getErrorMessage(error);
        });
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isSuccess = false;
        _message = 'Unable to send reset link. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        foregroundColor: AppTheme.textPrimary,
      ),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),

              child: Form(
                key: _formKey,

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [
                    // Password reset icon
                    Center(
                      child: Container(
                        width: 110,
                        height: 110,

                        decoration: const BoxDecoration(
                          color: AppTheme.softAccent,
                          shape: BoxShape.circle,
                        ),

                        child: const Icon(
                          Icons.lock_reset_outlined,
                          size: 60,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),

                    const SizedBox(height: 28),

                    const Text(
                      'Forgot Password?',
                      textAlign: TextAlign.center,

                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'Enter your registered email address '
                      'to receive a password reset link.',
                      textAlign: TextAlign.center,

                      style: TextStyle(color: AppTheme.textSecondary),
                    ),

                    const SizedBox(height: 32),

                    // Email label
                    const Text(
                      'Email address',

                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Email input
                    TextFormField(
                      controller: _emailController,

                      keyboardType: TextInputType.emailAddress,

                      enabled: !_isLoading,
                      autocorrect: false,

                      decoration: const InputDecoration(
                        hintText: 'Enter your email',

                        prefixIcon: Icon(Icons.email_outlined),
                      ),

                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your email.';
                        }

                        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(value.trim())) {
                          return 'Please enter a valid email.';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 24),

                    // Success or error message
                    if (_message != null) ...[
                      Container(
                        padding: const EdgeInsets.all(14),

                        decoration: BoxDecoration(
                          color: _isSuccess
                              ? const Color(0xFFF0FDF4)
                              : const Color(0xFFFEF2F2),

                          borderRadius: BorderRadius.circular(12),
                        ),

                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,

                          children: [
                            Icon(
                              _isSuccess
                                  ? Icons.check_circle_outline
                                  : Icons.error_outline,

                              color: _isSuccess
                                  ? AppTheme.success
                                  : AppTheme.error,
                            ),

                            const SizedBox(width: 12),

                            Expanded(
                              child: Text(
                                _message!,

                                style: TextStyle(
                                  fontSize: 13,

                                  color: _isSuccess
                                      ? AppTheme.success
                                      : AppTheme.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),
                    ],

                    // Send reset link button
                    ElevatedButton(
                      onPressed: _isLoading || _remainingSeconds > 0
                          ? null
                          : _resetPassword,

                      child: _isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,

                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _remainingSeconds > 0
                                  ? 'Resend in $_remainingSeconds s'
                                  : 'Send Reset Link',
                            ),
                    ),

                    const SizedBox(height: 16),

                    // Return to login
                    TextButton.icon(
                      onPressed: _isLoading
                          ? null
                          : () {
                              Navigator.of(context).pop();
                            },

                      icon: const Icon(Icons.arrow_back),

                      label: const Text('Back to Login'),
                    ),

                    const SizedBox(height: 32),

                    const Text(
                      'ReceiptScann · ITT632',
                      textAlign: TextAlign.center,

                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
