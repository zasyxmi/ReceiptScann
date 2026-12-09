import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:mobile_app/config/api_config.dart';
import 'package:mobile_app/models/receipt_scan_result.dart';
import 'package:mobile_app/services/receipt_image_service.dart';
import 'package:mobile_app/services/receipt_service.dart';

Map<String, dynamic> scanData({num? amount = 18.75}) => {
  'merchantName': null,
  'receiptDate': '2026-11-26',
  'totalAmount': amount,
  'currency': 'MYR',
  'category': 'Others',
  'missingFields': ['merchantName'],
  'requiresReview': true,
  'rawText': 'test fixture',
  'lines': ['test fixture'],
  'totalLines': 1,
  'totalCharacters': 12,
};

String _success() => jsonEncode({'success': true, 'data': scanData()});
ReceiptImage _image() {
  final bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
  );
  return ReceiptImage(
    file: XFile.fromData(bytes, path: 'misleading.txt'),
    bytes: bytes,
    mimeType: 'image/png',
  );
}

void main() {
  test(
    'Model preserves nulls, date, review flags, and integer/double amounts',
    () {
      for (final amount in [18, 18.75, null]) {
        final result = ReceiptScanResult.fromJson(scanData(amount: amount));
        expect(result.totalAmount, amount?.toDouble());
        expect(result.merchantName, isNull);
        expect(result.receiptDate, '2026-11-26');
        expect(result.missingFields, ['merchantName']);
        expect(result.requiresReview, isTrue);
      }
      final data = scanData()..['receiptDate'] = null;
      expect(ReceiptScanResult.fromJson(data).receiptDate, isNull);
    },
  );

  test('Model rejects malformed types and invalid dates', () {
    for (final field in <String, dynamic>{
      'totalAmount': '18.75',
      'receiptDate': '2026-02-30',
      'requiresReview': 'true',
      'missingFields': [3],
      'totalLines': -1,
    }.entries) {
      expect(
        () => ReceiptScanResult.fromJson(scanData()..[field.key] = field.value),
        throwsFormatException,
      );
    }
  });

  test(
    'Multipart uses validated MIME, field image, token and generated boundary',
    () async {
      final client = _Client((request, count) async {
        expect(request.url.toString(), ApiConfig.receiptScan);
        expect(request.method, 'POST');
        expect(request.headers['Authorization'], 'Bearer test-token');
        final multipart = request as http.MultipartRequest;
        expect(multipart.files.single.field, 'image');
        expect(multipart.files.single.contentType.toString(), 'image/png');
        expect(multipart.files.single.filename, 'receipt.png');
        await request.finalize().toBytes();
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data; boundary='),
        );
        return _response(200, _success());
      });
      final service = ReceiptService(
        userIdProvider: () => 'user-1',
        tokenProvider: ({bool forceRefresh = false}) async => 'test-token',
        clientFactory: () => client,
      );
      expect((await service.scanReceipt(_image())).totalAmount, 18.75);
      expect(client.closed, isTrue);
      expect(client.calls, 1);
    },
  );

  test(
    'Explicit 401 refreshes once; repeated rejection stops before OCR',
    () async {
      final refreshes = <bool>[];
      final client = _Client(
        (request, count) async => _response(count == 1 ? 401 : 200, _success()),
      );
      final service = ReceiptService(
        userIdProvider: () => 'user-1',
        tokenProvider: ({bool forceRefresh = false}) async {
          refreshes.add(forceRefresh);
          return forceRefresh ? 'fresh-test-token' : 'old-test-token';
        },
        clientFactory: () => client,
      );
      await service.scanReceipt(_image());
      expect(refreshes, [false, true]);
      expect(client.calls, 2);
      final denied = _Client((request, count) async => _response(401, '{}'));
      await expectLater(
        ReceiptService(
          userIdProvider: () => 'user-1',
          tokenProvider: ({bool forceRefresh = false}) async => 'test-token',
          clientFactory: () => denied,
        ).scanReceipt(_image()),
        throwsA(isA<ReceiptScanException>()),
      );
      expect(denied.calls, 2);
    },
  );

  test(
    'Missing auth sends no request; HTTP errors and bad JSON do not retry',
    () async {
      final noAuth = _Client(
        (request, count) async => _response(200, _success()),
      );
      await expectLater(
        ReceiptService(
          userIdProvider: () => 'user-1',
          tokenProvider: ({bool forceRefresh = false}) async => null,
          clientFactory: () => noAuth,
        ).scanReceipt(_image()),
        throwsA(isA<ReceiptScanException>()),
      );
      expect(noAuth.calls, 0);
      expect(noAuth.closed, isTrue);
      for (final status in [400, 403, 413, 415, 422, 429, 500, 200]) {
        final client = _Client(
          (request, count) async =>
              _response(status, 'not JSON or a safe backend message'),
        );
        await expectLater(
          ReceiptService(
            userIdProvider: () => 'user-1',
            tokenProvider: ({bool forceRefresh = false}) async => 'test-token',
            clientFactory: () => client,
          ).scanReceipt(_image()),
          throwsA(isA<ReceiptScanException>()),
        );
        expect(client.calls, 1);
        expect(client.closed, isTrue);
      }
    },
  );

  test(
    'Complete response timeout and network failures close client without retry',
    () async {
      final body = StreamController<List<int>>();
      final client = _Client(
        (request, count) async => http.StreamedResponse(body.stream, 200),
      );
      final service = ReceiptService(
        userIdProvider: () => 'user-1',
        tokenProvider: ({bool forceRefresh = false}) async => 'test-token',
        clientFactory: () => client,
        timeout: const Duration(milliseconds: 10),
      );
      await expectLater(
        service.scanReceipt(_image()),
        throwsA(
          isA<ReceiptScanException>().having(
            (e) => e.message,
            'message',
            contains('timed out'),
          ),
        ),
      );
      expect(client.calls, 1);
      expect(client.closed, isTrue);
      await body.close();
      final failed = _Client(
        (request, count) async => throw http.ClientException('test failure'),
      );
      await expectLater(
        ReceiptService(
          userIdProvider: () => 'user-1',
          tokenProvider: ({bool forceRefresh = false}) async => 'test-token',
          clientFactory: () => failed,
        ).scanReceipt(_image()),
        throwsA(isA<ReceiptScanException>()),
      );
      expect(failed.calls, 1);
      expect(failed.closed, isTrue);
    },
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
