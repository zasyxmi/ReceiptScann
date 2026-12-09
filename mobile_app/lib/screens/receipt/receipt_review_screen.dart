import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/receipt_draft.dart';
import '../../models/receipt_save_result.dart';
import '../../services/receipt_service.dart';
import 'receipt_success_screen.dart';
import '../../models/receipt_scan_result.dart';
import '../../services/receipt_image_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/receipt_image_view.dart';
import '../../widgets/receipt_feedback_card.dart';
import '../../exceptions/receipt_api_exception.dart';

class ReceiptReviewScreen extends StatefulWidget {
  const ReceiptReviewScreen({
    super.key,
    required this.result,
    required this.image,
    this.onDraftValidated,
    this.receiptService,
    this.ownsReceiptService = true,
  });
  final ReceiptScanResult result;
  final ReceiptImage image;
  final ValueChanged<ReceiptDraft>? onDraftValidated;
  final ReceiptService? receiptService;
  final bool ownsReceiptService;

  @override
  State<ReceiptReviewScreen> createState() => _ReceiptReviewScreenState();
}

class _ReceiptReviewScreenState extends State<ReceiptReviewScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _merchant;
  late final TextEditingController _amount;
  late final TextEditingController _notes;
  final _dateText = TextEditingController();
  String? _dateIso;
  String? _category;
  late final List<String> _initialValues;
  bool _allowPop = false;
  bool _leaving = false;
  bool _choosingDate = false;
  bool _viewingImage = false;
  late final ReceiptService _receiptService;
  bool _saving = false;
  bool _saveConfirmed = false;
  bool _outcomeUnknown = false;
  String? _saveError;
  final GlobalKey _saveStatusKey = GlobalKey();

  List<String> get _values => [
    _merchant.text,
    _dateIso ?? '',
    _amount.text,
    _category ?? '',
    _notes.text,
  ];
  bool get _dirty => !listEquals(_values, _initialValues);

  @override
  void initState() {
    super.initState();
    _receiptService = widget.receiptService ?? ReceiptService();
    _outcomeUnknown = _receiptService.hasUnconfirmedSave;
    if (_outcomeUnknown) {
      _saveError = ReceiptApiException.unconfirmedSaveMessage;
    }
    final result = widget.result;
    _merchant = TextEditingController(
      text: result.missingFields.contains('merchantName')
          ? ''
          : result.merchantName ?? '',
    );
    _amount = TextEditingController(
      text: result.missingFields.contains('totalAmount')
          ? ''
          : result.totalAmount?.toStringAsFixed(2) ?? '',
    );
    _notes = TextEditingController();
    _dateIso = result.missingFields.contains('receiptDate')
        ? null
        : result.receiptDate;
    if (_dateIso != null && ReceiptDraft.validateDate(_dateIso) == null) {
      _dateText.text = DateFormat('dd MMM yyyy')
          .format(DateTime.parse(_dateIso!));
    } else {
      _dateIso = null;
    }
    _category =
        !result.missingFields.contains('category') &&
            receiptCategories.contains(result.category)
        ? result.category
        : null;
    _initialValues = _values;
    for (final controller in [_merchant, _amount, _notes]) {
      controller.addListener(_changed);
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final controller in [_merchant, _amount, _notes, _dateText]) {
      controller.dispose();
    }
    if (widget.receiptService == null || widget.ownsReceiptService) {
      _receiptService.dispose();
    }
    super.dispose();
  }

  Map<String, String> get _missing {
    final checks = <String, (String, String?)>{
      'merchantName': (
        'Merchant Name',
        ReceiptDraft.validateMerchant(_merchant.text),
      ),
      'receiptDate': ('Receipt Date', ReceiptDraft.validateDate(_dateIso)),
      'totalAmount': (
        'Total Amount',
        ReceiptDraft.validateAmount(_amount.text),
      ),
      'category': ('Category', ReceiptDraft.validateCategory(_category)),
    };
    return {
      for (final field in <String>{
        ...widget.result.missingFields,
        ...checks.keys,
      })
        if (checks.containsKey(field) && checks[field]!.$2 != null)
          field: checks[field]!.$1,
    };
  }

  InputDecoration _decoration(String label, String field, {String? prefix}) =>
      InputDecoration(
        labelText: label,
        prefixText: prefix,
        helperText: _missing.containsKey(field)
            ? 'Not detected or invalid — please complete this field.'
            : null,
        helperMaxLines: 2,
      );

  Future<void> _chooseDate() async {
    if (_choosingDate || _leaving || _saving || _saveConfirmed) return;
    setState(() => _choosingDate = true);
    final selected = await showDatePicker(
      context: context,
      // Today is only the calendar's initial position, never a missing field value.
      initialDate: _dateIso == null
          ? DateTime.now()
          : DateTime.parse(_dateIso!),
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
    );
    if (!mounted) return;
    setState(() {
      _choosingDate = false;
      if (selected != null) {
        _dateIso =
            '${selected.year.toString().padLeft(4, '0')}-${selected.month.toString().padLeft(2, '0')}-${selected.day.toString().padLeft(2, '0')}';
        _dateText.text = DateFormat('dd MMM yyyy').format(selected);
      }
    });
  }

  Future<void> _viewImage() async {
    if (_viewingImage || _saving || _saveConfirmed) return;
    _viewingImage = true;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog.fullscreen(
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Original Receipt'),
              leading: IconButton(
                tooltip: 'Close image',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(dialogContext),
              ),
            ),
            body: SafeArea(child: ReceiptImageView(image: widget.image)),
          ),
        ),
      );
    } finally {
      _viewingImage = false;
    }
  }

  Future<void> _saveReceipt() async {
    if (_saving ||
        _saveConfirmed ||
        _outcomeUnknown ||
        _leaving ||
        _choosingDate ||
        _allowPop ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (widget.result.rawText.length > 50000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Extracted text exceeds the supported limit. Please scan another receipt.',
          ),
        ),
      );
      return;
    }
    final draft = ReceiptDraft.create(
      merchantName: _merchant.text,
      receiptDate: _dateIso!,
      amount: _amount.text,
      category: _category!,
      notes: _notes.text,
      rawText: widget.result.rawText,
      image: widget.image,
      ownerUserId: widget.result.ownerUserId,
    );
    setState(() {
      _saving = true;
      _saveError = null;
    });
    _revealSaveStatus();
    try {
      widget.onDraftValidated?.call(draft);
      final saved = await _receiptService.saveScannedReceipt(draft);
      if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
      setState(() => _saveConfirmed = true);
      final completion = await Navigator.of(context).push<ReceiptCompletion>(
        MaterialPageRoute<ReceiptCompletion>(
          builder: (_) => ReceiptSuccessScreen(draft: draft, saved: saved),
        ),
      );
      if (!mounted) return;
      setState(() => _allowPop = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).pop(
            completion ??
                ReceiptCompletion(
                  saved: saved,
                  action: ReceiptCompletionAction.dashboard,
                ),
          );
        }
      });
    } on ReceiptSaveException catch (error) {
      if (!mounted) return;
      setState(() {
        _saveError = error.message;
        _outcomeUnknown = error.outcomeUnknown;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saveError = 'Save status could not be confirmed. Check your receipts before trying again.';
        _outcomeUnknown = true;
      });
    } finally {
      if (mounted && !_saveConfirmed) {
        setState(() => _saving = false);
        _revealSaveStatus();
      }
    }
  }

  void _revealSaveStatus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final statusContext = _saveStatusKey.currentContext;
      if (statusContext != null) {
        Scrollable.ensureVisible(
          statusContext,
          duration: const Duration(milliseconds: 250),
        );
      }
    });
  }

  Future<void> _leave() async {
    if (_leaving || _choosingDate || _allowPop || _saving || _saveConfirmed) {
      return;
    }
    setState(() => _leaving = true);
    var leave = true;
    if (_dirty || _outcomeUnknown) {
      leave =
          await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Discard your changes?'),
              content: Text(
                _outcomeUnknown
                    ? 'Save status is unknown. The receipt may already be saved. Check your receipts before submitting it again.'
                    : 'Your edited receipt details have not been saved.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Keep Editing'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Discard'),
                ),
              ],
            ),
          ) ??
          false;
    }
    if (!mounted) return;
    setState(() {
      _leaving = false;
      _allowPop = leave;
    });
    if (leave) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final missing = _missing;
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(
          title: const Text('Review Receipt'),
          leading: IconButton(
            tooltip: 'Back',
            onPressed: _leaving || _saving || _saveConfirmed ? null : _leave,
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: AbsorbPointer(
                  absorbing: _saving || _saveConfirmed,
                  child: Form(
                    key: _formKey,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.check_circle_outline,
                              color: AppTheme.success,
                            ),
                            SizedBox(width: 10),
                            Expanded(child: Text('OCR Processing Complete')),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Compare every field with the original receipt. OCR may contain mistakes.',
                        ),
                        const SizedBox(height: 16),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 64,
                                  height: 90,
                                  child: Image.memory(
                                    widget.image.bytes,
                                    fit: BoxFit.contain,
                                    cacheWidth: widget.image.cacheWidth(128),
                                    semanticLabel: 'Receipt thumbnail',
                                    errorBuilder: (_, error, stack) =>
                                        const Icon(Icons.broken_image_outlined),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Original Receipt',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        widget.image.file.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      TextButton.icon(
                                        onPressed: _saving || _saveConfirmed
                                            ? null
                                            : _viewImage,
                                        icon: const Icon(Icons.zoom_in),
                                        label: const Text('View Image'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (missing.isNotEmpty) ...[
                          Text(
                            'Complete missing or invalid information: ${missing.values.join(', ')}',
                            style: const TextStyle(color: AppTheme.error),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Receipt Information',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 8),
                                const Text('* Required fields • Currency: MYR'),
                                const SizedBox(height: 20),
                                TextFormField(
                                  key: const Key('merchantName'),
                                  controller: _merchant,
                                  enabled: !_saving && !_saveConfirmed,
                                  maxLength: 150,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: _decoration(
                                    'Merchant Name *',
                                    'merchantName',
                                  ),
                                  validator: ReceiptDraft.validateMerchant,
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  key: const Key('receiptDate'),
                                  controller: _dateText,
                                  enabled: !_saving && !_saveConfirmed,
                                  readOnly: true,
                                  onTap: _chooseDate,
                                  decoration:
                                      _decoration(
                                        'Receipt Date *',
                                        'receiptDate',
                                      ).copyWith(
                                        suffixIcon: const Icon(
                                          Icons.calendar_month_outlined,
                                        ),
                                      ),
                                  validator: (_) =>
                                      ReceiptDraft.validateDate(_dateIso),
                                ),
                                const SizedBox(height: 20),
                                TextFormField(
                                  key: const Key('totalAmount'),
                                  controller: _amount,
                                  enabled: !_saving && !_saveConfirmed,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: _decoration(
                                    'Total Amount *',
                                    'totalAmount',
                                    prefix: 'RM ',
                                  ),
                                  validator: ReceiptDraft.validateAmount,
                                ),
                                const SizedBox(height: 20),
                                DropdownButtonFormField<String>(
                                  key: const Key('category'),
                                  initialValue: _category,
                                  isExpanded: true,
                                  decoration: _decoration(
                                    'Expense Category *',
                                    'category',
                                  ),
                                  items: receiptCategories
                                      .map(
                                        (category) => DropdownMenuItem(
                                          value: category,
                                          child: Text(category),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: _saving || _saveConfirmed
                                      ? null
                                      : (value) => setState(() {
                                          _category = value;
                                        }),
                                  validator: ReceiptDraft.validateCategory,
                                ),
                                const SizedBox(height: 20),
                                TextFormField(
                                  key: const Key('notes'),
                                  controller: _notes,
                                  enabled: !_saving && !_saveConfirmed,
                                  maxLength: 1000,
                                  minLines: 2,
                                  maxLines: 4,
                                  decoration: const InputDecoration(
                                    labelText: 'Notes (optional)',
                                    alignLabelWithHint: true,
                                  ),
                                  validator: ReceiptDraft.validateNotes,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Card(
                          child: ExpansionTile(
                            title: const Text('View Extracted OCR Text'),
                            childrenPadding: const EdgeInsets.all(16),
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: SelectableText(
                                  widget.result.rawText.isEmpty
                                      ? 'No extracted text available.'
                                      : widget.result.rawText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (_saving || _saveError != null) ...[
                          if (_saving)
                            ReceiptFeedbackCard.loading(
                              key: _saveStatusKey,
                              title: 'Saving Your Receipt...',
                              message: 'Saving your receipt information and original image securely.',
                            )
                          else
                            ReceiptFeedbackCard.error(
                              key: _saveStatusKey,
                              message: _saveError!,
                              detail: _outcomeUnknown
                                  ? 'Saving again is disabled for this receipt flow to avoid a duplicate receipt.'
                                  : 'Your edits are preserved. Review the details, then press Save Receipt to retry.',
                            ),
                          const SizedBox(height: 12),
                        ],
                        ElevatedButton.icon(
                          onPressed:
                              _leaving ||
                                  _choosingDate ||
                                  _saving ||
                                  _saveConfirmed ||
                                  _outcomeUnknown
                              ? null
                              : _saveReceipt,
                          icon: const Icon(Icons.save_outlined),
                          label: const Text('Save Receipt'),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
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
