
const {
    parseReceipt
} = require('./utils/receiptParser');

const testCases = [

    {
        name: "McDonald's Receipt",
        rawText: `
Gerbang Alaf Restaurants Sdn Bhd
Licensee of McDonald's
TAX INVOICE
26/11/2026 23:04:33
1 M PB Beef
TOTAL
18.75
CASH 20.00
CHANGE 1.25
`,
        expected: {
            merchantName: "McDonald's",
            receiptDate: '2026-11-26',
            totalAmount: 18.75,
            category: 'Food & Beverage'
        }
    },

    {
        name: '99 Speedmart Receipt',
        rawText: `
99 SPEEDMART
TAX INVOICE
09/12/2026
Bread 3.50
Milk 7.90
Other Items 34.40
GRAND TOTAL RM 45.80
CASH 50.00
CHANGE 4.20
`,
        expected: {
            merchantName: '99 Speedmart',
            receiptDate: '2026-12-09',
            totalAmount: 45.80,
            category: 'Groceries'
        }
    },

    {
        name: 'PETRONAS Receipt',
        rawText: `
PETRONAS
2026-12-09
RON95
TOTAL AMOUNT RM 50.00
`,
        expected: {
            merchantName: 'PETRONAS',
            receiptDate: '2026-12-09',
            totalAmount: 50.00,
            category: 'Transportation'
        }
    },

    {
        name: 'Local Restaurant Receipt',
        rawText: `
Restoran Nasi Kandar Maju
9 Disember 2026
Nasi Ayam 8.00
Teh Ais 2.50
JUMLAH RM 10.50
TUNAI RM 20.00
BAKI RM 9.50
`,
        expected: {
            merchantName: 'Restoran Nasi Kandar Maju',
            receiptDate: '2026-12-09',
            totalAmount: 10.50,
            category: 'Food & Beverage'
        }
    },

    {
        name: 'Incomplete Receipt',
        rawText: `
ABC Enterprise
Thank you
`,
        expected: {
            merchantName: 'ABC Enterprise',
            receiptDate: null,
            totalAmount: null,
            category: 'Others'
        }
    }
];

let passed = 0;

console.log('=================================');
console.log(' RECEIPTSCAN SMART PARSER TEST');
console.log('=================================');

for (const test of testCases) {

    const result = parseReceipt(test.rawText);

    const success = Object.entries(test.expected)
        .every(([key, value]) =>
            result[key] === value
        );

    console.log('\nTest:', test.name);

    console.log(
        success ? '[PASS]' : '[FAIL]'
    );

    console.log(
        JSON.stringify(result, null, 2)
    );

    if (success) {
        passed++;
    } else {
        console.log('Expected:', test.expected);
    }
}

console.log('\n=================================');

console.log(
    `Total Passed: ${passed}/${testCases.length}`
);

console.log('=================================');

if (passed !== testCases.length) {
    process.exitCode = 1;
}
