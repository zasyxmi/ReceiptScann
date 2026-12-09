import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/screens/user/dashboard_home.dart';
import 'package:mobile_app/services/expense_service.dart';
import 'package:mobile_app/models/expense_summary_model.dart';
import 'package:mobile_app/exceptions/receipt_api_exception.dart';
import 'package:mobile_app/theme/app_theme.dart';

import 'expense_summary_test.dart' as fixtures;

void main() {
  testWidgets(
    'Loading hides financial zeros; authoritative summary loads once and recent navigation works',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pending = Completer<ExpenseSummary>();
      final service = FakeExpense(() => pending.future);
      var manual = false, scan = false, viewed = false;
      String? opened;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            bottomNavigationBar: const SizedBox(height: 80),
            body: DashboardHome(
              userName: 'Long name ' * 10,
              serviceFactory: () => service,
              onLogout: () {},
              onScan: () => scan = true,
              onManual: () => manual = true,
              onViewAll: () => viewed = true,
              onReceipt: (id) => opened = id,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('RM 0.00'), findsNothing);
      final scanRect = tester.getRect(
        find.byKey(const Key('home-primary-scan')),
      );
      expect(scanRect.top, greaterThanOrEqualTo(0));
      expect(scanRect.bottom, lessThanOrEqualTo(488));
      await tester.pump();
      await tester.tap(find.text('Scan Receipt'));
      expect(scan, true);
      pending.complete(ExpenseSummary.fromJson(fixtures.fixture()));
      await tester.pumpAndSettle();
      expect(service.calls, 1);
      expect(find.text('January 2026'), findsOneWidget);
      expect(find.text('RM 10.00'), findsWidgets);
      await tester.ensureVisible(find.text('Cafe'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cafe'));
      expect(opened, 'recent-id');
      await tester.ensureVisible(find.text('View All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View All'));
      expect(viewed, true);
      await tester.ensureVisible(find.text('Add Manually').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Manually').first);
      expect(manual, true);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Recoverable refresh preserves old data and avoids overlap', (
    tester,
  ) async {
    Future<ExpenseSummary> Function() load = () async =>
        ExpenseSummary.fromJson(fixtures.fixture());
    final service = FakeExpense(() => load());
    Widget host(int version) => MaterialApp(
      home: Scaffold(
        body: DashboardHome(
          userName: 'User',
          serviceFactory: () => service,
          refreshVersion: version,
          onLogout: () {},
          onScan: () {},
          onManual: () {},
          onViewAll: () {},
          onReceipt: (_) {},
        ),
      ),
    );
    await tester.pumpWidget(host(0));
    await tester.pumpAndSettle();
    final pending = Completer<ExpenseSummary>();
    load = () => pending.future;
    await tester.pumpWidget(host(1));
    await tester.pump();
    await tester.pumpWidget(host(1));
    expect(service.calls, 2);
    pending.completeError(const ReceiptApiException('Connection lost.'));
    await tester.pumpAndSettle();
    expect(find.text('RM 10.00'), findsWidgets);
    expect(find.textContaining('may be outdated'), findsOneWidget);
  });
  testWidgets(
    'Initial failure never shows fake totals; retry can confirm empty account',
    (tester) async {
      var fail = true;
      final json = fixtures.fixture()
        ..addAll({
          'totalExpenses': 0,
          'monthlyExpenses': 0,
          'averageExpense': 0,
          'totalReceipts': 0,
          'monthlyReceipts': 0,
          'recentReceipts': [],
        });
      final service = FakeExpense(() async {
        if (fail) throw const ReceiptApiException('Unavailable');
        return ExpenseSummary.fromJson(json);
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardHome(
              userName: 'User',
              serviceFactory: () => service,
              onLogout: () {},
              onScan: () {},
              onManual: () {},
              onViewAll: () {},
              onReceipt: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('RM 0.00'), findsNothing);
      fail = false;
      await tester.ensureVisible(find.text('Retry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('RM 0.00'), findsWidgets);
      expect(find.text('No receipts yet'), findsOneWidget);
    },
  );
}

class FakeExpense extends ExpenseService {
  FakeExpense(this.load);
  final Future<ExpenseSummary> Function() load;
  int calls = 0;
  @override
  String? get currentUserId => 'test-user';
  @override
  Stream<String?> get userChanges => const Stream.empty();
  @override
  Future<ExpenseSummary> getExpenseSummary({String? month}) {
    calls++;
    return load();
  }
}
