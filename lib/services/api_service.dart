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
  return 'http://192.168.1.103:8000';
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

  Map<String, String> _getHeaders({String? token}) {
    final headers = {
      'Content-Type': 'application/json',
      'Accept':       'application/json',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  // ── GET avec token ──────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> _get(String path, {String? token}) async {
    final uri = Uri.parse('$_baseUrl$path');
    try {
      final response = await _client
          .get(uri, headers: _getHeaders(token: token))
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

  // ── POST avec token ─────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> _post(
      String path,
      Map<String, dynamic> body, {
        String? token,
      }) async {
    final uri = Uri.parse('$_baseUrl$path');
    try {
      final response = await _client
          .post(uri, headers: _getHeaders(token: token), body: jsonEncode(body))
          .timeout(_kTimeout);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw NetworkException('POST $path échoué : $e');
    }
  }

  // ── PUT avec token ──────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> _put(
      String path,
      Map<String, dynamic> body, {
        String? token,
      }) async {
    final uri = Uri.parse('$_baseUrl$path');
    try {
      final response = await _client
          .put(uri, headers: _getHeaders(token: token), body: jsonEncode(body))
          .timeout(_kTimeout);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw NetworkException('PUT $path échoué : $e');
    }
  }

  // ── DELETE avec token ──────────────────────────────────────────────────────
  Future<Map<String, dynamic>> _delete(String path, {String? token}) async {
    final uri = Uri.parse('$_baseUrl$path');
    try {
      final response = await _client
          .delete(uri, headers: _getHeaders(token: token))
          .timeout(_kTimeout);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw NetworkException('DELETE $path échoué : $e');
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

  // ── Endpoints existants ────────────────────────────────────────────────────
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

  // ── NOUVEAUX ENDPOINTS POUR LA GESTION DES CHAUFFEURS ────────────────────

  /// Récupère la liste de tous les utilisateurs (admin uniquement)
  Future<List<Map<String, dynamic>>> getUsers({required String token}) async {
    final json = await _get('/auth/users', token: token);
    final users = json['users'] as List? ?? [];
    return users.map((u) => u as Map<String, dynamic>).toList();
  }

  /// Récupère un utilisateur par son ID (admin uniquement)
  Future<Map<String, dynamic>> getUserById({
    required int id,
    required String token,
  }) async {
    return await _get('/auth/users/$id', token: token);
  }

  /// Met à jour un utilisateur (admin uniquement)
  Future<Map<String, dynamic>> updateUser({
    required int id,
    required Map<String, dynamic> data,
    required String token,
  }) async {
    return await _put('/auth/users/$id', data, token: token);
  }

  /// Supprime un utilisateur (admin uniquement)
  Future<void> deleteUser({
    required int id,
    required String token,
  }) async {
    await _delete('/auth/users/$id', token: token);
  }

  void dispose() => _client.close();
}

final apiService = ApiService();