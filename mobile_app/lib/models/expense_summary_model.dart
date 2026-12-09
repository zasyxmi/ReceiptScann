import 'receipt_draft.dart';

Never _invalid() => throw const FormatException('Invalid expense summary');
Map<String, dynamic> _object(Object? value) =>
    value is Map<String, dynamic> ? value : _invalid();
String _text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value : _invalid();
String _month(Object? value) {
  final text = _text(value);
  if (!RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(text)) _invalid();
  return text;
}

double _money(Object? value) {
  if (value is! num || !value.isFinite || value < 0) _invalid();
  final cents = value * 100;
  if ((cents - cents.round()).abs() > 0.00001) _invalid();
  return value.toDouble();
}

int _count(Object? value) =>
    value is num &&
        value.isFinite &&
        value >= 0 &&
        value == value.roundToDouble()
    ? value.toInt()
    : _invalid();
List<T> _list<T>(Object? value, T Function(Map<String, dynamic>) parse) {
  if (value is! List) _invalid();
  return List.unmodifiable(value.map((item) => parse(_object(item))));
}

String _date(Object? value) {
  final text = _text(value);
  if (ReceiptDraft.validateDate(text) != null) _invalid();
  return text;
}

class ExpenseSummary {
  ExpenseSummary.fromJson(Map<String, dynamic> json)
    : month = _month(json['month']),
      currency = _text(json['currency']),
      totalExpenses = _money(json['totalExpenses']),
      monthlyExpenses = _money(json['monthlyExpenses']),
      totalReceipts = _count(json['totalReceipts']),
      monthlyReceipts = _count(json['monthlyReceipts']),
      averageExpense = _money(json['averageExpense']),
      categoryBreakdown = _list(
        json['categoryBreakdown'],
        CategoryExpense.fromJson,
      ),
      monthlyTrend = _list(json['monthlyTrend'], MonthlyExpenseTrend.fromJson),
      recentReceipts = _list(
        json['recentReceipts'],
        RecentReceiptSummary.fromJson,
      ),
      highestExpense = json['highestExpense'] == null
          ? null
          : HighestExpense.fromJson(_object(json['highestExpense'])) {
    if (currency != 'MYR') _invalid();
  }
  final String month, currency;
  final double totalExpenses, monthlyExpenses, averageExpense;
  final int totalReceipts, monthlyReceipts;
  final List<CategoryExpense> categoryBreakdown;
  final List<MonthlyExpenseTrend> monthlyTrend;
  final List<RecentReceiptSummary> recentReceipts;
  final HighestExpense? highestExpense;
  int get totalCents => (totalExpenses * 100).round();
  int get monthlyCents => (monthlyExpenses * 100).round();
}

class CategoryExpense {
  CategoryExpense.fromJson(Map<String, dynamic> json)
    : category = _text(json['category']),
      totalAmount = _money(json['totalAmount']),
      totalReceipts = _count(json['totalReceipts']),
      percentage = json['percentage'] is num
          ? (json['percentage'] as num).toDouble()
          : _invalid() {
    if (!receiptCategories.contains(category) ||
        !percentage.isFinite ||
        percentage < 0 ||
        percentage > 100) {
      _invalid();
    }
  }
  final String category;
  final double totalAmount, percentage;
  final int totalReceipts;
}

class MonthlyExpenseTrend {
  MonthlyExpenseTrend.fromJson(Map<String, dynamic> json)
    : month = _month(json['month']),
      label = _text(json['label']),
      totalAmount = _money(json['totalAmount']),
      totalReceipts = _count(json['totalReceipts']);
  final String month, label;
  final double totalAmount;
  final int totalReceipts;
}

class HighestExpense {
  HighestExpense.fromJson(Map<String, dynamic> json)
    : id = _text(json['id']),
      merchantName = _text(json['merchantName']),
      totalAmount = _money(json['totalAmount']),
      receiptDate = _date(json['receiptDate']);
  final String id, merchantName, receiptDate;
  final double totalAmount;
}

class RecentReceiptSummary extends HighestExpense {
  RecentReceiptSummary.fromJson(super.json)
    : category = _text(json['category']),
      source = _text(json['source']),
      hasImage = json['hasImage'] is bool
          ? json['hasImage'] as bool
          : _invalid(),
      super.fromJson() {
    if (!['manual', 'scan'].contains(source)) _invalid();
  }
  final String category, source;
  final bool hasImage;
}
