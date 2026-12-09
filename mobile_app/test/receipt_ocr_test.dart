import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_app/models/receipt_scan_result.dart';
import 'package:mobile_app/screens/receipt/receipt_preview_screen.dart';
import 'package:mobile_app/screens/receipt/receipt_review_screen.dart';
import 'package:mobile_app/services/receipt_image_service.dart';
import 'package:mobile_app/services/receipt_service.dart';
import 'package:mobile_app/theme/app_theme.dart';

void main() {
  testWidgets(
    'Explicit scan locks actions and opens review without repeated OCR',
    (tester) async {
      final service = _ScanService();
      final image = await _showPreview(tester, service);
      expect(service.calls, 0);
      await tester.ensureVisible(find.text('Scan Receipt'));
      final scan = tester
          .widget<ElevatedButton>(find.byType(ElevatedButton))
          .onPressed!;
      scan();
      scan();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(service.calls, 1);
      expect(identical(service.image, image), isTrue);
      expect(find.text('Analyzing Receipt...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      for (final button in tester.widgetList<OutlinedButton>(
        find.byType(OutlinedButton),
      )) {
        expect(button.onPressed, isNull);
      }
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
      service.pending.complete(_result());
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptReviewScreen), findsOneWidget);
      expect(
        identical(
          tester
              .widget<ReceiptReviewScreen>(find.byType(ReceiptReviewScreen))
              .image,
          image,
        ),
        isTrue,
      );
      expect(
        find.textContaining('Complete missing or invalid information:'),
        findsOneWidget,
      );
      expect(find.text('0.00'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(service.calls, 1);
      await tester.ensureVisible(find.text('Review Receipt'));
      await tester.tap(find.text('Review Receipt'));
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptReviewScreen), findsOneWidget);
      expect(service.calls, 1);
    },
  );

  testWidgets(
    'Failure preserves preview and allows manual retry; disposal is safe',
    (tester) async {
      final service = _ScanService();
      await _showPreview(tester, service);
      tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed!();
      await tester.pump();
      service.pending.completeError(
        const ReceiptScanException('No readable text was detected.'),
      );
      await tester.pumpAndSettle();
      expect(find.text('No readable text was detected.'), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(service.calls, 1);
      service.pending = Completer<ReceiptScanResult>();
      tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed!();
      await tester.pump();
      expect(service.calls, 2);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(service.disposed, isTrue);
      service.pending.complete(_result());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}

Future<ReceiptImage> _showPreview(
  WidgetTester tester,
  ReceiptService service,
) async {
  final bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
  );
  final image = ReceiptImage(
    file: XFile.fromData(bytes, path: 'receipt.png'),
    bytes: bytes,
    mimeType: 'image/png',
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: ReceiptPreviewScreen(
        image: image,
        imageService: ReceiptImageService(),
        receiptService: service,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return image;
}

ReceiptScanResult _result() => ReceiptScanResult.fromJson({
  'merchantName': null,
  'receiptDate': null,
  'totalAmount': null,
  'currency': 'MYR',
  'category': 'Others',
  'missingFields': ['merchantName', 'receiptDate', 'totalAmount'],
  'requiresReview': true,
  'rawText': 'fixture',
  'lines': ['fixture'],
  'totalLines': 1,
  'totalCharacters': 7,
});

class _ScanService extends ReceiptService {
  Completer<ReceiptScanResult> pending = Completer<ReceiptScanResult>();
  int calls = 0;
  bool disposed = false;
  ReceiptImage? image;
  @override
  Future<ReceiptScanResult> scanReceipt(ReceiptImage image) {
    calls++;
    this.image = image;
    return pending.future;
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}
