
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'auth_service.dart';

class UserService {
  final AuthService _authService = AuthService();

  // Create user profile in Cloud Firestore
  Future<void> createProfile({
    required String fullName,
  }) async {
    final token = await _authService.getIdToken(
      forceRefresh: true,
    );

    if (token == null) {
      throw Exception('Authentication required');
    }

    final response = await http.post(
      Uri.parse(ApiConfig.userProfile),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'fullName': fullName.trim(),
      }),
    ).timeout(const Duration(seconds: 30));

    if (response.statusCode != 200 &&
        response.statusCode != 201) {
      throw Exception(
        'Unable to create profile (${response.statusCode})',
      );
    }
  }

  // Retrieve current user profile
  Future<Map<String, dynamic>> getProfile() async {
    final token = await _authService.getIdToken();

    if (token == null) {
      throw Exception('Authentication required');
    }

    final response = await http.get(
      Uri.parse(ApiConfig.userProfile),
      headers: {
        'Authorization': 'Bearer $token',
      },
    ).timeout(const Duration(seconds: 30));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return Map<String, dynamic>.from(data['user']);
    }

    throw Exception('Unable to retrieve profile');
  }
}
