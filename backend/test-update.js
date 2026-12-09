
const {
    validateUpdateFields
} = require('./utils/receiptValidator');

const validReceipt = {
    merchantName: "McDonald's",
    receiptDate: '2026-11-26',
    totalAmount: 18.75,
    category: 'Food & Beverage',
    notes: 'Dinner'
};

const tests = [
    {
        name: 'Valid receipt update',
        data: validReceipt,
        expected: true
    },
    {
        name: 'Invalid total amount',
        data: {
            ...validReceipt,
            totalAmount: -10
        },
        expected: false
    },
    {
        name: 'Invalid receipt date',
        data: {
            ...validReceipt,
            receiptDate: '2026-02-30'
        },
        expected: false
    },
    {
        name: 'Invalid category',
        data: {
            ...validReceipt,
            category: 'Unknown'
        },
        expected: false
    },
    {
        name: 'Unauthorized userId modification',
        data: {
            ...validReceipt,
            userId: 'another-user'
        },
        expected: false
    },
    {
        name: 'Unauthorized imagePath modification',
        data: {
            ...validReceipt,
            imagePath: 'another-user/image.jpg'
        },
        expected: false
    }
];

let passed = 0;

console.log('=================================');
console.log(' RECEIPTSCAN UPDATE VALIDATION');
console.log('=================================');

for (const test of tests) {

    const result = validateUpdateFields(test.data);

    const success =
        result.valid === test.expected;

    console.log(
        `${success ? '[PASS]' : '[FAIL]'} ${test.name}`
    );

    if (success) {
        passed++;
    } else {
        console.log(result.errors);
    }
}

console.log('=================================');

console.log(`Total Passed: ${passed}/${tests.length}`);

console.log('=================================');

if (passed !== tests.length) {
    process.exitCode = 1;
}
