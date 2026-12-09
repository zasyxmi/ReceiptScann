import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:mobile_app/config/api_config.dart';
import 'package:mobile_app/models/receipt_draft.dart';
import 'package:mobile_app/services/receipt_image_service.dart';
import 'package:mobile_app/services/receipt_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Save sends exact fields and actual PNG MIME, and accepts only confirmed 201', () async {
    final client = _Client((request, count) async {
      expect(request.url.toString(), ApiConfig.receiptScanned);
      expect(request.headers['Authorization'], 'Bearer test-token');
      final multipart = request as http.MultipartRequest;
      expect(multipart.fields, _draft().toMultipartFields());
      expect(multipart.fields.keys, isNot(contains('userId')));
      expect(multipart.files.single.field, 'image');
      expect(multipart.files.single.contentType.toString(), 'image/png');
      await multipart.finalize().toBytes();
      expect(
        multipart.headers['content-type'],
        startsWith('multipart/form-data; boundary='),
      );
      return _response(201, _saved);
    });
    final result = await _service(client).saveScannedReceipt(_draft());
    expect(result.receiptId, 'receipt-123');
    expect(result.imagePath, 'receipts/user-1/image.png');
    expect(client.calls, 1);
    expect(client.closed, isTrue);
  });

  test(
    'Missing or changed original image is rejected before sending',
    () async {
      final client = _Client((r, n) async => _response(201, _saved));
      final image = _image();
      final missing = ReceiptImage(
        file: XFile('missing-receiptscan-save.png'),
        bytes: image.bytes,
        mimeType: image.mimeType,
      );
      await expectLater(
        _service(client).saveScannedReceipt(_draft(image: missing)),
        throwsA(
          isA<ReceiptSaveException>().having(
            (e) => e.outcomeUnknown,
            'unknown',
            isFalse,
          ),
        ),
      );
      expect(client.calls, 0);
      final changed = ReceiptImage(
        file: image.file,
        bytes: image.bytes.sublist(0, 15),
        mimeType: image.mimeType,
      );
      await expectLater(
        _service(client).saveScannedReceipt(_draft(image: changed)),
        throwsA(isA<ReceiptSaveException>()),
      );
      expect(client.calls, 0);
    },
  );

  test('Only explicit 401 refreshes once for the same user', () async {
    final refreshes = <bool>[];
    final client = _Client(
      (r, n) async => _response(n == 1 ? 401 : 201, _saved),
    );
    await ReceiptService(
      userIdProvider: () => 'user-1',
      clientFactory: () => client,
      tokenProvider: ({bool forceRefresh = false}) async {
        refreshes.add(forceRefresh);
        return 'test-token';
      },
    ).saveScannedReceipt(_draft());
    expect(refreshes, [false, true]);
    expect(client.calls, 2);
  });

  test('Session change before upload prevents submission', () async {
    var uid = 'user-1';
    final client = _Client((r, n) async => _response(201, _saved));
    final service = ReceiptService(
      userIdProvider: () => uid,
      clientFactory: () => client,
      tokenProvider: ({bool forceRefresh = false}) async {
        uid = 'user-2';
        return 'test-token';
      },
    );
    await expectLater(
      service.saveScannedReceipt(_draft()),
      throwsA(
        isA<ReceiptSaveException>().having(
          (e) => e.outcomeUnknown,
          'unknown',
          isFalse,
        ),
      ),
    );
    expect(client.calls, 0);
  });

  test(
    'Session change after submission never confirms success or retries',
    () async {
      var uid = 'user-1';
      final client = _Client((r, n) async {
        uid = 'user-2';
        return _response(201, _saved);
      });
      await expectLater(
        _service(client, uid: () => uid).saveScannedReceipt(_draft()),
        throwsA(
          isA<ReceiptSaveException>().having(
            (e) => e.outcomeUnknown,
            'unknown',
            isTrue,
          ),
        ),
      );
      expect(client.calls, 1);
    },
  );

  test('Explicit validation/access rejection permits correction without auto retry', () async {
    for (final status in [400, 401, 403, 413, 415, 429]) {
      final client = _Client((r, n) async => _response(status, '{}'));
      await expectLater(
        _service(client).saveScannedReceipt(_draft()),
        throwsA(
          isA<ReceiptSaveException>().having(
            (e) => e.outcomeUnknown,
            'unknown',
            isFalse,
          ),
        ),
      );
      expect(client.calls, status == 401 ? 2 : 1);
      expect(client.closed, isTrue);
    }
  });

  test('500, invalid JSON, and wrong-owner success paths are ambiguous and never retried', () async {
    for (final response in [
      (500, '{}'),
      (201, 'not json'),
      (201, _saved.replaceAll('user-1', 'user-2')),
    ]) {
      final client = _Client(
        (r, n) async => _response(response.$1, response.$2),
      );
      await expectLater(
        _service(client).saveScannedReceipt(_draft()),
        throwsA(
          isA<ReceiptSaveException>().having(
            (e) => e.outcomeUnknown,
            'unknown',
            isTrue,
          ),
        ),
      );
      expect(client.calls, 1);
      expect(client.closed, isTrue);
    }
  });

  test('Full-response timeout closes resources and reports unknown status without retry', () async {
    final body = StreamController<List<int>>();
    final client = _Client(
      (r, n) async => http.StreamedResponse(body.stream, 201),
    );
    final service = _service(
      client,
      timeout: const Duration(milliseconds: 100),
    );
    await expectLater(
      service.saveScannedReceipt(_draft()),
      throwsA(
        isA<ReceiptSaveException>().having(
          (e) => e.outcomeUnknown,
          'unknown',
          isTrue,
        ),
      ),
    );
    expect(client.calls, 1);
    expect(client.closed, isTrue);
    await body.close();
  });
}

const _saved =
    '{"success":true,"receiptId":"receipt-123","imagePath":"receipts/user-1/image.png"}';
ReceiptService _service(
  _Client client, {
  String? Function()? uid,
  Duration timeout = const Duration(seconds: 60),
}) => ReceiptService(
  userIdProvider: uid ?? () => 'user-1',
  clientFactory: () => client,
  timeout: timeout,
  tokenProvider: ({bool forceRefresh = false}) async => 'test-token',
);
ReceiptDraft _draft({ReceiptImage? image}) => ReceiptDraft.create(
  merchantName: ' Cafe ',
  receiptDate: '2026-12-09',
  amount: '18.75',
  category: 'Food & Beverage',
  notes: ' lunch ',
  rawText: ' original\nOCR ',
  image: image ?? _image(),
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

http.StreamedResponse _response(int status, String body) =>
    http.StreamedResponse(Stream.value(utf8.encode(body)), status);

class _Client extends http.BaseClient {
  _Client(this.respond);
  final Future<http.StreamedResponse> Function(http.BaseRequest, int) respond;
  int calls = 0;
  bool closed = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      respond(request, ++calls);
  @override
  void close() => closed = true;
}
