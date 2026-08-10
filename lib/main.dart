// main.dart — COMPLET avec auth + navigation + 6 écrans + Prédiction manuelle + Gestion chauffeurs
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers/fleet_provider.dart';
import 'screens/ia_home_screen.dart';
import 'screens/vehicle_detail_screen.dart';
import 'screens/map_ia_screen.dart';
import 'screens/planning_screen.dart';
import 'screens/models_health_screen.dart';
import 'screens/login_screen.dart';
import 'screens/driver_home_screen.dart';
import 'screens/register_screen.dart';
import 'screens/predict_vehicle_screen.dart';
import 'screens/driver_management_screen.dart';   // ← NOUVEAU

void main() => runApp(const SmartFleetApp());

class SmartFleetApp extends StatelessWidget {
  const SmartFleetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<FleetProvider>(
          create: (_) => FleetProvider(),
          lazy: false,
        ),
      ],
      child: MaterialApp(
        title: 'Smart Fleet IA',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark().copyWith(
          scaffoldBackgroundColor: const Color(0xFF0D1117),
          colorScheme: const ColorScheme.dark(
            primary:   Color(0xFF388BFD),
            secondary: Color(0xFF3FB950),
            surface:   Color(0xFF161B22),
            error:     Color(0xFFF85149),
          ),
          cardTheme: CardThemeData(
            color: const Color(0xFF161B22), elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: Color(0xFF21262D)),
            ),
          ),
          snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
        ),
        home: const _SplashRouter(),
        onGenerateRoute: (settings) {
          switch (settings.name) {
            case '/login':
              return MaterialPageRoute(builder: (_) => const LoginScreen());
            case '/home':
              return MaterialPageRoute(builder: (_) => const _MainShell());
            case '/register':
              return MaterialPageRoute(builder: (_) => const RegisterScreen());
            case '/predict':
              return MaterialPageRoute(
                  builder: (_) => const PredictVehicleScreen());
            case '/drivers':                                      // ← NOUVEAU
              return MaterialPageRoute(
                  builder: (_) => const DriverManagementScreen()); // ← NOUVEAU
            case '/vehicle':
              final args = settings.arguments as Map<String, dynamic>;
              return MaterialPageRoute(
                builder: (_) => VehicleDetailScreen(
                  vehiculeId: args['vehiculeId'] as int,
                  immat:      args['immat']      as String,
                ),
              );
            default: return null;
          }
        },
      ),
    );
  }
}

// ── SplashRouter ─────────────────────────────────────────────────────────────
class _SplashRouter extends StatefulWidget {
  const _SplashRouter();
  @override
  State<_SplashRouter> createState() => _SplashRouterState();
}

class _SplashRouterState extends State<_SplashRouter> {
  @override
  void initState() { super.initState(); _route(); }

  Future<void> _route() async {
    await Future.delayed(const Duration(milliseconds: 300));
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt_token');
    final role  = prefs.getString('user_role') ?? '';
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginScreen()));
    } else if (role == 'chauffeur') {
      final nom   = prefs.getString('user_nom')   ?? '';
      final immat = prefs.getString('user_immat') ?? '';
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => DriverHomeScreen(nom: nom, immat: immat, token: token),
      ));
    } else {
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const _MainShell()));
    }
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: Color(0xFF0D1117),
    body: Center(child: CircularProgressIndicator(
        color: Color(0xFF388BFD), strokeWidth: 2)),
  );
}

// ── MainShell ─────────────────────────────────────────────────────────────────
class _MainShell extends StatefulWidget {
  const _MainShell();
  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> {
  int    _currentIndex = 0;
  String _userName     = '';
  String _userRole     = '';

  static const _kSurface  = Color(0xFF161B22);
  static const _kBorder   = Color(0xFF21262D);
  static const _kBlue     = Color(0xFF388BFD);
  static const _kTextPrim = Color(0xFFE6EDF3);
  static const _kTextSec  = Color(0xFF8B949E);
  static const _kRed      = Color(0xFFF85149);
  static const _kOrange   = Color(0xFFE3B341);
  static const _kPurple   = Color(0xFFA371F7);

  static const List<Widget> _screens = [
    IaHomeScreen(),
    MapIaScreen(),
    PlanningScreen(),
    ModelsHealthScreen(),
  ];

  @override
  void initState() { super.initState(); _loadUser(); }

  Future<void> _loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      final prenom = prefs.getString('user_prenom') ?? '';
      final nom    = prefs.getString('user_nom')    ?? '';
      _userName    = '$prenom $nom'.trim();
      _userRole    = prefs.getString('user_role')   ?? 'gestionnaire';
    });
  }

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
          TextButton(onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Annuler', style: TextStyle(color: _kTextSec))),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: _kRed,
                foregroundColor: Colors.white,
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

  int get _critiquesCount {
    try { return context.watch<FleetProvider>().nbCritiques; }
    catch (_) { return 0; }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: _buildDrawer(),
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  // ── Drawer ────────────────────────────────────────────────────────────────
  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: _kSurface,
      child: SafeArea(child: Column(children: [

        // Profil
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: _kBorder))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                color: _kBlue.withOpacity(0.12), shape: BoxShape.circle,
                border: Border.all(color: _kBlue.withOpacity(0.3), width: 2),
              ),
              child: const Icon(Icons.person, color: _kBlue, size: 28),
            ),
            const SizedBox(height: 12),
            Text(_userName.isNotEmpty ? _userName : 'Utilisateur',
                style: const TextStyle(color: _kTextPrim, fontSize: 16,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (_userRole == 'admin' ? _kOrange : _kBlue).withOpacity(0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                _userRole == 'admin' ? '👑 Administrateur' : '📊 Gestionnaire',
                style: TextStyle(
                  color: _userRole == 'admin' ? _kOrange : _kBlue,
                  fontSize: 11, fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ]),
        ),

        const SizedBox(height: 8),

        // Navigation principale
        _DrawerNavItem(icon: Icons.home_outlined, label: 'IA Home',
            isActive: _currentIndex == 0,
            onTap: () { setState(() => _currentIndex = 0); Navigator.pop(context); }),
        _DrawerNavItem(icon: Icons.map_outlined, label: 'Carte IA Live',
            isActive: _currentIndex == 1,
            onTap: () { setState(() => _currentIndex = 1); Navigator.pop(context); }),
        _DrawerNavItem(icon: Icons.calendar_today_outlined, label: 'Planning IA',
            isActive: _currentIndex == 2,
            onTap: () { setState(() => _currentIndex = 2); Navigator.pop(context); }),
        _DrawerNavItem(icon: Icons.monitor_heart_outlined, label: 'Santé Modèles',
            isActive: _currentIndex == 3,
            onTap: () { setState(() => _currentIndex = 3); Navigator.pop(context); }),

        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Divider(color: _kBorder),
        ),

        // ── GESTION DES CHAUFFEURS — Admin uniquement ──────────────────────
        if (_userRole == 'admin')
          _DrawerNavItem(
            icon:  Icons.people_outline,
            label: 'Gestion des chauffeurs',
            color: _kBlue,
            onTap: () {
              Navigator.pop(context);
              Navigator.of(context).pushNamed('/drivers');
            },
          ),

        // ── PRÉDICTION MANUELLE — Admin / Gestionnaire ─────────────────────
        _DrawerNavItem(
          icon:  Icons.science_outlined,
          label: 'Prédiction manuelle',
          color: _kPurple,
          onTap: () {
            Navigator.pop(context);
            Navigator.of(context).pushNamed('/predict');
          },
        ),

        // ── NOUVEAU CHAUFFEUR — Admin uniquement ────────────────────────────
        if (_userRole == 'admin')
          _DrawerNavItem(
            icon:  Icons.person_add_outlined,
            label: 'Nouveau chauffeur',
            color: _kBlue,
            onTap: () {
              Navigator.pop(context);
              Navigator.of(context).pushNamed('/register');
            },
          ),

        const Spacer(),

        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('Smart Fleet IA v3.0',
              style: TextStyle(color: _kTextSec, fontSize: 10)),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () { Navigator.pop(context); _logout(); },
              icon: const Icon(Icons.logout, size: 18, color: _kRed),
              label: const Text('Se déconnecter',
                  style: TextStyle(color: _kRed, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: _kRed.withOpacity(0.4)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
        ),
      ])),
    );
  }

  // ── Bottom NavBar ─────────────────────────────────────────────────────────
  Widget _buildBottomBar() {
    return Container(
      decoration: const BoxDecoration(
        color: _kSurface,
        border: Border(top: BorderSide(color: _kBorder, width: 1)),
      ),
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        backgroundColor: Colors.transparent,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedItemColor:   _kBlue,
        unselectedItemColor: _kTextSec,
        selectedFontSize:    10,
        unselectedFontSize:  10,
        selectedLabelStyle:  const TextStyle(fontWeight: FontWeight.w600),
        items: [
          BottomNavigationBarItem(
            label: 'IA Home',
            icon: _critiquesCount > 0
                ? Badge(
                label: Text('$_critiquesCount',
                    style: const TextStyle(color: Colors.white, fontSize: 9)),
                backgroundColor: _kRed,
                child: const Icon(Icons.home_outlined, size: 22))
                : const Icon(Icons.home_outlined, size: 22),
            activeIcon: const Icon(Icons.home, size: 22),
          ),
          const BottomNavigationBarItem(
              icon: Icon(Icons.map_outlined, size: 22),
              activeIcon: Icon(Icons.map, size: 22),
              label: 'Carte'),
          const BottomNavigationBarItem(
              icon: Icon(Icons.calendar_today_outlined, size: 22),
              activeIcon: Icon(Icons.calendar_today, size: 22),
              label: 'Planning'),
          const BottomNavigationBarItem(
              icon: Icon(Icons.monitor_heart_outlined, size: 22),
              activeIcon: Icon(Icons.monitor_heart, size: 22),
              label: 'Santé'),
        ],
      ),
    );
  }
}

// ── DrawerNavItem ─────────────────────────────────────────────────────────────
class _DrawerNavItem extends StatelessWidget {
  final IconData     icon;
  final String       label;
  final VoidCallback onTap;
  final bool         isActive;
  final Color        color;

  const _DrawerNavItem({
    required this.icon, required this.label, required this.onTap,
    this.isActive = false, this.color = const Color(0xFF8B949E),
  });

  @override
  Widget build(BuildContext context) {
    const kBlue    = Color(0xFF388BFD);
    final itemColor = isActive ? kBlue : color;
    return ListTile(
      leading: Icon(icon, color: itemColor, size: 20),
      title: Text(label, style: TextStyle(
          color: itemColor, fontSize: 13,
          fontWeight: isActive ? FontWeight.w700 : FontWeight.w500)),
      tileColor: isActive ? kBlue.withOpacity(0.08) : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      onTap: onTap,
      dense: true,
      horizontalTitleGap: 8,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    );
  }
}