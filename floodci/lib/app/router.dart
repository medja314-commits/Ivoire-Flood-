import 'package:go_router/go_router.dart';

import '../features/abris/abris_screen.dart';
import '../features/assistant/assistant_screen.dart';
import '../features/carte/carte_screen.dart';
import '../features/conseils/conseils_screen.dart';
import '../features/contribuer/contribuer_screen.dart';
import '../features/onboarding/premier_lancement_screen.dart';
import '../features/ouvrage/fiche_ouvrage_screen.dart';
import '../features/pluie/pluie_screen.dart';
import '../features/quartier/mon_quartier_screen.dart';
import '../features/sources/sources_screen.dart';
import '../features/urgence/urgence_screen.dart';
import '../features/vigilance/vigilance_screen.dart';
import 'shell.dart';

/// Arborescence (FE01) :
///   /bienvenue          premier lancement (3 écrans)
///   /quartier           onglet 1, accueil
///   /carte              onglet 2
///   /contribuer         onglet 3 : « Je signale », toute la saisie sur un seul écran
///   /conseils           onglet 4
///   /urgence            plein écran, accessible depuis tous les onglets
///   /vigilance          bulletin SODEXAM en cours et échelle des 4 niveaux
///   /ouvrage/:id        fiche d'un ouvrage : suivi du traitement, confirmation (PR03, TR02)
///   /sources            sources et licences (TR08)
///   /pluie              pluie prévue 48 h et 7 jours, non officielle (GE01)
///   /abris              sites d'abri désignés, ouverts d'abord (GE14)
///   /assistant          assistant FloodCi : questions des habitants
GoRouter creerRouter({String initialLocation = '/bienvenue'}) => GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(path: '/bienvenue', builder: (_, _) => const PremierLancementScreen()),
        GoRoute(path: '/urgence', builder: (_, _) => const UrgenceScreen()),
        GoRoute(path: '/vigilance', builder: (_, _) => const VigilanceScreen()),
        GoRoute(path: '/ouvrage/:id', builder: (_, s) => FicheOuvrageScreen(id: s.pathParameters['id']!)),
        GoRoute(path: '/sources', builder: (_, _) => const SourcesScreen()),
        GoRoute(path: '/abris', builder: (_, _) => const AbrisScreen()),
        GoRoute(path: '/pluie', builder: (_, _) => const PluieScreen()),
        GoRoute(path: '/assistant', builder: (_, _) => const AssistantScreen()),
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(navigationShell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(path: '/quartier', builder: (_, _) => const MonQuartierScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/carte', builder: (_, _) => const CarteScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/contribuer', builder: (_, _) => const ContribuerScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/conseils', builder: (_, _) => const ConseilsScreen()),
            ]),
          ],
        ),
      ],
    );
