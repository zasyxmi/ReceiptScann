import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_app/models/expense_summary_model.dart';
import 'package:mobile_app/services/expense_service.dart';
import 'package:mobile_app/exceptions/receipt_api_exception.dart';

Map<String, dynamic> fixture() => {
  'month': '2026-01',
  'currency': 'MYR',
  'totalExpenses': 30.5,
  'monthlyExpenses': 10,
  'totalReceipts': 2,
  'monthlyReceipts': 1,
  'averageExpense': 10.0,
  'categoryBreakdown': [
    {
      'category': 'Food & Beverage',
      'totalAmount': 7.5,
      'totalReceipts': 1,
      'percentage': 75,
    },
    {
      'category': 'Others',
      'totalAmount': 2.5,
      'totalReceipts': 0,
      'percentage': 25.0,
    },
  ],
  'monthlyTrend': [
    {
      'month': '2025-12',
      'label': 'Dec',
      'totalAmount': 20.5,
      'totalReceipts': 1,
    },
    {'month': '2026-01', 'label': 'Jan', 'totalAmount': 0, 'totalReceipts': 0},
  ],
  'recentReceipts': [
    {
      'id': 'recent-id',
      'merchantName': 'Cafe',
      'receiptDate': '2025-12-09',
      'totalAmount': 20.5,
      'category': 'Food & Beverage',
      'source': 'scan',
      'hasImage': true,
    },
  ],
  'highestExpense': null,
};
void main() {
  test(
    'Models preserve reduced receipts, zero months, percentages and year order',
    () {
      final model = ExpenseSummary.fromJson(fixture());
      expect(model.totalCents, 3050);
      expect(model.monthlyCents, 1000);
      expect(model.categoryBreakdown.first.percentage, 75);
      expect(model.monthlyTrend.map((m) => m.month), ['2025-12', '2026-01']);
      expect(model.monthlyTrend.last.totalAmount, 0);
      expect(model.recentReceipts.single.id, 'recent-id');
      expect(model.highestExpense, isNull);
      final highest = ExpenseSummary.fromJson(
        fixture()
          ..['highestExpense'] = {
            'id': 'high',
            'merchantName': 'Store',
            'receiptDate': '2026-01-01',
            'totalAmount': 10,
          },
      );
      expect(highest.highestExpense!.id, 'high');
    },
  );
  test('Empty account valid; malformed financial data never becomes zero', () {
    final json = fixture()
      ..addAll({
        'totalExpenses': 0,
        'monthlyExpenses': 0,
        'averageExpense': 0,
        'totalReceipts': 0,
        'monthlyReceipts': 0,
        'categoryBreakdown': [],
        'recentReceipts': [],
      });
    expect(ExpenseSummary.fromJson(json).totalExpenses, 0);
    for (final value in [null, '0', -1, double.nan, double.infinity]) {
      expect(
        () => ExpenseSummary.fromJson(fixture()..['totalExpenses'] = value),
        throwsFormatException,
      );
    }
  });
  test('Authenticated GET encodes month, blocks redirect and refreshes explicit 401 once', () async {
    var calls = 0;
    final refreshes = <bool>[];
    final service = ExpenseService(
      userIdProvider: () => 'user-1',
      tokenProvider: ({bool forceRefresh = false}) async {
        refreshes.add(forceRefresh);
        return 'mock';
      },
      clientFactory: () => MockClient((request) async {
        expect(request.url.path, '/api/expenses/summary');
        expect(request.url.queryParameters, {'month': '2026-01'});
        expect(request.headers['Authorization'], 'Bearer mock');
        expect(request.followRedirects, false);
        calls++;
        return calls == 1
            ? http.Response('{}', 401)
            : http.Response(
                jsonEncode({'success': true, 'data': fixture()}),
                200,
              );
      }),
    );
    expect(
      (await service.getExpenseSummary(month: '2026-01')).month,
      '2026-01',
    );
    expect(refreshes, [false, true]);
    service.dispose();
  });
  test(
    'Default month omitted and invalid options or API failures throw',
    () async {
      final service = ExpenseService(
        userIdProvider: () => 'user-1',
        tokenProvider: ({bool forceRefresh = false}) async => 'mock',
        clientFactory: () => MockClient((request) async {
          expect(request.url.queryParameters, isEmpty);
          return http.Response(
            jsonEncode({'success': true, 'data': fixture()}),
            200,
          );
        }),
      );
      await service.getExpenseSummary();
      for (final month in ['', '1999-12', '2101-01', '2026-13', '2026-1']) {
        await expectLater(
          service.getExpenseSummary(month: month),
          throwsA(isA<ReceiptApiException>()),
        );
      }
      service.dispose();
      for (final status in [400, 401, 403, 429, 500, 302, 200]) {
        final failed = ExpenseService(
          userIdProvider: () => 'user-1',
          tokenProvider: ({bool forceRefresh = false}) async => 'mock',
          clientFactory: () =>
              MockClient((r) async => http.Response('invalid', status)),
        );
        await expectLater(
          failed.getExpenseSummary(),
          throwsA(isA<ReceiptApiException>()),
        );
        failed.dispose();
      }
    },
  );
  test(
    'Account change during token acquisition prevents HTTP submission',
    () async {
      var uid = 'user-1';
      final service = ExpenseService(
        userIdProvider: () => uid,
        tokenProvider: ({bool forceRefresh = false}) async {
          uid = 'user-2';
          return 'mock';
        },
        clientFactory: () =>
            MockClient((r) async => throw StateError('Must not send')),
      );
      await expectLater(
        service.getExpenseSummary(),
        throwsA(isA<ReceiptApiException>()),
      );
      service.dispose();
    },
  );
}
