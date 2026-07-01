// screens/login_screen.dart — CORRIGÉ (importe kBaseUrl depuis api_service)
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';   // kBaseUrl ici
import 'driver_home_screen.dart';

const _kBg       = Color(0xFF0D1117);
const _kSurface  = Color(0xFF161B22);
const _kBorder   = Color(0xFF21262D);
const _kTextPrim = Color(0xFFE6EDF3);
const _kTextSec  = Color(0xFF8B949E);
const _kBlue     = Color(0xFF388BFD);
const _kGreen    = Color(0xFF3FB950);
const _kRed      = Color(0xFFF85149);

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _loginCtrl = TextEditingController();
  final _passCtrl  = TextEditingController();
  bool   _loading  = false;
  bool   _showPass = false;
  String? _error;

  @override
  void dispose() {
    _loginCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final login = _loginCtrl.text.trim();
    final pass  = _passCtrl.text.trim();
    if (login.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Veuillez remplir tous les champs');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final uri  = Uri.parse('${kBaseUrl}/auth/login');
      final resp = await http.post(uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'login': login, 'password': pass}),
      ).timeout(const Duration(seconds: 15));

      if (resp.statusCode == 200) {
        final data  = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('jwt_token',   data['token']   as String? ?? '');
        await prefs.setString('user_role',   data['role']    as String? ?? '');
        await prefs.setString('user_nom',    data['nom']     as String? ?? '');
        await prefs.setString('user_prenom', data['prenom']  as String? ?? '');
        await prefs.setString('user_immat',  data['immat']   as String? ?? '');
        await prefs.setInt('user_id',        data['user_id'] as int?    ?? 0);

        if (!mounted) return;
        final role  = data['role']  as String? ?? '';
        final immat = data['immat'] as String? ?? '';
        final nom   = data['nom']   as String? ?? '';
        final token = data['token'] as String? ?? '';

        if (role == 'chauffeur') {
          Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => DriverHomeScreen(nom: nom, immat: immat, token: token),
          ));
        } else {
          Navigator.of(context).pushReplacementNamed('/home');
        }
      } else {
        final err = jsonDecode(resp.body) as Map<String, dynamic>;
        setState(() => _error = err['detail'] as String? ?? 'Erreur de connexion');
      }
    } catch (e) {
      setState(() => _error = 'Serveur injoignable : $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [

              // Logo
              Container(
                width: 80, height: 80,
                decoration: BoxDecoration(
                  color: _kBlue.withOpacity(0.1), shape: BoxShape.circle,
                  border: Border.all(color: _kBlue.withOpacity(0.3), width: 2),
                ),
                child: const Icon(Icons.local_shipping_outlined,
                    color: _kBlue, size: 40),
              ),
              const SizedBox(height: 20),
              const Text('Smart Fleet IA',
                  style: TextStyle(color: _kTextPrim, fontSize: 24,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Connectez-vous pour continuer',
                  style: TextStyle(color: _kTextSec, fontSize: 13)),
              const SizedBox(height: 36),

              // Login
              _InputField(controller: _loginCtrl, label: 'Identifiant',
                  icon: Icons.person_outline, hint: 'Votre LOGIN'),
              const SizedBox(height: 14),

              // Mot de passe
              _InputField(
                controller: _passCtrl,
                label: 'Mot de passe',
                icon: Icons.lock_outline,
                hint: '••••••••',
                obscure: !_showPass,
                suffix: IconButton(
                  icon: Icon(_showPass ? Icons.visibility_off : Icons.visibility,
                      color: _kTextSec, size: 18),
                  onPressed: () => setState(() => _showPass = !_showPass),
                ),
                onSubmit: (_) => _submit(),
              ),
              const SizedBox(height: 10),

              // Erreur
              if (_error != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _kRed.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _kRed.withOpacity(0.3)),
                  ),
                  child: Text(_error!,
                      style: const TextStyle(color: _kRed, fontSize: 12)),
                ),
              const SizedBox(height: 20),

              // Bouton connexion
              SizedBox(
                width: double.infinity, height: 50,
                child: ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kBlue,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: _kBlue.withOpacity(0.4),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _loading
                      ? const SizedBox(width: 20, height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                      : const Text('Se connecter',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 32),

              // Info rôles
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: _kSurface, borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _kBorder)),
                child: Column(children: [
                  const Text('RÔLES', style: TextStyle(color: _kTextSec,
                      fontSize: 9, letterSpacing: 1.5)),
                  const SizedBox(height: 10),
                  _RoleInfo(icon: Icons.dashboard_outlined, color: _kBlue,
                      label: 'Gestionnaire', desc: 'Tableau de bord complet'),
                  const SizedBox(height: 8),
                  _RoleInfo(icon: Icons.local_shipping_outlined, color: _kGreen,
                      label: 'Chauffeur', desc: 'Envoi GPS automatique'),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final String label, hint;
  final IconData icon;
  final bool obscure;
  final Widget? suffix;
  final ValueChanged<String>? onSubmit;
  const _InputField({
    required this.controller, required this.label,
    required this.icon,       required this.hint,
    this.obscure = false, this.suffix, this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: _kTextSec, fontSize: 11,
          fontWeight: FontWeight.w500)),
      const SizedBox(height: 6),
      TextField(
        controller:  controller,
        obscureText: obscure,
        onSubmitted: onSubmit,
        style: const TextStyle(color: _kTextPrim, fontSize: 14),
        decoration: InputDecoration(
          hintText:       hint,
          hintStyle:      const TextStyle(color: _kTextSec, fontSize: 13),
          prefixIcon:     Icon(icon, color: _kTextSec, size: 18),
          suffixIcon:     suffix,
          filled:         true,
          fillColor:      const Color(0xFF161B22),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF21262D))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF21262D))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _kBlue, width: 1.5)),
        ),
      ),
    ]);
  }
}

class _RoleInfo extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label, desc;
  const _RoleInfo({required this.icon, required this.color,
    required this.label, required this.desc});
  @override
  Widget build(BuildContext context) => Row(children: [
    Container(width: 32, height: 32,
        decoration: BoxDecoration(color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6)),
        child: Icon(icon, color: color, size: 16)),
    const SizedBox(width: 10),
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: _kTextPrim, fontSize: 12,
          fontWeight: FontWeight.w600)),
      Text(desc, style: const TextStyle(color: _kTextSec, fontSize: 10)),
    ]),
  ]);
}