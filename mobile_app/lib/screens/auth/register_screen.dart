import '../../widgets/receiptscan_logo.dart';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../services/auth_service.dart';
import '../../services/user_service.dart';
import '../../theme/app_theme.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() =>
      _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  final AuthService _authService = AuthService();
  final UserService _userService = UserService();

  bool _isLoading = false;
  bool _accountCreated = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  // Register new account
  Future<void> _register() async {
    if (_isLoading) return;

    if (!_accountCreated &&
        !_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Create Firebase Authentication account
      if (!_accountCreated) {
        await _authService.register(
          fullName: _nameController.text,
          email: _emailController.text,
          password: _passwordController.text,
        );

        _accountCreated = true;
      }

      // Save profile through Express REST API
      await _userService.createProfile(
        fullName: _nameController.text,
      );

      // Send verification email
      await _authService.sendEmailVerification();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account created successfully. '
            'Please verify your email.',
          ),
        ),
      );

      // Return to AuthGate
      Navigator.of(context).pop();

    } on FirebaseAuthException catch (error) {
      if (!mounted) return;

      if (_authService.currentUser != null) {
        _accountCreated = true;
      }

      setState(() {
        _errorMessage =
            _authService.getErrorMessage(error);
      });

    } catch (error) {
      if (!mounted) return;

      if (_authService.currentUser != null) {
        _accountCreated = true;
      }

      setState(() {
        _errorMessage = _accountCreated
            ? 'Account created, but setup is incomplete. '
              'Check your connection and tap Retry Setup.'
            : 'Registration failed. Please try again.';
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
    return PopScope(
      canPop: !_isLoading && !_accountCreated,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: AppTheme.background,
          foregroundColor: AppTheme.textPrimary,
          automaticallyImplyLeading:
              !_isLoading && !_accountCreated,
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 450,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [

                      // Application logo
                      const Center(child: ReceiptScanLogo(size: 72)),

                      const SizedBox(height: 16),

                      const Text(
                        'ReceiptScann',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
                      ),

                      const SizedBox(height: 6),

                      const Text(
                        'Scan. Track. Manage.',
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 30),

                      const Text(
                        'Create Account',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        'Start managing your receipts '
                        'and expenses.',
                      ),

                      const SizedBox(height: 24),

                      // Full name
                      const Text(
                        'Full name',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 8),

                      TextFormField(
                        controller: _nameController,
                        enabled:
                            !_isLoading && !_accountCreated,
                        textCapitalization:
                            TextCapitalization.words,
                        decoration: const InputDecoration(
                          hintText: 'Enter your full name',
                          prefixIcon: Icon(
                            Icons.person_outline,
                          ),
                        ),
                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty) {
                            return 'Please enter your name.';
                          }

                          if (value.trim().length < 2 ||
                              value.trim().length > 100) {
                            return 'Name must contain '
                                '2–100 characters.';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 18),

                      // Email address
                      const Text(
                        'Email address',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 8),

                      TextFormField(
                        controller: _emailController,
                        enabled:
                            !_isLoading && !_accountCreated,
                        keyboardType:
                            TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          hintText: 'Enter your email',
                          prefixIcon: Icon(
                            Icons.email_outlined,
                          ),
                        ),
                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty) {
                            return 'Please enter your email.';
                          }

                          if (!RegExp(
                            r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                          ).hasMatch(value.trim())) {
                            return 'Please enter a valid email.';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 18),

                      // Password
                      const Text(
                        'Password',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 8),

                      TextFormField(
                        controller: _passwordController,
                        enabled:
                            !_isLoading && !_accountCreated,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          hintText: 'Create a password',
                          prefixIcon: const Icon(
                            Icons.lock_outline,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            onPressed: () {
                              setState(() {
                                _obscurePassword =
                                    !_obscurePassword;
                              });
                            },
                          ),
                        ),
                        validator: (value) {
                          if (value == null ||
                              value.isEmpty) {
                            return 'Please enter a password.';
                          }

                          if (value.length < 8) {
                            return 'Use at least 8 characters.';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 18),

                      // Confirm password
                      const Text(
                        'Confirm password',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 8),

                      TextFormField(
                        controller: _confirmController,
                        enabled:
                            !_isLoading && !_accountCreated,
                        obscureText:
                            _obscureConfirmPassword,
                        decoration: InputDecoration(
                          hintText: 'Confirm your password',
                          prefixIcon: const Icon(
                            Icons.lock_outline,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirmPassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            onPressed: () {
                              setState(() {
                                _obscureConfirmPassword =
                                    !_obscureConfirmPassword;
                              });
                            },
                          ),
                        ),
                        validator: (value) {
                          if (value == null ||
                              value.isEmpty) {
                            return 'Please confirm your password.';
                          }

                          if (value !=
                              _passwordController.text) {
                            return 'Passwords do not match.';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 10),

                      const Text(
                        'Password must contain at least '
                        '8 characters.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Error message
                      if (_errorMessage != null) ...[
                        Container(
                          padding:
                              const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius:
                                BorderRadius.circular(10),
                            border: Border.all(
                              color:
                                  const Color(0xFFFECACA),
                            ),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: AppTheme.error,
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),
                      ],

                      // Register button
                      ElevatedButton(
                        onPressed: _isLoading
                            ? null
                            : _register,
                        child: _isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                _accountCreated
                                    ? 'Retry Setup'
                                    : 'Create Account',
                              ),
                      ),

                      const SizedBox(height: 16),

                      // Return to login
                      if (!_accountCreated)
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment:
                              WrapCrossAlignment.center,
                          children: [
                            const Text(
                              'Already have an account?',
                            ),
                            TextButton(
                              onPressed: _isLoading
                                  ? null
                                  : () {
                                      Navigator.of(context)
                                          .pop();
                                    },
                              child: const Text('Sign In'),
                            ),
                          ],
                        ),

                      const SizedBox(height: 16),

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
      ),
    );
  }
}
