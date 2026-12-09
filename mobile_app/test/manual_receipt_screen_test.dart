import 'package:flutter/material.dart';
import 'package:mobile_app/models/receipt_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/screens/receipt/add_manual_receipt_screen.dart';
import 'package:mobile_app/services/receipt_service.dart';
import 'package:mobile_app/theme/app_theme.dart';

void main() {
  testWidgets('Edit prepopulates values and skips unchanged updates', (
    tester,
  ) async {
    final receipt = ReceiptModel.fromJson({
      'id': 'receipt-1',
      'userId': 'user-1',
      'merchantName': 'Cafe',
      'receiptDate': '2026-12-09',
      'totalAmount': 15.5,
      'currency': 'MYR',
      'category': 'Food & Beverage',
      'source': 'scan',
      'notes': 'Dinner',
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AddManualReceiptScreen(
          initialReceipt: receipt,
          serviceFactory: () => ReceiptService(
            userIdProvider: () => 'user-1',
            tokenProvider: ({bool forceRefresh = false}) async =>
                throw StateError('No request expected'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Edit Receipt'), findsOneWidget);
    expect(find.text('Cafe'), findsOneWidget);
    expect(find.text('15.50'), findsOneWidget);
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('No changes to save.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Manual form validates required fields without network and protects edits',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: AddManualReceiptScreen(
            serviceFactory: () => ReceiptService(
              userIdProvider: () => 'user-1',
              tokenProvider: ({bool forceRefresh = false}) async =>
                  'test-token',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save Receipt'));
      await tester.tap(find.text('Save Receipt'));
      await tester.pumpAndSettle();
      expect(find.text('Enter the merchant name.'), findsOneWidget);
      expect(find.text('Choose an expense category.'), findsOneWidget);
      final fields = find.byType(TextFormField);
      await tester.ensureVisible(fields.first);
      await tester.enterText(fields.first, 'Cafe');
      await tester.ensureVisible(find.text('Cancel'));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Discard receipt?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('Cafe'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
