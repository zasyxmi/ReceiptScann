
const MONTHS = {
    jan: 1, january: 1, januari: 1,
    feb: 2, february: 2, februari: 2,
    mar: 3, march: 3, mac: 3,
    apr: 4, april: 4,
    may: 5, mei: 5,
    jun: 6, june: 6,
    jul: 7, july: 7, julai: 7,
    aug: 8, august: 8, ogos: 8,
    sep: 9, sept: 9, september: 9,
    oct: 10, october: 10, oktober: 10,
    nov: 11, november: 11,
    dec: 12, december: 12, dis: 12,
    disember: 12
};


// =====================================
// NORMALIZE RECEIPT DATE
// =====================================

function normalizeDate(year, month, day) {

    year = Number(year);
    month = Number(month);
    day = Number(day);

    if (year < 100) {
        year += 2000;
    }

    if (year < 2000 || year > 2100) {
        return null;
    }

    const date = new Date(
        Date.UTC(year, month - 1, day)
    );

    if (
        date.getUTCFullYear() !== year ||
        date.getUTCMonth() + 1 !== month ||
        date.getUTCDate() !== day
    ) {
        return null;
    }

    return date.toISOString().slice(0, 10);
}


// =====================================
// DETECT RECEIPT DATE
// =====================================

function detectDate(rawText) {

    // YYYY-MM-DD
    const isoDate = rawText.match(
        /\b(\d{4})[-/](\d{1,2})[-/](\d{1,2})\b/
    );

    if (isoDate) {
        const date = normalizeDate(
            isoDate[1],
            isoDate[2],
            isoDate[3]
        );

        if (date) return date;
    }

    // DD/MM/YYYY or DD-MM-YY
    const numericDates = rawText.matchAll(
        /\b(\d{1,2})[./-](\d{1,2})[./-](\d{4}|\d{2})\b/g
    );

    for (const match of numericDates) {

        const date = normalizeDate(
            match[3],
            match[2],
            match[1]
        );

        if (date) return date;
    }

    // 26 Nov 2026 or 26 November 2026
    const textDate = rawText.match(
        /\b(\d{1,2})[\s-]+([a-zA-Z]+)[\s,-]+(\d{4}|\d{2})\b/i
    );

    if (textDate) {

        const month =
            MONTHS[textDate[2].toLowerCase()];

        if (month) {
            return normalizeDate(
                textDate[3],
                month,
                textDate[1]
            );
        }
    }

    return null;
}


// =====================================
// DETECT MERCHANT NAME
// =====================================

function detectMerchant(lines) {

    // Optional recognition of common merchants
    const knownMerchants = [
        [/mcdonald['’]?s/i, "McDonald's"],
        [/\bkfc\b/i, 'KFC'],
        [/99\s*speed\s*mart/i, '99 Speedmart'],
        [/family\s*mart/i, 'FamilyMart'],
        [/lotus['’]?s/i, "Lotus's"],
        [/\bpetronas\b/i, 'PETRONAS'],
        [/\bshell\b/i, 'Shell'],
        [/\bwatsons\b/i, 'Watsons'],
        [/\bguardian\b/i, 'Guardian'],
        [/mr\.?\s*diy/i, 'MR.DIY'],
        [/tealive/i, 'Tealive'],
        [/zus\s*coffee/i, 'ZUS Coffee'],
        [/7[\s-]*eleven/i, '7-Eleven']
    ];

    const header = lines.slice(0, 12).join(' ');

    for (const [pattern, name] of knownMerchants) {

        if (pattern.test(header)) {
            return name;
        }
    }

    // General detection for unknown merchants
    const ignoredPatterns =
        /^(tax invoice|invoice|receipt|official receipt|cash bill|resit|welcome|thank you|tel|phone|fax|sst|gst|tin|date|time|no\.|www\.|https?:)/i;

    for (const line of lines.slice(0, 10)) {

        if (
            line.length < 3 ||
            line.length > 100 ||
            ignoredPatterns.test(line) ||
            !/[a-zA-Z]/.test(line)
        ) {
            continue;
        }

        return line;
    }

    return null;
}


// =====================================
// EXTRACT MONETARY VALUES
// =====================================

function extractAmounts(line) {

    const matches = line.match(
        /\b(?:\d{1,3}(?:,\d{3})+|\d+)\.\d{2}\b/g
    ) || [];

    return matches
        .map(value =>
            Number(value.replace(/,/g, ''))
        )
        .filter(value =>
            Number.isFinite(value) &&
            value >= 0 &&
            value <= 1000000
        );
}


// =====================================
// DETECT TOTAL AMOUNT
// =====================================

function detectTotal(lines) {

    const candidates = [];

    const patterns = [
        {
            regex: /\bgrand\s*total\b/i,
            score: 100
        },
        {
            regex: /\b(amount\s*due|total\s*due|net\s*total|total\s*payable|total\s*paid|jumlah\s*bayaran|jumlah\s*besar)\b/i,
            score: 95
        },
        {
            regex: /\b(total\s*amount|jumlah\s*keseluruhan|amount\s*payable)\b/i,
            score: 90
        },
        {
            regex: /^\s*(total|jumlah)\b/i,
            score: 80
        }
    ];

    const excluded =
        /\b(sub\s*total|subtotal|tax|sst|gst|discount|change|rounding|savings|cash|tunai|baki|diskaun|cukai|qty|quantity|items?)\b/i;

    for (let i = 0; i < lines.length; i++) {

        const line = lines[i];

        if (excluded.test(line)) {
            continue;
        }

        for (const pattern of patterns) {

            if (!pattern.regex.test(line)) {
                continue;
            }

            let amounts = extractAmounts(line);
            let score = pattern.score;

            // Amount may be on the next line
            if (
                amounts.length === 0 &&
                i + 1 < lines.length
            ) {

                const nextLine = lines[i + 1];

                if (
                    /^\s*(?:RM|MYR)?\s*[\d,]+\.\d{2}\s*$/i
                        .test(nextLine)
                ) {
                    amounts = extractAmounts(nextLine);
                    score -= 5;
                }
            }

            if (amounts.length > 0) {

                candidates.push({
                    amount: amounts[amounts.length - 1],
                    score: score,
                    position: i
                });
            }

            break;
        }
    }

    if (candidates.length === 0) {
        return null;
    }

    candidates.sort((a, b) =>
        b.score - a.score ||
        b.position - a.position
    );

    return candidates[0].amount;
}


// =====================================
// DETECT EXPENSE CATEGORY
// =====================================

function detectCategory(merchant, rawText) {

    const rules = [
        {
            category: 'Transportation',
            pattern: /\b(petronas|shell|caltex|petrol|diesel|fuel|parking|toll|ron95|ron97)\b/i
        },
        {
            category: 'Healthcare',
            pattern: /\b(pharmacy|farmasi|clinic|klinik|hospital|watsons|guardian|medicine)\b/i
        },
        {
            category: 'Groceries',
            pattern: /supermarket|hypermarket|grocer|speed\s*mart|lotus|pasar raya|kedai runcit|giant|econsave|mydin/i
        },
        {
            category: 'Food & Beverage',
            pattern: /mcdonald|kfc|restaurant|restoran|cafe|coffee|tealive|family\s*mart|nasi|burger|pizza|kedai makan|kopitiam/i
        },
        {
            category: 'Entertainment',
            pattern: /cinema|movie|karaoke|game|bowling|gsc|tgv/i
        },
        {
            category: 'Bills & Utilities',
            pattern: /electricity|water bill|internet bill|tenaga nasional|unifi|bil elektrik|bil air/i
        },
        {
            category: 'Shopping',
            pattern: /mr\.?\s*diy|fashion|clothing|apparel|hardware|shoes|boutique/i
        }
    ];

    // Prioritize merchant name
    for (const rule of rules) {

        if (rule.pattern.test(merchant || '')) {
            return rule.category;
        }
    }

    // Fallback to receipt text
    for (const rule of rules) {

        if (rule.pattern.test(rawText)) {
            return rule.category;
        }
    }

    return 'Others';
}


// =====================================
// MAIN RECEIPT PARSER
// =====================================

function parseReceipt(rawText) {

    if (typeof rawText !== 'string') {
        throw new Error('Invalid OCR text');
    }

    const lines = rawText
        .split(/\r?\n/)
        .map(line => line.trim())
        .filter(Boolean);

    const merchantName = detectMerchant(lines);

    const receiptDate = detectDate(rawText);

    const totalAmount = detectTotal(lines);

    const category = detectCategory(
        merchantName,
        rawText
    );

    const missingFields = [];

    if (!merchantName) {
        missingFields.push('merchantName');
    }

    if (!receiptDate) {
        missingFields.push('receiptDate');
    }

    if (totalAmount === null || totalAmount <= 0) {
        missingFields.push('totalAmount');
    }

    return {
        merchantName: merchantName,
        receiptDate: receiptDate,
        totalAmount: totalAmount,
        currency: 'MYR',
        category: category,
        missingFields: missingFields,
        requiresReview: true
    };
}


module.exports = {
    parseReceipt
};
