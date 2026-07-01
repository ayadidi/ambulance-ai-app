// screens/models_health_screen.dart
// ════════════════════════════════════════════════════════════════════════════
// Écran 5 — Santé Modèles IA
//
// Fonctionnalités :
//   • AUC, MAPE, Recall par modèle (depuis GET /models/health)
//   • Indicateur drift MLflow (placeholder)
//   • Date et durée du dernier recalcul
//   • Confiance globale de la flotte
//   • Statistiques feedback technicien (approuvé / rejeté)
//   • Statut chargement de chaque modèle (✅ / ❌)
//   • Score de santé global [0–100]
// ════════════════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/fleet_provider.dart';
import '../services/api_service.dart';

// ── Palette ──────────────────────────────────────────────────────────────────
const _kBg       = Color(0xFF0D1117);
const _kSurface  = Color(0xFF161B22);
const _kBorder   = Color(0xFF21262D);
const _kTextPrim = Color(0xFFE6EDF3);
const _kTextSec  = Color(0xFF8B949E);
const _kBlue     = Color(0xFF388BFD);
const _kGreen    = Color(0xFF3FB950);
const _kOrange   = Color(0xFFE3B341);
const _kRed      = Color(0xFFF85149);
const _kPurple   = Color(0xFFA371F7);

// ════════════════════════════════════════════════════════════════════════════

class ModelsHealthScreen extends StatefulWidget {
  const ModelsHealthScreen({super.key});

  @override
  State<ModelsHealthScreen> createState() => _ModelsHealthScreenState();
}

class _ModelsHealthScreenState extends State<ModelsHealthScreen> {
  Map<String, dynamic>? _health;
  bool                  _loading = true;
  String?               _error;

  @override
  void initState() {
    super.initState();
    _fetchHealth();
  }

  Future<void> _fetchHealth() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await apiService.getModelsHealth();
      if (mounted) setState(() { _health = data; _loading = false; });
    } on NetworkException catch (e) {
      if (mounted) setState(() { _error = '🔌 ${e.message}'; _loading = false; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = '⚠️ ${e.statusCode}: ${e.message}'; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = '❌ $e'; _loading = false; });
    }
  }

  // ── Helpers données ───────────────────────────────────────────────────────

  Map<String, dynamic> get _metriques =>
      (_health?['metriques_reference'] as Map<String, dynamic>?) ?? {};

  Map<String, bool> get _modelsLoaded {
    final raw = _health?['models'] as Map<String, dynamic>?;
    if (raw == null) return {};
    return raw.map((k, v) => MapEntry(k, v as bool? ?? false));
  }

  Map<String, int> get _feedbackStats {
    final raw = _health?['feedback_stats'] as Map<String, dynamic>?;
    if (raw == null) return {};
    return raw.map((k, v) => MapEntry(k, (v as num).toInt()));
  }

  String get _cacheStatut   => _health?['cache_statut']   as String? ?? 'vide';
  double? get _cacheAgeS    => (_health?['cache_age_s']   as num?)?.toDouble();
  int    get _nFeatures     => (_health?['n_features']     as num?)?.toInt() ?? 44;
  bool   get _ready         => _health?['ready']           as bool? ?? false;

  String get _cacheAgeLabel {
    final age = _cacheAgeS;
    if (age == null) return 'Vide';
    if (age < 60)    return '${age.toInt()}s';
    if (age < 3600)  return '${(age / 60).round()} min';
    return '${(age / 3600).round()} h';
  }

  // Score de santé global [0–100]
  int get _globalScore {
    if (_metriques.isEmpty) return 0;
    double sum = 0; int n = 0;
    final xgb = _metriques['xgboost'];
    if (xgb != null) { sum += (xgb['auc'] as num? ?? 0) * 100; n++; }
    final tcn = _metriques['tcn'];
    if (tcn != null) { sum += (tcn['auc'] as num? ?? 0) * 100; n++; }
    return n > 0 ? (sum / n).round() : 0;
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: RefreshIndicator(
        color: _kBlue, backgroundColor: _kSurface,
        onRefresh: _fetchHealth,
        child: CustomScrollView(slivers: [

          // ── AppBar ───────────────────────────────────────────────────
          SliverAppBar(
            backgroundColor: _kSurface,
            elevation: 0,
            pinned: true,
            title: const Row(children: [
              Icon(Icons.monitor_heart_outlined, color: _kBlue, size: 18),
              SizedBox(width: 8),
              Text('Santé Modèles IA',
                  style: TextStyle(color: _kTextPrim, fontSize: 15,
                      fontWeight: FontWeight.w700)),
            ]),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh, color: _kTextSec, size: 20),
                onPressed: _fetchHealth,
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: _kBorder),
            ),
          ),

          // ── Corps ────────────────────────────────────────────────────
          if (_loading)
            const SliverFillRemaining(child: Center(
                child: CircularProgressIndicator(color: _kBlue, strokeWidth: 2)))
          else if (_error != null)
            SliverFillRemaining(child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.error_outline, color: _kRed, size: 48),
                  const SizedBox(height: 16),
                  Text(_error!, textAlign: TextAlign.center,
                      style: const TextStyle(color: _kTextSec, fontSize: 13)),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: _fetchHealth,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Réessayer'),
                    style: ElevatedButton.styleFrom(backgroundColor: _kBlue),
                  ),
                ]),
              ),
            ))
          else
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

                // ── Score global ──────────────────────────────────────
                _GlobalScoreCard(
                  score:    _globalScore,
                  ready:    _ready,
                  nFeat:    _nFeatures,
                  cacheAge: _cacheAgeLabel,
                  cacheStatut: _cacheStatut,
                ),
                const SizedBox(height: 20),

                // ── Modèles chargés ────────────────────────────────────
                _sectionLabel('Statut des modèles'),
                const SizedBox(height: 10),
                _ModelsLoadedGrid(models: _modelsLoaded),
                const SizedBox(height: 20),

                // ── Métriques classification ───────────────────────────
                _sectionLabel('Métriques · Classification pannes (NB-13)'),
                const SizedBox(height: 10),
                _MetriqueCard(
                  title: 'XGBoost',
                  color: _kOrange,
                  icon:  Icons.bar_chart,
                  chips: [
                    _MetChip('AUC',    _fmt(_metriques['xgboost']?['auc']),    _metColor(_metriques['xgboost']?['auc'], 0.8)),
                    _MetChip('Recall', _fmt(_metriques['xgboost']?['recall']), _metColor(_metriques['xgboost']?['recall'], 0.9)),
                    _MetChip('F1',     _fmt(_metriques['xgboost']?['f1']),     _metColor(_metriques['xgboost']?['f1'], 0.4)),
                  ],
                  subtitle: 'Gradient Boosting · 44 features NB-04',
                ),
                const SizedBox(height: 10),
                _MetriqueCard(
                  title: 'TCN',
                  color: _kBlue,
                  icon:  Icons.multiline_chart,
                  chips: [
                    _MetChip('AUC',    _fmt(_metriques['tcn']?['auc']),    _metColor(_metriques['tcn']?['auc'], 0.8)),
                    _MetChip('Recall', _fmt(_metriques['tcn']?['recall']), _metColor(_metriques['tcn']?['recall'], 0.9)),
                    _MetChip('F1',     _fmt(_metriques['tcn']?['f1']),     _metColor(_metriques['tcn']?['f1'], 0.4)),
                  ],
                  subtitle: 'Temporal Convolutional Network · séquentiel',
                ),
                const SizedBox(height: 20),

                // ── Métriques anomalie ─────────────────────────────────
                _sectionLabel('Métriques · Détection d\'anomalies (NB-11)'),
                const SizedBox(height: 10),
                _MetriqueCard(
                  title: 'LSTM Autoencoder',
                  color: _kRed,
                  icon:  Icons.waves,
                  chips: [
                    _MetChip('AUC',    _fmt(_metriques['lstm_ae']?['auc']),    _metColor(_metriques['lstm_ae']?['auc'], 0.8)),
                    _MetChip('Recall', _fmt(_metriques['lstm_ae']?['recall']), _metColor(_metriques['lstm_ae']?['recall'], 0.9)),
                  ],
                  subtitle: 'Reconstruction error · seuil adaptatif',
                ),
                const SizedBox(height: 10),
                _MetriqueCard(
                  title: 'VAE',
                  color: const Color(0xFF79C0FF),
                  icon:  Icons.blur_on,
                  chips: [
                    _MetChip('AUC',    _fmt(_metriques['vae']?['auc']),    _metColor(_metriques['vae']?['auc'], 0.8)),
                    _MetChip('Recall', _fmt(_metriques['vae']?['recall']), _metColor(_metriques['vae']?['recall'], 0.9)),
                  ],
                  subtitle: 'Variational Autoencoder · espace latent',
                ),
                const SizedBox(height: 20),

                // ── Métriques forecast ────────────────────────────────
                _sectionLabel('Métriques · Forecast carburant (NB-09)'),
                const SizedBox(height: 10),
                _MetriqueCard(
                  title: 'N-HiTS',
                  color: _kGreen,
                  icon:  Icons.trending_up,
                  chips: [
                    _MetChip('MAPE', '${_metriques['nhits']?['mape']?.toStringAsFixed(2) ?? '—'}%',
                        _mapaColor(_metriques['nhits']?['mape'])),
                    _MetChip('R²',   _fmt(_metriques['nhits']?['r2']),
                        _metColor(_metriques['nhits']?['r2'], 0.85)),
                  ],
                  subtitle: 'Neural Hierarchical Interpolation · horizon 3 mois',
                ),
                const SizedBox(height: 10),
                _MetriqueCard(
                  title: 'TFT',
                  color: const Color(0xFF56D364),
                  icon:  Icons.show_chart,
                  chips: [
                    _MetChip('MAPE', '${_metriques['tft']?['mape']?.toStringAsFixed(2) ?? '—'}%',
                        _mapaColor(_metriques['tft']?['mape'])),
                    _MetChip('R²',   _fmt(_metriques['tft']?['r2']),
                        _metColor(_metriques['tft']?['r2'], 0.85)),
                  ],
                  subtitle: 'Temporal Fusion Transformer',
                ),
                const SizedBox(height: 20),

                // ── PPO ───────────────────────────────────────────────
                _sectionLabel('Métriques · Décision PPO (NB-14)'),
                const SizedBox(height: 10),
                _MetriqueCard(
                  title: 'PPO',
                  color: _kPurple,
                  icon:  Icons.psychology_outlined,
                  chips: [
                    _MetChip('Reward',  '${_metriques['ppo']?['reward_moyen']?.toStringAsFixed(2) ?? '—'}',
                        _metColor(_metriques['ppo']?['reward_moyen'], 0.8)),
                    _MetChip('Dispo',   '${((_metriques['ppo']?['disponibilite'] as num?)?.toDouble() ?? 0) * 100 ~/ 1}%',
                        _kGreen),
                  ],
                  subtitle: 'Proximal Policy Optimization · obs_dim=216',
                ),
                const SizedBox(height: 20),

                // ── IC Bootstrap ──────────────────────────────────────
                if (_health?['bootstrap_ic95'] != null) ...[
                  _sectionLabel('Intervalle de confiance 95% · Bootstrap AUC'),
                  const SizedBox(height: 10),
                  _BootstrapCard(ic: _health!['bootstrap_ic95'] as List<dynamic>),
                  const SizedBox(height: 20),
                ],

                // ── Feedback stats ────────────────────────────────────
                _sectionLabel('Feedback technicien · Boucle apprentissage'),
                const SizedBox(height: 10),
                _FeedbackStatsCard(stats: _feedbackStats),
                const SizedBox(height: 20),

                // ── Info cache ────────────────────────────────────────
                _sectionLabel('Cache & Recalcul'),
                const SizedBox(height: 10),
                _CacheInfoCard(
                  statut: _cacheStatut,
                  ageLabel: _cacheAgeLabel,
                  lastRecalcul: _health?['dernier_recalcul'] as Map<String, dynamic>?,
                ),

              ]),
            )),
        ]),
      ),
    );
  }

  // ── Helpers formatage ─────────────────────────────────────────────────────

  String _fmt(dynamic v) {
    if (v == null) return '—';
    return (v as num).toStringAsFixed(3);
  }

  Color _metColor(dynamic v, double threshold) {
    if (v == null) return _kTextSec;
    return (v as num) >= threshold ? _kGreen : _kOrange;
  }

  Color _mapaColor(dynamic v) {
    if (v == null) return _kTextSec;
    final val = (v as num).toDouble();
    return val <= 5 ? _kGreen : val <= 10 ? _kOrange : _kRed;
  }

  Widget _sectionLabel(String label) => Text(label.toUpperCase(),
      style: const TextStyle(color: _kTextSec, fontSize: 10,
          fontWeight: FontWeight.w600, letterSpacing: 1.4));
}

// ════════════════════════════════════════════════════════════════════════════
// Widgets
// ════════════════════════════════════════════════════════════════════════════

// ── Score global ──────────────────────────────────────────────────────────

class _GlobalScoreCard extends StatelessWidget {
  final int    score;
  final bool   ready;
  final int    nFeat;
  final String cacheAge, cacheStatut;
  const _GlobalScoreCard({
    required this.score, required this.ready,
    required this.nFeat, required this.cacheAge,
    required this.cacheStatut,
  });

  @override
  Widget build(BuildContext context) {
    final color = score >= 85 ? _kGreen : score >= 70 ? _kOrange : _kRed;
    final cacheColor = cacheStatut == 'valide' ? _kGreen
        : cacheStatut == 'expiré' ? _kOrange : _kTextSec;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kSurface, borderRadius: BorderRadius.circular(10),
        border: Border(top: BorderSide(color: color, width: 2)),
      ),
      child: Row(children: [
        // Ring
        SizedBox(width: 80, height: 80, child: Stack(
          alignment: Alignment.center,
          children: [
            CircularProgressIndicator(
              value: score / 100,
              backgroundColor: _kBorder,
              color: color, strokeWidth: 6,
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$score', style: TextStyle(color: color, fontSize: 22,
                  fontWeight: FontWeight.w800)),
              const Text('/100', style: TextStyle(color: _kTextSec, fontSize: 9)),
            ]),
          ],
        )),
        const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Score de santé global IA',
              style: TextStyle(color: _kTextSec, fontSize: 11)),
          const SizedBox(height: 6),
          Row(children: [
            _miniChip(ready ? '✅ Moteur prêt' : '⚠️ Partiel',
                ready ? _kGreen : _kOrange),
            const SizedBox(width: 6),
            _miniChip('$nFeat features', _kBlue),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            _miniChip('Cache : $cacheStatut ($cacheAge)', cacheColor),
          ]),
        ])),
      ]),
    );
  }

  Widget _miniChip(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(4),
      border: Border.all(color: color.withOpacity(0.3)),
    ),
    child: Text(label, style: TextStyle(color: color, fontSize: 10,
        fontWeight: FontWeight.w500)),
  );
}

// ── Modèles chargés ───────────────────────────────────────────────────────

class _ModelsLoadedGrid extends StatelessWidget {
  final Map<String, bool> models;
  const _ModelsLoadedGrid({required this.models});

  static const _labels = {
    'scaler':    'RobustScaler',
    'xgboost':   'XGBoost',
    'tcn':       'TCN',
    'lstm_ae':   'LSTM-AE',
    'vae':       'VAE',
    'nhits':     'N-HiTS',
    'tft':       'TFT',
    'ppo':       'PPO',
    'shap':      'SHAP',
  };

  @override
  Widget build(BuildContext context) {
    final entries = _labels.entries.toList();
    return Wrap(spacing: 8, runSpacing: 8, children: entries.map((e) {
      final loaded = models[e.key] ?? false;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: _kSurface, borderRadius: BorderRadius.circular(6),
          border: Border.all(color: loaded
              ? _kGreen.withOpacity(0.3) : _kRed.withOpacity(0.3)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(loaded ? Icons.check_circle_outline : Icons.cancel_outlined,
              color: loaded ? _kGreen : _kRed, size: 13),
          const SizedBox(width: 5),
          Text(e.value, style: TextStyle(
              color: loaded ? _kTextPrim : _kTextSec,
              fontSize: 11, fontWeight: FontWeight.w500)),
        ]),
      );
    }).toList());
  }
}

// ── Métrique card ─────────────────────────────────────────────────────────

class _MetChip {
  final String label, value;
  final Color  color;
  const _MetChip(this.label, this.value, this.color);
}

class _MetriqueCard extends StatelessWidget {
  final String        title, subtitle;
  final Color         color;
  final IconData      icon;
  final List<_MetChip> chips;
  const _MetriqueCard({
    required this.title, required this.subtitle,
    required this.color, required this.icon,
    required this.chips,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kSurface, borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: _kTextPrim, fontSize: 13,
                fontWeight: FontWeight.w700)),
            Text(subtitle, style: const TextStyle(color: _kTextSec, fontSize: 10)),
          ]),
        ]),
        const SizedBox(height: 12),
        Row(children: chips.map((c) => Expanded(child: Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: _kBg, borderRadius: BorderRadius.circular(6),
              border: Border.all(color: _kBorder),
            ),
            child: Column(children: [
              Text(c.label, style: const TextStyle(color: _kTextSec, fontSize: 9,
                  letterSpacing: 0.5)),
              const SizedBox(height: 4),
              Text(c.value, style: TextStyle(color: c.color, fontSize: 16,
                  fontWeight: FontWeight.w800)),
            ]),
          ),
        ))).toList()),
      ]),
    );
  }
}

// ── Bootstrap IC ──────────────────────────────────────────────────────────

class _BootstrapCard extends StatelessWidget {
  final List<dynamic> ic;
  const _BootstrapCard({required this.ic});

  @override
  Widget build(BuildContext context) {
    final lo = (ic[0] as num).toDouble();
    final hi = (ic[1] as num).toDouble();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kSurface, borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder),
      ),
      child: Row(children: [
        const Icon(Icons.analytics_outlined, color: _kPurple, size: 20),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('AUC moyen XGBoost + TCN',
              style: TextStyle(color: _kTextSec, fontSize: 11)),
          const SizedBox(height: 6),
          Row(children: [
            Text('[${lo.toStringAsFixed(3)}', style: const TextStyle(
                color: _kPurple, fontSize: 18, fontWeight: FontWeight.w800)),
            Text(' — ', style: const TextStyle(color: _kTextSec, fontSize: 18)),
            Text('${hi.toStringAsFixed(3)}]', style: const TextStyle(
                color: _kPurple, fontSize: 18, fontWeight: FontWeight.w800)),
          ]),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _kPurple.withOpacity(0.12),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: _kPurple.withOpacity(0.3)),
          ),
          child: const Text('IC 95%',
              style: TextStyle(color: _kPurple, fontSize: 10, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

// ── Feedback stats ────────────────────────────────────────────────────────

class _FeedbackStatsCard extends StatelessWidget {
  final Map<String, int> stats;
  const _FeedbackStatsCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final approved = stats['approuve'] ?? 0;
    final rejected = stats['rejete']   ?? 0;
    final total    = approved + rejected;
    final tauxAppr = total > 0 ? approved / total : 0.0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kSurface, borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: _FbStat(label: 'Approuvées', value: approved, color: _kGreen)),
          const SizedBox(width: 10),
          Expanded(child: _FbStat(label: 'Rejetées',   value: rejected, color: _kOrange)),
          const SizedBox(width: 10),
          Expanded(child: _FbStat(label: 'Total',      value: total,    color: _kBlue)),
        ]),
        if (total > 0) ...[
          const SizedBox(height: 12),
          const Text('TAUX DE VALIDATION IA',
              style: TextStyle(color: _kTextSec, fontSize: 9, letterSpacing: 1.2)),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: tauxAppr,
              backgroundColor: _kBorder,
              color: _kGreen, minHeight: 6,
            ),
          ),
          const SizedBox(height: 4),
          Text('${(tauxAppr * 100).toInt()}% des actions validées par les techniciens',
              style: const TextStyle(color: _kTextSec, fontSize: 11)),
        ] else
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Aucun feedback enregistré pour l\'instant',
                style: TextStyle(color: _kTextSec, fontSize: 11)),
          ),
      ]),
    );
  }
}

class _FbStat extends StatelessWidget {
  final String label;
  final int    value;
  final Color  color;
  const _FbStat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(
      color: _kBg, borderRadius: BorderRadius.circular(6),
      border: Border.all(color: _kBorder),
    ),
    child: Column(children: [
      Text('$value', style: TextStyle(color: color, fontSize: 20,
          fontWeight: FontWeight.w800)),
      const SizedBox(height: 2),
      Text(label, style: const TextStyle(color: _kTextSec, fontSize: 9)),
    ]),
  );
}

// ── Cache info ────────────────────────────────────────────────────────────

class _CacheInfoCard extends StatelessWidget {
  final String              statut, ageLabel;
  final Map<String, dynamic>? lastRecalcul;
  const _CacheInfoCard({
    required this.statut, required this.ageLabel, this.lastRecalcul,
  });

  @override
  Widget build(BuildContext context) {
    final color = statut == 'valide' ? _kGreen
        : statut == 'expiré' ? _kOrange : _kTextSec;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kSurface, borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.storage_outlined, color: color, size: 18),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('SQLite · Cache rapports IA',
                style: const TextStyle(color: _kTextPrim, fontSize: 13,
                    fontWeight: FontWeight.w600)),
            Text('Âge : $ageLabel · Statut : $statut',
                style: TextStyle(color: color, fontSize: 11)),
          ]),
        ]),
        if (lastRecalcul != null) ...[
          const SizedBox(height: 10),
          const Divider(color: _kBorder, height: 1),
          const SizedBox(height: 10),
          _CacheRow('Véhicules calculés', '${lastRecalcul!['total'] ?? '—'}'),
          const SizedBox(height: 5),
          _CacheRow('Critiques',   '${lastRecalcul!['critiques'] ?? '—'}'),
          const SizedBox(height: 5),
          _CacheRow('En surveil.', '${(lastRecalcul!['hauts'] ?? 0) + (lastRecalcul!['moyens'] ?? 0)}'),
          const SizedBox(height: 5),
          _CacheRow('Stables',     '${lastRecalcul!['faibles'] ?? '—'}'),
        ],
      ]),
    );
  }
}

class _CacheRow extends StatelessWidget {
  final String label, value;
  const _CacheRow(this.label, this.value);

  @override
  Widget build(BuildContext context) => Row(children: [
    Text(label, style: const TextStyle(color: _kTextSec, fontSize: 11)),
    const Spacer(),
    Text(value, style: const TextStyle(color: _kTextPrim, fontSize: 11,
        fontWeight: FontWeight.w600)),
  ]);
}