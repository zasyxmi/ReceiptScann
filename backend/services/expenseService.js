
const {
    categories
} = require('../utils/receiptValidator');


// =====================================
// GET CURRENT MONTH (MALAYSIA)
// =====================================

function getCurrentMonth() {

    const parts = new Intl.DateTimeFormat(
        'en-MY',
        {
            timeZone: 'Asia/Kuala_Lumpur',
            year: 'numeric',
            month: '2-digit'
        }
    ).formatToParts(new Date());

    const year = parts.find(
        part => part.type === 'year'
    ).value;

    const month = parts.find(
        part => part.type === 'month'
    ).value;

    return `${year}-${month}`;
}


// =====================================
// CALCULATE TOTAL AMOUNT
// =====================================

function calculateTotal(receipts) {

    // Calculate in cents to reduce rounding errors
    const totalCents = receipts.reduce(
        (total, receipt) => {

            const amount = receipt.totalAmount;

            if (
                typeof amount !== 'number' ||
                !Number.isFinite(amount) ||
                amount < 0
            ) {
                return total;
            }

            return total + Math.round(amount * 100);

        }, 0
    );

    return totalCents / 100;
}


// =====================================
// GENERATE MONTHLY TREND
// =====================================

function generateMonthlyTrend(receipts, month) {

    const [year, monthNumber] =
        month.split('-').map(Number);

    const trend = [];

    for (let i = 5; i >= 0; i--) {

        const date = new Date(
            Date.UTC(year, monthNumber - 1 - i, 1)
        );

        const monthKey =
            date.toISOString().slice(0, 7);

        const monthlyReceipts = receipts.filter(
            receipt =>
                receipt.receiptDate.startsWith(monthKey)
        );

        trend.push({

            month: monthKey,

            label: new Intl.DateTimeFormat(
                'en-MY',
                {
                    month: 'short',
                    timeZone: 'UTC'
                }
            ).format(date),

            totalAmount:
                calculateTotal(monthlyReceipts),

            totalReceipts:
                monthlyReceipts.length
        });
    }

    return trend;
}


// =====================================
// CALCULATE EXPENSE SUMMARY
// =====================================

function calculateExpenseSummary(receipts, month) {

    const monthlyReceipts = receipts.filter(
        receipt =>
            receipt.receiptDate.startsWith(month)
    );

    const totalExpenses = calculateTotal(receipts);

    const monthlyExpenses =
        calculateTotal(monthlyReceipts);

    const averageExpense =
        monthlyReceipts.length > 0
            ? Math.round(
                monthlyExpenses /
                monthlyReceipts.length * 100
            ) / 100
            : 0;


    // Calculate expenses by category
    const categoryBreakdown = categories.map(
        category => {

            const categoryReceipts =
                monthlyReceipts.filter(
                    receipt => {

                        const receiptCategory =
                            categories.includes(
                                receipt.category
                            )
                            ? receipt.category
                            : 'Others';

                        return receiptCategory === category;
                    }
                );

            const totalAmount =
                calculateTotal(categoryReceipts);

            return {

                category: category,

                totalAmount: totalAmount,

                totalReceipts:
                    categoryReceipts.length,

                percentage: monthlyExpenses > 0
                    ? Math.round(
                        totalAmount /
                        monthlyExpenses * 10000
                    ) / 100
                    : 0
            };
        }
    );

    // Highest spending category first
    categoryBreakdown.sort(
        (a, b) => b.totalAmount - a.totalAmount
    );


    // Recent receipts
    const recentReceipts = [...receipts]
        .sort(
            (a, b) =>
                b.receiptDate.localeCompare(a.receiptDate)
        )
        .slice(0, 5)
        .map(receipt => ({

            id: receipt.id,

            merchantName: receipt.merchantName,

            receiptDate: receipt.receiptDate,

            totalAmount: receipt.totalAmount,

            category: receipt.category,

            source: receipt.source || 'manual',

            hasImage: Boolean(receipt.imagePath)
        }));


    // Highest monthly expense
    const highest = [...monthlyReceipts]
        .sort(
            (a, b) => b.totalAmount - a.totalAmount
        )[0];

    const highestExpense = highest
        ? {
            id: highest.id,
            merchantName: highest.merchantName,
            totalAmount: highest.totalAmount,
            receiptDate: highest.receiptDate
        }
        : null;


    // Return complete summary
    return {

        month: month,

        currency: 'MYR',

        totalExpenses: totalExpenses,

        monthlyExpenses: monthlyExpenses,

        totalReceipts: receipts.length,

        monthlyReceipts: monthlyReceipts.length,

        averageExpense: averageExpense,

        categoryBreakdown: categoryBreakdown,

        monthlyTrend:
            generateMonthlyTrend(receipts, month),

        recentReceipts: recentReceipts,

        highestExpense: highestExpense
    };
}


module.exports = {
    getCurrentMonth,
    calculateTotal,
    calculateExpenseSummary
};
