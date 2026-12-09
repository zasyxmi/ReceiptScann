import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/expense_service.dart';
import '../../models/expense_summary_model.dart';
import '../../exceptions/receipt_api_exception.dart';
import '../../widgets/expense_charts.dart';
import '../../widgets/receipt_category_icon.dart';
import '../../theme/app_theme.dart';

class ExpenseAnalyticsScreen extends StatefulWidget {
  const ExpenseAnalyticsScreen({
    super.key,
    required this.onReceipt,
    this.active = true,
    this.refreshVersion = 0,
    this.serviceFactory,
  });
  final ValueChanged<String> onReceipt;
  final bool active;
  final int refreshVersion;
  final ExpenseService Function()? serviceFactory;
  @override
  State<ExpenseAnalyticsScreen> createState() => _ExpenseAnalyticsScreenState();
}

class _ExpenseAnalyticsScreenState extends State<ExpenseAnalyticsScreen> {
  String? _month;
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
    if (widget.active) _load();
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
      _month = null;
      _summary = null;
      _error = null;
      _loading = false;
      _attemptedVersion = -1;
    });
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant ExpenseAnalyticsScreen oldWidget) {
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
      final summary = await _service.getExpenseSummary(month: _month);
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

  void _selectMonth(String? month) {
    if (month == _month) return;
    _generation++;
    _service.dispose();
    _service = _newService();
    setState(() {
      _month = month;
      _summary = null;
      _loading = false;
      _error = null;
    });
    if (widget.active) {
      _load();
    } else {
      _attemptedVersion = -1;
    }
  }

  Future<void> _pickMonth() async {
    final initial = DateTime.parse(
      '${_month ?? _summary?.month ?? DateFormat('yyyy-MM').format(DateTime.now().toUtc().add(const Duration(hours: 8)))}-01',
    );
    var year = initial.year;
    var month = initial.month;
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Select month'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: month,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Month'),
                items: List.generate(
                  12,
                  (i) => DropdownMenuItem(
                    value: i + 1,
                    child: Text(
                      DateFormat('MMMM').format(DateTime(2000, i + 1)),
                    ),
                  ),
                ),
                onChanged: (value) => update(() => month = value!),
              ),
              DropdownButtonFormField<int>(
                initialValue: year,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Year'),
                items: List.generate(
                  101,
                  (i) => DropdownMenuItem(
                    value: 2000 + i,
                    child: Text('${2000 + i}'),
                  ),
                ),
                onChanged: (value) => update(() => year = value!),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(
                context,
                '$year-${month.toString().padLeft(2, '0')}',
              ),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (mounted && selected != null) _selectMonth(selected);
  }

  Widget _card(String title, List<Widget> children) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );
  Widget _amount(double amount) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(
      expenseMoney(amount),
      style: const TextStyle(
        fontSize: 30,
        color: AppTheme.primary,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final month = _month ?? summary?.month;
    final highest = summary?.highestExpense;
    return ColoredBox(
      color: AppTheme.background,
      child: RefreshIndicator(
        onRefresh: _load,
        child: SingleChildScrollView(
          key: const PageStorageKey('expense-analytics'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Expense Analytics',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const Text('Understand your spending habits.'),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: _pickMonth,
                icon: const Icon(Icons.calendar_month),
                label: Text(
                  month == null
                      ? 'Current Month'
                      : DateFormat('MMMM yyyy')
                            .format(DateTime.parse('$month-01')),
                ),
              ),
              TextButton(
                onPressed: _month == null ? null : () => _selectMonth(null),
                child: const Text('Current Month'),
              ),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const CircularProgressIndicator(),
                      Text(
                        summary == null
                            ? 'Loading analytics...'
                            : 'Refreshing analytics...',
                      ),
                    ],
                  ),
                ),
              if (_error != null)
                _card('Unable to refresh analytics', [
                  Text(_error!),
                  if (summary != null)
                    const Text(
                      'Showing previously loaded information for this month. Values may be outdated.',
                    ),
                  TextButton(
                    onPressed: _loading ? null : _load,
                    child: const Text('Retry'),
                  ),
                ]),
              if (summary != null) ...[
                _card(
                  DateFormat('MMMM yyyy')
                      .format(DateTime.parse('${summary.month}-01')),
                  [
                    const Text('Monthly Expenses'),
                    _amount(summary.monthlyExpenses),
                    Text('Monthly Receipts: ${summary.monthlyReceipts}'),
                    Text(
                      'Average per Receipt (This Month): ${expenseMoney(summary.averageExpense)}',
                    ),
                    if (summary.monthlyReceipts == 0)
                      const Text('No spending recorded for this month.'),
                  ],
                ),
                _card('Spending by Category', [
                  ExpenseDonut(
                    key: ValueKey('donut-${summary.month}'),
                    categories: summary.categoryBreakdown,
                    total: summary.monthlyExpenses,
                  ),
                ]),
                _card('Monthly Spending Trend', [
                  ExpenseTrendChart(
                    key: ValueKey('trend-${summary.month}'),
                    trend: summary.monthlyTrend,
                    month: summary.month,
                  ),
                ]),
                _card('Highest Expense (This Month)', [
                  if (highest == null)
                    const Text('No highest expense for this month.')
                  else
                    InkWell(
                      onTap: () => widget.onReceipt(highest.id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Icon(Icons.local_atm, color: AppTheme.primary),
                          Text(
                            highest.merchantName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          _amount(highest.totalAmount),
                          Text(
                            DateFormat('dd MMM yyyy')
                                .format(DateTime.parse(highest.receiptDate)),
                          ),
                          const Align(
                            alignment: Alignment.centerRight,
                            child: Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                    ),
                ]),
                _card('Category Breakdown', [
                  if (summary.categoryBreakdown.isEmpty)
                    const Text('No category data available.'),
                  for (final category in summary.categoryBreakdown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                receiptCategoryIcon(category.category),
                                color: expenseCategoryColor(category.category),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(category.category)),
                            ],
                          ),
                          Text(
                            '${expenseMoney(category.totalAmount)} · ${category.totalReceipts} receipts · ${category.percentage.toStringAsFixed(2)}%',
                          ),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: (category.percentage / 100).clamp(0, 1),
                            color: expenseCategoryColor(category.category),
                            backgroundColor: AppTheme.softAccent,
                          ),
                        ],
                      ),
                    ),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
