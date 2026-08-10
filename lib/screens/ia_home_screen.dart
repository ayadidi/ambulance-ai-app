// screens/ia_home_screen.dart — VERSION FINALE avec bouton Prédiction manuelle
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/vehicle_report.dart';
import '../providers/fleet_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kBg        = Color(0xFF0D1117);
const _kSurface   = Color(0xFF161B22);
const _kBorder    = Color(0xFF21262D);
const _kTextPrim  = Color(0xFFE6EDF3);
const _kTextSec   = Color(0xFF8B949E);
const _kBlue      = Color(0xFF388BFD);
const _kGreen     = Color(0xFF3FB950);
const _kOrange    = Color(0xFFE3B341);
const _kRed       = Color(0xFFF85149);
const _kPurple    = Color(0xFFA371F7);   // ← couleur Prédiction manuelle

Color _prioriteColor(String priorite) {
  switch (priorite) {
    case 'CRITIQUE': return _kRed;
    case 'HAUTE':    return _kOrange;
    case 'MOYENNE':  return _kOrange;
    default:         return _kGreen;
  }
}

Color _criticiteColor(double criticite) {
  if (criticite >= 0.75) return _kRed;
  if (criticite >= 0.50) return _kOrange;
  return _kGreen;
}

String _prioriteLabel(String priorite) {
  switch (priorite) {
    case 'CRITIQUE': return '🔴 CRITIQUE';
    case 'HAUTE':    return '🟠 HAUTE';
    case 'MOYENNE':  return '🟡 SURVEILLANCE';
    default:         return '🟢 STABLE';
  }
}

class IaHomeScreen extends StatefulWidget {
  const IaHomeScreen({super.key});
  @override
  State<IaHomeScreen> createState() => _IaHomeScreenState();
}

class _IaHomeScreenState extends State<IaHomeScreen> {
  String _userRole = '';

  @override
  void initState() {
    super.initState();
    _loadRole();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FleetProvider>().loadFleetReport();
    });
  }

  Future<void> _loadRole() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _userRole = prefs.getString('user_role') ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: _buildAppBar(),
      body: Consumer<FleetProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && !provider.hasData) return _buildLoadingState();
          if (provider.hasError  && !provider.hasData) return _buildErrorState(provider);
          return _buildLoadedState(provider);
        },
      ),
    );
  }

  // ── AppBar avec bouton Prédiction manuelle ────────────────────────────────
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _kSurface,
      elevation: 0,
      title: Row(children: [
        Container(width: 8, height: 8,
            decoration: const BoxDecoration(color: _kRed, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Container(width: 8, height: 8,
            decoration: const BoxDecoration(color: _kOrange, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Container(width: 8, height: 8,
            decoration: const BoxDecoration(color: _kGreen, shape: BoxShape.circle)),
        const SizedBox(width: 12),
        const Text('FleetAI · IA Home',
            style: TextStyle(color: _kTextSec, fontSize: 13,
                fontWeight: FontWeight.w500, letterSpacing: 0.5)),
      ]),
        // Dans ia_home_screen.dart, remplacez la section des actions de l'AppBar :

        actions: [
          // ── 👤 Gestion des chauffeurs — admin uniquement ─────────────────────
          if (_userRole == 'admin')
            IconButton(
              icon: const Icon(Icons.people_outline, color: _kBlue, size: 20),
              tooltip: 'Gestion des chauffeurs',
              onPressed: () => Navigator.of(context).pushNamed('/drivers'),
            ),

          // ── 🔬 Prédiction manuelle — admin et gestionnaire ─────────────────
          if (_userRole == 'admin' || _userRole == 'gestionnaire')
            IconButton(
              icon: const Icon(Icons.science_outlined, color: _kPurple, size: 22),
              tooltip: 'Prédiction manuelle',
              onPressed: () => Navigator.of(context).pushNamed('/predict'),
            ),

          // ── 👤 Nouveau chauffeur — admin uniquement ────────────────────────
          if (_userRole == 'admin')
            IconButton(
              icon: const Icon(Icons.person_add_outlined, color: _kBlue, size: 20),
              tooltip: 'Nouveau chauffeur',
              onPressed: () => Navigator.of(context).pushNamed('/register'),
            ),

            // ── 🔄 Refresh ─────────────────────────────────────────────────────
        Consumer<FleetProvider>(
          builder: (_, p, __) => p.isRefreshing
              ? const Padding(
              padding: EdgeInsets.only(right: 16),
              child: SizedBox(width: 16, height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: _kBlue)))
              : IconButton(
              icon: const Icon(Icons.refresh, color: _kTextSec, size: 20),
              tooltip: 'Recalculer',
              onPressed: () => context.read<FleetProvider>().refresh()),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: _kBorder),
      ),
    );
  }

  Widget _buildLoadingState() => const Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      CircularProgressIndicator(color: _kBlue, strokeWidth: 2),
      SizedBox(height: 20),
      Text('Pipeline IA en cours…\nXGBoost · TCN · LSTM-AE · PPO',
          textAlign: TextAlign.center,
          style: TextStyle(color: _kTextSec, fontSize: 13)),
    ]),
  );

  Widget _buildErrorState(FleetProvider provider) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.wifi_off_rounded, color: _kRed, size: 48),
        const SizedBox(height: 20),
        Text(provider.errorMessage,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _kTextSec, fontSize: 13, height: 1.6)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: _kSurface, borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _kBorder)),
          child: const Text(
            'Vérifiez que python main.py tourne.\n'
                'Émulateur Android → 10.0.2.2:8000\n'
                'Appareil physique → IP de ton PC:8000',
            style: TextStyle(color: _kTextSec, fontSize: 11,
                fontFamily: 'monospace'),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: provider.loadFleetReport,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Réessayer'),
          style: ElevatedButton.styleFrom(
              backgroundColor: _kBlue, foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8))),
        ),
      ]),
    ),
  );

  Widget _buildLoadedState(FleetProvider provider) {
    return RefreshIndicator(
      color: _kBlue, backgroundColor: _kSurface,
      onRefresh: provider.refresh,
      child: CustomScrollView(slivers: [

        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

              // ── Bannière Prédiction manuelle ─────────────────────────────
              if (_userRole == 'admin' || _userRole == 'gestionnaire')
                GestureDetector(
                  onTap: () => Navigator.of(context).pushNamed('/predict'),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: _kPurple.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _kPurple.withOpacity(0.35)),
                    ),
                    child: Row(children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: _kPurple.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.science_outlined,
                            color: _kPurple, size: 18),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Prédiction manuelle',
                              style: TextStyle(color: _kPurple, fontSize: 13,
                                  fontWeight: FontWeight.w700)),
                          Text('Saisir les données d\'un véhicule → diagnostic IA complet',
                              style: TextStyle(color: _kTextSec, fontSize: 11)),
                        ],
                      )),
                      const Icon(Icons.arrow_forward_ios,
                          color: _kPurple, size: 14),
                    ]),
                  ),
                ),

              // ── KPI ──────────────────────────────────────────────────────
              _SectionLabel(
                label: "Vue d'ensemble flotte · Résultats IA",
                trailing: provider.cacheAgeLabel != null
                    ? Text('⚡ Cache · ${provider.cacheAgeLabel}',
                    style: const TextStyle(color: _kGreen, fontSize: 10))
                    : const Text('🔄 Fraîchement calculé',
                    style: TextStyle(color: _kBlue, fontSize: 10)),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: _KpiCard(label: 'Total',
                    value: provider.totalVehicules.toString(),
                    color: _kBlue, icon: Icons.local_shipping_outlined)),
                const SizedBox(width: 10),
                Expanded(child: _KpiCard(label: 'Critiques',
                    value: provider.nbCritiques.toString(),
                    color: _kRed, icon: Icons.warning_amber_rounded)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _KpiCard(label: 'Surveillance',
                    value: provider.nbHauts.toString(),
                    color: _kOrange, icon: Icons.remove_red_eye_outlined)),
                const SizedBox(width: 10),
                Expanded(child: _KpiCard(label: 'Stables',
                    value: provider.nbFaibles.toString(),
                    color: _kGreen, icon: Icons.check_circle_outline)),
              ]),
              const SizedBox(height: 20),
              _FleetHealthBar(data: provider.data!),
              const SizedBox(height: 24),
              _SectionLabel(
                label: 'Top 3 Urgences IA · PPO + XGBoost',
                trailing: const Icon(Icons.local_fire_department,
                    color: _kRed, size: 16),
              ),
              const SizedBox(height: 12),
            ]),
          ),
        ),

        // ── Top 3 urgences ────────────────────────────────────────────────
        SliverList(
          delegate: SliverChildBuilderDelegate(
                (context, index) {
              final vehicle = provider.top3[index];
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: _UrgencyCard(
                  vehicle:   vehicle,
                  rank:      index + 1,
                  onTap: () => Navigator.of(context).pushNamed(
                    '/vehicle',
                    arguments: {
                      'vehiculeId': vehicle.vehiculeId,
                      'immat':      vehicle.immat,
                    },
                  ),
                  onApprove: () => _onApprove(vehicle),
                  onReject:  () => _onReject(vehicle),
                ),
              );
            },
            childCount: provider.top3.length,
          ),
        ),

        if (provider.hasError && provider.hasData)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: const Color(0xFF2D0F0F),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF4A1F1F))),
                child: Text(provider.errorMessage,
                    style: const TextStyle(color: _kRed, fontSize: 12)),
              ),
            ),
          ),

        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ]),
    );
  }

  Future<void> _onApprove(VehicleReport vehicle) async {
    final ok = await context.read<FleetProvider>().submitFeedback(
        vehicle: vehicle, decision: 'approuve');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? '✅ Feedback approuvé pour ${vehicle.immat}'
          : '⚠️ Envoi partiel — ${context.read<FleetProvider>().errorMessage}'),
      backgroundColor: ok ? _kGreen : _kOrange,
      duration: const Duration(seconds: 3),
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _onReject(VehicleReport vehicle) async {
    final ok = await context.read<FleetProvider>().submitFeedback(
        vehicle: vehicle, decision: 'rejete');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? '🔄 Action rejetée pour ${vehicle.immat}'
          : '⚠️ Envoi échoué'),
      backgroundColor: ok ? _kTextSec : _kRed,
      duration: const Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
    ));
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Widgets
// ════════════════════════════════════════════════════════════════════════════

class _SectionLabel extends StatelessWidget {
  final String  label;
  final Widget? trailing;
  const _SectionLabel({required this.label, this.trailing});
  @override
  Widget build(BuildContext context) => Row(children: [
    Text(label.toUpperCase(),
        style: const TextStyle(color: _kTextSec, fontSize: 10,
            fontWeight: FontWeight.w500, letterSpacing: 1.5)),
    if (trailing != null) ...[const Spacer(), trailing!],
  ]);
}

class _KpiCard extends StatelessWidget {
  final String label, value;
  final Color  color;
  final IconData icon;
  const _KpiCard({required this.label, required this.value,
    required this.color, required this.icon});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
        color: _kSurface, borderRadius: BorderRadius.circular(8),
        border: Border(top: BorderSide(color: color, width: 2))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: _kTextSec, fontSize: 11)),
      const SizedBox(height: 6),
      Text(value, style: TextStyle(color: color, fontSize: 28,
          fontWeight: FontWeight.w700)),
    ]),
  );
}

class _FleetHealthBar extends StatelessWidget {
  final FleetReportResponse data;
  const _FleetHealthBar({required this.data});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: _kSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('SANTÉ GLOBALE FLOTTE', style: TextStyle(color: _kTextSec,
          fontSize: 10, fontWeight: FontWeight.w500, letterSpacing: 1.2)),
      const SizedBox(height: 10),
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: SizedBox(height: 8, child: Row(children: [
          Flexible(flex: data.critiques, child: Container(color: _kRed)),
          Flexible(flex: data.hauts + data.moyens, child: Container(color: _kOrange)),
          Flexible(flex: data.faibles, child: Container(color: _kGreen)),
          if (data.critiques + data.hauts + data.moyens + data.faibles == 0)
            Expanded(child: Container(color: _kTextSec)),
        ])),
      ),
      const SizedBox(height: 10),
      Row(children: [
        _HealthLegend(color: _kRed,    label: 'Critique (${data.critiques})'),
        const SizedBox(width: 14),
        _HealthLegend(color: _kOrange, label: 'Surveil. (${data.hauts + data.moyens})'),
        const SizedBox(width: 14),
        _HealthLegend(color: _kGreen,  label: 'Stable (${data.faibles})'),
      ]),
    ]),
  );
}

class _HealthLegend extends StatelessWidget {
  final Color color;
  final String label;
  const _HealthLegend({required this.color, required this.label});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 6, height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(color: _kTextSec, fontSize: 10)),
      ]);
}

class _UrgencyCard extends StatelessWidget {
  final VehicleReport vehicle;
  final int           rank;
  final VoidCallback  onApprove, onReject, onTap;
  const _UrgencyCard({required this.vehicle, required this.rank,
    required this.onApprove, required this.onReject, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = _criticiteColor(vehicle.criticite);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: _kSurface, borderRadius: BorderRadius.circular(10),
          border: Border(left: BorderSide(color: color, width: 3)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

            // En-tête
            Row(children: [
              Container(width: 22, height: 22,
                  decoration: BoxDecoration(color: color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4)),
                  child: Center(child: Text('$rank', style: TextStyle(
                      color: color, fontSize: 11, fontWeight: FontWeight.w700)))),
              const SizedBox(width: 10),
              Text(vehicle.immat, style: const TextStyle(color: _kTextPrim,
                  fontSize: 16, fontWeight: FontWeight.w700)),
              const Spacer(),
              const Icon(Icons.chevron_right, color: _kTextSec, size: 18),
              const SizedBox(width: 6),
              _CriticiteRing(value: vehicle.criticite, color: color),
            ]),
            const SizedBox(height: 10),

            // Badge priorité
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: color.withOpacity(0.3))),
              child: Text(_prioriteLabel(vehicle.priorite),
                  style: TextStyle(color: color, fontSize: 11,
                      fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 12),

            // Métriques
            Row(children: [
              Expanded(child: _MetricChip(label: 'XGBoost',
                  value: '${(vehicle.probPanne * 100).toInt()}%',
                  color: _criticiteColor(vehicle.probPanne))),
              const SizedBox(width: 8),
              Expanded(child: _MetricChip(label: 'LSTM-AE',
                  value: '${(vehicle.scoreAnomalie * 100).toInt()}%',
                  color: _criticiteColor(vehicle.scoreAnomalie))),
              const SizedBox(width: 8),
              Expanded(child: _MetricChip(label: 'Confiance',
                  value: '${(vehicle.actionConfidence * 100).toInt()}%',
                  color: _kBlue)),
            ]),
            const SizedBox(height: 12),

            // Action PPO
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: const Color(0xFF1C2333),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF388BFD33))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.psychology_outlined, color: _kBlue, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Action PPO', style: TextStyle(
                      color: _kTextSec, fontSize: 10, letterSpacing: 0.5)),
                  const SizedBox(height: 3),
                  Text(vehicle.actionRecommandee, style: const TextStyle(
                      color: _kBlue, fontSize: 13, fontWeight: FontWeight.w600)),
                ])),
              ]),
            ),

            // SHAP
            if (vehicle.topFeatures.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('VARIABLES SHAP INFLUENTES',
                  style: TextStyle(color: _kTextSec, fontSize: 10,
                      letterSpacing: 1.2, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              ...vehicle.topFeatures.take(3).map((f) => _ShapBar(feature: f)),
            ],

            // Explications
            if (vehicle.explications.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...vehicle.explications.map((e) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('• ', style: TextStyle(
                          color: _kTextSec, fontSize: 12)),
                      Expanded(child: Text(e, style: const TextStyle(
                          color: _kTextSec, fontSize: 12, height: 1.4))),
                    ]),
              )),
            ],
            const SizedBox(height: 14),

            // Boutons
            Row(children: [
              Expanded(flex: 2,
                child: ElevatedButton.icon(
                  onPressed: onApprove,
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: const Text('Approuver',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: color, foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6))),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(flex: 1,
                child: OutlinedButton(
                  onPressed: onReject,
                  style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: _kBorder),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6))),
                  child: const Text('Rejeter',
                      style: TextStyle(color: _kTextSec, fontSize: 12)),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _CriticiteRing extends StatelessWidget {
  final double value;
  final Color  color;
  const _CriticiteRing({required this.value, required this.color});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 54, height: 54,
    child: Stack(alignment: Alignment.center, children: [
      CircularProgressIndicator(value: value, backgroundColor: _kBorder,
          color: color, strokeWidth: 4),
      Column(mainAxisSize: MainAxisSize.min, children: [
        Text('${(value * 100).toInt()}', style: const TextStyle(
            color: _kTextPrim, fontSize: 14, fontWeight: FontWeight.w700)),
        const Text('%', style: TextStyle(color: _kTextSec, fontSize: 9)),
      ]),
    ]),
  );
}

class _MetricChip extends StatelessWidget {
  final String label, value;
  final Color  color;
  const _MetricChip({required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    decoration: BoxDecoration(color: _kBg, borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _kBorder)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: _kTextSec, fontSize: 9)),
      const SizedBox(height: 3),
      Text(value, style: TextStyle(color: color, fontSize: 14,
          fontWeight: FontWeight.w700)),
    ]),
  );
}

class _ShapBar extends StatelessWidget {
  final TopFeature feature;
  const _ShapBar({required this.feature});
  @override
  Widget build(BuildContext context) {
    final fill  = (feature.abs).clamp(0.0, 1.0);
    final color = feature.value > 0 ? _kRed : _kBlue;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(children: [
        SizedBox(width: 100, child: Text(feature.name,
            style: const TextStyle(color: _kTextSec, fontSize: 10),
            overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 8),
        Expanded(child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(value: fill, backgroundColor: _kBorder,
              color: color, minHeight: 4),
        )),
        const SizedBox(width: 8),
        SizedBox(width: 36, child: Text(
          feature.value > 0
              ? '+${feature.value.toStringAsFixed(2)}'
              : feature.value.toStringAsFixed(2),
          style: TextStyle(color: color, fontSize: 10),
          textAlign: TextAlign.right,
        )),
      ]),
    );
  }
}