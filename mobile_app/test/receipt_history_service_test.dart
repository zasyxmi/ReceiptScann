import 'dart:async';

import 'package:mobile_app/models/manual_receipt_draft.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_app/config/api_config.dart';
import 'package:mobile_app/exceptions/receipt_api_exception.dart';
import 'package:mobile_app/models/receipt_model.dart';
import 'package:mobile_app/services/receipt_service.dart';

Map<String, dynamic> receiptFixture({
  String id = 'receipt-1',
  String uid = 'user-1',
  String source = 'manual',
  String merchant = 'Cafe',
  String date = '2026-12-09',
  num amount = 18.75,
}) => {
  'id': id,
  'userId': uid,
  'merchantName': merchant,
  'receiptDate': date,
  'totalAmount': amount,
  'currency': 'MYR',
  'category': 'Food & Beverage',
  'source': source,
  'notes': '',
  'items': [],
  'imagePath': source == 'scan' ? 'receipts/$uid/image.png' : null,
  'hasImage': source == 'scan',
  'imageEndpoint': source == 'scan' ? '/api/receipts/$id/image' : null,
  'createdAt': {'_seconds': 1796803200, '_nanoseconds': 123000000},
  'updatedAt': null,
};
void main() {
  ManualReceiptDraft manual({String amount = '15.50'}) => ManualReceiptDraft(
    merchantName: ' Cafe ',
    receiptDate: '2026-12-09',
    amount: amount,
    category: 'Food & Beverage',
    notes: ' Dinner ',
    ownerUserId: 'user-1',
  );

  test('Mutation response limits and redirects remain unconfirmed; rate limit preserves delay', () async {
    for (final status in [200, 302]) {
      final client = _Client(
        (r, n) async => http.StreamedResponse(
          Stream.value([]),
          status,
          contentLength: 5242881,
        ),
      );
      await expectLater(
        _service(client).deleteReceipt('receipt-1', ownerUserId: 'user-1'),
        throwsA(
          isA<ReceiptApiException>().having(
            (e) => e.outcomeUnknown,
            'unconfirmed',
            true,
          ),
        ),
      );
      expect(client.calls, 1);
      expect(client.closed, true);
    }
    final client = _Client(
      (r, n) async => http.StreamedResponse(
        Stream.value([]),
        429,
        headers: {'retry-after': '12'},
      ),
    );
    await expectLater(
      _service(client).deleteReceipt('receipt-1', ownerUserId: 'user-1'),
      throwsA(
        isA<ReceiptApiException>().having(
          (e) => e.retryAfterSeconds,
          'retry delay',
          12,
        ),
      ),
    );
  });
  test('Query validation rejects unsupported options before HTTP', () async {
    final client = _Client((r, n) async => _response(200, _list([])));
    for (final query in [
      () => _service(client).getReceipts(category: 'All Categories'),
      () => _service(client).getReceipts(month: '2026-13'),
      () => _service(client).getReceipts(sort: 'highest'),
    ]) {
      await expectLater(query(), throwsA(isA<ReceiptApiException>()));
    }
    expect(client.calls, 0);
  });
  test('Search special characters encode safely and inactive parameters are omitted', () async {
    final client = _Client((request, count) async {
      expect(request.url.queryParameters, {
        'search': "McDonald's & Cafe",
        'sort': 'oldest',
      });
      return _response(200, _list([]));
    });
    await _service(client).getReceipts(
      search: " McDonald's & Cafe ",
      category: '',
      month: '',
      sort: 'oldest',
    );
  });
  test(
    'PUT JSON and DELETE accept authoritative response without image',
    () async {
      for (final method in ['PUT', 'DELETE']) {
        final client = _Client((request, count) async {
          expect(request.method, method);
          expect(request.followRedirects, false);
          expect(request.url.path, '/api/receipts/receipt-1');
          if (method == 'PUT') {
            final json = jsonDecode((request as http.Request).body) as Map;
            expect(json.keys.toSet(), {
              'merchantName',
              'receiptDate',
              'totalAmount',
              'category',
              'notes',
            });
            expect(json['totalAmount'], isA<num>());
          }
          return _response(
            200,
            '{"success":true,"receiptId":"receipt-1","imageDeleted":false}',
          );
        });
        final service = _service(client);
        if (method == 'PUT') {
          await service.updateReceipt('receipt-1', manual());
        } else {
          await service.deleteReceipt('receipt-1', ownerUserId: 'user-1');
        }
        expect(client.closed, true);
        expect(client.calls, 1);
      }
    },
  );
  test(
    'Ambiguous mutations do not retry or accept a wrong receipt ID',
    () async {
      for (final scenario in [
        (500, '{}'),
        (200, '{"success":true,"receiptId":"wrong","imageDeleted":true}'),
      ]) {
        final client = _Client(
          (r, n) async => _response(scenario.$1, scenario.$2),
        );
        await expectLater(
          _service(client).deleteReceipt('receipt-1', ownerUserId: 'user-1'),
          throwsA(
            isA<ReceiptApiException>().having(
              (e) => e.outcomeUnknown,
              'unknown',
              true,
            ),
          ),
        );
        expect(client.calls, 1);
        expect(client.closed, true);
      }
    },
  );
  test('Manual save sends only validated JSON fields and accepts missing imagePath', () async {
    final client = _Client((request, count) async {
      expect(request.method, 'POST');
      expect(request.url.toString(), ApiConfig.receipts);
      expect(request.followRedirects, false);
      final body = jsonDecode((request as http.Request).body);
      expect(body, {
        'merchantName': 'Cafe',
        'receiptDate': '2026-12-09',
        'totalAmount': 15.5,
        'category': 'Food & Beverage',
        'notes': 'Dinner',
      });
      return _response(201, '{"success":true,"receiptId":"manual-id"}');
    });
    final service = _service(client);
    final result = await service.createManualReceipt(manual());
    expect(result.receiptId, 'manual-id');
    expect(result.imagePath, isNull);
    await expectLater(
      service.createManualReceipt(manual()),
      throwsA(isA<ReceiptApiException>()),
    );
    expect(client.calls, 1);
    expect(client.closed, true);
  });
  test('Manual amount validation never rounds invalid input', () {
    for (final amount in [
      '0',
      '-1',
      'NaN',
      'Infinity',
      '1.234',
      '1000000.01',
    ]) {
      expect(() => manual(amount: amount), throwsFormatException);
    }
    expect(manual(amount: '0.01').totalCents, 1);
  });
  test(
    'Ambiguous manual creation locks resubmission and never retries',
    () async {
      for (final response in [(500, '{}'), (201, '{"success":true}')]) {
        final client = _Client(
          (r, n) async => _response(response.$1, response.$2),
        );
        final service = _service(client);
        await expectLater(
          service.createManualReceipt(manual()),
          throwsA(
            isA<ReceiptApiException>().having(
              (e) => e.outcomeUnknown,
              'unknown',
              true,
            ),
          ),
        );
        await expectLater(
          service.createManualReceipt(manual()),
          throwsA(isA<ReceiptApiException>()),
        );
        expect(client.calls, 1);
      }
    },
  );

  test('Detail endpoint checks ownership, ID and disables redirects', () async {
    final client = _Client((request, count) async {
      expect(request.followRedirects, false);
      expect(request.url.path, '/api/receipts/receipt-1');
      return _response(
        200,
        jsonEncode({'success': true, 'receipt': receiptFixture()}),
      );
    });
    expect(
      (await _service(client).getReceiptById('receipt-1')).id,
      'receipt-1',
    );
    expect(client.closed, true);
    final redirect = _Client((r, n) async => _response(302, ''));
    await expectLater(
      _service(redirect).getReceiptImage('receipt-1'),
      throwsA(isA<ReceiptApiException>()),
    );
    expect(redirect.closed, true);
  });
  test(
    'Image endpoint rejects unsupported content and oversized stream',
    () async {
      for (final large in [false, true]) {
        final client = _Client((request, count) async {
          expect(request.followRedirects, false);
          return http.StreamedResponse(
            Stream.value(List<int>.filled(large ? 5242881 : 10, 0)),
            200,
            headers: {'content-type': large ? 'image/png' : 'text/html'},
          );
        });
        await expectLater(
          _service(client).getReceiptImage('receipt-1'),
          throwsA(isA<ReceiptApiException>()),
        );
        expect(client.closed, true);
      }
    },
  );
  test('Saved model handles manual/scan, int/double, nullable fields and actual Firestore timestamps', () {
    final manual = ReceiptModel.fromJson(receiptFixture(amount: 50));
    final scan = ReceiptModel.fromJson(
      receiptFixture(source: 'scan', amount: 45.80),
    );
    expect(manual.totalCents + scan.totalCents, 9580);
    expect(manual.hasImage, isFalse);
    expect(manual.rawText, isNull);
    expect(scan.imageEndpoint, '/api/receipts/receipt-1/image');
    expect(scan.isScanned, isTrue);
    expect(manual.isManual, isTrue);
    expect(manual.receiptDate, '2026-12-09');
    expect(manual.createdAt!.isUtc, isTrue);
    expect(manual.createdAt!.millisecondsSinceEpoch, 1796803200123);
    expect(
      ReceiptModel.fromJson(
        receiptFixture()..['updatedAt'] = {'seconds': 0, 'nanoseconds': 0},
      ).updatedAt,
      DateTime.utc(1970),
    );
  });
  test('Malformed required financial data and invalid dates/timestamps are rejected', () {
    for (final entry in <String, dynamic>{
      'totalAmount': '18.75',
      'receiptDate': '2026-02-30',
      'currency': 'USD',
      'merchantName': ' ',
    }.entries) {
      expect(
        () =>
            ReceiptModel.fromJson(receiptFixture()..[entry.key] = entry.value),
        throwsFormatException,
      );
    }
    expect(
      () => ReceiptModel.fromJson(receiptFixture(amount: 1.234)),
      throwsFormatException,
    );
  });
  test(
    'GET uses central URL, token, supported query keys and releases client',
    () async {
      final client = _Client((request, count) async {
        expect(request.method, 'GET');
        expect(request.url.origin + request.url.path, ApiConfig.receipts);
        expect(request.url.queryParameters, {
          'search': 'Cafe',
          'category': 'Food & Beverage',
          'month': '2026-12',
          'sort': 'latest',
        });
        expect(request.headers['Authorization'], 'Bearer test-token');
        return _response(
          200,
          _list([
            receiptFixture(),
            receiptFixture(id: 'receipt-2', source: 'scan'),
          ]),
        );
      });
      final result = await _service(client).getReceipts(
        search: ' Cafe ',
        category: 'Food & Beverage',
        month: '2026-12',
      );
      expect(result.length, 2);
      expect(client.closed, isTrue);
      expect(client.calls, 1);
    },
  );
  test(
    'Empty results are valid; expired token refresh occurs only once',
    () async {
      final refreshes = <bool>[];
      final client = _Client(
        (request, count) async => _response(count == 1 ? 401 : 200, _list([])),
      );
      final service = ReceiptService(
        userIdProvider: () => 'user-1',
        clientFactory: () => client,
        tokenProvider: ({bool forceRefresh = false}) async {
          refreshes.add(forceRefresh);
          return 'test-token';
        },
      );
      expect(await service.getReceipts(), isEmpty);
      expect(refreshes, [false, true]);
      expect(client.calls, 2);
    },
  );
  test('Cross-owner data, malformed list and error responses never return partial data', () async {
    for (final scenario in [
      (200, _list([receiptFixture(uid: 'different-user')])),
      (200, 'not json'),
      (200, '{"success":true,"totalReceipts":1,"receipts":[]}'),
      (403, '{}'),
      (500, 'internal detail'),
    ]) {
      final client = _Client(
        (request, count) async => _response(scenario.$1, scenario.$2),
      );
      await expectLater(
        _service(client).getReceipts(),
        throwsA(isA<ReceiptApiException>()),
      );
      expect(client.calls, 1);
      expect(client.closed, isTrue);
    }
  });
  test('Session change during token acquisition prevents GET', () async {
    var uid = 'user-1';
    final client = _Client((r, n) async => _response(200, _list([])));
    final service = ReceiptService(
      userIdProvider: () => uid,
      clientFactory: () => client,
      tokenProvider: ({bool forceRefresh = false}) async {
        uid = 'user-2';
        return 'test-token';
      },
    );
    await expectLater(
      service.getReceipts(),
      throwsA(isA<ReceiptApiException>()),
    );
    expect(client.calls, 0);
  });
  test(
    'Complete GET response timeout closes resources without retry',
    () async {
      final body = StreamController<List<int>>();
      final client = _Client(
        (request, count) async => http.StreamedResponse(body.stream, 200),
      );
      await expectLater(
        _service(
          client,
          timeout: const Duration(milliseconds: 50),
        ).getReceipts(),
        throwsA(
          isA<ReceiptApiException>().having(
            (e) => e.kind,
            'kind',
            ReceiptErrorKind.timeout,
          ),
        ),
      );
      expect(client.calls, 1);
      expect(client.closed, isTrue);
      await body.close();
    },
  );
}

ReceiptService _service(
  _Client client, {
  Duration timeout = const Duration(seconds: 60),
}) => ReceiptService(
  userIdProvider: () => 'user-1',
  clientFactory: () => client,
  timeout: timeout,
  tokenProvider: ({bool forceRefresh = false}) async => 'test-token',
);
String _list(List<Map<String, dynamic>> receipts) => jsonEncode({
  'success': true,
  'totalReceipts': receipts.length,
  'receipts': receipts,
});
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
