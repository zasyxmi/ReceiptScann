import 'dart:async';

import '../../widgets/receipt_category_icon.dart';

import '../../models/receipt_draft.dart';

import 'receipt_details_screen.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../exceptions/receipt_api_exception.dart';
import '../../models/receipt_model.dart';
import '../../services/receipt_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/receipt_feedback_card.dart';

class ReceiptHistoryScreen extends StatefulWidget {
  const ReceiptHistoryScreen({
    super.key,
    required this.onScanReceipt,
    this.active = true,
    this.refreshVersion = 0,
    this.serviceFactory,
    this.onReceiptsChanged,
  });
  final VoidCallback onScanReceipt;
  final VoidCallback? onReceiptsChanged;
  final bool active;
  final int refreshVersion;
  final ReceiptService Function()? serviceFactory;
  @override
  State<ReceiptHistoryScreen> createState() => _ReceiptHistoryScreenState();
}

class _ReceiptHistoryScreenState extends State<ReceiptHistoryScreen> {
  late ReceiptService _service;
  StreamSubscription<String?>? _sessionSubscription;
  String? _userId;
  List<ReceiptModel>? _receipts;
  String? _error;
  bool _loading = false;
  int _generation = 0;
  int _attemptedVersion = -1;

  final _searchController = TextEditingController();
  Timer? _debounce;
  String _search = '', _sort = 'latest';
  String? _category, _month;
  bool get _filtered =>
      _search.isNotEmpty || _category != null || _month != null;
  bool get _canReset => _filtered || _sort != 'latest';
  void _applyQuery({bool debounce = false}) {
    _debounce?.cancel();
    _generation++;
    _service.dispose();
    _service = _newService();
    setState(() {
      _receipts = null;
      _error = null;
      _loading = false;
    });
    if (debounce) {
      _debounce = Timer(const Duration(milliseconds: 400), () {
        if (!mounted) return;
        if (widget.active) {
          _load();
        } else {
          _attemptedVersion = -1;
        }
      });
    } else if (widget.active) {
      _load();
    }
    _attemptedVersion = widget.active ? widget.refreshVersion : -1;
  }

  void _searchChanged(String value) {
    final search = value.trim();
    if (search == _search) {
      setState(() {});
      return;
    }
    _search = search;
    _applyQuery(debounce: true);
  }

  void _reset() {
    _searchController.clear();
    _search = '';
    _category = null;
    _month = null;
    _sort = 'latest';
    _applyQuery();
  }

  Future<void> _chooseMonth() async {
    final initial = _month == null
        ? DateTime.now()
        : DateTime.parse('$_month-01');
    var year = initial.year;
    var month = initial.month;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Receipt month'),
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
              TextFormField(
                initialValue: year.toString(),
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: const InputDecoration(
                  labelText: 'Year (0001Ã¢â‚¬â€œ9999)',
                ),
                onChanged: (value) =>
                    update(() => year = int.tryParse(value) ?? 0),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, ''),
              child: const Text('All Months'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: year < 1 || year > 9999
                  ? null
                  : () => Navigator.pop(
                      context,
                      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}',
                    ),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || result == null) return;
    final selected = result.isEmpty ? null : result;
    if (selected == _month) return;
    _month = selected;
    _applyQuery();
  }

  Widget _queryControls() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _searchController,
        maxLength: 150,
        textInputAction: TextInputAction.search,
        onChanged: _searchChanged,
        decoration: InputDecoration(
          hintText: 'Search merchant name...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _searchController.clear();
                    _searchChanged('');
                  },
                ),
        ),
      ),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        initialValue: _category ?? '',
        key: ValueKey('category-$_category'),
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Category'),
        items: ['', ...receiptCategories]
            .map(
              (category) => DropdownMenuItem(
                value: category,
                child: Text(category.isEmpty ? 'All Categories' : category),
              ),
            )
            .toList(),
        onChanged: (value) {
          final selected = value == '' ? null : value;
          if (selected == _category) return;
          _category = selected;
          _applyQuery();
        },
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: _chooseMonth,
        icon: const Icon(Icons.calendar_month),
        label: Text(
          _month == null
              ? 'All Months'
              : DateFormat('MMMM yyyy').format(DateTime.parse('$_month-01')),
        ),
      ),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        initialValue: _sort,
        key: ValueKey('sort-$_sort'),
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Sort'),
        items: const [
          DropdownMenuItem(value: 'latest', child: Text('Latest First')),
          DropdownMenuItem(value: 'oldest', child: Text('Oldest First')),
        ],
        onChanged: (value) {
          if (value == null || value == _sort) return;
          _sort = value;
          _applyQuery();
        },
      ),
      if (_canReset)
        TextButton(onPressed: _reset, child: const Text('Clear Filters')),
    ],
  );

  ReceiptService _newService() =>
      widget.serviceFactory?.call() ?? ReceiptService();

  @override
  void initState() {
    super.initState();
    _service = _newService();
    _userId = _service.currentUserId;
    _sessionSubscription = _service.userChanges.listen(
      _sessionChanged,
      onError: (Object error) {
        if (!mounted) return;
        _generation++;
        _debounce?.cancel();
        _service.dispose();
        setState(() {
          _receipts = null;
          _loading = false;
          _error = 'Unable to check your session. Please sign in again.';
        });
      },
    );
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant ReceiptHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active &&
        (_attemptedVersion < 0 || widget.refreshVersion > _attemptedVersion)) {
      _load();
    }
  }

  void _sessionChanged(String? uid) {
    if (!mounted || uid == _userId) return;
    _generation++;
    _debounce?.cancel();
    _searchController.clear();
    _search = '';
    _category = null;
    _month = null;
    _sort = 'latest';
    _service.dispose();
    _service = _newService();
    setState(() {
      _userId = uid;
      _receipts = null;
      _error = null;
      _loading = false;
      _attemptedVersion = -1;
    });
    if (widget.active) _load();
  }

  Future<void> _load() async {
    if (_loading || !mounted) return;
    _debounce?.cancel();
    final uid = _service.currentUserId;
    if (uid != _userId) {
      _sessionChanged(uid);
      return;
    }
    _attemptedVersion = widget.refreshVersion;
    if (uid == null) {
      setState(() {
        _receipts = null;
        _error = 'Please sign in to view your receipts.';
      });
      return;
    }
    final generation = ++_generation;
    final service = _service;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final receipts = await service.getReceipts(
        search: _search,
        category: _category,
        month: _month,
        sort: _sort,
      );
      if (!mounted || generation != _generation) return;
      if (service.currentUserId != uid) {
        _sessionChanged(service.currentUserId);
        return;
      }
      setState(() => _receipts = receipts);
    } on ReceiptApiException catch (error) {
      if (!mounted || generation != _generation) return;
      if (service.currentUserId != uid) {
        _sessionChanged(service.currentUserId);
        return;
      }
      setState(() {
        _error = error.message;
        if (error.kind == ReceiptErrorKind.authentication ||
            error.kind == ReceiptErrorKind.authorization) {
          _receipts = null;
        }
      });
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() => _error = 'Unable to load receipts. Please try again.');
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
        // If a successful save happened during this request, refresh once more.
        if (widget.active && widget.refreshVersion > _attemptedVersion) _load();
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    _debounce?.cancel();
    _searchController.dispose();
    _sessionSubscription?.cancel();
    _service.dispose();
    super.dispose();
  }

  String _money(int cents) => NumberFormat.currency(
    locale: 'en_MY',
    symbol: 'RM ',
    decimalDigits: 2,
  ).format(cents / 100);

  Widget _summary(List<ReceiptModel> receipts) {
    final total = receipts.fold<int>(
      0,
      (sum, receipt) => sum + receipt.totalCents,
    );
    return Card(
      color: AppTheme.primary,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _filtered ? 'Matching Expenses' : 'Total Recorded Expenses',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _money(total),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 24,
              runSpacing: 16,
              children: [
                _count(
                  _filtered ? 'Matching Receipts' : 'Total Receipts',
                  receipts.length,
                ),
                _count(
                  'Scanned Receipts',
                  receipts.where((r) => r.isScanned).length,
                ),
                _count(
                  'Manual Receipts',
                  receipts.where((r) => r.isManual).length,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _count(String label, int value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '$value',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 22,
          fontWeight: FontWeight.bold,
        ),
      ),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
    ],
  );

  bool _detailsOpen = false;
  Future<void> _openDetails(String id) async {
    if (_detailsOpen) return;
    _detailsOpen = true;
    try {
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => ReceiptDetailsScreen(receiptId: id),
        ),
      );
      if (mounted && changed == true) {
        widget.onReceiptsChanged?.call();
        await _load();
      }
    } finally {
      _detailsOpen = false;
    }
  }

  Widget _receiptCard(ReceiptModel receipt) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _openDetails(receipt.id),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  receiptCategoryIcon(receipt.category),
                  color: AppTheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    receipt.merchantName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              receipt.category,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    DateFormat('dd MMM yyyy').format(receipt.date),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      receipt.formattedAmount,
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  receipt.isScanned
                      ? 'Scanned'
                      : receipt.isManual
                      ? 'Manual'
                      : 'Unknown source',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
                if (receipt.hasImage)
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.image_outlined,
                        size: 16,
                        color: AppTheme.textSecondary,
                      ),
                      SizedBox(width: 4),
                      Text('Image available', style: TextStyle(fontSize: 12)),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final receipts = _receipts;
    final entries = <Object>[];
    String? previousMonth;
    for (final receipt in receipts ?? <ReceiptModel>[]) {
      if (receipt.monthKey != previousMonth) {
        entries.add(receipt.monthKey);
        previousMonth = receipt.monthKey;
      }
      entries.add(receipt);
    }
    return ColoredBox(
      color: AppTheme.background,
      child: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          key: const PageStorageKey('receipt-history'),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'My Receipts',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Refresh receipts',
                          onPressed: _loading ? null : _load,
                          icon: const Icon(
                            Icons.refresh,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text('Manage and track your expenses.'),
                    const SizedBox(height: 20),
                    _queryControls(),
                    const SizedBox(height: 16),
                    if (receipts != null) _summary(receipts),
                    if (_loading && receipts != null) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(
                        semanticsLabel: 'Refreshing receipts',
                      ),
                    ],
                    if ((_loading || (_debounce?.isActive ?? false)) &&
                        receipts == null)
                      const ReceiptFeedbackCard.loading(
                        title: 'Loading Receipts...',
                        message: 'Retrieving your saved receipts.',
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      ReceiptFeedbackCard.error(
                        title: 'Unable to load receipts',
                        message: _error!,
                        detail: receipts != null
                            ? 'Showing your previously loaded receipts. Pull down or refresh to try again.'
                            : 'Check your connection and sign-in session, then try again.',
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _loading ? null : _load,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ),
                    ],
                    if (receipts != null) ...[
                      const SizedBox(height: 24),
                      Text(
                        'Receipt History',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (receipts != null && receipts.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.all(24),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.receipt_long_outlined,
                        size: 72,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _filtered
                            ? 'No matching receipts found.'
                            : 'No receipts yet.',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _filtered
                            ? 'Try another search or clear your filters.'
                            : 'Scan or manually add your first receipt to start tracking expenses.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      if (_filtered)
                        TextButton(
                          onPressed: _reset,
                          child: const Text('Reset Filters'),
                        ),
                      ElevatedButton.icon(
                        onPressed: widget.onScanReceipt,
                        icon: const Icon(Icons.document_scanner_outlined),
                        label: const Text('Scan Receipt'),
                      ),
                    ],
                  ),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              sliver: SliverList.builder(
                itemCount: entries.length,
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  if (entry is String) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 16, bottom: 8),
                      child: Text(
                        DateFormat('MMMM yyyy')
                            .format(DateTime.parse('$entry-01')),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    );
                  }
                  return _receiptCard(entry as ReceiptModel);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
