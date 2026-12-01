import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app/router.dart';
import 'core/preferences.dart';
import 'core/theme/app_theme.dart';
import 'data/connexion_firebase.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Sans attendre : l'application s'ouvre même sans réseau.
  demarrerFirebase();
  final preferences = await PreferencesTelephone.ouvrir();
  // Quartier déjà choisi : on ouvre directement l'accueil, sans l'explication.
  final dejaInstalle = preferences.lire(Cles.zonesSuivies) != null || preferences.lire(Cles.zoneSuivie) != null;
  runApp(ProviderScope(
    overrides: [preferencesProvider.overrideWithValue(preferences)],
    child: FloodCiApp(router: creerRouter(initialLocation: dejaInstalle ? '/quartier' : '/bienvenue')),
  ));
}

class FloodCiApp extends StatelessWidget {
  const FloodCiApp({super.key, required this.router});
  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'FloodCi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.clair(),
      routerConfig: router,
    );
  }
}
