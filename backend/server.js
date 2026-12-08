
const express = require('express');
const cors = require('cors');
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 3000;

// Middleware
app.use(cors());
app.use(express.json());

// Main route
app.get('/', (req, res) => {
    res.json({
        application: 'ReceiptScan',
        message: 'ReceiptScan API is running',
        status: 'success',
        version: '1.0.0'
    });
});

// Health check API
app.get('/api/health', (req, res) => {
    res.status(200).json({
        status: 'healthy',
        service: 'ReceiptScan Backend'
    });
});

// Start server
app.listen(PORT, '0.0.0.0', () => {
    console.log(`ReceiptScan API running on port ${PORT}`);
    console.log(`http://localhost:${PORT}`);
});
