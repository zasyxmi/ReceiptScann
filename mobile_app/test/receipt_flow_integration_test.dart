import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:mobile_app/config/api_config.dart';
import 'package:mobile_app/models/receipt_save_result.dart';
import 'package:mobile_app/models/receipt_scan_result.dart';
import 'package:mobile_app/models/receipt_draft.dart';
import 'package:mobile_app/screens/receipt/receipt_scanner_screen.dart';
import 'package:mobile_app/screens/receipt/receipt_preview_screen.dart';
import 'package:mobile_app/screens/receipt/receipt_review_screen.dart';
import 'package:mobile_app/screens/receipt/receipt_success_screen.dart';
import 'package:mobile_app/services/receipt_image_service.dart';
import 'package:mobile_app/services/receipt_service.dart';
import 'package:mobile_app/theme/app_theme.dart';

void main() {
  for (final backAfterScanAnother in [false, true]) {
    testWidgets(
      'Mocked gallery to OCR to edited save; Dashboard reused (back after scan another: $backAfterScanAnother)',
      (tester) async {
        final requests = <String>[];
        final clients = <_ApiClient>[];
        final picker = _Picker();
        var confirmed = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    final result = await Navigator.of(context)
                        .push<ReceiptSaveResult>(
                          MaterialPageRoute<ReceiptSaveResult>(
                            builder: (_) => ReceiptScannerScreen(
                              imagePicker: picker,
                              receiptServiceFactory: () => ReceiptService(
                                userIdProvider: () => 'test-user',
                                tokenProvider: ({
                                  bool forceRefresh = false,
                                }) async => 'test-token',
                                clientFactory: () {
                                  final client = _ApiClient(requests);
                                  clients.add(client);
                                  return client;
                                },
                              ),
                            ),
                          ),
                        );
                    if (result != null) confirmed++;
                  },
                  child: const Text('Authenticated Dashboard Entry'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Authenticated Dashboard Entry'));
        await tester.pumpAndSettle();
        for (var round = 0; round < 2; round++) {
          expect(find.byType(ReceiptScannerScreen), findsOneWidget);
          expect(find.byType(ReceiptPreviewScreen), findsNothing);
          await tester.ensureVisible(find.text('Choose from Gallery'));
          await tester.tap(find.text('Choose from Gallery'));
          await _waitFor<ReceiptPreviewScreen>(tester);
          expect(find.text('Review Receipt'), findsNothing);
          await tester.ensureVisible(find.text('Scan Receipt'));
          await tester.tap(find.text('Scan Receipt'));
          await _waitFor<ReceiptReviewScreen>(tester);
          expect(
            tester
                .widget<TextFormField>(find.byKey(const Key('notes')))
                .controller!
                .text,
            isEmpty,
          );
          await tester.ensureVisible(find.byKey(const Key('notes')));
          await tester.enterText(
            find.byKey(const Key('notes')),
            ' reviewed notes ',
          );
          await tester.ensureVisible(find.text('Save Receipt'));
          await tester.tap(find.text('Save Receipt'));
          await _waitFor<ReceiptSuccessScreen>(tester);
          expect(find.text('Receipt Saved Successfully'), findsOneWidget);
          final action = round == 0
              ? 'Scan Another Receipt'
              : 'Back to Dashboard';
          await tester.ensureVisible(find.text(action));
          await tester.tap(find.text(action));
          await tester.pumpAndSettle();
          if (backAfterScanAnother) {
            // A normal back after saving must still return the save result so
            // the existing Dashboard can refresh history without another save.
            await tester.pageBack();
            await tester.pumpAndSettle();
            break;
          }
        }
        expect(find.byType(ReceiptScannerScreen), findsNothing);
        expect(find.byType(ReceiptPreviewScreen), findsNothing);
        expect(find.byType(ReceiptReviewScreen), findsNothing);
        expect(find.byType(ReceiptSuccessScreen), findsNothing);
        expect(find.text('Authenticated Dashboard Entry'), findsOneWidget);
        expect(confirmed, 1);
        expect(picker.picks, backAfterScanAnother ? 1 : 2);
        expect(requests, [
          if (!backAfterScanAnother) ApiConfig.receiptScan,
          if (!backAfterScanAnother) ApiConfig.receiptScanned,
          ApiConfig.receiptScan,
          ApiConfig.receiptScanned,
        ]);
        expect(clients.every((client) => client.closed), isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Late save response cannot open success over a route that replaced review',
    (tester) async {
      final pending = _PendingSave();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ReceiptReviewScreen(
                      result: _result(),
                      image: _image(),
                      receiptService: pending,
                    ),
                  ),
                ),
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
      final context = tester.element(find.byType(ReceiptReviewScreen));
      // Simulate external navigation while the request is pending. The review is
      // still mounted below this route; mounted alone is not sufficient.
      unawaited(
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Other screen')),
          ),
        ),
      );
      await tester.pump();
      pending.result.complete(
        const ReceiptSaveResult(
          receiptId: 'saved-id',
          imagePath: 'receipts/test-user/image.png',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Other screen'), findsOneWidget);
      expect(find.byType(ReceiptSuccessScreen), findsNothing);
    },
  );
}

Future<void> _waitFor<T>(WidgetTester tester) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    if (find.byType(T).evaluate().isNotEmpty) {
      await tester.pumpAndSettle();
      return;
    }
  }
  fail('Expected $T in the connected scanner workflow');
}

ReceiptScanResult _result() => const ReceiptScanResult(
  merchantName: 'Test Cafe',
  receiptDate: '2026-12-09',
  totalAmount: 18.75,
  currency: 'MYR',
  category: 'Food & Beverage',
  missingFields: [],
  requiresReview: true,
  rawText: 'fixture OCR text',
  lines: [],
  totalLines: 1,
  totalCharacters: 16,
);
ReceiptImage _image() {
  final bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
  );
  return ReceiptImage(
    file: XFile.fromData(bytes, path: 'fixture.png'),
    bytes: bytes,
    mimeType: 'image/png',
  );
}

class _Picker extends ImagePicker {
  int picks = 0;
  @override
  Future<LostDataResponse> retrieveLostData() async => LostDataResponse.empty();
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    expect(source, ImageSource.gallery);
    picks++;
    return _image().file;
  }
}

class _ApiClient extends http.BaseClient {
  _ApiClient(this.requests);
  final List<String> requests;
  bool closed = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request.url.toString());
    expect(request.headers['Authorization'], 'Bearer test-token');
    final multipart = request as http.MultipartRequest;
    expect(multipart.files.single.field, 'image');
    expect(multipart.files.single.contentType.toString(), 'image/png');
    if (request.url.toString() == ApiConfig.receiptScanned) {
      expect(multipart.fields, {
        'merchantName': 'Test Cafe',
        'receiptDate': '2026-12-09',
        'totalAmount': '18.75',
        'category': 'Food & Beverage',
        'rawText': 'fixture OCR text',
        'notes': 'reviewed notes',
      });
      return http.StreamedResponse(
        Stream.value(
          utf8.encode(
            '{"success":true,"receiptId":"saved-id","imagePath":"receipts/test-user/image.png"}',
          ),
        ),
        201,
      );
    }
    final data = {
      'merchantName': 'Test Cafe',
      'receiptDate': '2026-12-09',
      'totalAmount': 18.75,
      'currency': 'MYR',
      'category': 'Food & Beverage',
      'missingFields': [],
      'requiresReview': true,
      'rawText': 'fixture OCR text',
      'lines': [],
      'totalLines': 1,
      'totalCharacters': 16,
    };
    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode({'success': true, 'data': data}))),
      200,
    );
  }

  @override
  void close() => closed = true;
}

class _PendingSave extends ReceiptService {
  final result = Completer<ReceiptSaveResult>();
  @override
  Future<ReceiptSaveResult> saveScannedReceipt(ReceiptDraft draft) =>
      result.future;
}
