// screens/predict_vehicle_screen.dart
// ════════════════════════════════════════════════════════════════════════════
// Écran — Prédiction manuelle d'un véhicule
//
// L'admin saisit les données du véhicule → POST /vehicle/predict
// Les résultats sont affichés avec le rôle de chaque modèle IA expliqué
// en langage clair (pas de jargon technique).
//
// Endpoint : POST /vehicle/predict
// Accès    : Admin uniquement (rôle vérifié depuis SharedPreferences)
// ════════════════════════════════════════════════════════════════════════════

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../models/vehicle_report.dart';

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

// ── Définitions des modèles IA (rôle en langage clair) ───────────────────────
const List<_ModelInfo> _kModels = [
  _ModelInfo(
    key:       'xgboost',
    name:      'XGBoost',
    icon:      Icons.bar_chart,
    color:     _kOrange,
    emoji:     '🔧',
    role:      'Détecteur de pannes',
    question:  'Ce véhicule va-t-il tomber en panne prochainement ?',
    explication:
    'XGBoost analyse l\'historique de réparations, le kilométrage et '
        'la consommation pour calculer la probabilité de panne dans les '
        '30 prochains jours. C\'est le modèle principal de diagnostic.',
    seuil:     0.5,
    seuilLabel: 'Au-dessus de 50% → risque de panne',
  ),
  _ModelInfo(
    key:       'tcn',
    name:      'TCN',
    icon:      Icons.multiline_chart,
    color:     _kBlue,
    emoji:     '📈',
    role:      'Analyse de tendance',
    question:  'Les indicateurs du véhicule s\'aggravent-ils dans le temps ?',
    explication:
    'Le TCN (réseau de convolution temporel) étudie l\'évolution '
        'des données sur plusieurs mois pour détecter si la situation '
        'empire progressivement, même si chaque mesure seule semble normale.',
    seuil:     0.5,
    seuilLabel: 'Au-dessus de 50% → dégradation progressive détectée',
  ),
  _ModelInfo(
    key:       'lstm_ae',
    name:      'LSTM Autoencoder',
    icon:      Icons.waves,
    color:     _kRed,
    emoji:     '⚠️',
    role:      'Détecteur d\'anomalies',
    question:  'Ce véhicule se comporte-t-il de façon inhabituelle ?',
    explication:
    'Le LSTM Autoencoder apprend le comportement normal d\'un véhicule '
        'en bonne santé. S\'il détecte quelque chose d\'inhabituel — '
        'consommation anormale, trajets étranges — il lève une alerte, '
        'même sans savoir encore de quoi il s\'agit.',
    seuil:     0.5,
    seuilLabel: 'Au-dessus de 50% → comportement anormal détecté',
  ),
  _ModelInfo(
    key:       'vae',
    name:      'VAE',
    icon:      Icons.blur_on,
    color:     Color(0xFF79C0FF),
    emoji:     '🔍',
    role:      'Contrôle qualité des données',
    question:  'Les données de ce véhicule sont-elles cohérentes ?',
    explication:
    'Le VAE (Variational Autoencoder) vérifie si les données saisies '
        'sont plausibles et cohérentes avec le reste de la flotte. '
        'Un score élevé peut signifier une anomalie réelle ou '
        'une erreur de saisie.',
    seuil:     0.5,
    seuilLabel: 'Au-dessus de 50% → données inhabituelles ou anomalie',
  ),
  _ModelInfo(
    key:       'nhits',
    name:      'N-HiTS',
    icon:      Icons.trending_up,
    color:     _kGreen,
    emoji:     '⛽',
    role:      'Prévision carburant',
    question:  'Quelle sera la consommation du véhicule les 3 prochains mois ?',
    explication:
    'N-HiTS prédit la consommation de carburant mois par mois. '
        'Un écart important par rapport à la moyenne historique signale '
        'souvent un problème mécanique (moteur, filtre encrassé, pneus).',
    seuil:     10.0,
    seuilLabel: 'Écart > 10% → surconsommation à investiguer',
  ),
  _ModelInfo(
    key:       'ppo',
    name:      'PPO',
    icon:      Icons.psychology_outlined,
    color:     _kPurple,
    emoji:     '🎯',
    role:      'Conseiller d\'action',
    question:  'Que faut-il faire avec ce véhicule maintenant ?',
    explication:
    'PPO (Proximal Policy Optimization) est un agent de décision '
        'entraîné par renforcement. Il lit tous les scores des autres '
        'modèles et recommande l\'action optimale : laisser en service, '
        'inspecter, maintenance préventive ou corrective.',
    seuil:     0.0,
    seuilLabel: 'L\'action avec la plus haute probabilité est recommandée',
  ),
];

// ════════════════════════════════════════════════════════════════════════════
// Écran principal
// ════════════════════════════════════════════════════════════════════════════

class PredictVehicleScreen extends StatefulWidget {
  const PredictVehicleScreen({super.key});

  @override
  State<PredictVehicleScreen> createState() => _PredictVehicleScreenState();
}

class _PredictVehicleScreenState extends State<PredictVehicleScreen>
    with SingleTickerProviderStateMixin {

  // ── Contrôleurs du formulaire ─────────────────────────────────────────────
  final _formKey         = GlobalKey<FormState>();
  final _immatCtrl       = TextEditingController(text: 'AMB-');
  final _kmCtrl          = TextEditingController();
  final _carburantCtrl   = TextEditingController();
  final _pleinsCtrl      = TextEditingController();
  final _intervCtrl      = TextEditingController();
  final _coutCtrl        = TextEditingController();
  final _moisDebutCtrl   = TextEditingController();
  int   _moisActuel      = DateTime.now().month;

  // ── État ──────────────────────────────────────────────────────────────────
  bool          _loading  = false;
  VehicleReport? _result  = null;
  String?       _error    = null;
  late TabController _tabCtrl;

  // Quel modèle est développé dans l'accordéon résultats
  String? _expandedModel;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    for (final c in [_immatCtrl, _kmCtrl, _carburantCtrl, _pleinsCtrl,
      _intervCtrl, _coutCtrl, _moisDebutCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  // ── Prédiction ────────────────────────────────────────────────────────────

  Future<void> _predict() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() { _loading = true; _error = null; _result = null; });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('jwt_token') ?? '';

      final body = {
        'immat':               _immatCtrl.text.trim(),
        'vehicule_id':         0,
        'km_total_6m':         double.tryParse(_kmCtrl.text)        ?? 0,
        'carburant_total_6m':  double.tryParse(_carburantCtrl.text) ?? 0,
        'nb_pleins_6m':        double.tryParse(_pleinsCtrl.text)    ?? 0,
        'nb_interventions_6m': double.tryParse(_intervCtrl.text)    ?? 0,
        'cout_intervention_6m':double.tryParse(_coutCtrl.text)      ?? 0,
        'mois_depuis_debut':   double.tryParse(_moisDebutCtrl.text) ?? 0,
        'mois_actuel':         _moisActuel,
      };

      final uri  = Uri.parse('$kBaseUrl/vehicle/predict');
      final resp = await http.post(uri,
        headers: {
          'Content-Type':  'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 60));

      if (resp.statusCode == 200) {
        final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
        setState(() {
          _result = VehicleReport.fromJson(data);
          _loading = false;
        });
        // Basculer vers l'onglet Résultats
        _tabCtrl.animateTo(1);
      } else {
        final err = jsonDecode(resp.body);
        setState(() {
          _error   = err['detail'] ?? 'Erreur ${resp.statusCode}';
          _loading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error   = '🔌 Erreur : $e';
        _loading = false;
      });
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kSurface,
        elevation: 0,
        title: const Row(children: [
          Icon(Icons.science_outlined, color: _kPurple, size: 18),
          SizedBox(width: 8),
          Text('Prédiction manuelle',
              style: TextStyle(color: _kTextPrim, fontSize: 15,
                  fontWeight: FontWeight.w700)),
        ]),
        bottom: TabBar(
          controller: _tabCtrl,
          indicatorColor: _kBlue,
          labelColor: _kBlue,
          unselectedLabelColor: _kTextSec,
          labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
          tabs: const [
            Tab(icon: Icon(Icons.edit_outlined, size: 16), text: 'Données véhicule'),
            Tab(icon: Icon(Icons.analytics_outlined, size: 16), text: 'Résultats IA'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _buildForm(),
          _buildResults(),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // Onglet 1 — Formulaire
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

          // ── Info ──────────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _kBlue.withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _kBlue.withOpacity(0.3)),
            ),
            child: const Row(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: _kBlue, size: 16),
                  SizedBox(width: 8),
                  Expanded(child: Text(
                    'Entrez les données du véhicule sur les 6 derniers mois. '
                        'Les 6 modèles IA analyseront ces données et fourniront '
                        'un diagnostic complet avec recommandation d\'action.',
                    style: TextStyle(color: _kTextSec, fontSize: 12, height: 1.5),
                  )),
                ]),
          ),
          const SizedBox(height: 20),

          // ── Section identité ──────────────────────────────────────────────
          _sectionTitle('🚑 Identification du véhicule'),
          const SizedBox(height: 10),
          _FormField(
            controller: _immatCtrl,
            label:      'Immatriculation',
            hint:       'Ex: AMB-012',
            icon:       Icons.badge_outlined,
            validator:  (v) => v!.trim().isEmpty ? 'Requis' : null,
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _FormField(
              controller: _moisDebutCtrl,
              label:      'Ancienneté (mois)',
              hint:       'Ex: 36',
              icon:       Icons.calendar_month_outlined,
              keyboard:   TextInputType.number,
              validator:  (v) => v!.trim().isEmpty ? 'Requis' : null,
              tooltip:    'Nombre de mois depuis la mise en service du véhicule',
            )),
            const SizedBox(width: 10),
            Expanded(child: _MonthPicker(
              value:    _moisActuel,
              onChange: (v) => setState(() => _moisActuel = v),
            )),
          ]),
          const SizedBox(height: 20),

          // ── Section kilométrage ───────────────────────────────────────────
          _sectionTitle('🛣️ Kilométrage & Carburant — 6 derniers mois'),
          const SizedBox(height: 10),
          _FormField(
            controller: _kmCtrl,
            label:      'Kilomètres parcourus',
            hint:       'Ex: 4500',
            icon:       Icons.speed_outlined,
            keyboard:   TextInputType.number,
            suffix:     'km',
            validator:  (v) => v!.trim().isEmpty ? 'Requis' : null,
            tooltip:    'Total des kilomètres parcourus sur les 6 derniers mois',
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _FormField(
              controller: _carburantCtrl,
              label:      'Carburant total',
              hint:       'Ex: 360',
              icon:       Icons.local_gas_station_outlined,
              keyboard:   TextInputType.number,
              suffix:     'L',
              validator:  (v) => v!.trim().isEmpty ? 'Requis' : null,
              tooltip:    'Litres de carburant consommés au total sur 6 mois',
            )),
            const SizedBox(width: 10),
            Expanded(child: _FormField(
              controller: _pleinsCtrl,
              label:      'Nombre de pleins',
              hint:       'Ex: 12',
              icon:       Icons.countertops_outlined,
              keyboard:   TextInputType.number,
              validator:  (v) => v!.trim().isEmpty ? 'Requis' : null,
              tooltip:    'Combien de fois le réservoir a été rempli sur 6 mois',
            )),
          ]),
          const SizedBox(height: 20),

          // ── Section maintenance ───────────────────────────────────────────
          _sectionTitle('🔧 Historique de maintenance — 6 derniers mois'),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _FormField(
              controller: _intervCtrl,
              label:      'Nb interventions',
              hint:       'Ex: 2',
              icon:       Icons.build_outlined,
              keyboard:   TextInputType.number,
              validator:  (v) => v!.trim().isEmpty ? 'Requis' : null,
              tooltip:    'Nombre total de réparations ou maintenances effectuées',
            )),
            const SizedBox(width: 10),
            Expanded(child: _FormField(
              controller: _coutCtrl,
              label:      'Coût total (DA)',
              hint:       'Ex: 15000',
              icon:       Icons.attach_money_outlined,
              keyboard:   TextInputType.number,
              validator:  (v) => v!.trim().isEmpty ? 'Requis' : null,
              tooltip:    'Montant total dépensé en réparations sur 6 mois (en Dinars)',
            )),
          ]),
          const SizedBox(height: 28),

          // ── Bouton prédire ────────────────────────────────────────────────
          if (_error != null)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _kRed.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _kRed.withOpacity(0.3)),
              ),
              child: Text(_error!,
                  style: const TextStyle(color: _kRed, fontSize: 12)),
            ),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _loading ? null : _predict,
              icon: _loading
                  ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.auto_awesome, size: 20),
              label: Text(
                _loading ? 'Analyse en cours… (~30s)' : 'Lancer la prédiction IA',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _kPurple,
                foregroundColor: Colors.white,
                disabledBackgroundColor: _kPurple.withOpacity(0.4),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),

          // ── Indicateur de progression ─────────────────────────────────────
          if (_loading) ...[
            const SizedBox(height: 14),
            const LinearProgressIndicator(color: _kPurple,
                backgroundColor: Color(0xFF21262D)),
            const SizedBox(height: 8),
            const Text(
              'XGBoost → TCN → LSTM-AE → VAE → N-HiTS → PPO → SHAP…',
              style: TextStyle(color: _kTextSec, fontSize: 10),
              textAlign: TextAlign.center,
            ),
          ],

          const SizedBox(height: 32),
        ]),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // Onglet 2 — Résultats IA
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildResults() {
    if (_loading) {
      return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircularProgressIndicator(color: _kPurple, strokeWidth: 2),
        SizedBox(height: 16),
        Text('Les 6 modèles IA analysent les données…',
            style: TextStyle(color: _kTextSec, fontSize: 13)),
      ]));
    }

    if (_result == null) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.science_outlined, color: _kTextSec.withOpacity(0.3), size: 64),
        const SizedBox(height: 16),
        const Text('Remplissez le formulaire et lancez\nla prédiction pour voir les résultats.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _kTextSec, fontSize: 13, height: 1.6)),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => _tabCtrl.animateTo(0),
          icon: const Icon(Icons.edit_outlined, size: 16, color: _kBlue),
          label: const Text('Aller au formulaire',
              style: TextStyle(color: _kBlue)),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: _kBorder),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ]));
    }

    final r     = _result!;
    final color = _criticiteColor(r.criticite);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

        // ── Score global ──────────────────────────────────────────────────
        _GlobalScoreCard(report: r, color: color),
        const SizedBox(height: 20),

        // ── Résultats par modèle ──────────────────────────────────────────
        _sectionTitle('📊 Analyse détaillée par modèle IA'),
        const Text('Appuyez sur un modèle pour comprendre son rôle',
            style: TextStyle(color: _kTextSec, fontSize: 11)),
        const SizedBox(height: 12),

        ..._kModels.map((m) => _ModelResultCard(
          model:    m,
          report:   r,
          expanded: _expandedModel == m.key,
          onToggle: () => setState(() =>
          _expandedModel = _expandedModel == m.key ? null : m.key),
        )),

        const SizedBox(height: 20),

        // ── SHAP — Variables influentes ───────────────────────────────────
        if (r.topFeatures.isNotEmpty &&
            r.topFeatures.any((f) => f.abs > 0.001)) ...[
          _sectionTitle('🔬 Variables ayant influencé la décision (SHAP)'),
          const SizedBox(height: 4),
          const Text(
            'Ces variables sont celles qui ont le plus pesé dans la décision. '
                'Rouge = augmente le risque · Bleu = réduit le risque.',
            style: TextStyle(color: _kTextSec, fontSize: 11, height: 1.5),
          ),
          const SizedBox(height: 10),
          _ShapCard(features: r.topFeatures),
          const SizedBox(height: 20),
        ],

        // ── Explications en français ──────────────────────────────────────
        if (r.explications.isNotEmpty) ...[
          _sectionTitle('💬 Explication en langage clair'),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _kSurface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _kBorder),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: r.explications.map((e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('• ', style: TextStyle(color: _kBlue, fontSize: 14)),
                  Expanded(child: Text(e, style: const TextStyle(
                      color: _kTextSec, fontSize: 12, height: 1.5))),
                ]),
              )).toList(),
            ),
          ),
          const SizedBox(height: 20),
        ],

        // ── Nouvelle prédiction ───────────────────────────────────────────
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () {
              setState(() { _result = null; _error = null; });
              _tabCtrl.animateTo(0);
            },
            icon: const Icon(Icons.refresh, size: 16, color: _kBlue),
            label: const Text('Nouvelle prédiction',
                style: TextStyle(color: _kBlue, fontWeight: FontWeight.w600)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: _kBorder),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ),
        const SizedBox(height: 40),
      ]),
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Text(text, style: const TextStyle(color: _kTextPrim, fontSize: 13,
        fontWeight: FontWeight.w700)),
  );
}

// ════════════════════════════════════════════════════════════════════════════
// Widgets formulaire
// ════════════════════════════════════════════════════════════════════════════

class _FormField extends StatelessWidget {
  final TextEditingController controller;
  final String label, hint;
  final IconData icon;
  final TextInputType keyboard;
  final String? suffix, tooltip;
  final String? Function(String?)? validator;

  const _FormField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.keyboard = TextInputType.text,
    this.suffix,
    this.tooltip,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(label, style: const TextStyle(color: _kTextSec, fontSize: 11,
            fontWeight: FontWeight.w500)),
        if (tooltip != null) ...[
          const SizedBox(width: 4),
          Tooltip(
            message: tooltip!,
            preferBelow: false,
            decoration: BoxDecoration(
              color: _kSurface, borderRadius: BorderRadius.circular(6),
              border: Border.all(color: _kBorder),
            ),
            textStyle: const TextStyle(color: _kTextSec, fontSize: 11),
            child: const Icon(Icons.help_outline, color: _kTextSec, size: 13),
          ),
        ],
      ]),
      const SizedBox(height: 6),
      TextFormField(
        controller:   controller,
        keyboardType: keyboard,
        style: const TextStyle(color: _kTextPrim, fontSize: 13),
        inputFormatters: keyboard == TextInputType.number
            ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
            : null,
        validator: validator,
        decoration: InputDecoration(
          hintText:       hint,
          hintStyle: const TextStyle(color: _kTextSec, fontSize: 12),
          prefixIcon:     Icon(icon, color: _kTextSec, size: 17),
          suffixText:     suffix,
          suffixStyle: const TextStyle(color: _kTextSec, fontSize: 12),
          filled:         true,
          fillColor:      _kSurface,
          contentPadding: const EdgeInsets.symmetric(
              horizontal: 14, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _kBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _kBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _kBlue, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _kRed),
          ),
        ),
      ),
    ]);
  }
}

class _MonthPicker extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChange;
  const _MonthPicker({required this.value, required this.onChange});

  static const _months = [
    'Janvier','Février','Mars','Avril','Mai','Juin',
    'Juillet','Août','Septembre','Octobre','Novembre','Décembre',
  ];

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Mois actuel', style: TextStyle(color: _kTextSec,
          fontSize: 11, fontWeight: FontWeight.w500)),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: _kSurface, borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _kBorder),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            value: value,
            dropdownColor: _kSurface,
            style: const TextStyle(color: _kTextPrim, fontSize: 13),
            isExpanded: true,
            items: List.generate(12, (i) => DropdownMenuItem(
              value: i + 1,
              child: Text(_months[i]),
            )),
            onChanged: (v) { if (v != null) onChange(v); },
          ),
        ),
      ),
    ]);
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Widgets résultats
// ════════════════════════════════════════════════════════════════════════════

// ── Score global ──────────────────────────────────────────────────────────

class _GlobalScoreCard extends StatelessWidget {
  final VehicleReport report;
  final Color         color;
  const _GlobalScoreCard({required this.report, required this.color});

  @override
  Widget build(BuildContext context) {
    final emoji = report.priorite == 'CRITIQUE' ? '🔴'
        : report.priorite == 'HAUTE'   ? '🟠'
        : report.priorite == 'MOYENNE' ? '🟡' : '🟢';

    final verdict = report.priorite == 'CRITIQUE'
        ? 'Intervention immédiate requise'
        : report.priorite == 'HAUTE'
        ? 'Planifier une intervention rapidement'
        : report.priorite == 'MOYENNE'
        ? 'À surveiller de près'
        : 'Véhicule en bon état';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kSurface, borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Row(children: [
        // Anneau criticité
        SizedBox(width: 80, height: 80, child: Stack(
          alignment: Alignment.center,
          children: [
            CircularProgressIndicator(
              value: report.criticite,
              backgroundColor: _kBorder, color: color, strokeWidth: 7,
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${(report.criticite * 100).toInt()}',
                  style: TextStyle(color: color, fontSize: 22,
                      fontWeight: FontWeight.w800)),
              const Text('%', style: TextStyle(color: _kTextSec, fontSize: 10)),
            ]),
          ],
        )),
        const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(report.immat, style: const TextStyle(color: _kTextPrim,
                fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('$emoji  $verdict', style: TextStyle(color: color,
                fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: color.withOpacity(0.3)),
              ),
              child: Text('Priorité ${report.priorite}',
                  style: TextStyle(color: color, fontSize: 11,
                      fontWeight: FontWeight.w700)),
            ),
          ],
        )),
      ]),
    );
  }
}

// ── Carte résultat par modèle ─────────────────────────────────────────────

class _ModelInfo {
  final String   key, name, role, question, explication, seuilLabel;
  final IconData icon;
  final Color    color;
  final String   emoji;
  final double   seuil;
  const _ModelInfo({
    required this.key, required this.name, required this.icon,
    required this.color, required this.emoji, required this.role,
    required this.question, required this.explication,
    required this.seuil, required this.seuilLabel,
  });
}

class _ModelResultCard extends StatelessWidget {
  final _ModelInfo   model;
  final VehicleReport report;
  final bool         expanded;
  final VoidCallback onToggle;
  const _ModelResultCard({
    required this.model, required this.report,
    required this.expanded, required this.onToggle,
  });

  // Extraire la valeur pertinente selon le modèle
  double get _value {
    switch (model.key) {
      case 'xgboost': return report.probPanne;
      case 'tcn':     return report.probPanneTcn;
      case 'lstm_ae': return report.scoreAnomalieAe;
      case 'vae':     return report.scoreAnomalieVae;
      case 'nhits':   return (report.forecastEcartPct.abs() / 100).clamp(0, 1);
      case 'ppo':     return report.actionConfidence;
      default:        return 0;
    }
  }

  String get _valueLabel {
    switch (model.key) {
      case 'xgboost':
      case 'tcn':
      case 'lstm_ae':
      case 'vae':     return '${(_value * 100).toInt()}%';
      case 'nhits':   return '${report.forecastEcartPct >= 0 ? '+' : ''}'
          '${report.forecastEcartPct.toStringAsFixed(1)}%';
      case 'ppo':     return report.actionRecommandee;
      default:        return '—';
    }
  }

  Color get _valueColor {
    if (model.key == 'ppo') return model.color;
    if (_value >= 0.75) return _kRed;
    if (_value >= 0.40) return _kOrange;
    return _kGreen;
  }

  String get _verdict {
    if (model.key == 'ppo') {
      return 'Action conseillée : ${report.actionRecommandee}';
    }
    if (model.key == 'nhits') {
      final e = report.forecastEcartPct;
      if (e.abs() > 20) return 'Surconsommation importante détectée';
      if (e.abs() > 10) return 'Légère déviation de consommation';
      return 'Consommation dans la norme';
    }
    if (_value >= 0.75) return 'Risque élevé — action nécessaire';
    if (_value >= 0.40) return 'Risque modéré — à surveiller';
    return 'Aucun risque détecté';
  }

  @override
  Widget build(BuildContext context) {
    final c = _valueColor;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: _kSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: expanded
              ? model.color.withOpacity(0.4) : _kBorder),
        ),
        child: Column(children: [

          // ── En-tête toujours visible ────────────────────────────────
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                // Icône modèle
                Container(
                  width: 38, height: 38,
                  decoration: BoxDecoration(
                    color: model.color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(model.icon, color: model.color, size: 18),
                ),
                const SizedBox(width: 12),
                // Nom + rôle
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text(model.emoji, style: const TextStyle(fontSize: 13)),
                      const SizedBox(width: 6),
                      Text(model.name, style: const TextStyle(
                          color: _kTextPrim, fontSize: 13,
                          fontWeight: FontWeight.w700)),
                    ]),
                    Text(model.role, style: TextStyle(color: model.color,
                        fontSize: 10, fontWeight: FontWeight.w500)),
                  ],
                )),
                // Valeur + barre
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(_valueLabel, style: TextStyle(color: c, fontSize: 14,
                      fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: 80,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: _value.clamp(0.0, 1.0),
                        backgroundColor: _kBorder,
                        color: c, minHeight: 4,
                      ),
                    ),
                  ),
                ]),
                const SizedBox(width: 10),
                Icon(expanded ? Icons.expand_less : Icons.expand_more,
                    color: _kTextSec, size: 20),
              ]),
            ),
          ),

          // ── Détail expandable ──────────────────────────────────────
          if (expanded) ...[
            Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _kBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _kBorder),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  // Question que ce modèle répond
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.help_outline, color: _kBlue, size: 14),
                    const SizedBox(width: 6),
                    Expanded(child: Text(model.question,
                        style: const TextStyle(color: _kBlue, fontSize: 12,
                            fontWeight: FontWeight.w600))),
                  ]),
                  const SizedBox(height: 10),

                  // Explication en langage clair
                  Text(model.explication, style: const TextStyle(
                      color: _kTextSec, fontSize: 12, height: 1.6)),
                  const SizedBox(height: 10),

                  // Verdict pour ce véhicule
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: c.withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('VERDICT POUR ${report.immat}',
                            style: const TextStyle(color: _kTextSec,
                                fontSize: 9, letterSpacing: 1.2)),
                        const SizedBox(height: 4),
                        Text(_verdict, style: TextStyle(color: c,
                            fontSize: 12, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(model.seuilLabel, style: const TextStyle(
                            color: _kTextSec, fontSize: 10)),
                      ],
                    ),
                  ),

                  // Prévision N-HiTS si modèle nhits
                  if (model.key == 'nhits' &&
                      report.forecastCarburant.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text('PRÉVISION 3 MOIS', style: TextStyle(
                        color: _kTextSec, fontSize: 9, letterSpacing: 1.2)),
                    const SizedBox(height: 6),
                    Row(children: report.forecastCarburant.take(3)
                        .toList().asMap().entries.map((e) {
                      final labels = ['M+1', 'M+2', 'M+3'];
                      return Expanded(child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _kSurface, borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: _kBorder),
                          ),
                          child: Column(children: [
                            Text('${e.value.toStringAsFixed(0)}L',
                                style: const TextStyle(color: _kTextPrim,
                                    fontSize: 13, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 3),
                            Text(labels[e.key], style: const TextStyle(
                                color: _kTextSec, fontSize: 10)),
                          ]),
                        ),
                      ));
                    }).toList()),
                  ],

                  // Distribution PPO si modèle ppo
                  if (model.key == 'ppo' &&
                      report.actionProbs.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text('PROBABILITÉ PAR ACTION', style: TextStyle(
                        color: _kTextSec, fontSize: 9, letterSpacing: 1.2)),
                    const SizedBox(height: 6),
                    ...report.actionProbs.entries.map((e) {
                      final isSelected = e.key == report.actionRecommandee;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(children: [
                          SizedBox(width: 140,
                              child: Text(e.key, style: TextStyle(
                                  color: isSelected ? _kPurple : _kTextSec,
                                  fontSize: 11,
                                  fontWeight: isSelected
                                      ? FontWeight.w600 : FontWeight.normal),
                                  overflow: TextOverflow.ellipsis)),
                          const SizedBox(width: 8),
                          Expanded(child: LinearProgressIndicator(
                            value: e.value.clamp(0.0, 1.0),
                            backgroundColor: _kBorder,
                            color: isSelected ? _kPurple : _kBorder,
                            minHeight: 4,
                          )),
                          const SizedBox(width: 8),
                          Text('${(e.value * 100).toInt()}%',
                              style: TextStyle(
                                  color: isSelected ? _kPurple : _kTextSec,
                                  fontSize: 10)),
                        ]),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

// ── SHAP ──────────────────────────────────────────────────────────────────

class _ShapCard extends StatelessWidget {
  final List<TopFeature> features;
  const _ShapCard({required this.features});

  @override
  Widget build(BuildContext context) {
    final maxAbs = features.map((f) => f.abs).reduce((a, b) => a > b ? a : b);
    final norm   = maxAbs > 0 ? maxAbs : 1.0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kSurface, borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder),
      ),
      child: Column(children: features.take(5).map((f) {
        final fill  = (f.abs / norm).clamp(0.0, 1.0);
        final color = f.value > 0 ? _kRed : _kBlue;
        final sign  = f.value > 0 ? '+' : '';
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            SizedBox(width: 110, child: Text(f.name,
                style: const TextStyle(color: _kTextSec, fontSize: 11),
                overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            Expanded(child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: fill, backgroundColor: _kBorder,
                color: color, minHeight: 6,
              ),
            )),
            const SizedBox(width: 8),
            SizedBox(width: 48, child: Text(
              '$sign${f.value.toStringAsFixed(3)}',
              style: TextStyle(color: color, fontSize: 10,
                  fontWeight: FontWeight.w600),
              textAlign: TextAlign.right,
            )),
          ]),
        );
      }).toList()),
    );
  }
}

// ── Helpers ───────────────────────────────────────────────────────────────

Color _criticiteColor(double c) {
  if (c >= 0.75) return _kRed;
  if (c >= 0.50) return _kOrange;
  return _kGreen;
}