import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/bandeaux.dart';

/// Coque à 4 onglets (section 4.4 : quatre onglets au plus).
/// Le bouton Urgence reste visible sur tous les onglets : c'est le
/// premier des deux gestes pour appeler le 180.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    // La barre d'état du téléphone prend la couleur des en-têtes (nuit lagune).
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: AppColors.surface),
      child: Scaffold(
        body: ColoredBox(
          color: AppColors.surface,
          child: SafeArea(
            bottom: false,
            // Material (et non ColoredBox) : l'effet de toucher des listes reste visible.
            child: Material(
              color: AppColors.fond,
              child: Column(
                children: [
                  const BandeauxEtat(),
                  Expanded(child: navigationShell),
                ],
              ),
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          key: const Key('bouton-urgence'),
          onPressed: () => context.push('/urgence'),
          backgroundColor: AppColors.urgence,
          foregroundColor: Colors.white,
          elevation: 3,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          icon: const Icon(Icons.phone_rounded),
          label: const Text('Urgence 180', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ),
      // Coins hauts arrondis, comme les en-têtes.
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.rayonBarre)),
          boxShadow: [BoxShadow(color: Color(0x1A000000), blurRadius: 8, offset: Offset(0, -2))],
        ),
        child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppTheme.rayonBarre)),
        child: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (i) => navigationShell.goBranch(
          i,
          initialLocation: i == navigationShell.currentIndex,
        ),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Accueil'),
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map_rounded), label: 'Carte'),
          NavigationDestination(icon: Icon(Icons.campaign_outlined), selectedIcon: Icon(Icons.campaign_rounded), label: 'Signaler'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book_rounded), label: 'Conseils'),
        ],
      ),
      ),
      ),
      ),
    );
  }
}
