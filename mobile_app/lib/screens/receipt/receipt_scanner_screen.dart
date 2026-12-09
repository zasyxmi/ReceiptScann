import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../theme/app_theme.dart';
import '../../services/receipt_image_service.dart';
import '../../services/receipt_service.dart';
import '../../models/receipt_save_result.dart';
import 'receipt_preview_screen.dart';
import '../../widgets/receipt_feedback_card.dart';

class ReceiptScannerScreen extends StatefulWidget {
  const ReceiptScannerScreen({
    super.key,
    this.imagePicker,
    this.receiptServiceFactory,
  });

  final ImagePicker? imagePicker;
  final ReceiptService Function()? receiptServiceFactory;

  @override
  State<ReceiptScannerScreen> createState() => _ReceiptScannerScreenState();
}

class _ReceiptScannerScreenState extends State<ReceiptScannerScreen> {
  static const Color primaryColor = AppTheme.primary;
  static const Color backgroundColor = AppTheme.background;
  static const Color lightAccent = AppTheme.softAccent;

  late final ReceiptImageService _imageService;
  bool _previewOpen = false;
  bool _isBusy = false;
  String? _imageError;
  ReceiptSaveResult? _lastSaved;
  bool _allowExit = false;

  void _exitWithSavedResult() {
    if (_allowExit || _lastSaved == null) return;
    setState(() => _allowExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(_lastSaved);
    });
  }

  @override
  void initState() {
    super.initState();
    _imageService = ReceiptImageService(picker: widget.imagePicker);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _isBusy = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _recoverLostImage();
      });
    }
  }

  Future<void> _openPreview(ReceiptImage image) async {
    if (!mounted ||
        _previewOpen ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    _previewOpen = true;
    try {
      final completion = await Navigator.of(context).push<ReceiptCompletion>(
        MaterialPageRoute<ReceiptCompletion>(
          builder: (_) => ReceiptPreviewScreen(
            image: image,
            imageService: _imageService,
            receiptService: widget.receiptServiceFactory?.call(),
          ),
        ),
      );
      if (completion != null) _lastSaved = completion.saved;
      if (mounted && completion?.action == ReceiptCompletionAction.dashboard) {
        Navigator.of(context).pop(completion!.saved);
      }
      // scanAnother stays on this scanner. Preview, review, draft and OCR
      // state have been disposed; the picker service holds no selected image.
    } finally {
      _previewOpen = false;
    }
  }

  Future<void> _recoverLostImage() async {
    try {
      final image = await _imageService.recover();
      if (!mounted || image == null) return;
      await _openPreview(image);
    } on ReceiptImageException catch (error) {
      if (mounted) setState(() => _imageError = error.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_isBusy || _previewOpen) return;
    setState(() {
      _isBusy = true;
      _imageError = null;
    });
    try {
      final image = await _imageService.pick(source);
      if (!mounted || image == null) return;
      await _openPreview(image);
    } on ReceiptImageException catch (error) {
      if (mounted) setState(() => _imageError = error.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _takePhoto() => _pickImage(ImageSource.camera);

  Future<void> _chooseFromGallery() => _pickImage(ImageSource.gallery);

  // =====================================
  // SCANNING TIPS
  // =====================================

  Widget _buildTip(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_outline, color: primaryColor, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // SCANNER ILLUSTRATION
  // =====================================

  Widget _buildScannerIllustration() {
    return Container(
      width: double.infinity,
      height: 250,
      decoration: BoxDecoration(
        color: lightAccent,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              const SizedBox(width: 180, height: 180),

              // Receipt illustration
              Container(
                width: 105,
                height: 145,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  size: 85,
                  color: primaryColor,
                ),
              ),

              // Scanner frame
              const Icon(
                Icons.crop_free_rounded,
                size: 180,
                color: primaryColor,
              ),

              // Scanner line
              Container(width: 145, height: 2, color: AppTheme.coral),
            ],
          ),

          const SizedBox(height: 12),

          const Text(
            'Position your receipt clearly',
            style: TextStyle(
              color: primaryColor,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // MAIN SCREEN
  // =====================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _lastSaved == null || _allowExit,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _exitWithSavedResult();
      },
      child: Scaffold(
        backgroundColor: backgroundColor,

        appBar: AppBar(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'Scan Receipt',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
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
                    const SizedBox(height: 8),

                    // Heading
                    const Text(
                      'Capture Your Receipt',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Description
                    const Text(
                      'Scan your receipt and automatically '
                      'extract your expense information.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 28),

                    // Scanner illustration
                    _buildScannerIllustration(),

                    const SizedBox(height: 28),

                    if (_imageError != null) ...[
                      ReceiptFeedbackCard.error(
                        title: 'Unable to select image',
                        message: _imageError!,
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Take photo button
                    SizedBox(
                      height: 56,
                      child: ElevatedButton.icon(
                        onPressed: _isBusy ? null : _takePhoto,

                        icon: const Icon(Icons.camera_alt_outlined),

                        label: const Text(
                          'Take Photo',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Choose gallery button
                    SizedBox(
                      height: 56,
                      child: OutlinedButton.icon(
                        onPressed: _isBusy ? null : _chooseFromGallery,

                        icon: const Icon(Icons.photo_library_outlined),

                        label: const Text(
                          'Choose from Gallery',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryColor,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: primaryColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 28),

                    // Scanning tips card
                    Container(
                      padding: const EdgeInsets.all(18),

                      decoration: BoxDecoration(
                        color: lightAccent,
                        borderRadius: BorderRadius.circular(18),
                      ),

                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.lightbulb_outline,
                                color: primaryColor,
                              ),

                              SizedBox(width: 10),

                              Expanded(
                                child: Text(
                                  'Scanning Tips',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: primaryColor,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          _buildTip('Ensure good lighting'),

                          _buildTip('Keep the entire receipt visible'),

                          _buildTip('Avoid blurry images'),

                          _buildTip('Use a flat surface'),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Footer
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,

                      children: [
                        Icon(
                          Icons.cloud_outlined,
                          size: 16,
                          color: AppTheme.textSecondary,
                        ),

                        SizedBox(width: 6),

                        Flexible(
                          child: Text(
                            'Powered by Google Cloud Vision OCR',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),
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
