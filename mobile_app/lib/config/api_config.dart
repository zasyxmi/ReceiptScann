class ApiConfig {
  static const String expenseSummary = '$baseUrl/api/expenses/summary';
  static const String receipts = '$baseUrl/api/receipts';
  static const String receiptScanned = '$baseUrl/api/receipts/scanned';
  static const String receiptScan = '$baseUrl/api/receipts/scan';
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000',
  );

  static const String userProfile = '$baseUrl/api/users/profile';
}
