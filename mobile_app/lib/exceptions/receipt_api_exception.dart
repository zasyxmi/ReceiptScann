import 'dart:convert';

import 'package:http/http.dart' as http;

enum ReceiptErrorKind {
  authentication,
  authorization,
  invalidRequest,
  imageValidation,
  ocr,
  network,
  timeout,
  rateLimit,
  backend,
  unexpectedResponse,
  unconfirmedSave,
}

class ReceiptApiException implements Exception {
  const ReceiptApiException(
    this.message, {
    this.kind = ReceiptErrorKind.unexpectedResponse,
    this.statusCode,
    this.retryAfterSeconds,
    this.outcomeUnknown = false,
  });
  final String message;
  final ReceiptErrorKind kind;
  final int? statusCode;
  final int? retryAfterSeconds;
  final bool outcomeUnknown;

  static const unconfirmedSaveMessage =
      'Save status could not be confirmed. The receipt may already have been saved. Check your receipts before trying again.';

  static ReceiptApiException fromResponse(
    http.Response response, {
    bool saving = false,
  }) {
    final status = response.statusCode;
    // Read only known fields, and map known messages. Never echo arbitrary
    // backend text, HTML, validation details or stack traces into the UI.
    String? backendMessage;
    try {
      final json = jsonDecode(response.body);
      if (json is Map<String, dynamic> && json['message'] is String) {
        backendMessage = json['message'] as String;
      }
    } catch (_) {
      /* A status code remains usable for a non-JSON error body. */
    }
    final retry = int.tryParse(response.headers['retry-after'] ?? '');
    final seconds = retry != null && retry > 0 && retry <= 86400 ? retry : null;
    final (kind, message) = switch (status) {
      400 => (
        ReceiptErrorKind.invalidRequest,
        saving
            ? 'Some receipt information or the image is invalid. Review the fields and try again.'
            : 'The image request was invalid. Please choose the image again.',
      ),
      401 => (
        ReceiptErrorKind.authentication,
        'Your session is invalid or expired. Please sign in again.',
      ),
      403 => (
        ReceiptErrorKind.authorization,
        switch (backendMessage) {
          'Please verify your email address' =>
            'Please verify your email before continuing.',
          'Your account is not active' =>
            'Your account is inactive. Contact the administrator.',
          'User profile not found' => 'Your user profile is unavailable. Return to sign-in and try again.',
          _ => 'Access denied. Verify your email and make sure your account is active.',
        },
      ),
      404 => (
        ReceiptErrorKind.invalidRequest,
        'The requested receipt service was not found. Check that the correct backend is running.',
      ),
      413 => (
        ReceiptErrorKind.imageValidation,
        'The receipt image exceeds the 5 MB limit.',
      ),
      415 => (
        ReceiptErrorKind.imageValidation,
        'The image format is invalid. Choose a JPEG, PNG or WebP image.',
      ),
      422 => (
        ReceiptErrorKind.ocr,
        'No readable text was detected. Retake a clearer photo or choose another image.',
      ),
      429 => (
        ReceiptErrorKind.rateLimit,
        seconds == null
            ? 'Too many requests. Please wait one minute before trying again.'
            : 'Too many requests. Please wait $seconds seconds before trying again.',
      ),
      >= 500 => (
        ReceiptErrorKind.backend,
        'The receipt service is unavailable. Please try again later.',
      ),
      _ => (
        ReceiptErrorKind.unexpectedResponse,
        'The server returned an unexpected response. Please try again later.',
      ),
    };
    return ReceiptApiException(
      message,
      kind: kind,
      statusCode: status,
      retryAfterSeconds: seconds,
    );
  }
}
