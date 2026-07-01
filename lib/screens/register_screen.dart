// screens/register_screen.dart
// ════════════════════════════════════════════════════════════════════════════
// Inscription nouveau chauffeur — réservée à l'Admin
// L'admin se connecte, puis peut créer des comptes chauffeurs
// depuis ce formulaire accessible via Settings ou bouton dédié
// ════════════════════════════════════════════════════════════════════════════

import 'dart:convert';
import 'package:flutter/material.dart';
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

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey    = GlobalKey<FormState>();
  final _nomCtrl    = TextEditingController();
  final _prenomCtrl = TextEditingController();
  final _loginCtrl  = TextEditingController();
  final _passCtrl   = TextEditingController();
  final _pass2Ctrl  = TextEditingController();
  final _immatCtrl  = TextEditingController();

  bool   _loading   = false;
  bool   _showPass  = false;
  bool   _showPass2 = false;
  String? _error;
  String? _success;

  // Liste des immatriculations disponibles (chargée depuis l'API)
  List<String> _immatList = [];
  bool         _loadingImmat = true;

  @override
  void initState() {
    super.initState();
    _loadImmatriculations();
  }

  @override
  void dispose() {
    _nomCtrl.dispose();
    _prenomCtrl.dispose();
    _loginCtrl.dispose();
    _passCtrl.dispose();
    _pass2Ctrl.dispose();
    _immatCtrl.dispose();
    super.dispose();
  }

  // ── Charger les immatriculations depuis /fleet/report ────────────────────
  Future<void> _loadImmatriculations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('jwt_token') ?? '';
      final uri   = Uri.parse('$kBaseUrl/fleet/report');
      final resp  = await http.get(uri, headers: {
        'Authorization': 'Bearer $token',
      }).timeout(const Duration(seconds: 15));

      if (resp.statusCode == 200) {
        final data    = jsonDecode(utf8.decode(resp.bodyBytes));
        final reports = data['reports'] as List<dynamic>? ?? [];
        final immatList = reports
            .map((r) => r['immat'] as String? ?? '')
            .where((s) => s.isNotEmpty)
            .toList()
          ..sort();
        setState(() {
          _immatList      = immatList;
          _loadingImmat   = false;
        });
      } else {
        setState(() => _loadingImmat = false);
      }
    } catch (_) {
      setState(() => _loadingImmat = false);
    }
  }

  // ── Soumettre le formulaire ───────────────────────────────────────────────
  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() { _loading = true; _error = null; _success = null; });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('jwt_token') ?? '';

      final uri  = Uri.parse('$kBaseUrl/auth/register');
      final resp = await http.post(uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'nom':    _nomCtrl.text.trim(),
          'prenom': _prenomCtrl.text.trim(),
          'login':  _loginCtrl.text.trim(),
          'password': _passCtrl.text,
          'immat':  _immatCtrl.text.trim().isEmpty
              ? null : _immatCtrl.text.trim(),
        }),
      ).timeout(const Duration(seconds: 15));

      if (resp.statusCode == 200 || resp.statusCode == 201) {
        setState(() {
          _success = 'Chauffeur "${_loginCtrl.text.trim()}" créé avec succès !';
        });
        // Vider le formulaire
        _nomCtrl.clear();
        _prenomCtrl.clear();
        _loginCtrl.clear();
        _passCtrl.clear();
        _pass2Ctrl.clear();
        _immatCtrl.clear();
      } else {
        final err = jsonDecode(resp.body) as Map<String, dynamic>;
        setState(() => _error = err['detail'] as String? ?? 'Erreur création');
      }
    } catch (e) {
      setState(() => _error = 'Erreur réseau : $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kSurface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: _kTextSec, size: 18),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Row(children: [
          Icon(Icons.person_add_outlined, color: _kBlue, size: 18),
          SizedBox(width: 8),
          Text('Nouveau chauffeur',
              style: TextStyle(color: _kTextPrim, fontSize: 15,
                  fontWeight: FontWeight.w700)),
        ]),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _kBorder),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

            // ── Badge Admin ───────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _kOrange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _kOrange.withOpacity(0.3)),
              ),
              child: const Row(children: [
                Icon(Icons.admin_panel_settings_outlined,
                    color: _kOrange, size: 16),
                SizedBox(width: 8),
                Expanded(child: Text(
                  'Réservé à l\'Admin — Créer un compte chauffeur',
                  style: TextStyle(color: _kOrange, fontSize: 12),
                )),
              ]),
            ),
            const SizedBox(height: 24),

            // ── Informations personnelles ──────────────────────────────────
            _SectionTitle(label: 'Informations personnelles'),
            const SizedBox(height: 12),

            Row(children: [
              Expanded(child: _FormField(
                controller: _nomCtrl,
                label: 'Nom *',
                hint: 'ex: BENALI',
                icon: Icons.badge_outlined,
                validator: (v) => (v?.trim().isEmpty ?? true) ? 'Requis' : null,
              )),
              const SizedBox(width: 12),
              Expanded(child: _FormField(
                controller: _prenomCtrl,
                label: 'Prénom *',
                hint: 'ex: Ahmed',
                icon: Icons.person_outline,
                validator: (v) => (v?.trim().isEmpty ?? true) ? 'Requis' : null,
              )),
            ]),
            const SizedBox(height: 14),

            // ── Identifiants de connexion ──────────────────────────────────
            _SectionTitle(label: 'Identifiants de connexion'),
            const SizedBox(height: 12),

            _FormField(
              controller: _loginCtrl,
              label: 'Login (identifiant) *',
              hint: 'ex: ahmed.benali',
              icon: Icons.alternate_email,
              validator: (v) {
                if (v?.trim().isEmpty ?? true) return 'Requis';
                if ((v?.length ?? 0) < 4) return 'Minimum 4 caractères';
                return null;
              },
            ),
            const SizedBox(height: 14),

            _FormField(
              controller: _passCtrl,
              label: 'Mot de passe *',
              hint: 'Minimum 6 caractères',
              icon: Icons.lock_outline,
              obscure: !_showPass,
              suffix: IconButton(
                icon: Icon(_showPass
                    ? Icons.visibility_off : Icons.visibility,
                    color: _kTextSec, size: 18),
                onPressed: () => setState(() => _showPass = !_showPass),
              ),
              validator: (v) {
                if (v?.isEmpty ?? true) return 'Requis';
                if ((v?.length ?? 0) < 6) return 'Minimum 6 caractères';
                return null;
              },
            ),
            const SizedBox(height: 14),

            _FormField(
              controller: _pass2Ctrl,
              label: 'Confirmer le mot de passe *',
              hint: 'Répétez le mot de passe',
              icon: Icons.lock_reset_outlined,
              obscure: !_showPass2,
              suffix: IconButton(
                icon: Icon(_showPass2
                    ? Icons.visibility_off : Icons.visibility,
                    color: _kTextSec, size: 18),
                onPressed: () => setState(() => _showPass2 = !_showPass2),
              ),
              validator: (v) {
                if (v != _passCtrl.text) return 'Les mots de passe ne correspondent pas';
                return null;
              },
            ),
            const SizedBox(height: 24),

            // ── Véhicule assigné ───────────────────────────────────────────
            _SectionTitle(label: 'Véhicule assigné (optionnel)'),
            const SizedBox(height: 12),

            if (_loadingImmat)
              const Center(child: SizedBox(width: 20, height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: _kBlue)))
            else
              _ImmatDropdown(
                immatList:   _immatList,
                controller:  _immatCtrl,
                onChanged:   (v) => setState(() => _immatCtrl.text = v ?? ''),
              ),

            const SizedBox(height: 8),
            const Text(
              'Le chauffeur pourra envoyer sa position GPS pour ce véhicule.',
              style: TextStyle(color: _kTextSec, fontSize: 11),
            ),
            const SizedBox(height: 28),

            // ── Messages ───────────────────────────────────────────────────
            if (_error != null)
              _MessageBox(message: _error!, color: _kRed),
            if (_success != null)
              _MessageBox(message: _success!, color: _kGreen),
            if (_error != null || _success != null)
              const SizedBox(height: 16),

            // ── Bouton créer ───────────────────────────────────────────────
            SizedBox(
              width: double.infinity, height: 52,
              child: ElevatedButton.icon(
                onPressed: _loading ? null : _submit,
                icon: _loading
                    ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.person_add_outlined, size: 20),
                label: Text(
                  _loading ? 'Création en cours...' : 'Créer le compte chauffeur',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kBlue,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: _kBlue.withOpacity(0.4),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(height: 40),
          ]),
        ),
      ),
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
    style: const TextStyle(color: _kTextSec, fontSize: 10,
        fontWeight: FontWeight.w600, letterSpacing: 1.4),
  );
}

class _FormField extends StatelessWidget {
  final TextEditingController controller;
  final String label, hint;
  final IconData icon;
  final bool obscure;
  final Widget? suffix;
  final String? Function(String?)? validator;

  const _FormField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.obscure   = false,
    this.suffix,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: _kTextSec, fontSize: 11,
          fontWeight: FontWeight.w500)),
      const SizedBox(height: 6),
      TextFormField(
        controller:  controller,
        obscureText: obscure,
        validator:   validator,
        style: const TextStyle(color: _kTextPrim, fontSize: 14),
        decoration: InputDecoration(
          hintText:       hint,
          hintStyle:      const TextStyle(color: _kTextSec, fontSize: 12),
          prefixIcon:     Icon(icon, color: _kTextSec, size: 18),
          suffixIcon:     suffix,
          filled:         true,
          fillColor:      _kSurface,
          contentPadding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _kBorder)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _kBorder)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _kBlue, width: 1.5)),
          errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _kRed)),
          focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _kRed, width: 1.5)),
          errorStyle: const TextStyle(color: _kRed, fontSize: 10),
        ),
      ),
    ]);
  }
}

class _ImmatDropdown extends StatelessWidget {
  final List<String>          immatList;
  final TextEditingController controller;
  final ValueChanged<String?> onChanged;
  const _ImmatDropdown({
    required this.immatList,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Immatriculation', style: TextStyle(color: _kTextSec,
          fontSize: 11, fontWeight: FontWeight.w500)),
      const SizedBox(height: 6),
      DropdownButtonFormField<String>(
        value: controller.text.isEmpty ? null : controller.text,
        decoration: InputDecoration(
          hintText:       'Sélectionner un véhicule',
          hintStyle:      const TextStyle(color: _kTextSec, fontSize: 12),
          prefixIcon:     const Icon(Icons.local_shipping_outlined,
              color: _kTextSec, size: 18),
          filled:         true,
          fillColor:      _kSurface,
          contentPadding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _kBorder)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _kBorder)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _kBlue, width: 1.5)),
        ),
        dropdownColor: _kSurface,
        style: const TextStyle(color: _kTextPrim, fontSize: 13),
        items: [
          const DropdownMenuItem<String>(
            value: null,
            child: Text('Aucun véhicule assigné',
                style: TextStyle(color: _kTextSec, fontSize: 12)),
          ),
          ...immatList.map((immat) => DropdownMenuItem<String>(
            value: immat,
            child: Text(immat,
                style: const TextStyle(color: _kTextPrim, fontSize: 13)),
          )),
        ],
        onChanged: onChanged,
      ),
    ]);
  }
}

class _MessageBox extends StatelessWidget {
  final String message;
  final Color  color;
  const _MessageBox({required this.message, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3))),
    child: Row(children: [
      Icon(color == _kGreen
          ? Icons.check_circle_outline
          : Icons.error_outline,
          color: color, size: 16),
      const SizedBox(width: 8),
      Expanded(child: Text(message,
          style: TextStyle(color: color, fontSize: 12))),
    ]),
  );
}