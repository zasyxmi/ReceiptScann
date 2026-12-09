import '../services/receipt_image_service.dart';

const receiptCategories = <String>[
  'Food & Beverage',
  'Groceries',
  'Transportation',
  'Shopping',
  'Healthcare',
  'Entertainment',
  'Bills & Utilities',
  'Others',
];

/// Editable values are kept separate from the original OCR result.
abstract interface class ReceiptEntry {
  String get merchantName;
  String get receiptDate;
  String get amountText;
  String get category;
}

class ReceiptDraft implements ReceiptEntry {
  const ReceiptDraft._({
    required this.merchantName,
    required this.receiptDate,
    required this.totalCents,
    required this.category,
    required this.notes,
    required this.rawText,
    required this.image,
    this.ownerUserId,
  });

  @override
  final String merchantName;
  @override
  final String receiptDate;
  final int totalCents;
  @override
  final String category;
  final String notes;
  final String rawText;
  final ReceiptImage image;
  final String? ownerUserId;
  String get currency => 'MYR';
  double get totalAmount => totalCents / 100;
  @override
  String get amountText =>
      '${totalCents ~/ 100}.${(totalCents % 100).toString().padLeft(2, '0')}';

  factory ReceiptDraft.create({
    required String merchantName,
    required String receiptDate,
    required String amount,
    required String category,
    required String notes,
    required String rawText,
    required ReceiptImage image,
    String? ownerUserId,
  }) {
    if (validateMerchant(merchantName) != null ||
        validateDate(receiptDate) != null ||
        validateAmount(amount) != null ||
        validateCategory(category) != null ||
        validateNotes(notes) != null ||
        rawText.length > 50000) {
      throw const FormatException('Invalid receipt draft');
    }
    return ReceiptDraft._(
      ownerUserId: ownerUserId,
      merchantName: merchantName.trim(),
      receiptDate: receiptDate,
      totalCents: parseCents(amount)!,
      category: category,
      notes: notes.trim(),
      rawText: rawText,
      image: image,
    );
  }

  /// Future multipart text fields only. Image upload is intentionally separate.
  Map<String, String> toMultipartFields() => {
    'merchantName': merchantName,
    'receiptDate': receiptDate,
    'totalAmount': amountText,
    'category': category,
    'notes': notes,
    'rawText': rawText,
  };

  static String? validateMerchant(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Enter the merchant name.';
    return name.length > 150
        ? 'Merchant name must not exceed 150 characters.'
        : null;
  }

  static String? validateDate(String? value) {
    if (value == null || value.isEmpty) return 'Choose the receipt date.';
    final date = DateTime.tryParse(value);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) ||
        date == null ||
        date.year < 1 ||
        date.toIso8601String().substring(0, 10) != value) {
      return 'Choose a valid receipt date.';
    }
    return null;
  }

  static int? parseCents(String value) {
    final text = value.trim();
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(text)) return null;
    final parts = text.split('.');
    final ringgit = int.tryParse(parts.first);
    if (ringgit == null || ringgit > 1000000) return null;
    final sen = parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0;
    final cents = ringgit * 100 + sen;
    return cents >= 1 && cents <= 100000000 ? cents : null;
  }

  static String? validateAmount(String? value) =>
      parseCents(value ?? '') == null
      ? 'Enter RM0.01–RM1,000,000 with at most 2 decimal places.'
      : null;
  static String? validateCategory(String? value) =>
      receiptCategories.contains(value) ? null : 'Choose an expense category.';
  static String? validateNotes(String? value) => (value?.length ?? 0) > 1000
      ? 'Notes must not exceed 1000 characters.'
      : null;
}
