
const { db } = require('../config/cloud');

const {
    getCurrentMonth,
    calculateExpenseSummary
} = require('../services/expenseService');


// =====================================
// GET USER EXPENSE SUMMARY
// =====================================

async function getExpenseSummary(req, res) {

    try {

        const uid = req.user.uid;

        const month =
            req.query.month ?? getCurrentMonth();

        // Validate month
        if (
            typeof month !== 'string' ||
            !/^(20\d{2}|2100)-(0[1-9]|1[0-2])$/
                .test(month)
        ) {
            return res.status(400).json({

                success: false,

                message: 'Month must use YYYY-MM format'
            });
        }

        // Retrieve current user's receipts only
        const snapshot = await db
            .collection('receipts')
            .where('userId', '==', uid)
            .select(
                'merchantName',
                'receiptDate',
                'totalAmount',
                'category',
                'source',
                'imagePath'
            )
            .get();

        const receipts = snapshot.docs.map(
            doc => ({
                ...doc.data(),
                id: doc.id
            })
        );

        // Calculate expenses
        const summary =
            calculateExpenseSummary(receipts, month);

        return res.status(200).json({

            success: true,

            message:
                'Expense summary retrieved successfully',

            data: summary
        });

    } catch (error) {

        console.error(
            'Expense summary error:',
            error.message
        );

        return res.status(500).json({

            success: false,

            message:
                'Unable to retrieve expense summary'
        });
    }
}


module.exports = {
    getExpenseSummary
};
