import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:mobile_app/exceptions/receipt_api_exception.dart';
import 'package:mobile_app/models/receipt_draft.dart';
import 'package:mobile_app/models/receipt_scan_result.dart';
import 'package:mobile_app/models/receipt_save_result.dart';
import 'package:mobile_app/screens/receipt/receipt_review_screen.dart';
import 'package:mobile_app/screens/receipt/receipt_scanner_screen.dart';
import 'package:mobile_app/screens/receipt/receipt_success_screen.dart';
import 'package:mobile_app/services/receipt_image_service.dart';
import 'package:mobile_app/services/receipt_service.dart';
import 'package:mobile_app/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'API errors classify statuses, sanitize bodies and honor Retry-After',
    () {
      for (final status in [
        400,
        401,
        403,
        404,
        413,
        415,
        422,
        429,
        500,
        502,
        503,
        504,
      ]) {
        final error = ReceiptApiException.fromResponse(
          http.Response('<html>private-server-detail</html>', status),
        );
        expect(error.statusCode, status);
        expect(error.message, isNot(contains('private-server-detail')));
        expect(error.message, isNot(contains('<html>')));
      }
      expect(
        ReceiptApiException.fromResponse(
          http.Response('{"message":"Please verify your email address"}', 403),
        ).message,
        contains('verify your email'),
      );
      expect(
        ReceiptApiException.fromResponse(
          http.Response('{"message":"untrusted secret"}', 403),
        ).message,
        isNot(contains('untrusted secret')),
      );
      final limit = ReceiptApiException.fromResponse(
        http.Response('{}', 429, headers: {'retry-after': '45'}),
      );
      expect(limit.kind, ReceiptErrorKind.rateLimit);
      expect(limit.retryAfterSeconds, 45);
      expect(limit.message, contains('45 seconds'));
    },
  );

  test(
    'Draft from a different OCR owner is rejected before any request',
    () async {
      final client = _Client((request) async => _response(201));
      final service = _service(client, uid: () => 'new-user');
      await expectLater(
        service.saveScannedReceipt(_draft(owner: 'old-user')),
        throwsA(
          isA<ReceiptSaveException>().having(
            (e) => e.kind,
            'kind',
            ReceiptErrorKind.authentication,
          ),
        ),
      );
      expect(client.calls, 0);
    },
  );

  test('Session change interrupts pending OCR and cancels session subscription promptly', () async {
    var uid = 'user-1';
    var cancelled = false;
    final changes = StreamController<String?>(
      sync: true,
      onCancel: () => cancelled = true,
    );
    final started = Completer<void>();
    final reply = Completer<http.StreamedResponse>();
    final client = _Client((request) {
      started.complete();
      return reply.future;
    });
    final service = _service(
      client,
      uid: () => uid,
      changes: () => changes.stream,
    );
    final expectation = expectLater(
      service.scanReceipt(_image()),
      throwsA(
        isA<ReceiptScanException>().having(
          (e) => e.kind,
          'kind',
          ReceiptErrorKind.authentication,
        ),
      ),
    );
    await started.future;
    uid = 'user-2';
    changes.add(uid);
    await expectation.timeout(const Duration(seconds: 1));
    expect(client.closed, isTrue);
    expect(cancelled, isTrue);
    expect(client.calls, 1);
    reply.complete(_response(500));
    await changes.close();
  });

  test(
    'Disposal stops pending token retrieval and cannot send a late upload',
    () async {
      final token = Completer<String?>();
      final client = _Client((request) async => _response(200));
      final service = ReceiptService(
        userIdProvider: () => 'user-1',
        clientFactory: () => client,
        tokenProvider: ({bool forceRefresh = false}) => token.future,
      );
      final expectation = expectLater(
        service.scanReceipt(_image()),
        throwsA(isA<ReceiptScanException>()),
      );
      service.dispose();
      await expectation.timeout(const Duration(seconds: 1));
      token.complete('test-token');
      await Future<void>.delayed(Duration.zero);
      expect(client.calls, 0);
      expect(client.closed, isTrue);
    },
  );

  testWidgets(
    'Ambiguous save stays blocked when review is reopened with the same flow service',
    (tester) async {
      final client = _Client((request) async => _response(500));
      final service = _service(client);
      await tester.runAsync(() async {
        await expectLater(
          service.saveScannedReceipt(_draft()),
          throwsA(isA<ReceiptSaveException>()),
        );
      });
      expect(service.hasUnconfirmedSave, isTrue);
      await expectLater(
        service.saveScannedReceipt(_draft()),
        throwsA(isA<ReceiptSaveException>()),
      );
      expect(client.calls, 1);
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
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
      expect(
        find.textContaining('receipt may already have been saved'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Lost-data failure shows one inline error and unlocks picker actions',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ReceiptScannerScreen(imagePicker: _LostPicker()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unable to select image'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNotNull,
      );
      expect(
        tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'Long receipt details and large MYR amounts fit a small success screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final draft = ReceiptDraft.create(
        merchantName: 'Merchant ' * 16,
        receiptDate: '2026-12-09',
        amount: '1000000.00',
        category: 'Bills & Utilities',
        notes: '',
        rawText: 'long text\n' * 200,
        image: _image(),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ReceiptSuccessScreen(
            draft: draft,
            saved: const ReceiptSaveResult(
              receiptId: 'id',
              imagePath: 'receipts/user-1/image.png',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Scan Another Receipt'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}

ReceiptService _service(
  _Client client, {
  String? Function()? uid,
  Stream<String?> Function()? changes,
}) => ReceiptService(
  userIdProvider: uid ?? () => 'user-1',
  sessionChanges: changes,
  clientFactory: () => client,
  tokenProvider: ({bool forceRefresh = false}) async => 'test-token',
);
ReceiptDraft _draft({String? owner}) => ReceiptDraft.create(
  merchantName: 'Cafe',
  receiptDate: '2026-12-09',
  amount: '18.75',
  category: 'Food & Beverage',
  notes: '',
  rawText: 'original OCR',
  image: _image(),
  ownerUserId: owner,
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

http.StreamedResponse _response(int status) =>
    http.StreamedResponse(Stream.value(utf8.encode('{}')), status);

class _Client extends http.BaseClient {
  _Client(this.respond);
  final Future<http.StreamedResponse> Function(http.BaseRequest) respond;
  int calls = 0;
  bool closed = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    calls++;
    return respond(request);
  }

  @override
  void close() => closed = true;
}

class _LostPicker extends ImagePicker {
  @override
  Future<LostDataResponse> retrieveLostData() async =>
      throw PlatformException(code: 'recovery_failed');
}
