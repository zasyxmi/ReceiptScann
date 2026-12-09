import 'receipt_draft.dart';

class ManualReceiptDraft implements ReceiptEntry {
  ManualReceiptDraft({
    required String merchantName,
    required this.receiptDate,
    required String amount,
    required this.category,
    required String notes,
    required this.ownerUserId,
  }) : merchantName = merchantName.trim(),
       notes = notes.trim(),
       totalCents = ReceiptDraft.parseCents(amount) ?? -1 {
    if (ReceiptDraft.validateMerchant(merchantName) != null ||
        ReceiptDraft.validateDate(receiptDate) != null ||
        ReceiptDraft.validateAmount(amount) != null ||
        ReceiptDraft.validateCategory(category) != null ||
        ReceiptDraft.validateNotes(notes) != null ||
        ownerUserId.isEmpty) {
      throw const FormatException('Invalid manual receipt');
    }
  }
  @override
  final String merchantName;
  @override
  final String receiptDate;
  final int totalCents;
  @override
  final String category;
  final String notes;
  final String ownerUserId;
  @override
  String get amountText =>
      '${totalCents ~/ 100}.${(totalCents % 100).toString().padLeft(2, '0')}';
  Map<String, Object> toJson() => {
    'merchantName': merchantName,
    'receiptDate': receiptDate,
    'totalAmount': totalCents / 100,
    'category': category,
    'notes': notes,
  };
}
