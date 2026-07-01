// screens/planning_screen.dart
// ════════════════════════════════════════════════════════════════════════════
// Écran 4 — Planning IA
//
// Fonctionnalités :
//   • Liste de toutes les actions recommandées par PPO, triées par criticité
//   • Filtres : Tous / Critique / Haute / Stable
//   • Approuver ou Rejeter chaque action → POST /feedback
//   • Champ commentaire optionnel avant validation
//   • Compteurs d'actions en attente / approuvées / rejetées
//   • Données : GET /fleet/report (déjà en cache via FleetProvider)
// ════════════════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/vehicle_report.dart';
import '../providers/fleet_provider.dart';
import 'vehicle_detail_screen.dart';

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

Color _prioriteColor(String p) {
  switch (p) {
    case 'CRITIQUE': return _kRed;
    case 'HAUTE':    return _kOrange;
    case 'MOYENNE':  return _kOrange;
    default:         return _kGreen;
  }
}

// ── État local d'une action ───────────────────────────────────────────────────
enum _ActionStatus { pending, approved, rejected }

// ════════════════════════════════════════════════════════════════════════════

class PlanningScreen extends StatefulWidget {
  const PlanningScreen({super.key});

  @override
  State<PlanningScreen> createState() => _PlanningScreenState();
}

class _PlanningScreenState extends State<PlanningScreen> {
  // Statut local de chaque action (vehiculeId → status)
  final Map<int, _ActionStatus> _statuses    = {};
  final Map<int, bool>          _submitting  = {};

  // Filtre actif
  String _filter = 'Tous'; // 'Tous' | 'CRITIQUE' | 'HAUTE' | 'STABLE'

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = context.read<FleetProvider>();
      if (!p.hasData) p.loadFleetReport();
    });
  }

  // ── Filtrage ──────────────────────────────────────────────────────────────

  List<VehicleReport> _filtered(List<VehicleReport> reports) {
    if (_filter == 'Tous') return reports;
    if (_filter == 'STABLE') {
      return reports.where((r) =>
      r.priorite == 'FAIBLE' || r.priorite == 'MOYENNE').toList();
    }
    return reports.where((r) => r.priorite == _filter).toList();
  }

  // ── Feedback ──────────────────────────────────────────────────────────────

  Future<void> _approve(VehicleReport report, {String commentaire = ''}) async {
    setState(() => _submitting[report.vehiculeId] = true);
    final ok = await context.read<FleetProvider>().submitFeedback(
      vehicle: report, decision: 'approuve', commentaire: commentaire,
    );
    if (mounted) {
      setState(() {
        _submitting[report.vehiculeId] = false;
        if (ok) _statuses[report.vehiculeId] = _ActionStatus.approved;
      });
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('✅ ${report.immat} — intervention planifiée'),
          backgroundColor: _kGreen,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ));
      }
    }
  }

  Future<void> _reject(VehicleReport report, {String commentaire = ''}) async {
    setState(() => _submitting[report.vehiculeId] = true);
    final ok = await context.read<FleetProvider>().submitFeedback(
      vehicle: report, decision: 'rejete', commentaire: commentaire,
    );
    if (mounted) {
      setState(() {
        _submitting[report.vehiculeId] = false;
        if (ok) _statuses[report.vehiculeId] = _ActionStatus.rejected;
      });
    }
  }

  // ── Dialog commentaire ────────────────────────────────────────────────────

  Future<void> _showCommentDialog(
      VehicleReport report,
      String decision,
      ) async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _kBorder),
        ),
        title: Text(
          decision == 'approuve' ? '✅ Approuver l\'action' : '🔄 Rejeter l\'action',
          style: const TextStyle(color: _kTextPrim, fontSize: 15),
        ),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(report.actionRecommandee,
              style: const TextStyle(color: _kBlue, fontSize: 13,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 14),
          TextField(
            controller: ctrl,
            style: const TextStyle(color: _kTextPrim, fontSize: 13),
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Commentaire optionnel…',
              hintStyle: const TextStyle(color: _kTextSec, fontSize: 12),
              filled: true, fillColor: _kBg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _kBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _kBorder),
              ),
            ),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler', style: TextStyle(color: _kTextSec)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: decision == 'approuve' ? _kGreen : _kOrange,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6)),
            ),
            child: Text(decision == 'approuve' ? 'Confirmer' : 'Rejeter'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      if (decision == 'approuve') {
        await _approve(report, commentaire: ctrl.text.trim());
      } else {
        await _reject(report, commentaire: ctrl.text.trim());
      }
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: Consumer<FleetProvider>(
        builder: (context, provider, _) {
          if (!provider.hasData && provider.isLoading) {
            return const Center(
                child: CircularProgressIndicator(color: _kBlue, strokeWidth: 2));
          }

          final allReports = provider.data?.reports ?? [];
          final filtered   = _filtered(allReports);

          // Compteurs
          final nPending  = _statuses.values.where((s) => s == _ActionStatus.pending).length;
          final nApproved = _statuses.values.where((s) => s == _ActionStatus.approved).length;
          final nRejected = _statuses.values.where((s) => s == _ActionStatus.rejected).length;

          return RefreshIndicator(
            color: _kBlue, backgroundColor: _kSurface,
            onRefresh: provider.refresh,
            child: CustomScrollView(slivers: [

              // ── AppBar ─────────────────────────────────────────────
              SliverAppBar(
                backgroundColor: _kSurface,
                elevation: 0,
                pinned: true,
                title: const Row(children: [
                  Icon(Icons.calendar_today_outlined, color: _kBlue, size: 18),
                  SizedBox(width: 8),
                  Text('Planning IA',
                      style: TextStyle(color: _kTextPrim, fontSize: 15,
                          fontWeight: FontWeight.w700)),
                ]),
                actions: [
                  if (provider.isRefreshing)
                    const Padding(
                      padding: EdgeInsets.only(right: 16),
                      child: SizedBox(width: 16, height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: _kBlue)),
                    )
                  else
                    IconButton(
                      icon: const Icon(Icons.refresh, color: _kTextSec, size: 20),
                      onPressed: provider.refresh,
                    ),
                ],
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(1),
                  child: Container(height: 1, color: _kBorder),
                ),
              ),

              SliverToBoxAdapter(child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    // ── Compteurs ─────────────────────────────────────
                    Row(children: [
                      _CounterChip(label: 'En attente',
                          value: allReports.length - nApproved - nRejected,
                          color: _kOrange),
                      const SizedBox(width: 8),
                      _CounterChip(label: 'Approuvées',
                          value: nApproved, color: _kGreen),
                      const SizedBox(width: 8),
                      _CounterChip(label: 'Rejetées',
                          value: nRejected, color: _kTextSec),
                    ]),

                    const SizedBox(height: 14),

                    // ── Filtres ───────────────────────────────────────
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        for (final f in ['Tous', 'CRITIQUE', 'HAUTE', 'STABLE'])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _FilterChip(
                              label: f,
                              isActive: _filter == f,
                              color: f == 'CRITIQUE' ? _kRed
                                  : f == 'HAUTE'     ? _kOrange
                                  : f == 'STABLE'    ? _kGreen
                                  : _kBlue,
                              onTap: () => setState(() => _filter = f),
                            ),
                          ),
                      ]),
                    ),

                    const SizedBox(height: 6),
                    Text(
                      '${filtered.length} action${filtered.length != 1 ? 's' : ''} affichée${filtered.length != 1 ? 's' : ''}',
                      style: const TextStyle(color: _kTextSec, fontSize: 11),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              )),

              // ── Liste des actions ───────────────────────────────────
              SliverList(
                delegate: SliverChildBuilderDelegate(
                      (context, i) {
                    final report = filtered[i];
                    final status = _statuses[report.vehiculeId] ?? _ActionStatus.pending;
                    final isSubmitting = _submitting[report.vehiculeId] ?? false;
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: _PlanningCard(
                        report:      report,
                        status:      status,
                        isSubmitting: isSubmitting,
                        onApprove:   () => _showCommentDialog(report, 'approuve'),
                        onReject:    () => _showCommentDialog(report, 'rejete'),
                        onTapCard:   () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => VehicleDetailScreen(
                            vehiculeId: report.vehiculeId,
                            immat:      report.immat,
                          )),
                        ),
                      ),
                    );
                  },
                  childCount: filtered.length,
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ]),
          );
        },
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Widgets
// ════════════════════════════════════════════════════════════════════════════

// ── Counter chip ──────────────────────────────────────────────────────────

class _CounterChip extends StatelessWidget {
  final String label;
  final int    value;
  final Color  color;
  const _CounterChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Expanded(child: Container(
    padding: const EdgeInsets.symmetric(vertical: 10),
    decoration: BoxDecoration(
      color: _kSurface, borderRadius: BorderRadius.circular(8),
      border: Border.all(color: _kBorder),
    ),
    child: Column(children: [
      Text('$value', style: TextStyle(color: color, fontSize: 20,
          fontWeight: FontWeight.w800)),
      const SizedBox(height: 2),
      Text(label, style: const TextStyle(color: _kTextSec, fontSize: 10)),
    ]),
  ));
}

// ── Filter chip ───────────────────────────────────────────────────────────

class _FilterChip extends StatelessWidget {
  final String   label;
  final bool     isActive;
  final Color    color;
  final VoidCallback onTap;
  const _FilterChip({
    required this.label, required this.isActive,
    required this.color, required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: isActive ? color.withOpacity(0.15) : _kSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isActive ? color : _kBorder),
      ),
      child: Text(label, style: TextStyle(
        color: isActive ? color : _kTextSec,
        fontSize: 12, fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
      )),
    ),
  );
}

// ── Planning card ─────────────────────────────────────────────────────────

class _PlanningCard extends StatelessWidget {
  final VehicleReport  report;
  final _ActionStatus  status;
  final bool           isSubmitting;
  final VoidCallback   onApprove, onReject, onTapCard;

  const _PlanningCard({
    required this.report,
    required this.status,
    required this.isSubmitting,
    required this.onApprove,
    required this.onReject,
    required this.onTapCard,
  });

  @override
  Widget build(BuildContext context) {
    final color  = _prioriteColor(report.priorite);
    final isDone = status != _ActionStatus.pending;

    return GestureDetector(
      onTap: onTapCard,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: isDone ? 0.55 : 1.0,
        child: Container(
          decoration: BoxDecoration(
            color: _kSurface,
            borderRadius: BorderRadius.circular(10),
            border: Border(left: BorderSide(
              color: isDone
                  ? (status == _ActionStatus.approved ? _kGreen : _kTextSec)
                  : color,
              width: 3,
            )),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

              // ── En-tête ────────────────────────────────────────────
              Row(children: [
                // Anneau criticité
                SizedBox(width: 38, height: 38, child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: report.criticite,
                      backgroundColor: _kBorder,
                      color: color, strokeWidth: 3,
                    ),
                    Text('${(report.criticite * 100).toInt()}',
                        style: TextStyle(color: color, fontSize: 9,
                            fontWeight: FontWeight.w800)),
                  ],
                )),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(report.immat, style: const TextStyle(
                      color: _kTextPrim, fontSize: 15,
                      fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  _PriorityBadge(priorite: report.priorite, color: color),
                ]),
                const Spacer(),
                // Badge statut
                if (isDone)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: (status == _ActionStatus.approved
                          ? _kGreen : _kTextSec).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      status == _ActionStatus.approved ? '✅ Approuvé' : '🔄 Rejeté',
                      style: TextStyle(
                        color: status == _ActionStatus.approved ? _kGreen : _kTextSec,
                        fontSize: 10, fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                else
                  Row(children: [
                    Text('${(report.probPanne * 100).toInt()}%',
                        style: TextStyle(color: color, fontSize: 13,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(width: 4),
                    const Text('panne', style: TextStyle(color: _kTextSec, fontSize: 10)),
                  ]),
              ]),

              const SizedBox(height: 12),

              // ── Action PPO ─────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C2333),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF388BFD22)),
                ),
                child: Row(children: [
                  const Icon(Icons.psychology_outlined, color: _kBlue, size: 16),
                  const SizedBox(width: 8),
                  Expanded(child: Text(report.actionRecommandee,
                      style: const TextStyle(color: _kBlue, fontSize: 12,
                          fontWeight: FontWeight.w600))),
                  Text('${(report.actionConfidence * 100).toInt()}%',
                      style: const TextStyle(color: _kGreen, fontSize: 11,
                          fontWeight: FontWeight.w600)),
                ]),
              ),

              // ── Explication principale ─────────────────────────────
              if (report.explications.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(report.explications.first,
                    style: const TextStyle(color: _kTextSec, fontSize: 11,
                        height: 1.4),
                    maxLines: 2, overflow: TextOverflow.ellipsis),
              ],

              // ── Boutons (seulement si pending) ────────────────────
              if (!isDone) ...[
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    flex: 2,
                    child: isSubmitting
                        ? const Center(child: SizedBox(width: 20, height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: _kBlue)))
                        : ElevatedButton.icon(
                      onPressed: onApprove,
                      icon: const Icon(Icons.check, size: 15),
                      label: const Text('Approuver',
                          style: TextStyle(fontSize: 12,
                              fontWeight: FontWeight.w600)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: color,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 1,
                    child: OutlinedButton(
                      onPressed: isSubmitting ? null : onReject,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _kBorder),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                      ),
                      child: const Text('Rejeter',
                          style: TextStyle(color: _kTextSec, fontSize: 12)),
                    ),
                  ),
                ]),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class _PriorityBadge extends StatelessWidget {
  final String priorite;
  final Color  color;
  const _PriorityBadge({required this.priorite, required this.color});

  @override
  Widget build(BuildContext context) {
    final emoji = priorite == 'CRITIQUE' ? '🔴'
        : priorite == 'HAUTE'   ? '🟠'
        : priorite == 'MOYENNE' ? '🟡' : '🟢';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text('$emoji $priorite',
          style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w600)),
    );
  }
}