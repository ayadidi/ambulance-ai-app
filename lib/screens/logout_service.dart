// services/logout_service.dart
// ════════════════════════════════════════════════════════════════════════════
// Service logout réutilisable — appelé depuis n'importe quel écran admin
// ════════════════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LogoutService {
  /// Affiche une confirmation puis déconnecte l'utilisateur.
  /// Redirige vers /login en effaçant toute la pile de navigation.
  static Future<void> confirmAndLogout(BuildContext context) async {
    const kSurface  = Color(0xFF161B22);
    const kTextPrim = Color(0xFFE6EDF3);
    const kTextSec  = Color(0xFF8B949E);
    const kRed      = Color(0xFFF85149);

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Row(children: [
          Icon(Icons.logout, color: kRed, size: 20),
          SizedBox(width: 8),
          Text('Déconnexion',
              style: TextStyle(color: kTextPrim, fontSize: 16,
                  fontWeight: FontWeight.w700)),
        ]),
        content: const Text('Voulez-vous vraiment vous déconnecter ?',
            style: TextStyle(color: kTextSec, fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler',
                style: TextStyle(color: kTextSec)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: kRed, foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!context.mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }
}

// ── Widget bouton logout réutilisable ────────────────────────────────────────
class LogoutButton extends StatelessWidget {
  const LogoutButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.logout, color: Color(0xFFF85149), size: 20),
      tooltip: 'Déconnexion',
      onPressed: () => LogoutService.confirmAndLogout(context),
    );
  }
}