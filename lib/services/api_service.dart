// services/api_service.dart
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import '../models/vehicle_report.dart';

// ── URL de base ───────────────────────────────────────────────────────────────
// Web (Chrome)           → 127.0.0.1:8000
// Téléphone Android      → 10.39.77.228:8000 (IP WiFi du PC)
String get kBaseUrl {
  if (kIsWeb) return 'http://127.0.0.1:8000';
  return 'http://192.168.137.180:8000';
}

const Duration _kTimeout = Duration(seconds: 60);

class ApiException implements Exception {
  final int statusCode;
  final String message;
  const ApiException(this.statusCode, this.message);
  @override
  String toString() => 'ApiException($statusCode): $message';
}

class NetworkException implements Exception {
  final String message;
  const NetworkException(this.message);
  @override
  String toString() => 'NetworkException: $message';
}

class ApiService {
  final http.Client _client;
  final String?     _baseUrlOverride;

  ApiService({http.Client? client, String? baseUrl})
      : _client          = client ?? http.Client(),
        _baseUrlOverride = baseUrl;

  String get _baseUrl => _baseUrlOverride ?? kBaseUrl;

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'Accept':       'application/json',
  };

  Future<Map<String, dynamic>> _get(String path) async {
    final uri = Uri.parse('$_baseUrl$path');
    try {
      final response = await _client
          .get(uri, headers: _headers)
          .timeout(_kTimeout);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw NetworkException(
        'Impossible de joindre $uri\n'
            'Vérifiez que "python main.py" tourne.\nDétail : $e',
      );
    }
  }

  Future<Map<String, dynamic>> _post(
      String path,
      Map<String, dynamic> body,
      ) async {
    final uri = Uri.parse('$_baseUrl$path');
    try {
      final response = await _client
          .post(uri, headers: _headers, body: jsonEncode(body))
          .timeout(_kTimeout);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw NetworkException('POST $path échoué : $e');
    }
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    final decoded = utf8.decode(response.bodyBytes);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return jsonDecode(decoded) as Map<String, dynamic>;
    }
    String detail = 'Erreur serveur ${response.statusCode}';
    try {
      final err = jsonDecode(decoded) as Map<String, dynamic>;
      detail = err['detail'] as String? ?? detail;
    } catch (_) {}
    throw ApiException(response.statusCode, detail);
  }

  Future<FleetReportResponse> getFleetReport({bool forceRefresh = false}) async {
    final path = forceRefresh
        ? '/fleet/report?force_refresh=true'
        : '/fleet/report';
    final json = await _get(path);
    return FleetReportResponse.fromJson(json);
  }

  Future<VehicleReport> getVehicleReport(int vehiculeId) async {
    final json = await _get('/vehicle/$vehiculeId/report');
    return VehicleReport.fromJson(json);
  }

  Future<bool> submitFeedback(FeedbackRequest feedback) async {
    final json = await _post('/feedback', feedback.toJson());
    return json['success'] as bool? ?? false;
  }

  Future<Map<String, dynamic>> getModelsHealth() async {
    return _get('/models/health');
  }

  void dispose() => _client.close();
}

final apiService = ApiService();