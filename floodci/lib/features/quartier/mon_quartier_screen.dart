import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/bandeaux.dart';
import '../../core/widgets/choix_quartiers.dart';
import '../../core/widgets/composants.dart';
import '../../data/capteurs.dart';
import '../../data/demo_data.dart';
import '../../data/models.dart';
import '../pluie/pluie_screen.dart';
import '../vigilance/niveaux.dart';

/// Accueil « Mon quartier » (PR01, PR02, GE01, GE03, GE07).
/// Lecture de haut en bas : où je suis → est-ce dangereux → que faire.
class MonQuartierScreen extends ConsumerWidget {
  const MonQuartierScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zone = ref.watch(zoneSuivieProvider);
    final vigilance = ref.watch(vigilanceProvider);
    final prevision = ref.watch(previsionProvider);
    final points = ref.watch(pointsASurveillerProvider);
    final informations = ref.watch(informationsQuartierProvider);

    return ListView(
      // Place sous le dernier élément pour le bouton Urgence 180 : rien n'est caché dessous.
      padding: const EdgeInsets.only(bottom: 150),
      children: [
        _EnTete(
          actif: zone,
          suivis: ref.watch(zonesSuiviesProvider),
          vigilance: vigilance,
          onActif: ref.read(zoneSuivieProvider.notifier).choisir,
          onMesQuartiers: () => _mesQuartiers(context, ref),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Padding(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final i in informations) ...[_CarteInformation(info: i), const SizedBox(height: 12)],
                if (points.isNotEmpty) ...[_PointsASurveiller(points: points), const SizedBox(height: 12)],
                _CartePluie(prevision: prevision),
                const SizedBox(height: 12),
                // Les trois besoins les plus fréquents, en un toucher. L'abri
                // n'était accessible que depuis l'écran Urgence.
                const _AccesRapides(),
                const SizedBox(height: 16),
                // À gauche, court : le bouton Urgence 180 (à droite) ne le cache pas.
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('lien-sources'),
                    onPressed: () => context.push('/sources'),
                    icon: const Icon(Icons.info_outline_rounded, size: 18),
                    label: const Text('Sources des données'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Mes quartiers (TR03) : 1 à 3 quartiers suivis, sans géolocalisation.
void _mesQuartiers(BuildContext context, WidgetRef ref) {
  ouvrirMesQuartiers(
    context,
    actuels: [for (final z in ref.read(zonesSuiviesProvider)) z.id],
    onValider: (ids) {
      final disponibles = ref.read(zonesDisponiblesProvider);
      final zones = [for (final id in ids) disponibles.firstWhere((z) => z.id == id)];
      ref.read(zonesSuiviesProvider.notifier).definir(zones);
    },
  );
}

/// En-tête de l'accueil (variante B) : une barre blanche d'une ligne avec le
/// quartier affiché, puis la vigilance SODEXAM dans une carte de sa couleur.
/// La vigilance est la seule couleur forte de l'écran : elle saute aux yeux.
class _EnTete extends StatelessWidget {
  const _EnTete({
    required this.actif,
    required this.suivis,
    required this.vigilance,
    required this.onActif,
    required this.onMesQuartiers,
  });
  final Zone actif;
  final List<Zone> suivis;
  final Vigilance? vigilance;
  final ValueChanged<Zone> onActif;
  final VoidCallback onMesQuartiers;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BarreHaut(
          child: Row(
            children: [
              Expanded(child: _Quartier(actif: actif, suivis: suivis, onActif: onActif, onMesQuartiers: onMesQuartiers)),
              IconButton(
                key: const Key('changer-zone'),
                tooltip: 'Mes quartiers',
                onPressed: onMesQuartiers,
                icon: const Icon(Icons.swap_horiz_rounded, color: AppColors.primaire, size: 26),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: _CarteVigilance(vigilance: vigilance),
        ),
      ],
    );
  }
}

/// Le quartier affiché. Avec plusieurs quartiers suivis, un toucher ouvre la
/// liste pour passer de l'un à l'autre.
class _Quartier extends StatelessWidget {
  const _Quartier({required this.actif, required this.suivis, required this.onActif, required this.onMesQuartiers});
  final Zone actif;
  final List<Zone> suivis;
  final ValueChanged<Zone> onActif;
  final VoidCallback onMesQuartiers;

  @override
  Widget build(BuildContext context) {
    final contenu = Row(
      children: [
        const Icon(Icons.location_on_rounded, color: AppColors.primaire, size: 22),
        const SizedBox(width: 6),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(actif.nom,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.texte)),
              Text(actif.commune, style: const TextStyle(fontSize: 12, color: AppColors.texteSecondaire)),
            ],
          ),
        ),
        if (suivis.length > 1) const Icon(Icons.arrow_drop_down_rounded, color: AppColors.texteSecondaire),
      ],
    );
    if (suivis.length < 2) return Semantics(label: 'Mon quartier', child: contenu);
    return PopupMenuButton<Zone?>(
      key: const Key('menu-quartier'),
      tooltip: 'Changer de quartier affiché',
      position: PopupMenuPosition.under,
      onSelected: (z) => z == null ? onMesQuartiers() : onActif(z),
      itemBuilder: (_) => [
        for (final z in suivis)
          PopupMenuItem<Zone?>(
            key: Key('actif-${z.id}'),
            value: z,
            child: Row(
              children: [
                Icon(z.id == actif.id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    size: 20, color: AppColors.primaire),
                const SizedBox(width: 10),
                Flexible(child: Text(z.libelle)),
              ],
            ),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem<Zone?>(
          value: null,
          child: Row(
            children: [
              Icon(Icons.edit_location_alt_rounded, size: 20, color: AppColors.primaire),
              SizedBox(width: 10),
              Flexible(child: Text('Modifier mes quartiers')),
            ],
          ),
        ),
      ],
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: contenu),
    );
  }
}

/// La vigilance du jour, dans une carte de sa couleur : teintée en temps
/// calme, pleine pendant une vigilance. Un toucher ouvre la Vigilance météo.
class _CarteVigilance extends StatelessWidget {
  const _CarteVigilance({required this.vigilance});
  final Vigilance? vigilance;

  @override
  Widget build(BuildContext context) {
    final v = vigilance;
    final info = InfoNiveau.de(v?.niveau ?? NiveauVigilance.verte);
    final calme = v == null;
    // Pendant une vigilance : couleur pleine ; texte foncé sur le jaune.
    final fond = calme ? info.clair : info.couleur;
    final texte = calme ? info.texte : (info.niveau == NiveauVigilance.jaune ? AppColors.texte : Colors.white);
    return Material(
      color: fond,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const Key('voir-bulletin'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/vigilance'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          child: Row(
            children: [
              Icon(calme ? Icons.check_circle_rounded : info.icone, color: texte, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Vigilance SODEXAM', style: TextStyle(fontSize: 12, color: texte)),
                    Text(
                      calme ? 'Aucune vigilance' : 'Vigilance ${info.nom.toLowerCase()}',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: texte, height: 1.2),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      v == null
                          ? 'Rien à signaler. Voir les 4 niveaux'
                          : '${info.devise} · jusqu\'au ${formatDate(v.fin)}\n${v.zones.join(', ')}',
                      style: TextStyle(fontSize: 13, color: texte, height: 1.35),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: texte),
            ],
          ),
        ),
      ),
    );
  }
}

/// Information publiée par l'administrateur après un dépassement de seuil
/// d'un capteur (RM13). Toujours intitulée « Information » et distincte de
/// la vigilance SODEXAM : ce n'est jamais une alerte officielle (RM02).
class _CarteInformation extends StatelessWidget {
  const _CarteInformation({required this.info});
  final InformationPubliee info;

  @override
  Widget build(BuildContext context) {
    final couleur = info.critique ? AppColors.urgence : AppColors.vigilanceOrange;
    return Card(
      key: Key('information-${info.id}'),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: couleur, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Picto(Icons.sensors_rounded, couleur: couleur, taille: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Information', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: couleur)),
                      Text(
                        'Capteur dans un caniveau · ${formatDate(info.publieeLe)}',
                        style: const TextStyle(fontSize: 12, color: AppColors.texteSecondaire),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(info.message, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 8),
            Text(
              'Ce n\'est pas une vigilance SODEXAM.${info.simulee ? ' Données simulées.' : ''}',
              style: const TextStyle(fontSize: 12, color: AppColors.texteSecondaire),
            ),
          ],
        ),
      ),
    );
  }
}

/// Points à surveiller (GE07) : n'apparaît que pendant une vigilance.
/// Chaque point affiche les critères qui l'ont classé, pour que l'habitant
/// comprenne pourquoi il est cité. Ce n'est pas une alerte officielle.
class _PointsASurveiller extends StatelessWidget {
  const _PointsASurveiller({required this.points});
  final List<PointASurveiller> points;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('points-a-surveiller'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Picto(Icons.visibility_rounded, couleur: AppColors.vigilanceOrange, taille: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Points à surveiller', style: Theme.of(context).textTheme.titleMedium),
                      Text(
                        '${points.length} endroit${points.length > 1 ? 's' : ''} qui risque${points.length > 1 ? 'nt' : ''} de déborder',
                        style: const TextStyle(fontSize: 13, color: AppColors.texteSecondaire),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final (i, p) in points.indexed)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.push('/ouvrage/${p.ouvrage.id}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: AppColors.vigilanceOrange,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${p.ouvrage.type} · ${p.ouvrage.nom}',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            for (final c in p.criteres)
                              Text('• $c', style: const TextStyle(fontSize: 12, color: AppColors.texteSecondaire)),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.texteSecondaire),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 10),
            const Source('Calcul FloodCi à partir des signalements : information, pas une alerte officielle.'),
          ],
        ),
      ),
    );
  }
}

class _CartePluie extends StatelessWidget {
  const _CartePluie({required this.prevision});
  final PrevisionPluie prevision;

  // Échelle volontairement simple : trois mots plutôt qu'un chiffre seul.
  static (String, int) _intensite(double mm) => mm < 20
      ? ('Faible', 1)
      : mm < 50
      ? ('Modérée', 2)
      : ('Forte', 3);

  @override
  Widget build(BuildContext context) {
    final (mot, _) = _intensite(prevision.cumul48hMm);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('carte-pluie'),
        onTap: () => context.push('/pluie'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Picto(Icons.water_drop_rounded, couleur: AppColors.donnee, taille: 44),
                  const SizedBox(width: 12),
                  // Le titre, puis la valeur en dessous : jamais coupée en deux lignes.
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Pluie (2 jours)', style: TextStyle(fontSize: 14, color: AppColors.texteSecondaire)),
                        Text(
                          '$mot · ${prevision.cumul48hMm.round()} mm',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.donnee),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.texteSecondaire),
                ],
              ),
              const SizedBox(height: 10),
              Source('$mentionNonOfficielle · ${prevision.source} · ${formatDate(prevision.dateMaj)}'),
            ],
          ),
        ),
      ),
    );
  }
}

/// Accès rapides de l'accueil : trouver un abri, signaler, poser une question.
/// Une icône et un mot chacun, pour être compris même par qui lit peu.
class _AccesRapides extends StatelessWidget {
  const _AccesRapides();

  @override
  Widget build(BuildContext context) {
    // Trois tuiles de même hauteur, quelle que soit la longueur du libellé.
    return IntrinsicHeight(
      child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _Acces(
            cle: 'ouvrir-abris',
            icone: Icons.night_shelter_rounded,
            couleur: AppColors.calme,
            fond: AppColors.calmeClair,
            libelle: 'Trouver un abri',
            onTap: () => context.push('/abris'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Acces(
            cle: 'ouvrir-signaler',
            icone: Icons.campaign_rounded,
            couleur: AppColors.primaire,
            fond: AppColors.primaireClair,
            libelle: 'Signaler',
            onTap: () => context.go('/contribuer'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Acces(
            cle: 'ouvrir-assistant',
            icone: Icons.forum_rounded,
            couleur: AppColors.donneeTexte,
            fond: AppColors.donneeClair,
            libelle: 'Une question ?',
            onTap: () => context.push('/assistant'),
          ),
        ),
      ],
      ),
    );
  }
}

class _Acces extends StatelessWidget {
  const _Acces({
    required this.cle,
    required this.icone,
    required this.couleur,
    required this.fond,
    required this.libelle,
    required this.onTap,
  });
  final String cle;
  final IconData icone;
  final Color couleur;
  final Color fond;
  final String libelle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: Key(cle),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 96),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: fond, shape: BoxShape.circle),
                  child: Icon(icone, color: couleur, size: 24),
                ),
                const SizedBox(height: 8),
                Text(
                  libelle,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
