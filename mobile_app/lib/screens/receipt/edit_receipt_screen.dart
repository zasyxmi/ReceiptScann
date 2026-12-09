import 'package:flutter/material.dart';

import '../../models/receipt_model.dart';
import 'add_manual_receipt_screen.dart';

class EditReceiptScreen extends StatelessWidget {
  const EditReceiptScreen({super.key, required this.receipt});
  final ReceiptModel receipt;
  @override
  Widget build(BuildContext context) =>
      AddManualReceiptScreen(initialReceipt: receipt);
}
