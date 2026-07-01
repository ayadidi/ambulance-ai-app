// screens/map_ia_screen.dart — GPS RÉEL + fix immat INCONNU
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/vehicle_report.dart';
import '../providers/fleet_provider.dart';
import '../services/api_service.dart';

const _kBg       = Color(0xFF0D1117);
const _kSurface  = Color(0xFF161B22);
const _kBorder   = Color(0xFF21262D);
const _kTextPrim = Color(0xFFE6EDF3);
const _kTextSec  = Color(0xFF8B949E);
const _kBlue     = Color(0xFF388BFD);
const _kGreen    = Color(0xFF3FB950);
const _kOrange   = Color(0xFFE3B341);
const _kRed      = Color(0xFFF85149);

const _kCenter = LatLng(30.4702, -8.8774);

Color _criticiteColor(double c) {
  if (c >= 0.75) return _kRed;
  if (c >= 0.50) return _kOrange;
  return _kGreen;
}

class MapIaScreen extends StatefulWidget {
  const MapIaScreen({super.key});
  @override
  State<MapIaScreen> createState() => _MapIaScreenState();
}

class _MapIaScreenState extends State<MapIaScreen> {
  final MapController _mapController = MapController();
  VehicleReport?      _selected;

  // GPS réel — clé = immat OU chauffeur_login si immat=="INCONNU"
  Map<String, Map<String, dynamic>> _gpsByImmat     = {};
  Map<String, Map<String, dynamic>> _gpsByLogin     = {};
  // Toutes les entrées GPS (y compris INCONNU) pour les afficher sur la carte
  List<Map<String, dynamic>>        _allGpsEntries  = [];

  Timer?  _pollTimer;
  String? _token;
  int     _onlineCount = 0;

  @override
  void initState() {
    super.initState();
    _loadTokenAndPoll();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadTokenAndPoll() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('jwt_token');
    await _fetchGpsData();
    _pollTimer = Timer.periodic(
        const Duration(seconds: 10), (_) => _fetchGpsData());
  }

  Future<void> _fetchGpsData() async {
    if (_token == null) return;
    try {
      final uri  = Uri.parse('$kBaseUrl/location/all');
      final resp = await http.get(uri, headers: {
        'Authorization': 'Bearer $_token',
      }).timeout(const Duration(seconds: 8));

      if (resp.statusCode == 200) {
        final list = jsonDecode(utf8.decode(resp.bodyBytes)) as List;
        final now  = DateTime.now().toUtc();
        int online = 0;

        final newByImmat  = <String, Map<String, dynamic>>{};
        final newByLogin  = <String, Map<String, dynamic>>{};
        final allEntries  = <Map<String, dynamic>>[];

        for (final item in list) {
          final immat     = item['immatriculation'] as String? ?? '';
          final login     = item['chauffeur_login'] as String? ?? '';
          final updatedAt = item['updated_at']      as String?;
          bool isOnline   = false;

          if (updatedAt != null) {
            try {
              final t  = DateTime.parse(updatedAt);
              isOnline = now.difference(t).inMinutes < 2;
              if (isOnline) online++;
            } catch (_) {}
          }

          final entry = {
            'immat':      immat,
            'lat':        item['latitude']    as double,
            'lng':        item['longitude']   as double,
            'vitesse':    item['vitesse_kmh'] as double? ?? 0.0,
            'chauffeur':  login,
            'updated_at': updatedAt ?? '',
            'is_online':  isOnline,
          };

          allEntries.add(entry);

          // Indexer par immat (si valide) ET par login
          if (immat.isNotEmpty && immat != 'INCONNU') {
            newByImmat[immat] = entry;
          }
          if (login.isNotEmpty) {
            newByLogin[login] = entry;
          }
        }

        if (mounted) {
          setState(() {
            _gpsByImmat   = newByImmat;
            _gpsByLogin   = newByLogin;
            _allGpsEntries = allEntries;
            _onlineCount  = online;
          });
        }
      }
    } catch (_) {}
  }

  // ── Trouver la position GPS d'un véhicule ─────────────────────────────────
  // 1. Par immat exacte
  // 2. Par login chauffeur si le chauffeur a un véhicule assigné
  Map<String, dynamic>? _getGpsEntry(VehicleReport r) {
    // Match direct par immat
    if (_gpsByImmat.containsKey(r.immat)) return _gpsByImmat[r.immat];
    return null;
  }

  bool _isOnline(VehicleReport r) =>
      _getGpsEntry(r)?['is_online'] == true;

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Row(children: [
          Icon(Icons.logout, color: _kRed, size: 20),
          SizedBox(width: 8),
          Text('Déconnexion',
              style: TextStyle(color: _kTextPrim, fontSize: 16,
                  fontWeight: FontWeight.w700)),
        ]),
        content: const Text('Voulez-vous vraiment vous déconnecter ?',
            style: TextStyle(color: _kTextSec, fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler', style: TextStyle(color: _kTextSec)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
                backgroundColor: _kRed, foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8))),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: _buildAppBar(),
      body: Consumer<FleetProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && !provider.hasData) {
            return const Center(
                child: CircularProgressIndicator(color: _kBlue));
          }
          if (provider.hasError && !provider.hasData) {
            return Center(child: Text(provider.errorMessage,
                style: const TextStyle(color: _kTextSec)));
          }
          return _buildMap(provider);
        },
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _kSurface,
      elevation: 0,
      title: Row(children: [
        const Icon(Icons.map_outlined, color: _kBlue, size: 18),
        const SizedBox(width: 8),
        const Text('Carte IA Live',
            style: TextStyle(color: _kTextPrim, fontSize: 15,
                fontWeight: FontWeight.w700)),
        if (_onlineCount > 0) ...[
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
                color: _kGreen.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kGreen.withOpacity(0.3))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 6, height: 6,
                  decoration: const BoxDecoration(
                      color: _kGreen, shape: BoxShape.circle)),
              const SizedBox(width: 4),
              Text('$_onlineCount en ligne',
                  style: const TextStyle(color: _kGreen, fontSize: 9,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        ],
      ]),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh, color: _kTextSec, size: 20),
          onPressed: () {
            setState(() => _selected = null);
            _fetchGpsData();
            context.read<FleetProvider>().refresh();
          },
        ),
        IconButton(
          icon: const Icon(Icons.logout, color: _kRed, size: 20),
          tooltip: 'Déconnexion',
          onPressed: _logout,
        ),
        const SizedBox(width: 4),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: _kBorder),
      ),
    );
  }

  Widget _buildMap(FleetProvider provider) {
    final reports        = provider.data?.reports ?? [];
    final reportsWithGps = reports
        .where((r) => _getGpsEntry(r) != null)
        .toList();
    final nbSansGps = reports.length - reportsWithGps.length;

    // Marqueurs "INCONNU" — chauffeurs sans véhicule assigné
    final unknownEntries = _allGpsEntries
        .where((e) => e['immat'] == 'INCONNU')
        .toList();

    return Stack(children: [
      FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: _kCenter,
          initialZoom:   13.0,
          onTap: (_, __) => setState(() => _selected = null),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.smartfleet.pfa',
          ),
          MarkerLayer(
            markers: [
              // ── Véhicules avec immat connue ────────────────────────────
              ...reportsWithGps.map((r) {
                final gps   = _getGpsEntry(r)!;
                final pos   = LatLng(gps['lat'] as double, gps['lng'] as double);
                final color = _criticiteColor(r.criticite);
                return Marker(
                  point: pos, width: 48, height: 48,
                  child: GestureDetector(
                    onTap: () => setState(() => _selected = r),
                    child: _VehicleMarker(
                      color:      color,
                      criticite:  r.criticite,
                      isSelected: _selected?.vehiculeId == r.vehiculeId,
                      isOnline:   _isOnline(r),
                    ),
                  ),
                );
              }),

              // ── Chauffeurs "INCONNU" — sans véhicule assigné ───────────
              ...unknownEntries.map((e) {
                final pos      = LatLng(e['lat'] as double, e['lng'] as double);
                final isOnline = e['is_online'] == true;
                return Marker(
                  point: pos, width: 44, height: 44,
                  child: GestureDetector(
                    onTap: () => _showUnknownPopup(e),
                    child: _UnknownMarker(isOnline: isOnline),
                  ),
                );
              }),
            ],
          ),
        ],
      ),

      // ── Bandeau si aucune position ──────────────────────────────────────
      if (reportsWithGps.isEmpty && unknownEntries.isEmpty)
        Positioned(
          left: 12, right: 12, top: 12,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _kSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _kBorder),
            ),
            child: const Row(children: [
              Icon(Icons.gps_off, color: _kOrange, size: 20),
              SizedBox(width: 10),
              Expanded(child: Text(
                'Aucune position GPS reçue.\n'
                    'Les chauffeurs doivent activer le tracking depuis leur app.',
                style: TextStyle(color: _kTextSec, fontSize: 12, height: 1.4),
              )),
            ]),
          ),
        ),

      // ── Popup véhicule sélectionné ──────────────────────────────────────
      if (_selected != null)
        Positioned(
          left: 12, right: 12, top: 12,
          child: _VehiclePopup(
            report:   _selected!,
            gpsData:  _getGpsEntry(_selected!),
            onClose:  () => setState(() => _selected = null),
            onDetail: () => Navigator.of(context).pushNamed(
              '/vehicle',
              arguments: {
                'vehiculeId': _selected!.vehiculeId,
                'immat':      _selected!.immat,
              },
            ),
          ),
        ),

      // ── Légende ─────────────────────────────────────────────────────────
      Positioned(
        left: 12, bottom: 24,
        child: _MapLegend(
          totalGps:  reportsWithGps.length,
          nbSansGps: nbSansGps,
          nbInconnu: unknownEntries.length,
          nbOnline:  _onlineCount,
          nbCritiques: reportsWithGps
              .where((r) => r.priorite == 'CRITIQUE').length,
          nbHauts: reportsWithGps
              .where((r) => r.priorite == 'HAUTE' ||
              r.priorite == 'MOYENNE').length,
          nbFaibles: reportsWithGps
              .where((r) => r.priorite == 'FAIBLE').length,
        ),
      ),

      // ── Boutons zoom ─────────────────────────────────────────────────────
      Positioned(
        right: 12, bottom: 60,
        child: Column(children: [
          _ZoomBtn(icon: Icons.add, onTap: () => _mapController.move(
              _mapController.camera.center,
              _mapController.camera.zoom + 1)),
          const SizedBox(height: 6),
          _ZoomBtn(icon: Icons.remove, onTap: () => _mapController.move(
              _mapController.camera.center,
              _mapController.camera.zoom - 1)),
          const SizedBox(height: 6),
          _ZoomBtn(icon: Icons.my_location,
              onTap: () => _mapController.move(_kCenter, 13.0)),
        ]),
      ),
    ]);
  }

  void _showUnknownPopup(Map<String, dynamic> e) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kSurface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
        title: const Row(children: [
          Icon(Icons.person_pin_circle, color: _kOrange, size: 20),
          SizedBox(width: 8),
          Text('Chauffeur sans véhicule',
              style: TextStyle(color: _kTextPrim, fontSize: 14,
                  fontWeight: FontWeight.w700)),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              _InfoRow(label: 'Login',    value: e['chauffeur'] as String),
              _InfoRow(label: 'Lat',
                  value: (e['lat'] as double).toStringAsFixed(5)),
              _InfoRow(label: 'Lng',
                  value: (e['lng'] as double).toStringAsFixed(5)),
              _InfoRow(label: 'Vitesse',
                  value: '${(e['vitesse'] as double).toStringAsFixed(0)} km/h'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: _kOrange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: _kOrange.withOpacity(0.3))),
                child: const Text(
                  'Ce chauffeur n\'a pas de véhicule assigné.\n'
                      'Assignez-lui un véhicule via Inscription chauffeur.',
                  style: TextStyle(color: _kOrange, fontSize: 11, height: 1.4),
                ),
              ),
            ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fermer',
                style: TextStyle(color: _kTextSec)),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Widgets
// ════════════════════════════════════════════════════════════════════════════

class _VehicleMarker extends StatelessWidget {
  final Color  color;
  final double criticite;
  final bool   isSelected, isOnline;
  const _VehicleMarker({required this.color, required this.criticite,
    required this.isSelected, required this.isOnline});

  @override
  Widget build(BuildContext context) {
    return Stack(alignment: Alignment.topRight, children: [
      AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: isSelected ? 44 : 36, height: isSelected ? 44 : 36,
        decoration: BoxDecoration(
          color: color.withOpacity(0.15), shape: BoxShape.circle,
          border: Border.all(color: color, width: isSelected ? 3 : 2),
          boxShadow: isSelected ? [
            BoxShadow(color: color.withOpacity(0.5),
                blurRadius: 12, spreadRadius: 2),
          ] : [],
        ),
        child: Stack(alignment: Alignment.center, children: [
          SizedBox(
            width: isSelected ? 36 : 28, height: isSelected ? 36 : 28,
            child: CircularProgressIndicator(
              value: criticite, strokeWidth: 2,
              backgroundColor: Colors.white12, color: color,
            ),
          ),
          Icon(Icons.local_shipping, color: color,
              size: isSelected ? 16 : 13),
        ]),
      ),
      Container(
        width: 10, height: 10,
        decoration: BoxDecoration(
          color: isOnline ? _kGreen : _kTextSec,
          shape: BoxShape.circle,
          border: Border.all(color: _kBg, width: 1.5),
        ),
      ),
    ]);
  }
}

class _UnknownMarker extends StatelessWidget {
  final bool isOnline;
  const _UnknownMarker({required this.isOnline});
  @override
  Widget build(BuildContext context) {
    return Stack(alignment: Alignment.topRight, children: [
      Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: _kOrange.withOpacity(0.15), shape: BoxShape.circle,
          border: Border.all(color: _kOrange, width: 2),
        ),
        child: const Icon(Icons.person_pin, color: _kOrange, size: 18),
      ),
      Container(
        width: 10, height: 10,
        decoration: BoxDecoration(
          color: isOnline ? _kGreen : _kTextSec,
          shape: BoxShape.circle,
          border: Border.all(color: _kBg, width: 1.5),
        ),
      ),
    ]);
  }
}

class _VehiclePopup extends StatelessWidget {
  final VehicleReport          report;
  final Map<String, dynamic>?  gpsData;
  final VoidCallback           onClose, onDetail;
  const _VehiclePopup({required this.report, required this.gpsData,
    required this.onClose, required this.onDetail});

  @override
  Widget build(BuildContext context) {
    final color     = _criticiteColor(report.criticite);
    final emoji     = report.priorite == 'CRITIQUE' ? '🔴'
        : report.priorite == 'HAUTE'   ? '🟠'
        : report.priorite == 'MOYENNE' ? '🟡' : '🟢';
    final isOnline  = gpsData?['is_online'] == true;
    final vitesse   = (gpsData?['vitesse'] as double?) ?? 0.0;
    final chauffeur = gpsData?['chauffeur'] as String? ?? '';
    final updatedAt = gpsData?['updated_at'] as String? ?? '';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: color, width: 4)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5),
            blurRadius: 20, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.local_shipping, color: color, size: 18),
          const SizedBox(width: 8),
          Text(report.immat, style: const TextStyle(color: _kTextPrim,
              fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          Text('$emoji ${report.priorite}',
              style: TextStyle(color: color, fontSize: 11,
                  fontWeight: FontWeight.w600)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isOnline
                  ? _kGreen.withOpacity(0.15)
                  : _kOrange.withOpacity(0.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(isOnline ? '📡 En ligne' : '🕓 Dernière position',
                style: TextStyle(
                    color: isOnline ? _kGreen : _kOrange, fontSize: 9)),
          ),
          const SizedBox(width: 8),
          GestureDetector(onTap: onClose,
              child: const Icon(Icons.close, color: _kTextSec, size: 18)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _PopupMetric(label: 'Criticité',
              value: '${(report.criticite * 100).toInt()}%', color: color),
          const SizedBox(width: 12),
          _PopupMetric(label: 'XGBoost',
              value: '${(report.probPanne * 100).toInt()}%',
              color: report.probPanne > 0.5 ? _kRed : _kGreen),
          const SizedBox(width: 12),
          _PopupMetric(label: 'Vitesse',
              value: '${vitesse.toStringAsFixed(0)} km/h', color: _kBlue),
        ]),
        if (chauffeur.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(children: [
            const Icon(Icons.person, color: _kTextSec, size: 14),
            const SizedBox(width: 4),
            Text('Chauffeur : $chauffeur',
                style: const TextStyle(color: _kTextSec, fontSize: 11)),
          ]),
        ],
        if (!isOnline && updatedAt.isNotEmpty) ...[
          const SizedBox(height: 4),
          Row(children: [
            const Icon(Icons.history, color: _kTextSec, size: 14),
            const SizedBox(width: 4),
            Text('Dernier : ${_fmt(updatedAt)}',
                style: const TextStyle(color: _kTextSec, fontSize: 11)),
          ]),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: const Color(0xFF1C2333),
              borderRadius: BorderRadius.circular(6)),
          child: Row(children: [
            const Icon(Icons.psychology_outlined, color: _kBlue, size: 14),
            const SizedBox(width: 6),
            Expanded(child: Text(report.actionRecommandee,
                style: const TextStyle(color: _kBlue, fontSize: 12,
                    fontWeight: FontWeight.w600))),
          ]),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: onDetail,
            icon: const Icon(Icons.open_in_new, size: 14),
            label: const Text('Voir fiche complète',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            style: ElevatedButton.styleFrom(
              backgroundColor: color, foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6)),
            ),
          ),
        ),
      ]),
    );
  }

  String _fmt(String iso) {
    try {
      final t = DateTime.parse(iso).toLocal();
      return '${t.hour.toString().padLeft(2,'0')}:'
          '${t.minute.toString().padLeft(2,'0')}';
    } catch (_) { return iso; }
  }
}

class _InfoRow extends StatelessWidget {
  final String label, value;
  const _InfoRow({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(children: [
      SizedBox(width: 60, child: Text(label,
          style: const TextStyle(color: _kTextSec, fontSize: 11))),
      Text(value,
          style: const TextStyle(color: _kTextPrim, fontSize: 11,
              fontWeight: FontWeight.w600)),
    ]),
  );
}

class _PopupMetric extends StatelessWidget {
  final String label, value;
  final Color  color;
  const _PopupMetric({required this.label, required this.value,
    required this.color});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: _kTextSec, fontSize: 9)),
      const SizedBox(height: 2),
      Text(value, style: TextStyle(color: color, fontSize: 14,
          fontWeight: FontWeight.w700)),
    ],
  );
}

class _MapLegend extends StatelessWidget {
  final int totalGps, nbSansGps, nbInconnu, nbOnline;
  final int nbCritiques, nbHauts, nbFaibles;
  const _MapLegend({required this.totalGps, required this.nbSansGps,
    required this.nbInconnu, required this.nbOnline,
    required this.nbCritiques, required this.nbHauts,
    required this.nbFaibles});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
        color: _kSurface.withOpacity(0.92),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$totalGps véhicule${totalGps > 1 ? 's' : ''} localisé${totalGps > 1 ? 's' : ''}',
          style: const TextStyle(color: _kTextPrim, fontSize: 11,
              fontWeight: FontWeight.w700)),
      if (nbOnline > 0) ...[
        const SizedBox(height: 2),
        Text('$nbOnline en ligne maintenant',
            style: const TextStyle(color: _kGreen, fontSize: 9)),
      ],
      if (nbInconnu > 0) ...[
        const SizedBox(height: 2),
        Text('$nbInconnu chauffeur${nbInconnu > 1 ? 's' : ''} sans véhicule',
            style: const TextStyle(color: _kOrange, fontSize: 9)),
      ],
      if (nbSansGps > 0) ...[
        const SizedBox(height: 2),
        Text('$nbSansGps sans GPS',
            style: const TextStyle(color: _kTextSec, fontSize: 9)),
      ],
      const SizedBox(height: 6),
      _LegendItem(color: _kRed,    label: 'Critique ($nbCritiques)'),
      const SizedBox(height: 3),
      _LegendItem(color: _kOrange, label: 'Surveillance ($nbHauts)'),
      const SizedBox(height: 3),
      _LegendItem(color: _kGreen,  label: 'Stable ($nbFaibles)'),
    ]),
  );
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendItem({required this.color, required this.label});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 10, height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(color: _kTextSec, fontSize: 10)),
    ],
  );
}

class _ZoomBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _ZoomBtn({required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(width: 36, height: 36,
      decoration: BoxDecoration(color: _kSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _kBorder)),
      child: Icon(icon, color: _kTextSec, size: 18),
    ),
  );
}