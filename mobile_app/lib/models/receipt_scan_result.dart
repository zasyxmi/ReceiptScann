class ReceiptScanResult {
  const ReceiptScanResult({
    required this.merchantName,
    required this.receiptDate,
    required this.totalAmount,
    required this.currency,
    required this.category,
    required this.missingFields,
    required this.requiresReview,
    required this.rawText,
    required this.lines,
    required this.totalLines,
    required this.totalCharacters,
    this.ownerUserId,
  });

  final String? merchantName;
  final String? receiptDate;
  final double? totalAmount;
  final String currency;
  final String category;
  final List<String> missingFields;
  final bool requiresReview;
  final String rawText;
  final List<String> lines;
  final int totalLines;
  final int totalCharacters;
  // Local session binding; never read from an untrusted API response.
  final String? ownerUserId;

  factory ReceiptScanResult.fromJson(
    Map<String, dynamic> json, {
    String? ownerUserId,
  }) {
    Never invalid() =>
        throw const FormatException('Invalid receipt scan response');
    String text(String key, {bool allowEmpty = false}) {
      final value = json[key];
      if (value is! String || (!allowEmpty && value.trim().isEmpty)) invalid();
      return value;
    }

    String? nullableText(String key) {
      if (!json.containsKey(key)) invalid();
      final value = json[key];
      if (value == null) return null;
      if (value is! String || value.trim().isEmpty) invalid();
      return value;
    }

    List<String> strings(String key) {
      final value = json[key];
      if (value is! List || value.any((item) => item is! String)) invalid();
      return List<String>.unmodifiable(value.cast<String>());
    }

    int count(String key) {
      final value = json[key];
      if (value is! int || value < 0) invalid();
      return value;
    }

    final date = nullableText('receiptDate');
    if (date != null) {
      final parsed = DateTime.tryParse(date);
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
          parsed == null ||
          parsed.toIso8601String().substring(0, 10) != date) {
        invalid();
      }
    }
    if (!json.containsKey('totalAmount')) invalid();
    final amount = json['totalAmount'];
    if (amount != null && (amount is! num || !amount.isFinite || amount < 0)) {
      invalid();
    }
    final review = json['requiresReview'];
    if (review is! bool) invalid();
    return ReceiptScanResult(
      ownerUserId: ownerUserId,
      merchantName: nullableText('merchantName'),
      receiptDate: date,
      totalAmount: (amount as num?)?.toDouble(),
      currency: text('currency'),
      category: text('category'),
      missingFields: strings('missingFields'),
      requiresReview: review,
      rawText: text('rawText', allowEmpty: true),
      lines: strings('lines'),
      totalLines: count('totalLines'),
      totalCharacters: count('totalCharacters'),
    );
  }
}
