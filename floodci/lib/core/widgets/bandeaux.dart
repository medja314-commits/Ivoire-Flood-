import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/demo_data.dart';
import '../../data/file_attente.dart';
import '../theme/app_colors.dart';

String formatDate(DateTime d) {
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${deux(d.day)}/${deux(d.month)} à ${deux(d.hour)}h${deux(d.minute)}';
}

/// Bandeaux d'état en haut de chaque écran : démonstration, hors connexion.
class BandeauxEtat extends ConsumerWidget {
  const BandeauxEtat({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final horsConnexion = ref.watch(horsConnexionProvider).value ?? false;
    // Date des données affichées : dernier moment où le téléphone avait du réseau.
    final maj = ref.watch(derniereSynchroProvider);
    return Column(
      children: [
        // Plus de bandeau « Données de démonstration » en haut : il prenait de
        // la place sur chaque écran. Les données simulées restent signalées là
        // où elles s'affichent (fiches de la carte, capteurs, sources).
        if (horsConnexion)
          _Bandeau(
            couleur: AppColors.horsConnexion,
            icone: Icons.cloud_off,
            texte: maj == null ? 'Hors connexion · aucune donnée récente' : 'Hors connexion · données du ${formatDate(maj)}',
          ),
      ],
    );
  }
}

class _Bandeau extends StatelessWidget {
  const _Bandeau({required this.couleur, required this.icone, required this.texte});
  final Color couleur;
  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: couleur,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Icon(icone, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(texte, style: const TextStyle(color: Colors.white, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
