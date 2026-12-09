import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_app/models/receipt_draft.dart';
import 'package:mobile_app/models/receipt_save_result.dart';
import 'package:mobile_app/models/receipt_scan_result.dart';
import 'package:mobile_app/screens/receipt/receipt_review_screen.dart';
import 'package:mobile_app/screens/receipt/receipt_success_screen.dart';
import 'package:mobile_app/services/receipt_image_service.dart';
import 'package:mobile_app/services/receipt_service.dart';
import 'package:mobile_app/theme/app_theme.dart';

void main() {
  testWidgets(
    'Saving locks edits and duplicate taps; only confirmed response opens success',
    (tester) async {
      final service = _SaveService();
      await _show(tester, service);
      await tester.ensureVisible(find.text('Save Receipt'));
      final save = tester
          .widget<ElevatedButton>(find.byType(ElevatedButton))
          .onPressed!;
      save();
      save();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(service.calls, 1);
      expect(find.text('Saving Your Receipt...'), findsOneWidget);
      expect(find.byType(ReceiptSuccessScreen), findsNothing);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('merchantName')))
            .enabled,
        isFalse,
      );
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
      service.pending.complete(_saved);
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptSuccessScreen), findsOneWidget);
      expect(find.text('Receipt Saved Successfully'), findsOneWidget);
      expect(find.text('MYR 18.75'), findsOneWidget);
      expect(service.calls, 1);
    },
  );

  testWidgets(
    'Ambiguous result preserves form and blocks resubmission even after edits',
    (tester) async {
      final service = _SaveService();
      await _show(tester, service);
      await tester.ensureVisible(find.text('Save Receipt'));
      tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed!();
      await tester.pump();
      service.pending.completeError(
        const ReceiptSaveException(
          'Check your receipts before trying again.',
          outcomeUnknown: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptSuccessScreen), findsNothing);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('merchantName')))
            .controller!
            .text,
        'Cafe',
      );
      await tester.ensureVisible(find.byKey(const Key('merchantName')));
      await tester.enterText(
        find.byKey(const Key('merchantName')),
        'Corrected Cafe',
      );
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
      expect(service.calls, 1);
    },
  );

  for (final action in [
    ReceiptCompletionAction.dashboard,
    ReceiptCompletionAction.scanAnother,
  ]) {
    testWidgets(
      'Success action $action returns a typed completion and cannot go back to save',
      (tester) async {
        ReceiptCompletion? completion;
        final service = _SaveService();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    completion = await Navigator.of(context)
                        .push<ReceiptCompletion>(
                          MaterialPageRoute<ReceiptCompletion>(
                            builder: (_) => ReceiptReviewScreen(
                              result: _result(),
                              image: _image(),
                              receiptService: service,
                            ),
                          ),
                        );
                  },
                  child: const Text('Open review'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open review'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Save Receipt'));
        await tester.tap(find.text('Save Receipt'));
        await tester.pump();
        service.pending.complete(_saved);
        await tester.pumpAndSettle();
        final label = action == ReceiptCompletionAction.dashboard
            ? 'Back to Dashboard'
            : 'Scan Another Receipt';
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(completion?.action, action);
        expect(completion?.saved.receiptId, 'receipt-123');
        expect(find.byType(ReceiptSuccessScreen), findsNothing);
        expect(find.byType(ReceiptReviewScreen), findsNothing);
        expect(find.text('Open review'), findsOneWidget);
        expect(service.calls, 1);
      },
    );
  }
}

Future<void> _show(WidgetTester tester, ReceiptService service) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: ReceiptReviewScreen(
        result: _result(),
        image: _image(),
        receiptService: service,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _saved = ReceiptSaveResult(
  receiptId: 'receipt-123',
  imagePath: 'receipts/user-1/image.png',
);
ReceiptScanResult _result() => const ReceiptScanResult(
  merchantName: 'Cafe',
  receiptDate: '2026-12-09',
  totalAmount: 18.75,
  currency: 'MYR',
  category: 'Food & Beverage',
  missingFields: [],
  requiresReview: true,
  rawText: 'original OCR',
  lines: [],
  totalLines: 1,
  totalCharacters: 12,
);
ReceiptImage _image() {
  final bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
  );
  return ReceiptImage(
    file: XFile.fromData(bytes, path: 'receipt.png'),
    bytes: bytes,
    mimeType: 'image/png',
  );
}

class _SaveService extends ReceiptService {
  final pending = Completer<ReceiptSaveResult>();
  int calls = 0;
  @override
  Future<ReceiptSaveResult> saveScannedReceipt(ReceiptDraft draft) {
    calls++;
    return pending.future;
  }
}
