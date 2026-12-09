import '../receipt/receipt_scanner_screen.dart';
import '../receipt/receipt_details_screen.dart';
import 'dashboard_home.dart';
import 'expense_analytics_screen.dart';
import '../receipt/add_manual_receipt_screen.dart';
import '../receipt/receipt_history_screen.dart';
import '../../models/receipt_save_result.dart';

import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final AuthService _authService = AuthService();

  int _selectedIndex = 0;
  bool _isLoggingOut = false;
  int _receiptRefreshVersion = 0;
  int _expenseRefreshVersion = 0;
  bool _scannerOpen = false, _detailsOpen = false;

  String get _userName => _authService.currentUser?.displayName ?? 'User';

  String get _userEmail => _authService.currentUser?.email ?? '';

  // Logout
  Future<void> _logout() async {
    if (_isLoggingOut) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Sign Out',
              style: TextStyle(color: AppTheme.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isLoggingOut = true;
    });

    try {
      await _authService.logout();
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to sign out. Try again.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoggingOut = false;
        });
      }
    }
  }

  void _invalidateReceipts({bool refreshHistory = true}) {
    if (!mounted) return;
    setState(() {
      _expenseRefreshVersion++;
      if (refreshHistory) _receiptRefreshVersion++;
    });
  }

  bool _manualOpen = false;
  Future<void> _openManualReceipt() async {
    if (_manualOpen || _scannerOpen || _detailsOpen) return;
    _manualOpen = true;
    try {
      final result = await Navigator.of(context).push<ReceiptCompletion>(
        MaterialPageRoute(builder: (_) => const AddManualReceiptScreen()),
      );
      if (!mounted || result == null) return;
      _invalidateReceipts();
      setState(() {
        if (result.action == ReceiptCompletionAction.history) {
          _selectedIndex = 1;
        }
        if (result.action == ReceiptCompletionAction.dashboard) {
          _selectedIndex = 0;
        }
      });
    } finally {
      _manualOpen = false;
    }
  }

  Future<void> _openReceiptScanner() async {
    if (_scannerOpen || _manualOpen || _detailsOpen) return;
    _scannerOpen = true;
    try {
      final saved = await Navigator.of(context).push<ReceiptSaveResult>(
        MaterialPageRoute(builder: (_) => const ReceiptScannerScreen()),
      );
      if (!mounted || saved == null) return;
      _invalidateReceipts();
    } finally {
      _scannerOpen = false;
    }
  }

  Future<void> _openRecent(String id) async {
    if (_detailsOpen || _scannerOpen || _manualOpen) return;
    _detailsOpen = true;
    try {
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => ReceiptDetailsScreen(receiptId: id)),
      );
      if (mounted && changed == true) {
        _invalidateReceipts();
      }
    } finally {
      _detailsOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            _buildHome(),
            ReceiptHistoryScreen(
              active: _selectedIndex == 1,
              refreshVersion: _receiptRefreshVersion,
              onScanReceipt: _openReceiptScanner,
              onReceiptsChanged: () {
                _invalidateReceipts(refreshHistory: false);
              },
            ),
            ExpenseAnalyticsScreen(
              active: _selectedIndex == 2,
              refreshVersion: _expenseRefreshVersion,
              onReceipt: _openRecent,
            ),
            _buildProfile(),
          ],
        ),
      ),

      // Bottom Navigation
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        backgroundColor: Colors.white,
        indicatorColor: AppTheme.peach,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppTheme.primary),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long, color: AppTheme.primary),
            label: 'Receipts',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart, color: AppTheme.primary),
            label: 'Analytics',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: AppTheme.primary),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildHome() => DashboardHome(
    userName: _userName,
    onLogout: _logout,
    loggingOut: _isLoggingOut,
    active: _selectedIndex == 0,
    refreshVersion: _expenseRefreshVersion,
    onScan: _openReceiptScanner,
    onManual: _openManualReceipt,
    onReceipt: _openRecent,
    onViewAll: () => setState(() => _selectedIndex = 1),
  );

  // User Profile
  Widget _buildProfile() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 20),

          const Text(
            'My Profile',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 32),

          const Center(
            child: CircleAvatar(
              radius: 50,
              backgroundColor: AppTheme.softAccent,
              child: Icon(
                Icons.person_outline,
                size: 60,
                color: AppTheme.primary,
              ),
            ),
          ),

          const SizedBox(height: 20),

          Text(
            _userName,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 8),

          Text(_userEmail, textAlign: TextAlign.center),

          const SizedBox(height: 30),

          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Full Name'),
                  subtitle: Text(_userName),
                ),

                const Divider(height: 1),

                ListTile(
                  leading: const Icon(Icons.email_outlined),
                  title: const Text('Email Address'),
                  subtitle: Text(_userEmail),
                ),

                const Divider(height: 1),

                ListTile(
                  leading: const Icon(Icons.verified_user_outlined),
                  title: const Text('Email Status'),
                  subtitle: Text(
                    _authService.currentUser?.emailVerified == true
                        ? 'Verified'
                        : 'Not verified',
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          OutlinedButton.icon(
            onPressed: _isLoggingOut ? null : _logout,
            icon: const Icon(Icons.logout, color: AppTheme.error),
            label: const Text(
              'Sign Out',
              style: TextStyle(color: AppTheme.error),
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'ReceiptScann v1.0.1\nITT632 Group Project',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}
