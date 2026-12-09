import '../theme/app_theme.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/expense_summary_model.dart';

Color expenseCategoryColor(String category) => switch (category) {
  'Food & Beverage' => AppTheme.primary,
  'Groceries' => AppTheme.peach,
  'Transportation' => AppTheme.coral,
  'Shopping' => AppTheme.secondary,
  'Healthcare' => const Color(0xFFBC667E),
  'Entertainment' => const Color(0xFF9C89B8),
  'Bills & Utilities' => const Color(0xFFB48058),
  _ => const Color(0xFF736674),
};
String expenseMoney(double value) => NumberFormat.currency(
  locale: 'en_MY',
  symbol: 'RM ',
  decimalDigits: 2,
).format(value);

class ExpenseDonut extends StatefulWidget {
  const ExpenseDonut({
    super.key,
    required this.categories,
    required this.total,
  });
  final List<CategoryExpense> categories;
  final double total;
  @override
  State<ExpenseDonut> createState() => _ExpenseDonutState();
}

class _ExpenseDonutState extends State<ExpenseDonut> {
  String? _selected;
  @override
  Widget build(BuildContext context) {
    final categories = widget.categories
        .where((c) => c.totalAmount > 0)
        .toList();
    final sum = categories.fold<double>(0, (sum, c) => sum + c.totalAmount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sum <= 0)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No spending recorded for this month.',
              textAlign: TextAlign.center,
            ),
          )
        else
          SizedBox(
            height: 240,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final side = math.min(constraints.maxWidth, 240.0);
                return Center(
                  child: GestureDetector(
                    onTapUp: (details) {
                      final delta =
                          details.localPosition - Offset(side / 2, side / 2);
                      if (delta.distance < side * .30 ||
                          delta.distance > side * .49) {
                        return;
                      }
                      var angle =
                          (math.atan2(delta.dy, delta.dx) +
                              math.pi / 2 +
                              2 * math.pi) %
                          (2 * math.pi);
                      var start = 0.0;
                      for (final category in categories) {
                        start += category.totalAmount / sum * 2 * math.pi;
                        if (angle <= start) {
                          setState(() => _selected = category.category);
                          break;
                        }
                      }
                    },
                    child: SizedBox(
                      width: side,
                      height: side,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          ExcludeSemantics(
                            child: CustomPaint(
                              size: Size.square(side),
                              painter: _DonutPainter(categories, _selected),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: side * .23,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Monthly Total',
                                  textAlign: TextAlign.center,
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    expenseMoney(widget.total),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 22,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        for (final category in categories)
          Semantics(
            selected: _selected == category.category,
            child: TextButton(
              onPressed: () => setState(() => _selected = category.category),
              child: Row(
                children: [
                  Icon(
                    Icons.circle,
                    size: 14,
                    color: expenseCategoryColor(category.category),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${category.category}\n${expenseMoney(category.totalAmount)} · ${category.percentage.toStringAsFixed(2)}%',
                      style: TextStyle(
                        fontWeight: _selected == category.category
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.categories, this.selected);
  final List<CategoryExpense> categories;
  final String? selected;
  @override
  void paint(Canvas canvas, Size size) {
    final sum = categories.fold<double>(0, (sum, c) => sum + c.totalAmount);
    if (sum <= 0) return;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide * .39,
    );
    var start = -math.pi / 2;
    for (final category in categories) {
      final sweep = category.totalAmount / sum * 2 * math.pi;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth =
              size.shortestSide * (selected == category.category ? .19 : .16)
          ..color = expenseCategoryColor(category.category),
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.categories != categories || old.selected != selected;
}

class ExpenseTrendChart extends StatefulWidget {
  const ExpenseTrendChart({
    super.key,
    required this.trend,
    required this.month,
  });
  final List<MonthlyExpenseTrend> trend;
  final String month;
  @override
  State<ExpenseTrendChart> createState() => _ExpenseTrendChartState();
}

class _ExpenseTrendChartState extends State<ExpenseTrendChart> {
  String? _selected;
  @override
  Widget build(BuildContext context) {
    if (widget.trend.isEmpty) return const Text('No trend data available.');
    final largest = widget.trend.fold<double>(
      0,
      (max, item) => math.max(max, item.totalAmount),
    );
    final ceiling = largest > 0 ? largest * 1.15 : 1.0;
    final selected = widget.trend
        .where((item) => item.month == _selected)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Scale: RM 0 – ${expenseMoney(ceiling)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 230,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: math.max(
                  constraints.maxWidth,
                  widget.trend.length * 48.0,
                ),
                child: CustomPaint(
                  painter: _TrendGridPainter(),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: widget.trend
                        .map(
                          (item) => Expanded(
                            child: Semantics(
                              label:
                                  '${item.month}, ${expenseMoney(item.totalAmount)}',
                              button: true,
                              selected: _selected == item.month,
                              child: Tooltip(
                                message:
                                    '${item.month}: ${expenseMoney(item.totalAmount)}',
                                child: InkWell(
                                  onTap: () =>
                                      setState(() => _selected = item.month),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        SizedBox(
                                          height: 170,
                                          child: Align(
                                            alignment: Alignment.bottomCenter,
                                            child: Container(
                                              height:
                                                  item.totalAmount /
                                                  ceiling *
                                                  170,
                                              decoration: BoxDecoration(
                                                color:
                                                    item.month == widget.month
                                                    ? AppTheme.primary
                                                    : AppTheme.peach,
                                                borderRadius:
                                                    const BorderRadius.vertical(
                                                      top: Radius.circular(6),
                                                    ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          '${item.label}\n${item.month.substring(0, 4)}',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (selected != null)
          Text(
            '${selected.month}: ${expenseMoney(selected.totalAmount)}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
      ],
    );
  }
}

class _TrendGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.border
      ..strokeWidth = 1;
    final bottom = size.height - 38;
    for (final fraction in [0.0, 0.5, 1.0]) {
      final y = bottom - 170 * fraction;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TrendGridPainter old) => false;
}
