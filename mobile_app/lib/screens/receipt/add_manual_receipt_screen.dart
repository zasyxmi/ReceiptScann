import '../../theme/app_theme.dart';

import 'dart:async';

import '../../models/receipt_model.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/receipt_draft.dart';
import '../../models/manual_receipt_draft.dart';
import '../../models/receipt_save_result.dart';
import '../../services/receipt_service.dart';
import '../../exceptions/receipt_api_exception.dart';
import 'receipt_success_screen.dart';

class AddManualReceiptScreen extends StatefulWidget {
  const AddManualReceiptScreen({
    super.key,
    this.serviceFactory,
    this.initialReceipt,
  });
  final ReceiptService Function()? serviceFactory;
  final ReceiptModel? initialReceipt;
  @override
  State<AddManualReceiptScreen> createState() => _AddManualReceiptScreenState();
}

class _AddManualReceiptScreenState extends State<AddManualReceiptScreen> {
  final _form = GlobalKey<FormState>();
  final _merchant = TextEditingController();
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  late ReceiptService _service;
  StreamSubscription<String?>? _session;
  String? _owner, _category, _error;
  late DateTime _date;
  late DateTime _initialDate;
  bool _saving = false,
      _blocked = false,
      _allowExit = false,
      _confirming = false;
  ReceiptCompletion? _lastSave;
  bool _uncertainEdit = false;
  int _generation = 0;
  DateTime _today() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    return DateTime(now.year, now.month, now.day);
  }

  bool get _dirty {
    final receipt = widget.initialReceipt;
    if (receipt != null) {
      return _merchant.text.trim() != receipt.merchantName ||
          ReceiptDraft.parseCents(_amount.text) != receipt.totalCents ||
          _notes.text.trim() != (receipt.notes ?? '') ||
          _category != receipt.category ||
          _date != _initialDate;
    }
    return _merchant.text.isNotEmpty ||
        _amount.text.isNotEmpty ||
        _notes.text.isNotEmpty ||
        _category != null ||
        _date != _initialDate;
  }

  bool get _locked => _saving || _blocked;
  @override
  void initState() {
    super.initState();
    _date = _initialDate = _today();
    _service = widget.serviceFactory?.call() ?? ReceiptService();
    _owner = widget.initialReceipt?.userId ?? _service.currentUserId;
    final receipt = widget.initialReceipt;
    if (receipt != null) {
      _merchant.text = receipt.merchantName;
      _amount.text = (receipt.totalCents / 100).toStringAsFixed(2);
      _notes.text = receipt.notes ?? '';
      _category = receipt.category;
      _date = _initialDate = receipt.date;
    }
    _session = _service.userChanges.listen((uid) {
      if (uid != _owner) _endSession();
    }, onError: (Object error) => _endSession());
  }

  void _endSession() {
    if (!mounted) return;
    _generation++;
    final route = ModalRoute.of(context);
    Navigator.of(context).popUntil((candidate) => candidate == route);
    _service.dispose();
    _merchant.clear();
    _amount.clear();
    _notes.clear();
    setState(() {
      _category = null;
      _blocked = true;
      _saving = false;
      _lastSave = null;
      _error =
          'Session changed. Return to the Dashboard and start a new receipt.';
    });
  }

  Future<void> _exit() async {
    if (_saving || _confirming || _allowExit) return;
    _confirming = true;
    final discard =
        !_dirty ||
        await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Discard receipt?'),
                content: const Text('Your unsaved changes will be lost.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Keep editing'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Discard'),
                  ),
                ],
              ),
            ) ==
            true;
    _confirming = false;
    if (!mounted || !discard) return;
    _finish(
      widget.initialReceipt != null && _uncertainEdit
          ? ReceiptEditOutcome.unconfirmed
          : _lastSave,
    );
  }

  void _finish(Object? result) {
    setState(() => _allowExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(result);
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
    );
    if (mounted && !_locked && picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (_locked) return;
    if (widget.initialReceipt != null && !_dirty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('No changes to save.')));
      return;
    }
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    if (_owner == null || _service.currentUserId != _owner) {
      _endSession();
      return;
    }
    final draft = ManualReceiptDraft(
      merchantName: _merchant.text,
      receiptDate: DateFormat('yyyy-MM-dd').format(_date),
      amount: _amount.text,
      category: _category!,
      notes: _notes.text,
      ownerUserId: _owner!,
    );
    final generation = ++_generation;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.initialReceipt != null) {
        await _service.updateReceipt(widget.initialReceipt!.id, draft);
        if (mounted &&
            generation == _generation &&
            _service.currentUserId == _owner) {
          _finish(true);
        }
        return;
      }
      final saved = await _service.createManualReceipt(draft);
      if (!mounted ||
          generation != _generation ||
          _service.currentUserId != _owner) {
        return;
      }
      final fallback = ReceiptCompletion(
        saved: saved,
        action: ReceiptCompletionAction.dashboard,
      );
      _lastSave = fallback;
      final completion = await Navigator.of(context).push<ReceiptCompletion>(
        MaterialPageRoute(
          builder: (_) =>
              ReceiptSuccessScreen(draft: draft, saved: saved, manual: true),
        ),
      );
      if (!mounted || generation != _generation) return;
      if (completion?.action == ReceiptCompletionAction.scanAnother) {
        _service.dispose();
        _service = widget.serviceFactory?.call() ?? ReceiptService();
        _merchant.clear();
        _amount.clear();
        _notes.clear();
        setState(() {
          _date = _initialDate = _today();
          _category = null;
        });
      } else {
        _finish(completion ?? fallback);
      }
    } on ReceiptApiException catch (error) {
      if (mounted && generation == _generation) {
        setState(() {
          _error = error.message;
          _uncertainEdit =
              widget.initialReceipt != null && error.outcomeUnknown;
          _blocked =
              error.outcomeUnknown ||
              error.kind == ReceiptErrorKind.authentication ||
              error.kind == ReceiptErrorKind.authorization;
        });
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _generation++;
    _session?.cancel();
    _service.dispose();
    _merchant.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _allowExit,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _exit();
    },
    child: Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(
          widget.initialReceipt == null ? 'Add Receipt' : 'Edit Receipt',
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _form,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.initialReceipt == null)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'Manual Entry\nNo receipt image is required. This expense will be recorded as a manual receipt.',
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _merchant,
                      enabled: !_locked,
                      maxLength: 150,
                      validator: ReceiptDraft.validateMerchant,
                      decoration: const InputDecoration(
                        labelText: 'Merchant name *',
                        hintText: 'Enter merchant name',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _amount,
                      enabled: !_locked,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: ReceiptDraft.validateAmount,
                      decoration: const InputDecoration(
                        labelText: 'Total amount *',
                        prefixText: 'RM ',
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _locked ? null : _pickDate,
                      icon: const Icon(Icons.calendar_today),
                      label: Text(
                        'Receipt date *: ${DateFormat('dd MMM yyyy').format(_date)}',
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      key: ValueKey(_category),
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Expense category *',
                      ),
                      items: receiptCategories
                          .map(
                            (category) => DropdownMenuItem(
                              value: category,
                              child: Text(category),
                            ),
                          )
                          .toList(),
                      onChanged: _locked
                          ? null
                          : (value) => setState(() => _category = value),
                      validator: ReceiptDraft.validateCategory,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _notes,
                      enabled: !_locked,
                      maxLength: 1000,
                      maxLines: 4,
                      validator: ReceiptDraft.validateNotes,
                      decoration: const InputDecoration(
                        labelText: 'Notes',
                        hintText: 'Add a note about this expense...',
                      ),
                    ),
                    const Text('Currency: MYR'),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    if (_saving)
                      Column(
                        children: [
                          CircularProgressIndicator(),
                          Text(
                            widget.initialReceipt == null
                                ? 'Saving Your Receipt...'
                                : 'Updating Receipt...',
                          ),
                        ],
                      ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _locked ? null : _save,
                      child: Text(
                        widget.initialReceipt == null
                            ? 'Save Receipt'
                            : 'Save Changes',
                      ),
                    ),
                    TextButton(
                      onPressed: _saving ? null : _exit,
                      child: const Text('Cancel'),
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
