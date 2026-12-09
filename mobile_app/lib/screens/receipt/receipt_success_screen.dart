import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/receipt_draft.dart';
import '../../models/receipt_save_result.dart';
import '../../theme/app_theme.dart';

class ReceiptSuccessScreen extends StatefulWidget {
  const ReceiptSuccessScreen({
    super.key,
    required this.draft,
    required this.saved,
    this.manual = false,
  });
  final ReceiptEntry draft;
  final bool manual;
  final ReceiptSaveResult saved;
  @override
  State<ReceiptSuccessScreen> createState() => _ReceiptSuccessScreenState();
}

class _ReceiptSuccessScreenState extends State<ReceiptSuccessScreen> {
  bool _finishing = false;
  void _finish(ReceiptCompletionAction action) {
    if (_finishing) return;
    setState(() => _finishing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context)
            .pop(ReceiptCompletion(saved: widget.saved, action: action));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    return PopScope(
      canPop: _finishing,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _finish(ReceiptCompletionAction.dashboard);
      },
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(
          title: const Text('Receipt Saved'),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.check_circle,
                      color: AppTheme.success,
                      size: 88,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Receipt Saved Successfully',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.manual ? 'Your manual expense has been recorded.' : 'Your reviewed receipt and original image have been saved.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              draft.merchantName,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'MYR ${draft.amountText}',
                              style: const TextStyle(
                                color: AppTheme.primary,
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              DateFormat('dd MMM yyyy')
                                  .format(DateTime.parse(draft.receiptDate)),
                            ),
                            const SizedBox(height: 8),
                            Text(draft.category),
                            if (widget.manual) const Text('Manual Receipt'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: _finishing
                          ? null
                          : () => _finish(ReceiptCompletionAction.dashboard),
                      icon: const Icon(Icons.home_outlined),
                      label: const Text('Back to Dashboard'),
                    ),
                    if (widget.manual)
                      TextButton(
                        onPressed: _finishing
                            ? null
                            : () => _finish(ReceiptCompletionAction.history),
                        child: const Text('View My Receipts'),
                      ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _finishing
                          ? null
                          : () => _finish(ReceiptCompletionAction.scanAnother),
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: Text(
                        widget.manual
                            ? 'Add Another Receipt'
                            : 'Scan Another Receipt',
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
