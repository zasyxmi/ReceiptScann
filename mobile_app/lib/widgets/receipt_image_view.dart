import 'package:flutter/material.dart';

import '../services/receipt_image_service.dart';

/// Shared aspect-preserving receipt viewer for preview and review.
class ReceiptImageView extends StatelessWidget {
  const ReceiptImageView({
    super.key,
    required this.image,
    this.controller,
    this.onError,
  });
  final ReceiptImage image;
  final TransformationController? controller;
  final VoidCallback? onError;

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    transformationController: controller,
    minScale: 1,
    maxScale: 5,
    child: SizedBox.expand(
      child: Image.memory(
        image.bytes,
        key: ObjectKey(image),
        fit: BoxFit.contain,
        cacheWidth: image.cacheWidth(1600),
        semanticLabel: 'Original receipt image',
        errorBuilder: (context, error, stackTrace) {
          if (onError != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) => onError!());
          }
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Unable to display this image. Please choose another image.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        },
      ),
    ),
  );
}
