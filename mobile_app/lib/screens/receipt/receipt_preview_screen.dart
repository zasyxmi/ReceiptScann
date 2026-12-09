import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/receipt_image_service.dart';
import '../../services/receipt_service.dart';
import '../../models/receipt_scan_result.dart';
import '../../models/receipt_save_result.dart';
import '../../theme/app_theme.dart';
import '../../widgets/receipt_image_view.dart';
import '../../widgets/receipt_feedback_card.dart';
import 'receipt_review_screen.dart';

class ReceiptPreviewScreen extends StatefulWidget {
  const ReceiptPreviewScreen({
    super.key,
    required this.image,
    required this.imageService,
    this.receiptService,
  });

  final ReceiptImage image;
  final ReceiptImageService imageService;
  final ReceiptService? receiptService;

  @override
  State<ReceiptPreviewScreen> createState() => _ReceiptPreviewScreenState();
}

class _ReceiptPreviewScreenState extends State<ReceiptPreviewScreen> {
  late ReceiptImage _image;
  final TransformationController _transformation = TransformationController();
  bool _isBusy = false;
  bool _confirming = false;
  bool _allowPop = false;
  bool _displayError = false;
  bool _isScanning = false;
  bool _reviewOpen = false;
  late final ReceiptService _receiptService;
  ReceiptScanResult? _scanResult;
  String? _scanError;
  String? _imageError;
  final GlobalKey _scanStatusKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _image = widget.image;
    _receiptService = widget.receiptService ?? ReceiptService();
  }

  @override
  void dispose() {
    _transformation.dispose();
    _receiptService.dispose();
    super.dispose();
  }

  Future<void> _replaceImage(ImageSource source) async {
    if (_isBusy || _confirming || _allowPop || _reviewOpen) return;
    setState(() {
      _isBusy = true;
      _imageError = null;
    });
    try {
      final image = await widget.imageService.pick(source);
      if (!mounted || image == null) return;
      setState(() {
        _image = image;
        _displayError = false;
        _scanResult = null;
        _scanError = null;
        _transformation.value = Matrix4.identity();
      });
    } on ReceiptImageException catch (error) {
      if (mounted) setState(() => _imageError = error.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _scanReceipt() async {
    if (_isBusy ||
        _confirming ||
        _allowPop ||
        _displayError ||
        _reviewOpen ||
        _scanResult != null) {
      return;
    }
    setState(() {
      _isBusy = true;
      _isScanning = true;
      _scanError = null;
      _imageError = null;
    });
    _revealScanStatus();
    try {
      final result = await _receiptService.scanReceipt(_image);
      if (!mounted) return;
      setState(() => _scanResult = result);
    } on ReceiptScanException catch (error) {
      if (mounted) setState(() => _scanError = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _scanError =
              'Unable to scan the receipt. Please try again later.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _isScanning = false;
        });
        if (_scanError != null) _revealScanStatus();
      }
    }
    if (mounted && _scanResult != null && _scanError == null) {
      await _openReview();
    }
  }

  Future<void> _openReview() async {
    final result = _scanResult;
    if (!mounted ||
        result == null ||
        _reviewOpen ||
        _isBusy ||
        _allowPop ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    setState(() => _reviewOpen = true);
    try {
      final completion = await Navigator.of(context).push<ReceiptCompletion>(
        MaterialPageRoute<ReceiptCompletion>(
          builder: (_) => ReceiptReviewScreen(
            result: result,
            image: _image,
            receiptService: _receiptService,
            ownsReceiptService: false,
          ),
        ),
      );
      if (mounted && completion != null) {
        setState(() => _allowPop = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).pop(completion);
        });
      }
    } finally {
      if (mounted) setState(() => _reviewOpen = false);
    }
  }

  void _revealScanStatus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final statusContext = _scanStatusKey.currentContext;
      if (statusContext != null) {
        Scrollable.ensureVisible(
          statusContext,
          duration: const Duration(milliseconds: 250),
        );
      }
    });
  }

  Widget _scanStatus() {
    if (_isScanning) {
      return ReceiptFeedbackCard.loading(
        key: _scanStatusKey,
        title: 'Analyzing Receipt...',
        message: 'Extracting receipt information...',
      );
    }
    return ReceiptFeedbackCard.error(
      key: _scanStatusKey,
      message: (_imageError ?? _scanError)!,
      detail: 'Your image is still available. Retry manually, retake the photo or choose another image.',
      onRetry: _imageError == null && !_isBusy ? _scanReceipt : null,
    );
  }

  Future<void> _discard() async {
    if (_isBusy || _confirming || _allowPop || _reviewOpen) return;
    setState(() => _confirming = true);
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard receipt image?'),
        content: Text(
          _receiptService.hasUnconfirmedSave
              ? 'Save status is unknown. Check your receipts before submitting this image again.'
              : 'This image has not been saved. Return to the scanner?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep Reviewing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() {
      _confirming = false;
      _allowPop = discard == true;
    });
    if (_allowPop) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  Widget _info(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 85,
          child: Text(
            label,
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final displayedImage = _image;
    final disabled = _isBusy || _confirming || _allowPop || _reviewOpen;
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _discard();
      },
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(
          title: const Text('Preview Receipt'),
          leading: IconButton(
            tooltip: 'Back',
            onPressed: disabled ? null : _discard,
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Review Your Image',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Make sure the entire receipt is clear and readable.',
                    ),
                    const SizedBox(height: 20),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: SizedBox(
                        height: (MediaQuery.sizeOf(context).height * 0.48)
                            .clamp(240.0, 480.0),
                        child: ReceiptImageView(
                          image: _image,
                          controller: _transformation,
                          onError: _displayError
                              ? null
                              : () {
                                  if (mounted &&
                                      identical(_image, displayedImage)) {
                                    setState(() => _displayError = true);
                                  }
                                },
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Pinch to zoom and drag to inspect your receipt.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Image Information',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            _info('File name', _image.file.name),
                            _info('Format', _image.format),
                            _info('File size', _image.sizeLabel),
                            _info(
                              'Status',
                              _displayError
                                  ? 'Unable to display image'
                                  : 'Validated • Ready for OCR',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (_isScanning ||
                        _scanError != null ||
                        _imageError != null) ...[
                      _scanStatus(),
                      const SizedBox(height: 20),
                    ],
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: disabled
                              ? null
                              : () => _replaceImage(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Retake Photo'),
                        ),
                        OutlinedButton.icon(
                          onPressed: disabled
                              ? null
                              : () => _replaceImage(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Change Image'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: disabled || _displayError
                          ? null
                          : _scanResult == null
                          ? _scanReceipt
                          : _openReview,
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: Text(
                        _scanResult == null ? 'Scan Receipt' : 'Review Receipt',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: disabled ? null : _discard,
                      child: const Text('Cancel'),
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
