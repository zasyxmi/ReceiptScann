
const {
    calculateExpenseSummary
} = require('./services/expenseService');


// Sample receipt data
const receipts = [

    {
        id: 'receipt001',
        merchantName: 'McDonald\'s',
        receiptDate: '2026-12-01',
        totalAmount: 18.75,
        category: 'Food & Beverage'
    },

    {
        id: 'receipt002',
        merchantName: '99 Speedmart',
        receiptDate: '2026-12-05',
        totalAmount: 45.80,
        category: 'Groceries'
    },

    {
        id: 'receipt003',
        merchantName: 'PETRONAS',
        receiptDate: '2026-12-09',
        totalAmount: 50.00,
        category: 'Transportation'
    },

    {
        id: 'receipt004',
        merchantName: 'ZUS Coffee',
        receiptDate: '2026-12-09',
        totalAmount: 12.90,
        category: 'Food & Beverage'
    },

    {
        id: 'receipt005',
        merchantName: 'MR.DIY',
        receiptDate: '2026-11-26',
        totalAmount: 25.50,
        category: 'Shopping'
    }
];


// Calculate summary
const summary = calculateExpenseSummary(
    receipts,
    '2026-12'
);

const emptySummary = calculateExpenseSummary(
    [],
    '2026-12'
);


// Define test cases
const tests = [

    {
        name: 'Total expenses calculation',
        passed: summary.totalExpenses === 152.95
    },

    {
        name: 'Monthly expenses calculation',
        passed: summary.monthlyExpenses === 127.45
    },

    {
        name: 'Total receipt count',
        passed: summary.totalReceipts === 5
    },

    {
        name: 'Monthly receipt count',
        passed: summary.monthlyReceipts === 4
    },

    {
        name: 'Average expense calculation',
        passed: summary.averageExpense === 31.86
    },

    {
        name: 'Category breakdown calculation',
        passed: summary.categoryBreakdown.find(
            item => item.category === 'Food & Beverage'
        ).totalAmount === 31.65
    },

    {
        name: 'Six-month spending trend',
        passed: summary.monthlyTrend.length === 6
    },

    {
        name: 'Highest monthly expense',
        passed:
            summary.highestExpense.totalAmount === 50
    },

    {
        name: 'Recent receipts',
        passed: summary.recentReceipts.length === 5
    },

    {
        name: 'Empty receipt collection',
        passed:
            emptySummary.totalExpenses === 0 &&
            emptySummary.monthlyExpenses === 0 &&
            emptySummary.totalReceipts === 0 &&
            emptySummary.averageExpense === 0 &&
            emptySummary.highestExpense === null
    }
];


// Display test results
let passed = 0;

console.log('=================================');
console.log(' RECEIPTSCAN EXPENSE SUMMARY TEST');
console.log('=================================');

for (const test of tests) {

    console.log(
        `${test.passed ? '[PASS]' : '[FAIL]'} ${test.name}`
    );

    if (test.passed) {
        passed++;
    }
}

console.log('\n-------- EXPENSE SUMMARY --------');

console.log(
    'Total Expenses: RM',
    summary.totalExpenses.toFixed(2)
);

console.log(
    'Monthly Expenses: RM',
    summary.monthlyExpenses.toFixed(2)
);

console.log(
    'Total Receipts:',
    summary.totalReceipts
);

console.log(
    'Monthly Receipts:',
    summary.monthlyReceipts
);

console.log(
    'Average Expense: RM',
    summary.averageExpense.toFixed(2)
);

console.log('\n-------- CATEGORY BREAKDOWN --------');

console.table(summary.categoryBreakdown);

console.log('\n-------- MONTHLY TREND --------');

console.table(summary.monthlyTrend);

console.log('=================================');

console.log(`Total Passed: ${passed}/${tests.length}`);

console.log('=================================');

if (passed !== tests.length) {
    process.exitCode = 1;
}
