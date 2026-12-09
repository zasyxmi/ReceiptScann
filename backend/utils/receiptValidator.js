
const categories = [
    'Food & Beverage',
    'Groceries',
    'Transportation',
    'Shopping',
    'Healthcare',
    'Entertainment',
    'Bills & Utilities',
    'Others'
];

// Validate receipt date
function isValidDate(value) {

    if (
        typeof value !== 'string' ||
        !/^\d{4}-\d{2}-\d{2}$/.test(value)
    ) {
        return false;
    }

    const date = new Date(value);

    return !Number.isNaN(date.getTime()) &&
        date.toISOString().slice(0, 10) === value;
}

// Validate receipt information
function validateReceipt(data) {

    const errors = [];

    if (
        !data ||
        typeof data !== 'object' ||
        Array.isArray(data)
    ) {
        return {
            valid: false,
            errors: ['Invalid receipt data']
        };
    }

    if (
        typeof data.merchantName !== 'string' ||
        !data.merchantName.trim() ||
        data.merchantName.trim().length > 150
    ) {
        errors.push('Invalid merchant name');
    }

    if (!isValidDate(data.receiptDate)) {
        errors.push(
            'Receipt date must be a valid YYYY-MM-DD date'
        );
    }

    if (
        typeof data.totalAmount !== 'number' ||
        !Number.isFinite(data.totalAmount) ||
        data.totalAmount < 0.01 ||
        data.totalAmount > 1000000
    ) {
        errors.push('Invalid total amount');
    }

    if (!categories.includes(data.category)) {
        errors.push('Invalid expense category');
    }

    if (
        data.notes !== undefined &&
        (
            typeof data.notes !== 'string' ||
            data.notes.length > 1000
        )
    ) {
        errors.push('Invalid receipt notes');
    }

    return {
        valid: errors.length === 0,
        errors
    };
}

// Validate update fields
function validateUpdateFields(data) {

    const allowedFields = [
        'merchantName',
        'receiptDate',
        'totalAmount',
        'category',
        'notes'
    ];

    if (
        !data ||
        typeof data !== 'object' ||
        Array.isArray(data)
    ) {
        return {
            valid: false,
            errors: ['Invalid update data']
        };
    }

    const invalidFields = Object.keys(data)
        .filter(field => !allowedFields.includes(field));

    if (invalidFields.length > 0) {
        return {
            valid: false,
            errors: invalidFields.map(field =>
                `Field '${field}' cannot be modified`
            )
        };
    }

    return validateReceipt(data);
}

// Export all functions
module.exports = {
    categories,
    validateReceipt,
    validateUpdateFields
};
