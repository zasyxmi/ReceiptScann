class ReceiptSaveResult {
  const ReceiptSaveResult({required this.receiptId, this.imagePath});
  final String receiptId;
  final String? imagePath;

  factory ReceiptSaveResult.fromJson(
    Map<String, dynamic> json, {
    required String userId,
  }) {
    final id = json['receiptId'];
    final path = json['imagePath'];
    final prefix = 'receipts/$userId/';
    if (json['success'] != true ||
        id is! String ||
        id.trim().isEmpty ||
        id.contains('/') ||
        path is! String ||
        !path.startsWith(prefix) ||
        path.length <= prefix.length ||
        path.substring(prefix.length).contains('/') ||
        path.contains('..')) {
      throw const FormatException('Invalid receipt save response');
    }
    return ReceiptSaveResult(receiptId: id, imagePath: path);
  }
}

enum ReceiptCompletionAction { dashboard, scanAnother, history }

class ReceiptCompletion {
  const ReceiptCompletion({required this.saved, required this.action});
  final ReceiptSaveResult saved;
  final ReceiptCompletionAction action;
}

enum ReceiptEditOutcome { unconfirmed }
