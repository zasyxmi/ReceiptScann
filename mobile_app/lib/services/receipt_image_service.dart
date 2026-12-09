import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

class ReceiptImage {
  const ReceiptImage({
    required this.file,
    required this.bytes,
    required this.mimeType,
    this.pixelWidth,
  });

  final XFile file;
  final Uint8List bytes;
  final String mimeType;
  final int? pixelWidth;
  int? cacheWidth(int maximum) => pixelWidth == null
      ? null
      : (pixelWidth! < maximum ? pixelWidth : maximum);

  String get format => mimeType.split('/').last.toUpperCase();
  String get sizeLabel => bytes.length < 1024 * 1024
      ? '${(bytes.length / 1024).toStringAsFixed(1)} KB'
      : '${(bytes.length / (1024 * 1024)).toStringAsFixed(2)} MB';
}

class ReceiptImageException implements Exception {
  const ReceiptImageException(this.message);
  final String message;
}

/// One picker and validation path shared by scanner, preview and recovery.
class ReceiptImageService {
  ReceiptImageService({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  bool _busy = false;
  static const int maxImageBytes = 5 * 1024 * 1024;

  Future<ReceiptImage?> pick(ImageSource source) async {
    if (_busy) return null;
    _busy = true;
    try {
      final file = await _picker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 2000,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      return file == null ? null : await validate(file);
    } on ReceiptImageException {
      rethrow;
    } on PlatformException catch (error) {
      throw ReceiptImageException(_pickerError(error, source: source));
    } on MissingPluginException {
      throw const ReceiptImageException(
        'Image picking is unavailable. Restart the app on an Android device.',
      );
    } catch (_) {
      throw const ReceiptImageException(
        'Unable to open or read the image. Please take or choose another image.',
      );
    } finally {
      _busy = false;
    }
  }

  Future<ReceiptImage?> recover() async {
    if (_busy) return null;
    _busy = true;
    try {
      final response = await _picker.retrieveLostData();
      if (response.isEmpty) return null;
      if (response.exception != null) {
        throw ReceiptImageException(_pickerError(response.exception!));
      }
      final files = response.files;
      return files == null || files.isEmpty
          ? null
          : await validate(files.first);
    } on ReceiptImageException {
      rethrow;
    } on PlatformException catch (error) {
      throw ReceiptImageException(_pickerError(error));
    } catch (_) {
      throw const ReceiptImageException(
        'Unable to recover the previous image. Please take or choose it again.',
      );
    } finally {
      _busy = false;
    }
  }

  Future<ReceiptImage> validate(XFile file) async {
    const retry = 'Please take or choose another image.';
    try {
      final length = await file.length();
      if (length > maxImageBytes) {
        throw const ReceiptImageException(
          'Receipt image must not exceed 5 MB. $retry',
        );
      }
      if (length < 12) {
        throw const ReceiptImageException(
          'The image is empty or invalid. $retry',
        );
      }
      final bytes = await file.readAsBytes();
      if (bytes.length > maxImageBytes) {
        throw const ReceiptImageException(
          'Receipt image must not exceed 5 MB. $retry',
        );
      }
      String? mimeType;
      if (bytes.length >= 3 &&
          bytes[0] == 0xFF &&
          bytes[1] == 0xD8 &&
          bytes[2] == 0xFF) {
        mimeType = 'image/jpeg';
      } else if (bytes.length >= 8 &&
          listEquals(bytes.sublist(0, 8), [
            0x89,
            0x50,
            0x4E,
            0x47,
            0x0D,
            0x0A,
            0x1A,
            0x0A,
          ])) {
        mimeType = 'image/png';
      } else if (bytes.length >= 12 &&
          String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
          String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
        mimeType = 'image/webp';
      }
      if (mimeType == null) {
        throw const ReceiptImageException(
          'Only JPEG, PNG and WebP images are supported. $retry',
        );
      }
      int? pixelWidth;
      try {
        final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
        try {
          final descriptor = await ui.ImageDescriptor.encoded(buffer);
          try {
            pixelWidth = descriptor.width;
            final codec = await descriptor.instantiateCodec(
              targetWidth: pixelWidth < 64 ? pixelWidth : 64,
            );
            try {
              final frame = await codec.getNextFrame();
              frame.image.dispose();
            } finally {
              codec.dispose();
            }
          } finally {
            descriptor.dispose();
          }
        } finally {
          buffer.dispose();
        }
      } catch (_) {
        throw const ReceiptImageException(
          'The image could not be read. $retry',
        );
      }
      return ReceiptImage(
        file: file,
        bytes: bytes,
        mimeType: mimeType,
        pixelWidth: pixelWidth,
      );
    } on ReceiptImageException {
      rethrow;
    } catch (_) {
      throw const ReceiptImageException(
        'The image is missing or unreadable. $retry',
      );
    }
  }

  String _pickerError(PlatformException error, {ImageSource? source}) {
    if (kDebugMode) {
      debugPrint(
        'ReceiptScan image picker: source=${source?.name ?? 'recovery'}, code=${error.code}',
      );
    }
    switch (error.code) {
      case 'camera_access_denied':
      case 'camera_access_restricted':
      case 'camera_access_denied_without_prompt':
        return 'Camera access is unavailable. Allow camera access in Settings and try again.';
      case 'no_available_camera':
      case 'camera_unavailable':
        return 'No camera is available. Check your device camera and try again.';
      case 'photo_access_denied':
      case 'photo_access_restricted':
      case 'photo_access_denied_without_prompt':
        return 'Photo access is unavailable. Check photo access in Settings and try again.';
      case 'no_available_gallery':
      case 'gallery_unavailable':
        return 'The photo picker is unavailable. Please try again on your Android device.';
      case 'already_active':
        return 'An image picker is already open. Finish or cancel it first.';
      default:
        return source == ImageSource.gallery
            ? 'Unable to open the gallery or read the image. Please try again.'
            : 'Unable to open or recover the image picker. Please try again.';
    }
  }
}
