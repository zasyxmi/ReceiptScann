import '../../theme/app_theme.dart';

import 'dart:async';

import '../../models/receipt_save_result.dart';

import 'edit_receipt_screen.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/receipt_model.dart';
import '../../services/receipt_service.dart';
import '../../exceptions/receipt_api_exception.dart';
import 'receipt_image_viewer_screen.dart';

class ReceiptDetailsScreen extends StatefulWidget {
  const ReceiptDetailsScreen({
    super.key,
    required this.receiptId,
    this.serviceFactory,
  });
  final String receiptId;
  final ReceiptService Function()? serviceFactory;
  @override
  State<ReceiptDetailsScreen> createState() => _ReceiptDetailsScreenState();
}

class _ReceiptDetailsScreenState extends State<ReceiptDetailsScreen> {
  late ReceiptService _service;
  StreamSubscription<String?>? _session;
  String? _owner;
  ReceiptModel? _receipt;
  Uint8List? _bytes;
  String? _error, _imageError;
  bool _loading = false, _imageLoading = false, _viewerOpen = false;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    _service = widget.serviceFactory?.call() ?? ReceiptService();
    _owner = _service.currentUserId;
    _session = _service.userChanges.listen((uid) {
      if (uid != _owner) _clearSession();
    }, onError: (Object error) => _clearSession());
    _load();
  }

  void _clearSession() {
    if (!mounted) return;
    _generation++;
    _service.dispose();
    _evict();
    setState(() {
      _receipt = null;
      _bytes = null;
      _loading = _imageLoading = _mutating = false;
      _error = 'Session changed. Return to sign-in.';
    });
  }

  void _evict() {
    final bytes = _bytes;
    if (bytes != null) {
      MemoryImage(bytes).evict();
      ResizeImage(MemoryImage(bytes), width: 1600).evict();
    }
  }

  bool _valid(int generation) =>
      mounted && generation == _generation && _service.currentUserId == _owner;
  Future<void> _load() async {
    if (_loading || _imageLoading) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final receipt = await _service.getReceiptById(widget.receiptId);
      if (!mounted || !_valid(generation)) return;
      setState(() => _receipt = receipt);
    } on ReceiptApiException catch (error) {
      if (_valid(generation)) {
        _evict();
        setState(() {
          _error = error.message;
          _receipt = null;
          _bytes = null;
        });
      }
    } finally {
      if (_valid(generation)) {
        setState(() => _loading = false);
        if (_receipt?.hasImage == true) _loadImage();
      }
    }
  }

  Future<void> _loadImage() async {
    if (_imageLoading || _bytes != null || _receipt?.hasImage != true) return;
    final generation = _generation;
    setState(() {
      _imageLoading = true;
      _imageError = null;
    });
    try {
      final bytes = await _service.getReceiptImage(widget.receiptId);
      if (_valid(generation)) setState(() => _bytes = bytes);
    } on ReceiptApiException catch (error) {
      if (_valid(generation) &&
          (error.kind == ReceiptErrorKind.authentication ||
              error.kind == ReceiptErrorKind.authorization)) {
        _clearSession();
        setState(() => _error = error.message);
        return;
      }
      if (_valid(generation)) setState(() => _imageError = error.message);
    } finally {
      if (_valid(generation)) setState(() => _imageLoading = false);
    }
  }

  Future<void> _view() async {
    if (_viewerOpen || _bytes == null) return;
    final bytes = _bytes!;
    final owner = _owner!;
    _viewerOpen = true;
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReceiptImageViewerScreen(bytes: bytes, owner: owner),
        ),
      );
    } finally {
      _viewerOpen = false;
    }
  }

  bool _mutating = false, _changed = false, _mutationBlocked = false;
  Future<void> _edit() async {
    if (_mutating ||
        _loading ||
        _imageLoading ||
        _receipt == null ||
        _mutationBlocked) {
      return;
    }
    setState(() => _mutating = true);
    final generation = _generation;
    final updated = await Navigator.of(context).push<Object>(
      MaterialPageRoute(builder: (_) => EditReceiptScreen(receipt: _receipt!)),
    );
    if (!mounted || !_valid(generation)) return;
    setState(() => _mutating = false);
    if (updated == ReceiptEditOutcome.unconfirmed) {
      _changed = true;
      _mutationBlocked = true;
      await _load();
      if (mounted) {
        setState(
          () => _error = 'Update outcome was not confirmed. Details were checked again. Return to Receipt History before editing again.',
        );
      }
    }
    if (!mounted || !_valid(_generation)) return;
    if (updated == true) {
      _changed = true;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Receipt updated successfully.')),
      );
      await _load();
      if (mounted && _error != null) {
        setState(
          () => _error =
              'Update succeeded, but refreshing details failed. Please retry.',
        );
      }
    }
  }

  Future<void> _delete() async {
    if (_mutating ||
        _loading ||
        _imageLoading ||
        _receipt == null ||
        _mutationBlocked) {
      return;
    }
    setState(() => _mutating = true);
    final generation = _generation;
    final hasImage = _receipt!.hasImage;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Receipt?'),
        content: Text(
          hasImage
              ? 'This will permanently delete your receipt and its attached image. This action cannot be undone.'
              : 'This will permanently delete your receipt. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete Receipt'),
          ),
        ],
      ),
    );
    if (!mounted || !_valid(generation)) return;
    if (confirmed != true) {
      setState(() => _mutating = false);
      return;
    }
    setState(() => _error = null);
    try {
      await _service.deleteReceipt(widget.receiptId, ownerUserId: _owner!);
      if (!mounted || !_valid(generation)) return;
      _evict();
      _bytes = null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Receipt Deleted Successfully')),
      );
      setState(() => _mutating = false);
      _leave(true);
    } on ReceiptApiException catch (error) {
      if (!mounted || !_valid(generation)) return;
      if (error.kind == ReceiptErrorKind.authentication ||
          error.kind == ReceiptErrorKind.authorization) {
        _clearSession();
        setState(() => _error = error.message);
        return;
      }
      setState(() {
        _error = error.message;
        _mutating = false;
        _mutationBlocked = error.outcomeUnknown;
      });
      if (error.outcomeUnknown) {
        _changed = true;
        _evict();
        _bytes = null;
        await _load();
        if (mounted) {
          setState(
            () => _error = 'Deletion outcome could not be confirmed. Details were checked again; the image may already be unavailable. Return to Receipt History before trying again.',
          );
        }
      }
    }
  }

  bool _allowLeave = false;
  void _leave(bool changed) {
    setState(() => _allowLeave = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(changed);
    });
  }

  @override
  void dispose() {
    _generation++;
    _session?.cancel();
    _service.dispose();
    _evict();
    _bytes = null;
    super.dispose();
  }

  Widget _section(String title, List<Widget> children) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );
  Widget _line(String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text('$title: $value'),
  );
  String _timestamp(DateTime? date) => date == null
      ? 'Not available'
      : DateFormat('dd MMM yyyy, HH:mm')
            .format(date.toUtc().add(const Duration(hours: 8)));
  @override
  Widget build(BuildContext context) {
    final receipt = _receipt;
    return PopScope(
      canPop: _allowLeave,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_mutating) _leave(_changed);
      },
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(title: const Text('Receipt Details')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_mutating)
                const Column(
                  children: [
                    CircularProgressIndicator(),
                    Text('Deleting Receipt...'),
                  ],
                ),
              if (_loading) const Center(child: CircularProgressIndicator()),
              if (_error != null)
                _section('Unable to load receipt', [
                  Text(_error!),
                  TextButton(
                    onPressed: _loading || _mutating ? null : _load,
                    child: const Text('Retry'),
                  ),
                ]),
              if (receipt != null) ...[
                Wrap(
                  spacing: 12,
                  children: [
                    OutlinedButton.icon(
                      onPressed:
                          _mutating ||
                              _loading ||
                              _imageLoading ||
                              _mutationBlocked
                          ? null
                          : _edit,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit Receipt'),
                    ),
                    TextButton.icon(
                      onPressed:
                          _mutating ||
                              _loading ||
                              _imageLoading ||
                              _mutationBlocked
                          ? null
                          : _delete,
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete Receipt'),
                    ),
                  ],
                ),
                _section(receipt.merchantName, [
                  const Icon(Icons.receipt_long, color: AppTheme.primary),
                  FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      receipt.formattedAmount,
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _line('Date', DateFormat('dd MMM yyyy').format(receipt.date)),
                  _line(
                    'Source',
                    receipt.isScanned
                        ? 'Scanned'
                        : receipt.isManual
                        ? 'Manual'
                        : 'Not available',
                  ),
                ]),
                _section('Receipt Information', [
                  _line('Merchant', receipt.merchantName),
                  _line('Category', receipt.category),
                  _line('Currency', receipt.currency),
                  _line('Total amount', receipt.formattedAmount),
                ]),
                _section('Original Receipt', [
                  if (!receipt.hasImage)
                    const Text('No original image attached'),
                  if (_imageLoading)
                    const Center(child: CircularProgressIndicator()),
                  if (_imageError != null) ...[
                    Text(_imageError!),
                    TextButton(
                      onPressed: _imageLoading ? null : _loadImage,
                      child: const Text('Retry image'),
                    ),
                  ],
                  if (_bytes != null) ...[
                    SizedBox(
                      height: 220,
                      child: Image.memory(
                        _bytes!,
                        cacheWidth: 1600,
                        fit: BoxFit.contain,
                        errorBuilder: (_, error, stack) =>
                            const Text('Unable to display original image.'),
                      ),
                    ),
                    TextButton(
                      onPressed: _view,
                      child: const Text('View Full Image'),
                    ),
                  ],
                ]),
                _section('Notes', [
                  Text(
                    receipt.notes?.trim().isNotEmpty == true
                        ? receipt.notes!
                        : 'No notes added.',
                  ),
                ]),
                if (receipt.isScanned &&
                    receipt.rawText?.trim().isNotEmpty == true)
                  Card(
                    child: ExpansionTile(
                      title: const Text('View Extracted OCR Text'),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: SelectableText(receipt.rawText!),
                        ),
                      ],
                    ),
                  ),
                _section('Record Information', [
                  _line('Created (MYT)', _timestamp(receipt.createdAt)),
                  _line('Updated (MYT)', _timestamp(receipt.updatedAt)),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
