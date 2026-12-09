import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/exceptions/receipt_api_exception.dart';
import 'package:mobile_app/models/receipt_model.dart';
import 'package:mobile_app/screens/receipt/receipt_history_screen.dart';
import 'package:mobile_app/services/receipt_service.dart';
import 'package:mobile_app/theme/app_theme.dart';

void main() {
  testWidgets(
    'Debounce ignores late responses, preserves combined query and resets once',
    (tester) async {
      final session = _Session();
      addTearDown(session.changes.close);
      final late = Completer<List<ReceiptModel>>();
      var pending = false;
      final service = _Service(
        session,
        () => pending ? late.future : Future.value([]),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: ReceiptHistoryScreen(
              serviceFactory: () => service,
              onScanReceipt: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      await tester.enterText(field, 'Speed');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(field, 'Speedmart');
      await tester.pump(const Duration(milliseconds: 399));
      expect(service.calls, 1);
      pending = true;
      await tester.pump(const Duration(milliseconds: 1));
      expect(service.calls, 2);
      await tester.enterText(field, 'Cafe');
      pending = false;
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(service.queries.last['search'], 'Cafe');
      late.complete([
        _receipt('Private stale merchant', '2026-12-09', 50, 'manual'),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Private stale merchant'), findsNothing);
      await tester.ensureVisible(find.text('Clear Filters'));
      await tester.tap(find.text('Clear Filters'));
      await tester.pumpAndSettle();
      expect(service.calls, 4);
      expect(service.queries.last['search'], '');
      expect(service.queries.last['sort'], 'latest');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Loads lazily once, hides unconfirmed totals, sorts/groups and refreshes after save signal',
    (tester) async {
      final session = _Session();
      addTearDown(session.changes.close);
      final first = Completer<List<ReceiptModel>>();
      final service = _Service(session, () => first.future);
      Widget screen(bool active, int version) => MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: ReceiptHistoryScreen(
            active: active,
            refreshVersion: version,
            serviceFactory: () => service,
            onScanReceipt: () {},
          ),
        ),
      );
      await tester.pumpWidget(screen(false, 0));
      expect(service.calls, 0);
      await tester.pumpWidget(screen(true, 0));
      await tester.pump();
      expect(service.calls, 1);
      expect(find.text('Total Recorded Expenses'), findsNothing);
      first.complete([
        _receipt('New merchant', '2026-12-09', 45.8, 'scan'),
        _receipt('Old merchant', '2026-11-01', 50, 'manual'),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('RM 95.80'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('December 2026'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('December 2026'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      await tester.pumpWidget(screen(true, 0));
      await tester.pumpAndSettle();
      expect(service.calls, 1);
      await tester.pumpWidget(screen(true, 1));
      await tester.pumpAndSettle();
      expect(service.calls, 2);
    },
  );

  testWidgets(
    'Initial error has retry but no totals; empty result connects existing scan callback',
    (tester) async {
      final session = _Session();
      addTearDown(session.changes.close);
      var fail = true;
      var scanned = false;
      final service = _Service(session, () async {
        if (fail) throw const ReceiptApiException('Backend unavailable.');
        return [];
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: ReceiptHistoryScreen(
              serviceFactory: () => service,
              onScanReceipt: () => scanned = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Backend unavailable.'), findsOneWidget);
      expect(find.text('Total Recorded Expenses'), findsNothing);
      fail = false;
      await tester.ensureVisible(find.text('Retry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('No receipts yet.'),
        180,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('No receipts yet.'), findsOneWidget);
      await tester.ensureVisible(find.text('Scan Receipt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scan Receipt'));
      expect(scanned, isTrue);
    },
  );

  testWidgets(
    'Failed refresh preserves confirmed receipts and avoids overlapping requests',
    (tester) async {
      final session = _Session();
      addTearDown(session.changes.close);
      Future<List<ReceiptModel>> Function() load = () async => [
        _receipt('Existing merchant', '2026-12-09', 10, 'manual'),
      ];
      final service = _Service(session, () => load());
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: ReceiptHistoryScreen(
              serviceFactory: () => service,
              onScanReceipt: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final pending = Completer<List<ReceiptModel>>();
      load = () => pending.future;
      final refresh = tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is IconButton && widget.tooltip == 'Refresh receipts',
            ),
          )
          .onPressed!;
      refresh();
      refresh();
      await tester.pump();
      expect(service.calls, 2);
      pending.completeError(const ReceiptApiException('Connection lost.'));
      await tester.pumpAndSettle();
      expect(find.text('RM 10.00'), findsWidgets);
      expect(find.text('Connection lost.'), findsOneWidget);
      expect(find.textContaining('previously loaded receipts'), findsOneWidget);
    },
  );

  testWidgets('Account changes clear old receipts and ignore late responses', (
    tester,
  ) async {
    final session = _Session();
    addTearDown(session.changes.close);
    final old = Completer<List<ReceiptModel>>();
    final newer = Completer<List<ReceiptModel>>();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: ReceiptHistoryScreen(
            serviceFactory: () => _Service(
              session,
              () => session.uid == 'user-1' ? old.future : newer.future,
            ),
            onScanReceipt: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    session.uid = 'user-2';
    session.changes.add(session.uid);
    await tester.pump();
    newer.complete([]);
    await tester.pumpAndSettle();
    old.complete([_receipt('Private old data', '2026-12-09', 10, 'manual')]);
    await tester.pumpAndSettle();
    expect(find.text('Private old data'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('No receipts yet.'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('No receipts yet.'), findsOneWidget);
  });

  testWidgets('Long merchant and million-ringgit value fit a small screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = _Session();
    addTearDown(session.changes.close);
    final service = _Service(
      session,
      () async => [
        _receipt('Long merchant ' * 10, '2026-12-09', 1000000, 'scan'),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: ReceiptHistoryScreen(
            serviceFactory: () => service,
            onScanReceipt: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Scanned'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tester.takeException(), isNull);
  });
}

ReceiptModel _receipt(String name, String date, num amount, String source) =>
    ReceiptModel.fromJson({
      'id': name,
      'userId': 'user-1',
      'merchantName': name,
      'receiptDate': date,
      'totalAmount': amount,
      'currency': 'MYR',
      'category': 'Food & Beverage',
      'source': source,
      'imagePath': source == 'scan' ? 'receipts/user-1/image.png' : null,
      'hasImage': source == 'scan',
    });

class _Session {
  String? uid = 'user-1';
  final changes = StreamController<String?>.broadcast(sync: true);
}

class _Service extends ReceiptService {
  _Service(this.session, this.load);
  final _Session session;
  final Future<List<ReceiptModel>> Function() load;
  int calls = 0;
  final queries = <Map<String, String?>>[];
  @override
  String? get currentUserId => session.uid;
  @override
  Stream<String?> get userChanges => session.changes.stream;
  @override
  Future<List<ReceiptModel>> getReceipts({
    String? search,
    String? category,
    String? month,
    String sort = 'latest',
  }) {
    calls++;
    queries.add({
      'search': search,
      'category': category,
      'month': month,
      'sort': sort,
    });
    return load();
  }
}
