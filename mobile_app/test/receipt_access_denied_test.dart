import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/services/receipt_service.dart';
import 'package:mobile_app/models/receipt_model.dart';
import 'package:mobile_app/exceptions/receipt_api_exception.dart';
import 'package:mobile_app/screens/receipt/receipt_details_screen.dart';

void main() {
  testWidgets(
    'Confirmed image access denial clears loaded receipt information',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ReceiptDetailsScreen(
            receiptId: 'receipt-id',
            serviceFactory: () => _Denied(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Private merchant'), findsNothing);
      expect(find.text('Your account is inactive.'), findsOneWidget);
      expect(find.text('Edit Receipt'), findsNothing);
    },
  );
}

class _Denied extends ReceiptService {
  _Denied() : super(userIdProvider: () => 'user-1');
  @override
  Future<ReceiptModel> getReceiptById(String id) async =>
      ReceiptModel.fromJson({
        'id': id,
        'userId': 'user-1',
        'merchantName': 'Private merchant',
        'receiptDate': '2026-12-10',
        'totalAmount': 10,
        'currency': 'MYR',
        'category': 'Others',
        'source': 'scan',
        'hasImage': true,
      });
  @override
  Future<Uint8List> getReceiptImage(String id) async =>
      throw const ReceiptApiException(
        'Your account is inactive.',
        kind: ReceiptErrorKind.authorization,
      );
}
