
const assert = require('node:assert/strict');
const { calculateExpenseSummary } = require('./services/expenseService');
let checks = 0;
function check(actual, expected) { assert.deepEqual(actual, expected); checks++; }
// All mutations below affect only this in-memory array. No cloud imports/writes.
const receipts = [];
const summary = month => calculateExpenseSummary(receipts, month);
check(summary('2026-12').totalExpenses, 0);
receipts.push({ id: 'manual', merchantName: 'Cafe', receiptDate: '2026-12-10',
  totalAmount: 15.5, category: 'Food & Beverage', source: 'manual' });
check(summary('2026-12').monthlyExpenses, 15.5);
receipts.push({ id: 'scan', merchantName: 'Shop', receiptDate: '2026-12-09',
  totalAmount: 20.75, category: 'Others', source: 'scan' });
check(summary('2026-12').totalReceipts, 2);
check(summary('2026-12').monthlyExpenses, 36.25);
receipts[1].totalAmount = 30;
check(summary('2026-12').totalExpenses, 45.5);
receipts[1].category = 'Shopping';
check(summary('2026-12').categoryBreakdown.find(c => c.category === 'Shopping').totalAmount, 30);
receipts[1].receiptDate = '2026-11-09';
check(summary('2026-12').monthlyExpenses, 15.5);
check(summary('2026-11').monthlyExpenses, 30);
check(summary('2026-11').averageExpense, 30);
check(summary('2026-11').highestExpense.id, 'scan');
check(summary('2026-12').monthlyTrend.find(m => m.month === '2026-11').totalAmount, 30);
receipts.splice(0, 1);
check(summary('2026-12').monthlyExpenses, 0);
check(summary('2026-12').totalReceipts, 1);
receipts.length = 0;
check(summary('2026-12').highestExpense, null);
console.log('Dashboard consistency assertions passed: ' + checks);
