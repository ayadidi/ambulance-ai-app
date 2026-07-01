// screens/driver_home_screen.dart — locationSettings corrigé
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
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

class DriverHomeScreen extends StatefulWidget {
  final String nom;
  final String immat;
  final String token;
  const DriverHomeScreen({
    super.key,
    required this.nom,
    required this.immat,
    required this.token,
  });
  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  bool      _tracking    = false;
  Timer?    _timer;
  Position? _lastPos;
  String    _statusMsg   = 'GPS eteint';
  Color     _statusColor = _kTextSec;
  int       _sendCount   = 0;
  String?   _lastSentAt;
  bool      _sending     = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<bool> _checkPermissions() async {
    bool ok = await Geolocator.isLocationServiceEnabled();
    if (!ok) {
      _setStatus('GPS desactive — activez-le dans les parametres', _kRed);
      return false;
    }
    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      _setStatus('Permission GPS refusee', _kRed);
      return false;
    }
    return true;
  }

  Future<void> _startTracking() async {
    if (!await _checkPermissions()) return;
    setState(() {
      _tracking    = true;
      _statusMsg   = 'Tracking actif...';
      _statusColor = _kBlue;
    });
    await _sendLocation();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _sendLocation());
  }

  void _stopTracking() {
    _timer?.cancel();
    setState(() {
      _tracking    = false;
      _statusMsg   = 'Tracking arrete';
      _statusColor = _kTextSec;
    });
  }

  Future<void> _sendLocation() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      // ✅ Correction : desiredAccuracy au lieu de locationSettings
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      if (mounted) setState(() => _lastPos = pos);

      final uri  = Uri.parse('$kBaseUrl/location/update');
      final resp = await http.post(uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'immatriculation': widget.immat.isNotEmpty ? widget.immat : 'INCONNU',
          'latitude':    pos.latitude,
          'longitude':   pos.longitude,
          'vitesse_kmh': (pos.speed * 3.6).clamp(0.0, 999.0),
          'cap_degrees': pos.heading,
          'precision_m': pos.accuracy,
        }),
      ).timeout(const Duration(seconds: 10));

      if (resp.statusCode == 200) {
        setState(() {
          _sendCount++;
          _lastSentAt  = _timeNow();
          _statusMsg   = 'Position envoyee (x$_sendCount)';
          _statusColor = _kGreen;
        });
      } else {
        setState(() {
          _statusMsg   = 'Erreur envoi : ${resp.statusCode}';
          _statusColor = _kOrange;
        });
      }
    } catch (e) {
      setState(() {
        _statusMsg   = 'Erreur : $e';
        _statusColor = _kRed;
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _timeNow() {
    final n = DateTime.now();
    return '${n.hour.toString().padLeft(2,'0')}:'
        '${n.minute.toString().padLeft(2,'0')}:'
        '${n.second.toString().padLeft(2,'0')}';
  }

  void _setStatus(String msg, Color color) =>
      setState(() { _statusMsg = msg; _statusColor = color; });

  Future<void> _logout() async {
    _stopTracking();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kSurface,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Row(children: [
          Container(width: 32, height: 32,
              decoration: BoxDecoration(
                  color: _kGreen.withOpacity(0.1), shape: BoxShape.circle,
                  border: Border.all(color: _kGreen.withOpacity(0.3))),
              child: const Icon(Icons.person, color: _kGreen, size: 16)),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.nom, style: const TextStyle(color: _kTextPrim,
                fontSize: 14, fontWeight: FontWeight.w700)),
            const Text('Chauffeur',
                style: TextStyle(color: _kGreen, fontSize: 10)),
          ]),
        ]),
        actions: [
          IconButton(
              icon: const Icon(Icons.logout, color: _kRed, size: 20),
              onPressed: _logout),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _kBorder),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(children: [

          // Vehicule assigné
          Container(
            width: double.infinity, padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: _kSurface, borderRadius: BorderRadius.circular(12),
                border: const Border(
                    left: BorderSide(color: _kBlue, width: 4))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('VEHICULE ASSIGNE', style: TextStyle(
                      color: _kTextSec, fontSize: 9,
                      letterSpacing: 1.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Row(children: [
                    const Icon(Icons.local_shipping, color: _kBlue, size: 28),
                    const SizedBox(width: 12),
                    Text(
                      widget.immat.isNotEmpty ? widget.immat : 'Non assigne',
                      style: TextStyle(
                          color: widget.immat.isNotEmpty ? _kTextPrim : _kOrange,
                          fontSize: 26, fontWeight: FontWeight.w800),
                    ),
                  ]),
                ]),
          ),
          const SizedBox(height: 16),

          // Statut GPS
          Container(
            width: double.infinity, padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: _kSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _kBorder)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 10, height: 10,
                      decoration: BoxDecoration(
                          color: _tracking ? _kGreen : _kTextSec,
                          shape: BoxShape.circle,
                          boxShadow: _tracking ? [
                            BoxShadow(color: _kGreen.withOpacity(0.5),
                                blurRadius: 8, spreadRadius: 2)
                          ] : []),
                    ),
                    const SizedBox(width: 8),
                    Text(_tracking ? 'TRACKING ACTIF' : 'TRACKING INACTIF',
                        style: TextStyle(
                            color: _tracking ? _kGreen : _kTextSec,
                            fontSize: 11, fontWeight: FontWeight.w700,
                            letterSpacing: 1.2)),
                    if (_sending) ...[
                      const Spacer(),
                      const SizedBox(width: 12, height: 12,
                          child: CircularProgressIndicator(
                              strokeWidth: 1.5, color: _kBlue)),
                    ],
                  ]),
                  const SizedBox(height: 12),
                  Text(_statusMsg,
                      style: TextStyle(color: _statusColor, fontSize: 13)),
                  if (_lastSentAt != null) ...[
                    const SizedBox(height: 4),
                    Text('Dernier envoi : $_lastSentAt',
                        style: const TextStyle(color: _kTextSec, fontSize: 11)),
                  ],
                ]),
          ),
          const SizedBox(height: 16),

          // Position actuelle
          if (_lastPos != null)
            Container(
              width: double.infinity, padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: _kSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _kBorder)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('POSITION ACTUELLE', style: TextStyle(
                        color: _kTextSec, fontSize: 9, letterSpacing: 1.5)),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _GpsMetric(label: 'Latitude',
                          value: _lastPos!.latitude.toStringAsFixed(6),
                          icon: Icons.north)),
                      const SizedBox(width: 10),
                      Expanded(child: _GpsMetric(label: 'Longitude',
                          value: _lastPos!.longitude.toStringAsFixed(6),
                          icon: Icons.east)),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: _GpsMetric(
                          label: 'Vitesse',
                          value: '${(_lastPos!.speed * 3.6).toStringAsFixed(1)} km/h',
                          icon: Icons.speed)),
                      const SizedBox(width: 10),
                      Expanded(child: _GpsMetric(
                          label: 'Precision',
                          value: '+-${_lastPos!.accuracy.toStringAsFixed(0)} m',
                          icon: Icons.gps_fixed)),
                    ]),
                  ]),
            ),
          const SizedBox(height: 24),

          // Bouton ON/OFF
          SizedBox(
            width: double.infinity, height: 60,
            child: ElevatedButton.icon(
              onPressed: _tracking ? _stopTracking : _startTracking,
              icon: Icon(_tracking
                  ? Icons.stop_circle_outlined
                  : Icons.play_circle_outlined, size: 24),
              label: Text(
                _tracking
                    ? 'Arreter le tracking GPS'
                    : 'Demarrer le tracking GPS',
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _tracking ? _kRed : _kGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _tracking
                ? 'Position envoyee toutes les 30 secondes'
                : 'Appuyez pour commencer le tracking GPS',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _kTextSec, fontSize: 11),
          ),
          const SizedBox(height: 24),

          if (_sendCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                  color: _kGreen.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _kGreen.withOpacity(0.2))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.check_circle, color: _kGreen, size: 16),
                const SizedBox(width: 8),
                Text('$_sendCount position(s) envoyee(s)',
                    style: const TextStyle(color: _kGreen, fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _GpsMetric extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _GpsMetric(
      {required this.label, required this.value, required this.icon});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: _kBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, color: _kTextSec, size: 12),
        const SizedBox(width: 4),
        Text(label,
            style: const TextStyle(color: _kTextSec, fontSize: 9)),
      ]),
      const SizedBox(height: 4),
      Text(value, style: const TextStyle(color: _kBlue, fontSize: 12,
          fontWeight: FontWeight.w700)),
    ]),
  );
}