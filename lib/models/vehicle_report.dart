// models/vehicle_report.dart
// ════════════════════════════════════════════════════════════════════════════
// Modèles Dart alignés exactement sur les clés JSON de l'API FastAPI.
//
// Source : AIVehicleReport.to_dict() dans ai_engine.py
// Endpoint : GET /fleet/report  →  FleetReportResponse
//            GET /vehicle/{id}/report  →  VehicleReport
// ════════════════════════════════════════════════════════════════════════════

// ── TopFeature — SHAP explicabilité ─────────────────────────────────────────

class TopFeature {
  final String name;
  final double value;   // SHAP value signée (+= augmente le risque)
  final double abs;     // valeur absolue — pour la largeur de la barre

  const TopFeature({
    required this.name,
    required this.value,
    required this.abs,
  });

  factory TopFeature.fromJson(Map<String, dynamic> json) => TopFeature(
    name:  json['name']  as String? ?? '',
    value: (json['value'] as num?)?.toDouble() ?? 0.0,
    abs:   (json['abs']   as num?)?.toDouble() ?? 0.0,
  );
}

// ── VehicleReport — rapport IA complet d'un véhicule ────────────────────────

class VehicleReport {
  // Identité
  final int    vehiculeId;
  final String immat;
  final double timestamp;

  // Scores IA
  final double criticite;          // 0.5×panne + 0.3×anomalie + 0.2×forecast_ecart
  final String priorite;           // CRITIQUE | HAUTE | MOYENNE | FAIBLE
  final double probPanne;          // XGBoost
  final double probPanneTcn;       // TCN
  final double scoreAnomalie;      // max(LSTM-AE, VAE)
  final double scoreAnomalieAe;
  final double scoreAnomalieVae;
  final bool   anomalieDetectee;

  // Prévision carburant N-HiTS
  final List<double> forecastCarburant;  // 3 mois [L]
  final double       forecastEcartPct;   // écart % vs historique

  // Action PPO
  final String             actionRecommandee;
  final int                actionIndex;
  final double             actionConfidence;
  final Map<String,double> actionProbs;

  // Explicabilité SHAP
  final Map<String,double> shapValues;
  final List<TopFeature>   topFeatures;
  final List<String>       explications;

  // Méta
  final List<String> modelesUtilises;
  final double       confidenceGlobale;

  const VehicleReport({
    required this.vehiculeId,
    required this.immat,
    required this.timestamp,
    required this.criticite,
    required this.priorite,
    required this.probPanne,
    required this.probPanneTcn,
    required this.scoreAnomalie,
    required this.scoreAnomalieAe,
    required this.scoreAnomalieVae,
    required this.anomalieDetectee,
    required this.forecastCarburant,
    required this.forecastEcartPct,
    required this.actionRecommandee,
    required this.actionIndex,
    required this.actionConfidence,
    required this.actionProbs,
    required this.shapValues,
    required this.topFeatures,
    required this.explications,
    required this.modelesUtilises,
    required this.confidenceGlobale,
  });

  // ── Désérialisation JSON → Dart ──────────────────────────────────────────

  factory VehicleReport.fromJson(Map<String, dynamic> json) {
    // Helper — convertit n'importe quelle valeur num en double
    double _d(dynamic v) => (v as num?)?.toDouble() ?? 0.0;

    return VehicleReport(
      vehiculeId:        (json['vehicule_id']    as num?)?.toInt() ?? 0,
      immat:             json['immat']            as String? ?? '',
      timestamp:         _d(json['timestamp']),

      criticite:         _d(json['criticite']),
      priorite:          json['priorite']         as String? ?? 'FAIBLE',
      probPanne:         _d(json['prob_panne']),
      probPanneTcn:      _d(json['prob_panne_tcn']),
      scoreAnomalie:     _d(json['score_anomalie']),
      scoreAnomalieAe:   _d(json['score_anomalie_ae']),
      scoreAnomalieVae:  _d(json['score_anomalie_vae']),
      anomalieDetectee:  json['anomalie_detectee'] as bool? ?? false,

      forecastCarburant: (json['forecast_carburant'] as List<dynamic>?)
          ?.map((v) => (v as num).toDouble()).toList()
          ?? [],
      forecastEcartPct:  _d(json['forecast_ecart_pct']),

      actionRecommandee: json['action_recommandee'] as String? ?? '',
      actionIndex:       (json['action_index'] as num?)?.toInt() ?? 0,
      actionConfidence:  _d(json['action_confidence']),
      actionProbs:       (json['action_probs'] as Map<String, dynamic>?)
          ?.map((k, v) => MapEntry(k, (v as num).toDouble()))
          ?? {},

      shapValues:        (json['shap_values'] as Map<String, dynamic>?)
          ?.map((k, v) => MapEntry(k, (v as num).toDouble()))
          ?? {},
      topFeatures:       (json['top_features'] as List<dynamic>?)
          ?.map((e) => TopFeature.fromJson(e as Map<String, dynamic>))
          .toList()
          ?? [],
      explications:      List<String>.from(json['explications'] ?? []),

      modelesUtilises:   List<String>.from(json['modeles_utilises'] ?? []),
      confidenceGlobale: _d(json['confidence_globale']),
    );
  }
}

// ── FleetReportResponse — réponse complète de GET /fleet/report ─────────────

class FleetReportResponse {
  final int                total;
  final int                critiques;
  final int                hauts;
  final int                moyens;
  final int                faibles;
  final double?            cacheAgeS;    // null = vient d'être calculé
  final List<VehicleReport> reports;     // triés par criticité décroissante

  const FleetReportResponse({
    required this.total,
    required this.critiques,
    required this.hauts,
    required this.moyens,
    required this.faibles,
    this.cacheAgeS,
    required this.reports,
  });

  factory FleetReportResponse.fromJson(Map<String, dynamic> json) =>
      FleetReportResponse(
        total:     (json['total']     as num?)?.toInt() ?? 0,
        critiques: (json['critiques'] as num?)?.toInt() ?? 0,
        hauts:     (json['hauts']     as num?)?.toInt() ?? 0,
        moyens:    (json['moyens']    as num?)?.toInt() ?? 0,
        faibles:   (json['faibles']   as num?)?.toInt() ?? 0,
        cacheAgeS: (json['cache_age_s'] as num?)?.toDouble(),
        reports:   (json['reports'] as List<dynamic>?)
            ?.map((e) => VehicleReport.fromJson(e as Map<String, dynamic>))
            .toList()
            ?? [],
      );

  /// Santé globale [0–1] : fraction de véhicules stables
  double get scoreGlobalSante =>
      total == 0 ? 1.0 : (moyens + faibles) / total;

  /// Les 3 premiers rapports (déjà triés par l'API)
  List<VehicleReport> get top3 => reports.take(3).toList();
}

// ── FeedbackRequest — corps de POST /feedback ────────────────────────────────

class FeedbackRequest {
  final int     vehiculeId;
  final String  immat;
  final String  actionProposee;
  final String  decision;        // 'approuve' | 'rejete'
  final String  commentaire;
  final bool?   panneSurvenue;   // null = inconnu

  const FeedbackRequest({
    required this.vehiculeId,
    required this.immat,
    required this.actionProposee,
    required this.decision,
    this.commentaire = '',
    this.panneSurvenue,
  });

  Map<String, dynamic> toJson() => {
    'vehicule_id':     vehiculeId,
    'immat':           immat,
    'action_proposee': actionProposee,
    'decision':        decision,
    'commentaire':     commentaire,
    if (panneSurvenue != null) 'panne_survenue': panneSurvenue,
    'invalidate_cache': true,
  };
}