// providers/fleet_provider.dart
// ════════════════════════════════════════════════════════════════════════════
// Gestion d'état — ChangeNotifier simple (sans Riverpod ni Provider externe).
//
// Utilisé avec un ChangeNotifierProvider dans main.dart.
// L'écran IaHomeScreen écoute FleetProvider pour reconstruire automatiquement
// quand les données IA arrivent de l'API.
//
// Cycle d'une requête :
//   1. loadFleetReport() → état = loading
//   2. ApiService.getFleetReport() → appel HTTP
//   3. succès → état = loaded, _data = FleetReportResponse
//   4. erreur → état = error, _errorMessage = message lisible
//   5. notifyListeners() → Flutter reconstruit les widgets
// ════════════════════════════════════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import '../models/vehicle_report.dart';
import '../services/api_service.dart';

// ── États possibles du provider ──────────────────────────────────────────────

enum FleetState { initial, loading, loaded, error }

// ── Provider ─────────────────────────────────────────────────────────────────

class FleetProvider extends ChangeNotifier {
  final ApiService _api;

  FleetProvider({ApiService? api}) : _api = api ?? apiService;

  // ── État ──────────────────────────────────────────────────────────────────

  FleetState         _state        = FleetState.initial;
  FleetReportResponse? _data       = null;
  String             _errorMessage = '';
  bool               _isRefreshing = false;  // pull-to-refresh silencieux

  // ── Getters ───────────────────────────────────────────────────────────────

  FleetState           get state        => _state;
  FleetReportResponse? get data         => _data;
  String               get errorMessage => _errorMessage;
  bool                 get isLoading    => _state == FleetState.loading;
  bool                 get isRefreshing => _isRefreshing;
  bool                 get hasData      => _data != null;
  bool                 get hasError     => _state == FleetState.error;

  /// Top 3 urgences directement accessibles pour IaHomeScreen
  List<VehicleReport> get top3 => _data?.top3 ?? [];

  /// Statistiques globales
  int get totalVehicules => _data?.total    ?? 0;
  int get nbCritiques    => _data?.critiques ?? 0;
  int get nbHauts        => _data?.hauts     ?? 0;
  int get nbMoyens       => _data?.moyens    ?? 0;
  int get nbFaibles      => _data?.faibles   ?? 0;

  /// Âge du cache en minutes (null si données fraîches)
  String? get cacheAgeLabel {
    final age = _data?.cacheAgeS;
    if (age == null) return null;
    if (age < 60)   return 'calculé à l\'instant';
    if (age < 3600) return 'il y a ${(age / 60).round()} min';
    return 'il y a ${(age / 3600).round()} h';
  }

  // ── Chargement initial ────────────────────────────────────────────────────

  /// Charge le rapport de flotte depuis le cache ou recalcule.
  /// Appelé au `initState` de IaHomeScreen.
  Future<void> loadFleetReport() async {
    _state = FleetState.loading;
    _errorMessage = '';
    notifyListeners();

    try {
      _data  = await _api.getFleetReport();
      _state = FleetState.loaded;
    } on NetworkException catch (e) {
      _state        = FleetState.error;
      _errorMessage = '🔌 Serveur injoignable\n${e.message}';
    } on ApiException catch (e) {
      _state        = FleetState.error;
      _errorMessage = '⚠️ Erreur API (${e.statusCode})\n${e.message}';
    } catch (e) {
      _state        = FleetState.error;
      _errorMessage = '❌ Erreur inattendue\n$e';
    }

    notifyListeners();
  }

  // ── Rafraîchissement (pull-to-refresh) ───────────────────────────────────

  /// Recalcule les rapports en forçant un recalcul IA.
  /// N'affiche pas le spinner plein écran — utilise [isRefreshing].
  Future<void> refresh() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    notifyListeners();

    try {
      _data  = await _api.getFleetReport(forceRefresh: true);
      _state = FleetState.loaded;
    } on NetworkException catch (e) {
      // En cas d'erreur refresh, on garde les données précédentes
      _errorMessage = '🔌 Recalcul impossible : ${e.message}';
    } on ApiException catch (e) {
      _errorMessage = '⚠️ Erreur recalcul (${e.statusCode}) : ${e.message}';
    } catch (e) {
      _errorMessage = '❌ $e';
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  // ── Feedback technicien ───────────────────────────────────────────────────

  /// Envoie la décision du technicien à POST /feedback.
  ///
  /// Retourne true si enregistré, false si erreur (avec message dans [errorMessage]).
  Future<bool> submitFeedback({
    required VehicleReport vehicle,
    required String        decision,     // 'approuve' | 'rejete'
    String                 commentaire = '',
  }) async {
    try {
      final ok = await _api.submitFeedback(
        FeedbackRequest(
          vehiculeId:    vehicle.vehiculeId,
          immat:         vehicle.immat,
          actionProposee: vehicle.actionRecommandee,
          decision:      decision,
          commentaire:   commentaire,
        ),
      );
      return ok;
    } on NetworkException catch (e) {
      _errorMessage = '🔌 Feedback non envoyé : ${e.message}';
      notifyListeners();
      return false;
    } on ApiException catch (e) {
      _errorMessage = '⚠️ Feedback refusé (${e.statusCode}) : ${e.message}';
      notifyListeners();
      return false;
    }
  }
}