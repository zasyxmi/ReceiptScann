import 'dart:async';

import 'package:http/http.dart' as http;

import '../models/expense_summary_model.dart';
import 'receipt_service.dart';

/// Session-bound, read-only summary service; no statistics cache or image reads.
class ExpenseService {
  ExpenseService({
    ReceiptTokenProvider? tokenProvider,
    http.Client Function()? clientFactory,
    String? Function()? userIdProvider,
    Stream<String?> Function()? sessionChanges,
    Duration timeout = const Duration(seconds: 60),
  }) : _requests = ReceiptService(
         tokenProvider: tokenProvider,
         clientFactory: clientFactory,
         userIdProvider: userIdProvider,
         sessionChanges: sessionChanges,
         timeout: timeout,
       );
  final ReceiptService _requests;
  String? get currentUserId => _requests.currentUserId;
  Stream<String?> get userChanges => _requests.userChanges;
  Future<ExpenseSummary> getExpenseSummary({String? month}) =>
      _requests.getExpenseSummary(month: month);
  void dispose() => _requests.dispose();
}
