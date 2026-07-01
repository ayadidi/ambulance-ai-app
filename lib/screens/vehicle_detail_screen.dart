// ════════════════════════════════════════════════════════════════════════════
// FICHIERS À CRÉER / MODIFIER
// ════════════════════════════════════════════════════════════════════════════
//
// 1. screens/vehicle_detail_screen.dart  ← NOUVEAU
// 2. screens/ia_home_screen.dart         ← MODIFIER (ajouter onTap)
// 3. main.dart                           ← MODIFIER (ajouter bottom navbar + 5 écrans)
//
// ════════════════════════════════════════════════════════════════════════════

// ════════════════════════════════════════════════════════════════════════════
// FICHIER 1 : screens/vehicle_detail_screen.dart
// ════════════════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/vehicle_report.dart';
import '../providers/fleet_provider.dart';
import '../services/api_service.dart';

// ── Palette (identique à ia_home_screen) ────────────────────────────────────
const _kBg       = Color(0xFF0D1117);
const _kSurface  = Color(0xFF161B22);
const _kBorder   = Color(0xFF21262D);
const _kTextPrim = Color(0xFFE6EDF3);
const _kTextSec  = Color(0xFF8B949E);
const _kBlue     = Color(0xFF388BFD);
const _kGreen    = Color(0xFF3FB950);
const _kOrange   = Color(0xFFE3B341);
const _kRed      = Color(0xFFF85149);

Color _prioriteColor(String p) {
  switch (p) {
    case 'CRITIQUE': return _kRed;
    case 'HAUTE':    return _kOrange;
    case 'MOYENNE':  return _kOrange;
    default:         return _kGreen;
  }
}

// ════════════════════════════════════════════════════════════════════════════

class VehicleDetailScreen extends StatefulWidget {
  final int    vehiculeId;
  final String immat;       // pour afficher immédiatement sans attendre l'API

  const VehicleDetailScreen({
    super.key,
    required this.vehiculeId,
    required this.immat,
  });

  @override
  State<VehicleDetailScreen> createState() => _VehicleDetailScreenState();
}

class _VehicleDetailScreenState extends State<VehicleDetailScreen> {
  VehicleReport? _report;
  bool           _loading = true;
  String?        _error;

  @override
  void initState() {
    super.initState();
    _fetchReport();
  }

  Future<void> _fetchReport({bool forceRefresh = false}) async {
    setState(() { _loading = true; _error = null; });
    try {
      final report = await apiService.getVehicleReport(widget.vehiculeId);
      if (mounted) setState(() { _report = report; _loading = false; });
    } on NetworkException catch (e) {
      if (mounted) setState(() { _error = '🔌 ${e.message}'; _loading = false; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = '⚠️ Erreur ${e.statusCode}: ${e.message}'; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = '❌ $e'; _loading = false; });
    }
  }

  // ── Feedback ──────────────────────────────────────────────────────────────

  Future<void> _onFeedback(String decision) async {
    if (_report == null) return;
    final ok = await context.read<FleetProvider>().submitFeedback(
      vehicle:  _report!,
      decision: decision,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? (decision == 'approuve'
          ? '✅ Action approuvée — ${_report!.immat}'
          : '🔄 Action rejetée — ${_report!.immat}')
          : '⚠️ Envoi échoué'),
      backgroundColor: ok ? (decision == 'approuve' ? _kGreen : _kTextSec) : _kRed,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 3),
    ));
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: _buildAppBar(),
      body: _loading
          ? _buildLoading()
          : _error != null
          ? _buildError()
          : _buildContent(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _kSurface,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new, color: _kTextSec, size: 18),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Row(children: [
        const Icon(Icons.local_shipping_outlined, color: _kBlue, size: 18),
        const SizedBox(width: 8),
        Text(
          widget.immat,
          style: const TextStyle(color: _kTextPrim, fontSize: 16, fontWeight: FontWeight.w700),
        ),
        if (_report != null) ...[
          const SizedBox(width: 10),
          _PriorityBadge(priorite: _report!.priorite),
        ],
      ]),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh, color: _kTextSec, size: 20),
          tooltip: 'Recalculer',
          onPressed: () => _fetchReport(forceRefresh: true),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: _kBorder),
      ),
    );
  }

  Widget _buildLoading() => const Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      CircularProgressIndicator(color: _kBlue, strokeWidth: 2),
      SizedBox(height: 16),
      Text('Calcul IA en cours…', style: TextStyle(color: _kTextSec, fontSize: 13)),
    ]),
  );

  Widget _buildError() => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline, color: _kRed, size: 48),
        const SizedBox(height: 16),
        Text(_error!, textAlign: TextAlign.center,
            style: const TextStyle(color: _kTextSec, fontSize: 13)),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: _fetchReport,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Réessayer'),
          style: ElevatedButton.styleFrom(
            backgroundColor: _kBlue, foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ]),
    ),
  );

  Widget _buildContent() {
    final r = _report!;
    final color = _prioriteColor(r.priorite);
    return RefreshIndicator(
      color: _kBlue,
      backgroundColor: _kSurface,
      onRefresh: () => _fetchReport(forceRefresh: true),
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

            // ── Score criticité ──────────────────────────────────────────
            _CriticiteHeader(report: r, color: color),
            const SizedBox(height: 16),

            // ── Scores IA détaillés ──────────────────────────────────────
            _SectionTitle(label: 'Scores IA'),
            const SizedBox(height: 10),
            _IaScoresGrid(report: r),
            const SizedBox(height: 20),

            // ── SHAP Top Features ────────────────────────────────────────
            _SectionTitle(label: 'Explicabilité SHAP · Top features'),
            const SizedBox(height: 10),
            _ShapSection(report: r),
            const SizedBox(height: 20),

            // ── Forecast carburant N-HiTS ────────────────────────────────
            if (r.forecastCarburant.isNotEmpty) ...[
              _SectionTitle(label: 'Prévision carburant N-HiTS · 3 mois [L]'),
              const SizedBox(height: 10),
              _ForecastBar(forecast: r.forecastCarburant, ecart: r.forecastEcartPct),
              const SizedBox(height: 20),
            ],

            // ── Action PPO ───────────────────────────────────────────────
            _SectionTitle(label: 'Action recommandée · PPO'),
            const SizedBox(height: 10),
            _ActionPpoCard(report: r, color: color),
            const SizedBox(height: 20),

            // ── Explications ─────────────────────────────────────────────
            if (r.explications.isNotEmpty) ...[
              _SectionTitle(label: 'Explications IA'),
              const SizedBox(height: 10),
              _ExplicationsCard(explications: r.explications),
              const SizedBox(height: 20),
            ],

            // ── Modèles utilisés ─────────────────────────────────────────
            _ModelsUsedChips(models: r.modelesUtilises),
            const SizedBox(height: 20),

            // ── Boutons feedback ─────────────────────────────────────────
            _FeedbackButtons(
              color:      color,
              onApprove:  () => _onFeedback('approuve'),
              onReject:   () => _onFeedback('rejete'),
            ),
            const SizedBox(height: 40),
          ]),
        )),
      ]),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Widgets internes
// ════════════════════════════════════════════════════════════════════════════

class _SectionTitle extends StatelessWidget {
  final String label;
  const _SectionTitle({required this.label});
  @override
  Widget build(BuildContext context) => Text(
    label.toUpperCase(),
    style: const TextStyle(
      color: _kTextSec, fontSize: 10,
      fontWeight: FontWeight.w600, letterSpacing: 1.4,
    ),
  );
}

// ── Badge priorité ────────────────────────────────────────────────────────

class _PriorityBadge extends StatelessWidget {
  final String priorite;
  const _PriorityBadge({required this.priorite});
  @override
  Widget build(BuildContext context) {
    final color = _prioriteColor(priorite);
    final emoji = priorite == 'CRITIQUE' ? '🔴'
        : priorite == 'HAUTE'    ? '🟠'
        : priorite == 'MOYENNE'  ? '🟡'
        : '🟢';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text('$emoji $priorite',
          style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600)),
    );
  }
}

// ── Criticité header ──────────────────────────────────────────────────────

class _CriticiteHeader extends StatelessWidget {
  final VehicleReport report;
  final Color color;
  const _CriticiteHeader({required this.report, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Row(children: [
        // Anneau criticité
        SizedBox(width: 70, height: 70, child: Stack(
          alignment: Alignment.center,
          children: [
            CircularProgressIndicator(
              value: report.criticite,
              backgroundColor: _kBorder,
              color: color, strokeWidth: 6,
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${(report.criticite * 100).toInt()}',
                  style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w800)),
              const Text('%', style: TextStyle(color: _kTextSec, fontSize: 10)),
            ]),
          ],
        )),
        const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Score criticité composite',
              style: const TextStyle(color: _kTextSec, fontSize: 11)),
          const SizedBox(height: 4),
          Text(report.immat,
              style: const TextStyle(color: _kTextPrim, fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Confiance globale : ${(report.confidenceGlobale * 100).toInt()}%',
              style: const TextStyle(color: _kTextSec, fontSize: 11)),
        ])),
      ]),
    );
  }
}

// ── Grille scores IA ──────────────────────────────────────────────────────

class _IaScoresGrid extends StatelessWidget {
  final VehicleReport report;
  const _IaScoresGrid({required this.report});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Row(children: [
        Expanded(child: _ScoreCard(label: 'XGBoost\nProb. panne',
            value: '${(report.probPanne * 100).toInt()}%',
            sub: 'Classification',
            color: _scoreColor(report.probPanne))),
        const SizedBox(width: 10),
        Expanded(child: _ScoreCard(label: 'TCN\nProb. panne',
            value: '${(report.probPanneTcn * 100).toInt()}%',
            sub: 'Séquentiel',
            color: _scoreColor(report.probPanneTcn))),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _ScoreCard(label: 'LSTM-AE\nAnomalie',
            value: '${(report.scoreAnomalieAe * 100).toInt()}%',
            sub: report.anomalieDetectee ? '⚠️ Détectée' : '✅ Normal',
            color: _scoreColor(report.scoreAnomalieAe))),
        const SizedBox(width: 10),
        Expanded(child: _ScoreCard(label: 'VAE\nAnomalie',
            value: '${(report.scoreAnomalieVae * 100).toInt()}%',
            sub: 'Autoencoder variationnel',
            color: _scoreColor(report.scoreAnomalieVae))),
      ]),
    ]);
  }

  Color _scoreColor(double v) {
    if (v >= 0.75) return _kRed;
    if (v >= 0.50) return _kOrange;
    return _kGreen;
  }
}

class _ScoreCard extends StatelessWidget {
  final String label, value, sub;
  final Color  color;
  const _ScoreCard({required this.label, required this.value,
    required this.sub, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: _kTextSec, fontSize: 10, height: 1.4)),
        const SizedBox(height: 6),
        Text(value, style: TextStyle(color: color, fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(sub, style: const TextStyle(color: _kTextSec, fontSize: 9)),
      ]),
    );
  }
}

// ── SHAP section ──────────────────────────────────────────────────────────

class _ShapSection extends StatelessWidget {
  final VehicleReport report;
  const _ShapSection({required this.report});

  @override
  Widget build(BuildContext context) {
    if (report.topFeatures.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _kSurface, borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _kBorder),
        ),
        child: const Text('Pas de features SHAP disponibles',
            style: TextStyle(color: _kTextSec, fontSize: 12)),
      );
    }

    // Normaliser par le max pour l'affichage des barres
    final maxAbs = report.topFeatures.map((f) => f.abs).reduce((a, b) => a > b ? a : b);
    final norm   = maxAbs > 0 ? maxAbs : 1.0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kSurface, borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder),
      ),
      child: Column(children: report.topFeatures.take(5).map((f) {
        final fill  = (f.abs / norm).clamp(0.0, 1.0);
        final color = f.value > 0 ? _kRed : _kBlue;
        final sign  = f.value > 0 ? '+' : '';
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            SizedBox(
              width: 110,
              child: Text(f.name,
                  style: const TextStyle(color: _kTextSec, fontSize: 11),
                  overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            Expanded(child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: fill, backgroundColor: _kBorder, color: color, minHeight: 6,
              ),
            )),
            const SizedBox(width: 8),
            SizedBox(
              width: 44,
              child: Text('$sign${f.value.toStringAsFixed(3)}',
                  style: TextStyle(color: color, fontSize: 10),
                  textAlign: TextAlign.right),
            ),
          ]),
        );
      }).toList()),
    );
  }
}

// ── Forecast N-HiTS ───────────────────────────────────────────────────────

class _ForecastBar extends StatelessWidget {
  final List<double> forecast;
  final double       ecart;
  const _ForecastBar({required this.forecast, required this.ecart});

  @override
  Widget build(BuildContext context) {
    final labels = ['M+1', 'M+2', 'M+3'];
    final max    = forecast.reduce((a, b) => a > b ? a : b);
    final ecartColor = ecart > 15 ? _kRed : ecart > 5 ? _kOrange : _kGreen;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kSurface, borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: ecartColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'Écart vs historique : ${ecart >= 0 ? '+' : ''}${ecart.toStringAsFixed(1)}%',
              style: TextStyle(color: ecartColor, fontSize: 10, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(forecast.take(3).length, (i) {
            final val  = forecast[i];
            final fill = max > 0 ? val / max : 0.0;
            return Expanded(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(children: [
                Text('${val.toStringAsFixed(0)}L',
                    style: const TextStyle(color: _kTextPrim, fontSize: 11,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                  child: Container(
                    height: 80 * fill + 20,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [_kBlue.withOpacity(0.8), _kBlue.withOpacity(0.3)],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(labels[i],
                    style: const TextStyle(color: _kTextSec, fontSize: 10)),
              ]),
            ));
          }),
        ),
      ]),
    );
  }
}

// ── Action PPO card ───────────────────────────────────────────────────────

class _ActionPpoCard extends StatelessWidget {
  final VehicleReport report;
  final Color         color;
  const _ActionPpoCard({required this.report, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1C2333),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF388BFD33)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.psychology_outlined, color: _kBlue, size: 20),
          const SizedBox(width: 8),
          Text(report.actionRecommandee,
              style: const TextStyle(color: _kBlue, fontSize: 15,
                  fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 12),
        // Probabilités des actions
        if (report.actionProbs.isNotEmpty)
          ...report.actionProbs.entries.map((e) {
            final isSelected = e.key == report.actionRecommandee;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                SizedBox(
                  width: 130,
                  child: Text(e.key,
                      style: TextStyle(
                          color: isSelected ? _kBlue : _kTextSec, fontSize: 10),
                      overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 8),
                Expanded(child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: e.value.clamp(0.0, 1.0),
                    backgroundColor: _kBorder,
                    color: isSelected ? _kBlue : _kBorder,
                    minHeight: 4,
                  ),
                )),
                const SizedBox(width: 8),
                Text('${(e.value * 100).toInt()}%',
                    style: TextStyle(
                        color: isSelected ? _kBlue : _kTextSec, fontSize: 10)),
              ]),
            );
          }),
        const SizedBox(height: 6),
        Text('Confiance : ${(report.actionConfidence * 100).toInt()}%',
            style: const TextStyle(color: _kTextSec, fontSize: 11)),
      ]),
    );
  }
}

// ── Explications ──────────────────────────────────────────────────────────

class _ExplicationsCard extends StatelessWidget {
  final List<String> explications;
  const _ExplicationsCard({required this.explications});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: explications.map((e) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('• ', style: TextStyle(color: _kBlue, fontSize: 13)),
            Expanded(child: Text(e,
                style: const TextStyle(color: _kTextSec, fontSize: 12, height: 1.5))),
          ]),
        )).toList(),
      ),
    );
  }
}

// ── Chips modèles utilisés ────────────────────────────────────────────────

class _ModelsUsedChips extends StatelessWidget {
  final List<String> models;
  const _ModelsUsedChips({required this.models});

  @override
  Widget build(BuildContext context) {
    if (models.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 6, runSpacing: 6, children: models.map((m) =>
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _kSurface,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: _kBorder),
          ),
          child: Text(m, style: const TextStyle(color: _kTextSec, fontSize: 10)),
        )).toList(),
    );
  }
}

// ── Boutons feedback ──────────────────────────────────────────────────────

class _FeedbackButtons extends StatelessWidget {
  final Color        color;
  final VoidCallback onApprove, onReject;
  const _FeedbackButtons({
    required this.color,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        flex: 2,
        child: ElevatedButton.icon(
          onPressed: onApprove,
          icon: const Icon(Icons.check_circle_outline, size: 18),
          label: const Text('Approuver l\'action',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          style: ElevatedButton.styleFrom(
            backgroundColor: color, foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        flex: 1,
        child: OutlinedButton(
          onPressed: onReject,
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: _kBorder),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: const Text('Rejeter',
              style: TextStyle(color: _kTextSec, fontSize: 12)),
        ),
      ),
    ]);
  }
}