import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_app/models/receipt_draft.dart';
import 'package:mobile_app/models/receipt_scan_result.dart';
import 'package:mobile_app/screens/receipt/receipt_review_screen.dart';
import 'package:mobile_app/services/receipt_image_service.dart';
import 'package:mobile_app/services/receipt_service.dart';
import 'package:mobile_app/models/receipt_save_result.dart';
import 'package:mobile_app/theme/app_theme.dart';

void main() {
  test('Amounts are parsed as cents and enforce backend limits', () {
    expect(ReceiptDraft.parseCents('0.01'), 1);
    expect(ReceiptDraft.parseCents('12.3'), 1230);
    expect(ReceiptDraft.parseCents('1000000.00'), 100000000);
    for (final value in [
      '0',
      '-1',
      'NaN',
      'Infinity',
      '1.234',
      '1000000.01',
      '1e3',
      'abc',
      '',
    ]) {
      expect(ReceiptDraft.parseCents(value), isNull);
    }
    expect(ReceiptDraft.validateDate('2026-02-30'), isNotNull);
    expect(ReceiptDraft.validateDate('2024-02-29'), isNull);
    expect(ReceiptDraft.validateMerchant(' '), isNotNull);
    expect(ReceiptDraft.validateMerchant('x' * 151), isNotNull);
    expect(ReceiptDraft.validateNotes('x' * 1001), isNotNull);
    expect(receiptCategories.length, 8);
  });

  test(
    'Draft trims editable text and preserves original image and raw OCR',
    () {
      final image = _image();
      final draft = ReceiptDraft.create(
        merchantName: ' Cafe ',
        receiptDate: '2026-12-09',
        amount: '18.75',
        category: 'Food & Beverage',
        notes: ' lunch ',
        rawText: ' original\ntext ',
        image: image,
      );
      expect(draft.totalCents, 1875);
      expect(draft.totalAmount, 18.75);
      expect(draft.currency, 'MYR');
      expect(draft.merchantName, 'Cafe');
      expect(draft.notes, 'lunch');
      expect(draft.rawText, ' original\ntext ');
      expect(identical(draft.image, image), isTrue);
      expect(draft.toMultipartFields().keys.toSet(), {
        'merchantName',
        'receiptDate',
        'totalAmount',
        'category',
        'notes',
        'rawText',
      });
      expect(draft.toMultipartFields()['totalAmount'], '18.75');
    },
  );

  testWidgets(
    'Missing values stay empty, date cancellation stays empty, and Save validates inline',
    (tester) async {
      await _show(tester, missing: true);
      for (final key in ['merchantName', 'receiptDate', 'totalAmount']) {
        expect(
          tester.widget<TextFormField>(find.byKey(Key(key))).controller!.text,
          isEmpty,
        );
      }
      await tester.ensureVisible(find.byKey(const Key('receiptDate')));
      await tester.tap(find.byKey(const Key('receiptDate')));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('receiptDate')))
            .controller!
            .text,
        isEmpty,
      );
      await tester.ensureVisible(find.text('Save Receipt'));
      await tester.tap(find.text('Save Receipt'));
      await tester.pumpAndSettle();
      expect(find.text('Enter the merchant name.'), findsOneWidget);
      expect(find.text('Choose the receipt date.'), findsOneWidget);
      expect(find.text('Choose an expense category.'), findsOneWidget);
      expect(find.textContaining('ready for saving'), findsNothing);
    },
  );

  testWidgets(
    'Edits survive image viewing and dirty back asks for confirmation',
    (tester) async {
      await _show(tester);
      await tester.ensureVisible(find.byKey(const Key('merchantName')));
      await tester.enterText(
        find.byKey(const Key('merchantName')),
        'Corrected Cafe',
      );
      await tester.ensureVisible(find.text('View Image'));
      await tester.tap(find.text('View Image'));
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await tester.tap(find.byTooltip('Close image'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('merchantName')))
            .controller!
            .text,
        'Corrected Cafe',
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Discard your changes?'), findsOneWidget);
      await tester.tap(find.text('Keep Editing'));
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptReviewScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Valid form submits reviewed draft and preserves edits after explicit rejection',
    (tester) async {
      ReceiptDraft? draft;
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _show(tester, onDraft: (value) => draft = value);
      await tester.ensureVisible(find.byKey(const Key('notes')));
      await tester.enterText(find.byKey(const Key('notes')), ' lunch ');
      await tester.ensureVisible(find.text('Save Receipt'));
      await tester.tap(find.text('Save Receipt'));
      await tester.pumpAndSettle();
      expect(draft, isNotNull);
      expect(draft!.receiptDate, '2026-12-09');
      expect(draft!.notes, 'lunch');
      expect(draft!.totalCents, 1875);
      expect(find.text('Review the fields and try again.'), findsOneWidget);
    },
  );
}

Future<void> _show(
  WidgetTester tester, {
  bool missing = false,
  ValueChanged<ReceiptDraft>? onDraft,
}) async {
  final result = ReceiptScanResult(
    merchantName: missing ? null : 'Cafe',
    receiptDate: missing ? null : '2026-12-09',
    totalAmount: missing ? null : 18.75,
    currency: 'MYR',
    category: missing ? 'unsupported' : 'Food & Beverage',
    missingFields: missing
        ? ['merchantName', 'receiptDate', 'totalAmount']
        : [],
    requiresReview: true,
    rawText: 'Original OCR text',
    lines: [],
    totalLines: 1,
    totalCharacters: 17,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: ReceiptReviewScreen(
        result: result,
        image: _image(),
        onDraftValidated: onDraft,
        receiptService: _RejectedSaveService(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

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

class _RejectedSaveService extends ReceiptService {
  @override
  Future<ReceiptSaveResult> saveScannedReceipt(ReceiptDraft draft) async {
    throw const ReceiptSaveException('Review the fields and try again.');
  }
}
