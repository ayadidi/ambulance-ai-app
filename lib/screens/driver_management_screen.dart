// screens/driver_management_screen.dart
// ════════════════════════════════════════════════════════════════════════════
// Gestion des chauffeurs - Admin uniquement
// CRUD complet : Liste, Créer, Modifier, Supprimer
// ════════════════════════════════════════════════════════════════════════════

import 'dart:convert';
import 'package:flutter/material.dart';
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
const _kPurple   = Color(0xFFA371F7);

class DriverManagementScreen extends StatefulWidget {
  const DriverManagementScreen({super.key});

  @override
  State<DriverManagementScreen> createState() => _DriverManagementScreenState();
}

class _DriverManagementScreenState extends State<DriverManagementScreen> {
  List<Driver> _drivers = [];
  bool _loading = true;
  bool _refreshing = false;
  String? _error;
  String? _token;

  @override
  void initState() {
    super.initState();
    _loadTokenAndDrivers();
  }

  Future<void> _loadTokenAndDrivers() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('jwt_token') ?? '';
    await _loadDrivers();
  }

  Future<void> _loadDrivers() async {
    if (_token == null || _token!.isEmpty) {
      setState(() {
        _error = 'Token d\'authentification manquant';
        _loading = false;
      });
      return;
    }

    setState(() => _loading = true);
    try {
      final users = await apiService.getUsers(token: _token!);
      final drivers = users
          .where((u) => u['role'] == 'chauffeur')
          .map((u) => Driver.fromJson(u))
          .toList();
      setState(() {
        _drivers = drivers;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    await _loadDrivers();
    if (mounted) setState(() => _refreshing = false);
  }

  // ── Supprimer un chauffeur ──────────────────────────────────────────────
  Future<void> _deleteDriver(Driver driver) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kSurface,
        title: const Text('Supprimer le chauffeur',
            style: TextStyle(color: _kTextPrim)),
        content: Text(
          'Voulez-vous vraiment supprimer le compte de ${driver.prenom} ${driver.nom} ?\nCette action est irréversible.',
          style: const TextStyle(color: _kTextSec),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler',
                style: TextStyle(color: _kTextSec)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Supprimer',
                style: TextStyle(color: _kRed)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await apiService.deleteUser(
        id: driver.id,
        token: _token!,
      );
      setState(() {
        _drivers.removeWhere((d) => d.id == driver.id);
      });
      _showSnackBar('✅ Chauffeur supprimé avec succès', _kGreen);
    } catch (e) {
      _showSnackBar('❌ Erreur: $e', _kRed);
    }
  }

  // ── Modifier un chauffeur ──────────────────────────────────────────────
  Future<void> _editDriver(Driver driver) async {
    final result = await Navigator.of(context).push<Driver>(
      MaterialPageRoute(
        builder: (ctx) => EditDriverScreen(
          driver: driver,
          token: _token!,
        ),
      ),
    );
    if (result != null) {
      final index = _drivers.indexWhere((d) => d.id == result.id);
      if (index != -1) {
        setState(() {
          _drivers[index] = result;
        });
      }
      _showSnackBar('✅ Chauffeur modifié avec succès', _kGreen);
    }
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kSurface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: _kTextSec, size: 18),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Row(children: [
          Icon(Icons.people_outline, color: _kBlue, size: 20),
          SizedBox(width: 8),
          Text('Gestion des chauffeurs',
              style: TextStyle(color: _kTextPrim, fontSize: 16,
                  fontWeight: FontWeight.w700)),
        ]),
        actions: [
          if (_refreshing)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: SizedBox(width: 20, height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: _kBlue)),
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh, color: _kTextSec, size: 20),
              onPressed: _refresh,
            ),
          IconButton(
            icon: const Icon(Icons.person_add_outlined, color: _kBlue),
            onPressed: () {
              Navigator.of(context).pushNamed('/register');
            },
            tooltip: 'Nouveau chauffeur',
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _kBorder),
        ),
      ),
      body: _loading
          ? _buildLoading()
          : _error != null
          ? _buildError()
          : _buildDriverList(),
    );
  }

  Widget _buildLoading() => const Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      CircularProgressIndicator(color: _kBlue, strokeWidth: 2),
      SizedBox(height: 16),
      Text('Chargement des chauffeurs...',
          style: TextStyle(color: _kTextSec)),
    ]),
  );

  Widget _buildError() => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline, color: _kRed, size: 48),
        const SizedBox(height: 16),
        Text(_error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _kTextSec)),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: _refresh,
          style: ElevatedButton.styleFrom(
              backgroundColor: _kBlue,
              foregroundColor: Colors.white),
          child: const Text('Réessayer'),
        ),
      ]),
    ),
  );

  Widget _buildDriverList() {
    if (_drivers.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.people_outline, color: _kTextSec.withOpacity(0.3), size: 64),
          const SizedBox(height: 16),
          const Text('Aucun chauffeur enregistré',
              style: TextStyle(color: _kTextSec, fontSize: 16)),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => Navigator.of(context).pushNamed('/register'),
            icon: const Icon(Icons.person_add_outlined),
            label: const Text('Créer un chauffeur'),
            style: TextButton.styleFrom(foregroundColor: _kBlue),
          ),
        ]),
      );
    }

    return RefreshIndicator(
      color: _kBlue,
      backgroundColor: _kSurface,
      onRefresh: _refresh,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _drivers.length,
        itemBuilder: (ctx, index) {
          final driver = _drivers[index];
          return _DriverCard(
            driver: driver,
            onEdit: () => _editDriver(driver),
            onDelete: () => _deleteDriver(driver),
          );
        },
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Modèle Driver
// ════════════════════════════════════════════════════════════════════════════

class Driver {
  final int id;
  final String nom;
  final String prenom;
  final String login;
  final String? immat;
  final bool actif;
  final DateTime? dateCreation;

  Driver({
    required this.id,
    required this.nom,
    required this.prenom,
    required this.login,
    this.immat,
    required this.actif,
    this.dateCreation,
  });

  factory Driver.fromJson(Map<String, dynamic> json) {
    return Driver(
      id: json['id'] as int? ?? 0,
      nom: json['nom'] as String? ?? '',
      prenom: json['prenom'] as String? ?? '',
      login: json['login'] as String? ?? '',
      immat: json['immat'] as String?,
      actif: json['actif'] as bool? ?? true,
      dateCreation: json['date_creation'] != null
          ? DateTime.tryParse(json['date_creation'])
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nom': nom,
    'prenom': prenom,
    'login': login,
    'immat': immat,
    'actif': actif,
    'date_creation': dateCreation?.toIso8601String(),
  };

  String get fullName => '$prenom $nom';
}

// ════════════════════════════════════════════════════════════════════════════
// Widget Carte Chauffeur
// ════════════════════════════════════════════════════════════════════════════

class _DriverCard extends StatelessWidget {
  final Driver driver;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _DriverCard({
    required this.driver,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _kBorder),
      ),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _kBlue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                driver.prenom.isNotEmpty ? driver.prenom[0].toUpperCase() : '?',
                style: const TextStyle(
                  color: _kBlue,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          // Infos
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      driver.fullName,
                      style: const TextStyle(
                        color: _kTextPrim,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: driver.actif
                            ? _kGreen.withOpacity(0.15)
                            : _kRed.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        driver.actif ? 'Actif' : 'Inactif',
                        style: TextStyle(
                          color: driver.actif ? _kGreen : _kRed,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '@${driver.login}',
                  style: const TextStyle(
                    color: _kTextSec,
                    fontSize: 12,
                  ),
                ),
                if (driver.immat != null) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(Icons.local_shipping_outlined,
                          color: _kTextSec, size: 12),
                      const SizedBox(width: 4),
                      Text(
                        driver.immat!,
                        style: const TextStyle(
                          color: _kTextSec,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          // Actions
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.edit_outlined,
                    color: _kBlue, size: 20),
                onPressed: onEdit,
                tooltip: 'Modifier',
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline,
                    color: _kRed, size: 20),
                onPressed: onDelete,
                tooltip: 'Supprimer',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Écran Modification Chauffeur
// ════════════════════════════════════════════════════════════════════════════

class EditDriverScreen extends StatefulWidget {
  final Driver driver;
  final String token;
  const EditDriverScreen({
    super.key,
    required this.driver,
    required this.token,
  });

  @override
  State<EditDriverScreen> createState() => _EditDriverScreenState();
}

class _EditDriverScreenState extends State<EditDriverScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nomCtrl;
  late TextEditingController _prenomCtrl;
  late TextEditingController _loginCtrl;
  late TextEditingController _immatCtrl;
  bool _actif = true;
  bool _loading = false;
  String? _error;

  List<String> _immatList = [];
  bool _loadingImmat = true;

  @override
  void initState() {
    super.initState();
    _nomCtrl = TextEditingController(text: widget.driver.nom);
    _prenomCtrl = TextEditingController(text: widget.driver.prenom);
    _loginCtrl = TextEditingController(text: widget.driver.login);
    _immatCtrl = TextEditingController(text: widget.driver.immat ?? '');
    _actif = widget.driver.actif;
    _loadImmatriculations();
  }

  @override
  void dispose() {
    _nomCtrl.dispose();
    _prenomCtrl.dispose();
    _loginCtrl.dispose();
    _immatCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadImmatriculations() async {
    try {
      // Utiliser l'API pour récupérer les immatriculations
      // Ou utiliser une requête directe
      final data = await apiService.getFleetReport();
      final immatList = data.reports
          .map((r) => r.immat)
          .where((s) => s.isNotEmpty)
          .toList()
        ..sort();
      setState(() {
        _immatList = immatList;
        _loadingImmat = false;
      });
    } catch (_) {
      setState(() => _loadingImmat = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() { _loading = true; _error = null; });

    try {
      final data = {
        'nom': _nomCtrl.text.trim(),
        'prenom': _prenomCtrl.text.trim(),
        'login': _loginCtrl.text.trim(),
        'immat': _immatCtrl.text.trim().isEmpty ? null : _immatCtrl.text.trim(),
        'actif': _actif,
      };

      final result = await apiService.updateUser(
        id: widget.driver.id,
        data: data,
        token: widget.token,
      );

      final updatedDriver = Driver.fromJson(result);
      if (mounted) {
        Navigator.of(context).pop(updatedDriver);
      }
    } catch (e) {
      setState(() => _error = 'Erreur: $e');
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
          icon: const Icon(Icons.arrow_back_ios_new,
              color: _kTextSec, size: 18),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Modifier le chauffeur',
            style: TextStyle(color: _kTextPrim, fontSize: 15,
                fontWeight: FontWeight.w700)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _kBorder),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(children: [
            // Infos personnelles
            const _SectionTitle(label: 'Informations personnelles'),
            const SizedBox(height: 12),

            Row(children: [
              Expanded(child: _FormField(
                controller: _nomCtrl,
                label: 'Nom *',
                hint: 'ex: BENALI',
                validator: (v) =>
                (v?.trim().isEmpty ?? true) ? 'Requis' : null,
              )),
              const SizedBox(width: 12),
              Expanded(child: _FormField(
                controller: _prenomCtrl,
                label: 'Prénom *',
                hint: 'ex: Ahmed',
                validator: (v) =>
                (v?.trim().isEmpty ?? true) ? 'Requis' : null,
              )),
            ]),
            const SizedBox(height: 14),

            // Login
            const _SectionTitle(label: 'Identifiant de connexion'),
            const SizedBox(height: 12),
            _FormField(
              controller: _loginCtrl,
              label: 'Login *',
              hint: 'ex: ahmed.benali',
              validator: (v) {
                if (v?.trim().isEmpty ?? true) return 'Requis';
                if ((v?.length ?? 0) < 4) return 'Minimum 4 caractères';
                return null;
              },
            ),
            const SizedBox(height: 14),

            // Véhicule assigné
            const _SectionTitle(label: 'Véhicule assigné'),
            const SizedBox(height: 12),

            if (_loadingImmat)
              const Center(child: SizedBox(width: 20, height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: _kBlue)))
            else
              _ImmatDropdown(
                immatList: _immatList,
                controller: _immatCtrl,
                onChanged: (v) => setState(() => _immatCtrl.text = v ?? ''),
              ),
            const SizedBox(height: 14),

            // Statut actif
            const _SectionTitle(label: 'Statut du compte'),
            const SizedBox(height: 8),
            SwitchListTile(
              title: Text('Compte actif',
                  style: TextStyle(color: _actif ? _kGreen : _kTextSec)),
              subtitle: Text(
                _actif
                    ? 'Le chauffeur peut se connecter'
                    : 'Le chauffeur ne peut pas se connecter',
                style: const TextStyle(color: _kTextSec, fontSize: 11),
              ),
              value: _actif,
              activeColor: _kGreen,
              inactiveThumbColor: _kTextSec,
              onChanged: (v) => setState(() => _actif = v),
              tileColor: _kBg,
            ),
            const SizedBox(height: 14),

            // Erreur
            if (_error != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: _kRed.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _kRed.withOpacity(0.3)),
                ),
                child: Text(_error!,
                    style: const TextStyle(color: _kRed, fontSize: 12)),
              ),

            // Bouton
            SizedBox(
              width: double.infinity,
              height: 52,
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
                    : const Text('Enregistrer les modifications',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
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
// Widgets réutilisables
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
  final bool obscure;
  final Widget? suffix;
  final String? Function(String?)? validator;

  const _FormField({
    required this.controller,
    required this.label,
    required this.hint,
    this.obscure = false,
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
        controller: controller,
        obscureText: obscure,
        validator: validator,
        style: const TextStyle(color: _kTextPrim, fontSize: 14),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: _kTextSec, fontSize: 12),
          suffixIcon: suffix,
          filled: true,
          fillColor: _kSurface,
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
  final List<String> immatList;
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
          hintText: 'Sélectionner un véhicule',
          hintStyle: const TextStyle(color: _kTextSec, fontSize: 12),
          prefixIcon: const Icon(Icons.local_shipping_outlined,
              color: _kTextSec, size: 18),
          filled: true,
          fillColor: _kSurface,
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