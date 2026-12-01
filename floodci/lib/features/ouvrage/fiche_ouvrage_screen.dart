import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/bandeaux.dart';
import '../../core/widgets/composants.dart';
import '../../data/demo_data.dart';
import '../../data/models.dart';

/// Fiche d'un ouvrage de drainage : son état, où en est son traitement
/// (PR03 : l'habitant voit la suite donnée à son signalement) et la
/// confirmation par d'autres habitants (PR02, TR02).
class FicheOuvrageScreen extends ConsumerWidget {
  const FicheOuvrageScreen({super.key, required this.id});
  final String id;

  static (String, Color, IconData) etat(EtatOuvrage e) => switch (e) {
        EtatOuvrage.bouche => ('Bouché', AppColors.ouvrageBouche, Icons.block_rounded),
        EtatOuvrage.bon => ('En bon état', AppColors.ouvrageBon, Icons.check_circle_rounded),
        EtatOuvrage.cure => ('Nettoyé récemment', AppColors.ouvrageCure, Icons.cleaning_services_rounded),
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(ouvragesProvider).where((o) => o.id == id).firstOrNull;
    if (o == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Ouvrage introuvable')));
    }
    final confirme = ref.watch(confirmesProvider).contains(o.id);
    // RM06 : un ouvrage curé passe « vérifié » dès qu'un habitant confirme.
    final statut = o.statut == StatutTraitement.cure && confirme ? StatutTraitement.verifie : o.statut;
    final confirmations = o.confirmations + (confirme ? 1 : 0);
    final (libelleEtat, couleurEtat, iconeEtat) = etat(o.etat);
    final derniere = o.historique.isEmpty ? null : o.historique.last.date;

    return Scaffold(
      appBar: AppBar(title: const Text('Fiche de l\'ouvrage')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Picto(iconeEtat, couleur: couleurEtat),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(o.type, style: Theme.of(context).textTheme.titleLarge),
                            if (o.nom.isNotEmpty)
                              Text(o.nom, style: const TextStyle(fontSize: 14, color: AppColors.texteSecondaire)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _Pastille(texte: libelleEtat, couleur: couleurEtat),
                  const SizedBox(height: 10),
                  Source('Source : ${o.source}${derniere == null ? '' : ' · mis à jour le ${formatDate(derniere)}'}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Où en est le traitement ?', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          _SuiviTraitement(statut: statut),
          const SizedBox(height: 12),
          const _PhotosAvantApres(),
          const SizedBox(height: 20),
          _Confirmation(
            ouvrage: o,
            confirmations: confirmations,
            confirme: confirme,
            onConfirmer: () => ref.read(confirmesProvider.notifier).confirmer(o.id),
          ),
          const SizedBox(height: 20),
          Text('Historique', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final e in [
            ...o.historique,
            if (confirme)
              EvenementOuvrage(
                date: DateTime.now(),
                texte: o.statut == StatutTraitement.cure ? 'Vérifié : vous avez confirmé que l\'eau passe' : 'Vous avez confirmé cet état',
                auteur: 'Vous',
              ),
          ].reversed)
            _LigneHistorique(e),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => context.go('/contribuer'),
            icon: const Icon(Icons.edit_note_rounded),
            label: const Text('Signaler un changement'),
          ),
          const SizedBox(height: 12),
          const Source('Danger immédiat : appelez le 180.', couleur: AppColors.urgence),
        ],
      ),
    );
  }
}

class _Pastille extends StatelessWidget {
  const _Pastille({required this.texte, required this.couleur});
  final String texte;
  final Color couleur;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(color: couleur.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
        child: Text(texte, style: TextStyle(color: couleur, fontWeight: FontWeight.w700)),
      );
}

/// Les 4 étapes du cycle, l'étape en cours mise en avant (RM06).
class _SuiviTraitement extends StatelessWidget {
  const _SuiviTraitement({required this.statut});
  final StatutTraitement statut;

  static const _etapes = [
    (StatutTraitement.signale, Icons.campaign_rounded, 'Signalé', 'Des habitants ont signalé le problème.'),
    (StatutTraitement.transmis, Icons.send_rounded, 'Transmis à la mairie', 'Le service technique est prévenu.'),
    (StatutTraitement.cure, Icons.cleaning_services_rounded, 'Curé', 'Un agent a nettoyé l\'ouvrage.'),
    (StatutTraitement.verifie, Icons.verified_rounded, 'Vérifié', 'Un habitant ou une photo confirme que l\'eau passe.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          children: [
            for (final (i, (s, icone, titre, detail)) in _etapes.indexed)
              _Etape(
                icone: icone,
                titre: titre,
                detail: detail,
                fait: s.index <= statut.index,
                actuel: s == statut,
                dernier: i == _etapes.length - 1,
              ),
          ],
        ),
      ),
    );
  }
}

class _Etape extends StatelessWidget {
  const _Etape({
    required this.icone,
    required this.titre,
    required this.detail,
    required this.fait,
    required this.actuel,
    required this.dernier,
  });
  final IconData icone;
  final String titre;
  final String detail;
  final bool fait;
  final bool actuel;
  final bool dernier;

  @override
  Widget build(BuildContext context) {
    final couleur = fait ? AppColors.calme : AppColors.texteSecondaire.withValues(alpha: 0.5);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: fait ? couleur : AppColors.bordure,
                child: Icon(fait ? icone : Icons.more_horiz_rounded, size: 18, color: fait ? Colors.white : couleur),
              ),
              if (!dernier) Expanded(child: Container(width: 3, color: fait ? couleur : AppColors.bordure)),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(titre,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: actuel ? FontWeight.w700 : FontWeight.w600,
                              color: fait ? AppColors.texte : AppColors.texteSecondaire,
                            )),
                      ),
                      if (actuel) ...[
                        const SizedBox(width: 8),
                        const _Pastille(texte: 'Maintenant', couleur: AppColors.calme),
                      ],
                    ],
                  ),
                  Text(detail, style: const TextStyle(fontSize: 13, color: AppColors.texteSecondaire)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotosAvantApres extends StatelessWidget {
  const _PhotosAvantApres();

  @override
  Widget build(BuildContext context) {
    Widget cadre(String titre, String detail) => Expanded(
          child: Container(
            height: 96,
            decoration: BoxDecoration(
              color: AppColors.primaireClair,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.photo_camera_outlined, color: AppColors.primaire),
                const SizedBox(height: 4),
                Text(titre, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(detail, style: const TextStyle(fontSize: 11, color: AppColors.texteSecondaire)),
              ],
            ),
          ),
        );
    return Row(children: [
      cadre('Avant', 'Photo du signalement'),
      const SizedBox(width: 10),
      cadre('Après', 'Photo après curage'),
    ]);
  }
}

/// Confirmation croisée (TR02) : une seule par appareil ; au-delà du seuil
/// (D15), le signalement devient public sans passer par un modérateur.
class _Confirmation extends StatelessWidget {
  const _Confirmation({
    required this.ouvrage,
    required this.confirmations,
    required this.confirme,
    required this.onConfirmer,
  });
  final Ouvrage ouvrage;
  final int confirmations;
  final bool confirme;
  final VoidCallback onConfirmer;

  @override
  Widget build(BuildContext context) {
    final public = confirmations >= seuilConfirmations;
    final verification = ouvrage.statut == StatutTraitement.cure;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Picto(Icons.groups_rounded, taille: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$confirmations habitant${confirmations > 1 ? 's ont' : ' a'} confirmé',
                          key: const Key('compteur-confirmations'),
                          style: Theme.of(context).textTheme.titleMedium),
                      Text(
                        public ? 'Information vérifiée par plusieurs habitants' : 'En attente d\'une autre confirmation',
                        style: const TextStyle(fontSize: 13, color: AppColors.texteSecondaire),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(verification ? 'Vous êtes sur place ? L\'eau passe-t-elle bien ?' : 'Vous êtes sur place ? Est-ce toujours ainsi ?',
                style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 8),
            confirme
                ? FilledButton.tonalIcon(
                    onPressed: null,
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Merci, vous avez confirmé'),
                  )
                : FilledButton.icon(
                    key: const Key('confirmer-ouvrage'),
                    onPressed: onConfirmer,
                    icon: const Icon(Icons.thumb_up_alt_rounded),
                    label: Text(verification ? 'Oui, l\'eau passe bien' : 'Oui, je confirme'),
                  ),
            const SizedBox(height: 8),
            const Source('Une seule confirmation par téléphone.'),
          ],
        ),
      ),
    );
  }
}

class _LigneHistorique extends StatelessWidget {
  const _LigneHistorique(this.e);
  final EvenementOuvrage e;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: CircleAvatar(radius: 4, backgroundColor: AppColors.primaire),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.texte, style: const TextStyle(fontSize: 14)),
                  Text('${formatDate(e.date)}${e.auteur == null ? '' : ' · ${e.auteur}'}',
                      style: const TextStyle(fontSize: 12, color: AppColors.texteSecondaire)),
                ],
              ),
            ),
          ],
        ),
      );
}
