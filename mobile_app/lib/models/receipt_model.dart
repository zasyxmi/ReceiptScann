import 'package:intl/intl.dart';

/// Saved API receipt, separate from editable drafts and OCR results.
class ReceiptModel {
  const ReceiptModel._({
    required this.id,
    required this.userId,
    required this.merchantName,
    required this.receiptDate,
    required this.totalCents,
    required this.currency,
    required this.category,
    required this.source,
    required this.notes,
    required this.items,
    required this.imagePath,
    required this.hasImage,
    required this.imageEndpoint,
    required this.rawText,
    required this.createdAt,
    required this.updatedAt,
  });
  final String id;
  final String userId;
  final String merchantName;
  final String receiptDate;
  final int totalCents;
  double get totalAmount => totalCents / 100;
  final String currency;
  final String category;
  final String? source;
  final String? notes;
  final List<Object?> items;
  final String? imagePath;
  final bool hasImage;
  final String? imageEndpoint;
  final String? rawText;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  bool get isScanned => source == 'scan';
  bool get isManual => source == 'manual';
  DateTime get date => DateTime.parse(receiptDate);
  String get monthKey => receiptDate.substring(0, 7);
  String get formattedAmount => NumberFormat.currency(
    locale: 'en_MY',
    symbol: 'RM ',
    decimalDigits: 2,
  ).format(totalAmount);

  factory ReceiptModel.fromJson(Map<String, dynamic> json) {
    Never invalid() =>
        throw const FormatException('Invalid saved receipt response');
    String requiredText(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) invalid();
      return value;
    }

    String? optionalText(String key) {
      final value = json[key];
      if (value == null) return null;
      if (value is! String) invalid();
      return value;
    }

    final date = requiredText('receiptDate');
    final parsed = DateTime.tryParse(date);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
        parsed == null ||
        parsed.toIso8601String().substring(0, 10) != date) {
      invalid();
    }
    final amount = json['totalAmount'];
    if (amount is! num ||
        !amount.isFinite ||
        amount < 0.01 ||
        amount > 1000000) {
      invalid();
    }
    final cents = (amount * 100).round();
    if ((amount * 100 - cents).abs() > 0.00001) invalid();
    final currency = requiredText('currency');
    if (currency != 'MYR') invalid();
    final source = optionalText('source');
    if (source != null && !['manual', 'scan'].contains(source)) invalid();
    final items = json['items'];
    if (items != null && items is! List) invalid();
    final imagePath = optionalText('imagePath');
    final hasImage = json['hasImage'];
    if (hasImage != null && hasImage is! bool) invalid();
    return ReceiptModel._(
      id: requiredText('id'),
      userId: requiredText('userId'),
      merchantName: requiredText('merchantName'),
      receiptDate: date,
      totalCents: cents,
      currency: currency,
      category: requiredText('category'),
      source: source,
      notes: optionalText('notes'),
      items: List<Object?>.unmodifiable(items ?? const []),
      imagePath: imagePath,
      hasImage: hasImage as bool? ?? (imagePath?.isNotEmpty ?? false),
      imageEndpoint: optionalText('imageEndpoint'),
      rawText: optionalText('rawText'),
      createdAt: _optionalTimestamp(json['createdAt']),
      updatedAt: _optionalTimestamp(json['updatedAt']),
    );
  }

  static DateTime? _optionalTimestamp(Object? value) {
    try {
      return _timestamp(value);
    } on FormatException {
      return null;
    }
  }

  static DateTime? _timestamp(Object? value) {
    if (value == null) return null;
    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return parsed.toUtc();
    }
    if (value is Map) {
      final seconds = value['_seconds'] ?? value['seconds'];
      final nanos = value['_nanoseconds'] ?? value['nanoseconds'] ?? 0;
      if (seconds is int &&
          seconds >= -62135596800 &&
          seconds <= 253402300799 &&
          nanos is int &&
          nanos >= 0 &&
          nanos < 1000000000) {
        try {
          return DateTime.fromMicrosecondsSinceEpoch(
            seconds * 1000000 + nanos ~/ 1000,
            isUtc: true,
          );
        } on ArgumentError {
          /* reject malformed optional timestamps safely */
        }
      }
    }
    throw const FormatException('Invalid receipt timestamp');
  }
}
