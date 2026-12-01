import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config.dart';

/// Calls the Vercel serverless functions with the user's Firebase ID token.
class Api {
  static Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    if (AppConfig.apiUrl.isEmpty) throw Exception('API_URL not configured');
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    final res = await http
        .post(
          Uri.parse('${AppConfig.apiUrl.replaceAll(RegExp(r'/$'), '')}$path'),
          headers: {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));
    final json = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) throw Exception(json['error'] ?? 'Request failed (${res.statusCode})');
    return json;
  }

  /// Fire-and-forget push + email + SMS for an order / service event.
  static void notify(String event, String id) {
    post('/api/notify', {'event': event, 'id': id}).catchError((e) {
      debugPrint('notify failed: $e');
      return <String, dynamic>{};
    });
  }
}
