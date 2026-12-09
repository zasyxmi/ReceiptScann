import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/screens/user/dashboard_home.dart';
import 'package:mobile_app/screens/user/expense_analytics_screen.dart';
import 'package:mobile_app/services/expense_service.dart';
import 'package:mobile_app/models/expense_summary_model.dart';

import 'expense_summary_test.dart' as fixtures;

void main() {
  for (final analytics in [false, true]) {
    Widget screen(
      _Session session,
      Future<ExpenseSummary> Function() load, {
      bool active = true,
      int version = 0,
    }) => MaterialApp(
      home: Scaffold(
        body: analytics
            ? ExpenseAnalyticsScreen(
                active: active,
                refreshVersion: version,
                serviceFactory: () => _Service(session, load),
                onReceipt: (_) {},
              )
            : DashboardHome(
                userName: 'User',
                active: active,
                refreshVersion: version,
                serviceFactory: () => _Service(session, load),
                onReceipt: (_) {},
                onLogout: () {},
                onScan: () {},
                onManual: () {},
                onViewAll: () {},
              ),
      ),
    );
    testWidgets(
      'Hidden tab defers invalidation and coalesces mutation while loading (analytics=$analytics)',
      (tester) async {
        final session = _Session();
        addTearDown(session.changes.close);
        var calls = 0;
        final pending = Completer<ExpenseSummary>();
        Future<ExpenseSummary> load() {
          calls++;
          if (calls == 2) return pending.future;
          return Future.value(
            ExpenseSummary.fromJson(
              fixtures.fixture()..['monthlyExpenses'] = calls == 3 ? 40 : 10,
            ),
          );
        }

        await tester.pumpWidget(screen(session, load));
        await tester.pumpAndSettle();
        expect(calls, 1);
        await tester.pumpWidget(
          screen(session, load, active: false, version: 1),
        );
        await tester.pumpAndSettle();
        expect(calls, 1);
        await tester.pumpWidget(screen(session, load, version: 1));
        await tester.pump();
        expect(calls, 2);
        await tester.pumpWidget(screen(session, load, version: 2));
        await tester.pump();
        expect(calls, 2);
        pending.complete(ExpenseSummary.fromJson(fixtures.fixture()));
        await tester.pumpAndSettle();
        expect(calls, 3);
        expect(find.text('RM 40.00'), findsNWidgets(analytics ? 2 : 1));
        await tester.pumpWidget(screen(session, load, version: 2));
        await tester.pumpAndSettle();
        expect(calls, 3);
      },
    );
    testWidgets(
      'Account changes discard pending financial data (analytics=$analytics)',
      (tester) async {
        final session = _Session();
        addTearDown(session.changes.close);
        final old = Completer<ExpenseSummary>();
        Future<ExpenseSummary> load() => session.uid == 'user-a'
            ? old.future
            : Future.value(
                ExpenseSummary.fromJson(
                  fixtures.fixture()..['monthlyExpenses'] = 0,
                ),
              );
        await tester.pumpWidget(screen(session, load));
        await tester.pump();
        session.uid = 'user-b';
        session.changes.add(session.uid);
        await tester.pumpAndSettle();
        old.complete(
          ExpenseSummary.fromJson(
            fixtures.fixture()..['monthlyExpenses'] = 999,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('RM 999.00'), findsNothing);
        expect(find.text('RM 0.00'), findsNWidgets(analytics ? 2 : 1));
        expect(tester.takeException(), isNull);
      },
    );
  }
}

class _Session {
  String uid = 'user-a';
  final changes = StreamController<String?>.broadcast(sync: true);
}

class _Service extends ExpenseService {
  _Service(this.session, this.load);
  final _Session session;
  final Future<ExpenseSummary> Function() load;
  @override
  String? get currentUserId => session.uid;
  @override
  Stream<String?> get userChanges => session.changes.stream;
  @override
  Future<ExpenseSummary> getExpenseSummary({String? month}) => load();
}
