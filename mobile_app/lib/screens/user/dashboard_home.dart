import '../../theme/app_theme.dart';

import 'dart:async';

import '../../widgets/receipt_category_icon.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/expense_summary_model.dart';
import '../../services/expense_service.dart';
import '../../exceptions/receipt_api_exception.dart';

class DashboardHome extends StatefulWidget {
  const DashboardHome({
    super.key,
    required this.userName,
    required this.onLogout,
    required this.onScan,
    required this.onManual,
    required this.onViewAll,
    required this.onReceipt,
    this.loggingOut = false,
    this.active = true,
    this.refreshVersion = 0,
    this.serviceFactory,
  });
  final String userName;
  final VoidCallback onLogout, onScan, onManual, onViewAll;
  final ValueChanged<String> onReceipt;
  final bool loggingOut, active;
  final int refreshVersion;
  final ExpenseService Function()? serviceFactory;
  @override
  State<DashboardHome> createState() => _DashboardHomeState();
}

class _DashboardHomeState extends State<DashboardHome> {
  late ExpenseService _service;
  StreamSubscription<String?>? _session;
  String? _owner, _error;
  ExpenseSummary? _summary;
  bool _loading = false;
  int _generation = 0, _attemptedVersion = -1;
  ExpenseService _newService() =>
      widget.serviceFactory?.call() ?? ExpenseService();
  @override
  void initState() {
    super.initState();
    _service = _newService();
    _owner = _service.currentUserId;
    _session = _service.userChanges.listen(
      _sessionChanged,
      onError: (Object error) => _clear(),
    );
    _load();
  }

  void _clear() {
    if (!mounted) return;
    _generation++;
    _service.dispose();
    setState(() {
      _summary = null;
      _loading = false;
      _error = 'Session unavailable. Please sign in again.';
    });
  }

  void _sessionChanged(String? uid) {
    if (!mounted || uid == _owner) return;
    _generation++;
    _service.dispose();
    _service = _newService();
    setState(() {
      _owner = uid;
      _summary = null;
      _error = null;
      _loading = false;
      _attemptedVersion = -1;
    });
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant DashboardHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && widget.refreshVersion > _attemptedVersion) _load();
  }

  Future<void> _load() async {
    if (!mounted || _loading) return;
    if (_service.currentUserId != _owner) {
      _sessionChanged(_service.currentUserId);
      return;
    }
    _attemptedVersion = widget.refreshVersion;
    if (_owner == null) {
      setState(() {
        _summary = null;
        _error = 'Please sign in again.';
      });
      return;
    }
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await _service.getExpenseSummary();
      if (!mounted || generation != _generation) return;
      if (_service.currentUserId != _owner) {
        _sessionChanged(_service.currentUserId);
        return;
      }
      setState(() => _summary = summary);
    } on ReceiptApiException catch (error) {
      if (!mounted || generation != _generation) return;
      if (_service.currentUserId != _owner) {
        _sessionChanged(_service.currentUserId);
        return;
      }
      setState(() {
        _error = error.message;
        if (error.kind == ReceiptErrorKind.authentication ||
            error.kind == ReceiptErrorKind.authorization) {
          _summary = null;
        }
      });
    } catch (_) {
      if (mounted && generation == _generation) {
        if (_service.currentUserId != _owner) {
          _sessionChanged(_service.currentUserId);
          return;
        }
        setState(
          () => _error = 'Unable to load expense summary. Please retry.',
        );
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
        if (widget.active && widget.refreshVersion > _attemptedVersion) _load();
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    _session?.cancel();
    _service.dispose();
    super.dispose();
  }

  String _money(double value) => NumberFormat.currency(
    locale: 'en_MY',
    symbol: 'RM ',
    decimalDigits: 2,
  ).format(value);
  Widget _number(String value, {double size = 28}) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(
      value,
      style: TextStyle(
        color: AppTheme.primary,
        fontSize: size,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
  Widget _stat(
    IconData icon,
    String label,
    String value, {
    Color accent = AppTheme.peach,
  }) => Card(
    color: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: AppTheme.border),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .38),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: AppTheme.primary, size: 20),
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Text(
              label,
              style: const TextStyle(color: AppTheme.secondary),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: _number(value),
            ),
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: Theme.of(context).colorScheme
            .copyWith(primary: AppTheme.secondary, onPrimary: Colors.white),
        cardTheme: Theme.of(context).cardTheme.copyWith(
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppTheme.border),
          ),
        ),
      ),
      child: ColoredBox(
        color: AppTheme.background,
        child: RefreshIndicator(
          color: AppTheme.secondary,
          onRefresh: _load,
          child: SingleChildScrollView(
            key: const PageStorageKey('dashboard-home'),
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppTheme.primary, AppTheme.secondary],
                    ),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.document_scanner_outlined,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'ReceiptScann',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Sign out',
                            onPressed: widget.loggingOut
                                ? null
                                : widget.onLogout,
                            icon: const Icon(Icons.logout, color: Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Welcome back,',
                        style: TextStyle(color: Colors.white70),
                      ),
                      Text(
                        widget.userName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Material(
                        key: const Key('home-primary-scan'),
                        color: AppTheme.peach,
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          onTap: widget.onScan,
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: .40),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(
                                    Icons.document_scanner_outlined,
                                    color: AppTheme.primary,
                                    size: 32,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Scan Receipt',
                                        style: TextStyle(
                                          color: AppTheme.primary,
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Take a photo or choose an image',
                                        style: TextStyle(
                                          color: AppTheme.secondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right,
                                  color: AppTheme.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      TextButton.icon(
                        onPressed: widget.onManual,
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.coral,
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.add_circle_outline),
                        label: const Text('Add Manually'),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        color: AppTheme.warmSurface,
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Monthly Expenses',
                                style: TextStyle(
                                  color: AppTheme.secondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (summary != null) ...[
                                const SizedBox(height: 12),
                                _number(
                                  _money(summary.monthlyExpenses),
                                  size: 32,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  DateFormat('MMMM yyyy').format(
                                    DateTime.parse('${summary.month}-01'),
                                  ),
                                ),
                              ] else if (_loading)
                                const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      semanticsLabel: 'Loading expenses',
                                    ),
                                  ),
                                ),
                              if (summary == null && !_loading)
                                const Text('Summary unavailable'),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_loading && summary != null)
                        const LinearProgressIndicator(),
                      if (_error != null)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(_error!),
                                if (summary != null)
                                  const Text(
                                    'Showing previously loaded information. These values may be outdated.',
                                  ),
                                TextButton(
                                  onPressed: _loading ? null : _load,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (summary != null) ...[
                        Text(
                          'Expense Summary',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: AppTheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 12),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _stat(
                                  Icons.receipt_long_outlined,
                                  'Total Receipts (All Time)',
                                  '${summary.totalReceipts}',
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _stat(
                                  Icons.calendar_month_outlined,
                                  'Monthly Receipts',
                                  '${summary.monthlyReceipts}',
                                  accent: AppTheme.coral,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _stat(
                                  Icons.calculate_outlined,
                                  'Average per Receipt (This Month)',
                                  _money(summary.averageExpense),
                                  accent: AppTheme.coral,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _stat(
                                  Icons.account_balance_wallet_outlined,
                                  'All-time Expenses',
                                  _money(summary.totalExpenses),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Recent Receipts',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    color: AppTheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          TextButton(
                            onPressed: widget.onViewAll,
                            child: const Text('View All'),
                          ),
                        ],
                      ),
                      const Text(
                        'Latest records across all months',
                        style: TextStyle(color: AppTheme.secondary),
                      ),
                      const SizedBox(height: 8),
                      if (summary != null && summary.recentReceipts.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 60,
                                  color: AppTheme.secondary,
                                ),
                                const Text('No receipts yet'),
                                const Text(
                                  'Record your first expense to get started.',
                                ),
                                TextButton(
                                  onPressed: widget.onManual,
                                  child: const Text('Add Manually'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      for (final receipt
                          in summary?.recentReceipts ??
                              <RecentReceiptSummary>[])
                        Card(
                          child: InkWell(
                            onTap: () => widget.onReceipt(receipt.id),
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    receipt.merchantName,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Icon(
                                        receiptCategoryIcon(receipt.category),
                                        color: AppTheme.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(child: Text(receipt.category)),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  _number(
                                    _money(receipt.totalAmount),
                                    size: 20,
                                  ),
                                  Text(
                                    '${DateFormat('dd MMM yyyy').format(DateTime.parse(receipt.receiptDate))} \u00b7 ${receipt.source == 'scan' ? 'Scanned' : 'Manual'}',
                                  ),
                                  const Align(
                                    alignment: Alignment.centerRight,
                                    child: Icon(Icons.chevron_right),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
