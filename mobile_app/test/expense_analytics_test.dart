import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/screens/user/expense_analytics_screen.dart';
import 'package:mobile_app/services/expense_service.dart';
import 'package:mobile_app/models/expense_summary_model.dart';
import 'package:mobile_app/models/receipt_draft.dart';
import 'package:mobile_app/widgets/expense_charts.dart';
import 'package:mobile_app/theme/app_theme.dart';

import 'expense_summary_test.dart' as fixtures;

void main() {
  testWidgets(
    'Analytics loads lazily; narrow screen renders eight categories and highest navigation',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final json = fixtures.fixture()..['monthlyExpenses'] = 1000000;
      json['categoryBreakdown'] = receiptCategories
          .map(
            (c) => {
              'category': c,
              'totalAmount': 125000,
              'totalReceipts': 1,
              'percentage': 12.5,
            },
          )
          .toList();
      json['highestExpense'] = {
        'id': 'highest',
        'merchantName': 'Long merchant ' * 12,
        'totalAmount': 1000000,
        'receiptDate': '2026-01-01',
      };
      final service = FakeAnalytics(
        (month) async => ExpenseSummary.fromJson(json),
      );
      String? opened;
      Widget host(bool active) => MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: ExpenseAnalyticsScreen(
            active: active,
            serviceFactory: () => service,
            onReceipt: (id) => opened = id,
          ),
        ),
      );
      await tester.pumpWidget(host(false));
      expect(service.months, isEmpty);
      await tester.pumpWidget(host(true));
      await tester.pumpAndSettle();
      expect(service.months, [null]);
      expect(find.byType(ExpenseDonut), findsOneWidget);
      await tester.ensureVisible(find.text('Highest Expense (This Month)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Long merchant ' * 12));
      expect(opened, 'highest');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(host(true));
      await tester.pumpAndSettle();
      expect(service.months.length, 1);
    },
  );
  testWidgets(
    'Zero month has no fabricated donut or highest record; trend remains selectable',
    (tester) async {
      final json = fixtures.fixture()
        ..addAll({
          'monthlyExpenses': 0,
          'monthlyReceipts': 0,
          'averageExpense': 0,
          'categoryBreakdown': [],
          'highestExpense': null,
        });
      final service = FakeAnalytics(
        (month) async => ExpenseSummary.fromJson(json),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExpenseAnalyticsScreen(
              serviceFactory: () => service,
              onReceipt: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('RM 0.00'), findsOneWidget);
      expect(find.text('No spending recorded for this month.'), findsWidgets);
      expect(find.text('No highest expense for this month.'), findsOneWidget);
      expect(find.byType(ExpenseTrendChart), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Month change clears old values and reset ignores late historical response',
    (tester) async {
      final historical = Completer<ExpenseSummary>();
      final service = FakeAnalytics(
        (month) => month == null
            ? Future.value(ExpenseSummary.fromJson(fixtures.fixture()))
            : historical.future,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExpenseAnalyticsScreen(
              serviceFactory: () => service,
              onReceipt: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('January 2026').first);
      await tester.pumpAndSettle();
      final dropdowns = find.byType(DropdownButtonFormField<int>);
      tester.widget<DropdownButtonFormField<int>>(dropdowns.last).onChanged!(
        2025,
      );
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await tester.pump();
      expect(service.months.last, '2025-01');
      expect(find.byType(ExpenseDonut), findsNothing);
      await tester.tap(find.text('Current Month'));
      await tester.pumpAndSettle();
      final late = fixtures.fixture()
        ..['month'] = '2025-01'
        ..['monthlyExpenses'] = 999;
      historical.complete(ExpenseSummary.fromJson(late));
      await tester.pumpAndSettle();
      expect(find.text('RM 999.00'), findsNothing);
      expect(service.months, [null, '2025-01', null]);
      expect(tester.takeException(), isNull);
    },
  );
}

class FakeAnalytics extends ExpenseService {
  FakeAnalytics(this.load);
  final Future<ExpenseSummary> Function(String?) load;
  final months = <String?>[];
  @override
  String? get currentUserId => 'user-1';
  @override
  Stream<String?> get userChanges => const Stream.empty();
  @override
  Future<ExpenseSummary> getExpenseSummary({String? month}) {
    months.add(month);
    return load(month);
  }
}
