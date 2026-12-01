import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/bandeaux.dart';
import '../../core/widgets/composants.dart';
import '../../data/capteurs.dart';
import '../../data/demo_data.dart';
import '../../data/models.dart';
import '../pluie/pluie_screen.dart' show mentionNonOfficielle;
import 'niveaux.dart';

/// Vigilance météo (GE03, GE01, GE07). Lecture de haut en bas :
/// 1. le bulletin du jour (niveau, période, communes, référence) ;
/// 2. ce qu'il faut faire à ce niveau ;
/// 3. la pluie prévue (prévision de modèle, jamais présentée comme officielle) ;
/// 4. le risque d'inondation près de chez vous (points à surveiller, informations) ;
/// 5. l'échelle des 4 niveaux, pour apprendre à les reconnaître.
/// Aucune donnée n'est inventée : tout vient des mêmes sources que l'accueil.
class VigilanceScreen extends ConsumerWidget {
  const VigilanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vigilance = ref.watch(vigilanceProvider);
    final actuel = InfoNiveau.de(vigilance?.niveau ?? NiveauVigilance.verte);
    final prevision = ref.watch(previsionProvider);
    final points = ref.watch(pointsASurveillerProvider);
    final informations = ref.watch(informationsQuartierProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Vigilance météo')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          _Bulletin(info: actuel, vigilance: vigilance),
          const SizedBox(height: 12),
          _QueFaire(info: actuel),
          const SizedBox(height: 20),
          const _Titre('Pluie prévue', 'Prévision de modèle, à lire avec le bulletin SODEXAM.'),
          _Pluie(prevision: prevision),
          if (points.isNotEmpty || informations.isNotEmpty) ...[
            const SizedBox(height: 20),
            const _Titre('Risque d\'inondation près de vous', null),
            _RisqueLocal(points: points, informations: informations),
          ],
          const SizedBox(height: 20),
          const _Titre('Les 4 niveaux', 'Du plus faible au plus grave.'),
          _Echelle(actuel: actuel.niveau),
          const SizedBox(height: 10),
          const Source('Textes des niveaux provisoires, à aligner sur les bulletins SODEXAM.'),
        ],
      ),
    );
  }
}

/// Titre de section : une ligne forte, une ligne d'explication facultative.
class _Titre extends StatelessWidget {
  const _Titre(this.titre, this.aide);
  final String titre;
  final String? aide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titre, style: Theme.of(context).textTheme.titleMedium),
          if (aide != null) Text(aide!, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// 1. Le bulletin du jour. Blanc, avec un bandeau de la couleur du niveau à
/// gauche et la jauge de crue à droite : le niveau se lit avant le texte.
class _Bulletin extends StatelessWidget {
  const _Bulletin({required this.info, required this.vigilance});
  final InfoNiveau info;
  final Vigilance? vigilance;

  @override
  Widget build(BuildContext context) {
    final v = vigilance;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 6, color: info.couleur),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _Pastille(info: info, libelle: v == null ? 'Aujourd\'hui' : 'Bulletin en cours'),
                              const SizedBox(height: 8),
                              Text(
                                v == null ? 'Aucune vigilance' : 'Vigilance ${info.nom.toLowerCase()}',
                                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: info.texte, height: 1.1),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                v == null
                                    ? 'La SODEXAM n\'a publié aucune vigilance pour vos communes.'
                                    : '${v.phenomene} : ${info.devise.toLowerCase()}.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _JaugeSurBlanc(info: info),
                      ],
                    ),
                    if (v != null) ...[
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 10),
                      _Ligne(Icons.schedule_rounded, 'Période', 'Du ${formatDate(v.debut)} au ${formatDate(v.fin)}'),
                      _LigneZones(zones: v.zones, info: info),
                      _Ligne(Icons.description_outlined, 'Bulletin', v.referenceBulletin),
                      _Ligne(Icons.update_rounded, 'Relayé par FloodCi', formatDate(v.publieeLe)),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Icône et nom du niveau dans une pastille teintée : couleur, icône et mot,
/// jamais la couleur seule.
class _Pastille extends StatelessWidget {
  const _Pastille({required this.info, required this.libelle});
  final InfoNiveau info;
  final String libelle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 3, 10, 3),
      decoration: BoxDecoration(color: info.clair, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(info.icone, size: 16, color: info.texte),
          const SizedBox(width: 4),
          Flexible(
            child: Text(libelle,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: info.texte)),
          ),
        ],
      ),
    );
  }
}

/// La jauge de crue, posée sur une surface sombre pour ressortir sur le blanc.
class _JaugeSurBlanc extends StatelessWidget {
  const _JaugeSurBlanc({required this.info});
  final InfoNiveau info;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: AppColors.nuit, borderRadius: BorderRadius.circular(12)),
      child: JaugeCrue(cran: info.niveau.index + 1, couleur: info.couleur, hauteur: 76),
    );
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne(this.icone, this.libelle, this.valeur);
  final IconData icone;
  final String libelle;
  final String valeur;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 18, color: AppColors.texteSecondaire),
          const SizedBox(width: 10),
          SizedBox(width: 96, child: Text(libelle, style: Theme.of(context).textTheme.bodySmall)),
          Expanded(child: Text(valeur, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}

/// Les communes concernées, une pastille chacune : plus lisibles qu'une liste.
class _LigneZones extends StatelessWidget {
  const _LigneZones({required this.zones, required this.info});
  final List<String> zones;
  final InfoNiveau info;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.location_on_outlined, size: 18, color: AppColors.texteSecondaire),
          const SizedBox(width: 10),
          SizedBox(width: 96, child: Text('Communes', style: Theme.of(context).textTheme.bodySmall)),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final z in zones)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      border: Border.all(color: info.couleur),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(z, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: info.texte)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 2. Ce qu'il faut faire au niveau du jour.
class _QueFaire extends StatelessWidget {
  const _QueFaire({required this.info});
  final InfoNiveau info;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: info.clair, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Que faire maintenant ?', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: info.texte)),
          const SizedBox(height: 6),
          for (final g in info.gestes)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_circle_outline_rounded, size: 18, color: info.texte),
                  const SizedBox(width: 8),
                  Expanded(child: Text(g, style: const TextStyle(fontSize: 14))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 3. Indicateurs de pluie, tirés de la prévision déjà affichée sur l'accueil
/// (aucun chiffre inventé : cumuls et pics calculés sur les mêmes valeurs).
class _Pluie extends StatelessWidget {
  const _Pluie({required this.prevision});
  final PrevisionPluie prevision;

  static String _mm(double v) => '${v.round()} mm';

  @override
  Widget build(BuildContext context) {
    final p = prevision;
    final h24 = p.horaireMm.take(24).fold<double>(0, (s, v) => s + v);
    var iPic = 0;
    for (var i = 1; i < p.horaireMm.length; i++) {
      if (p.horaireMm[i] > p.horaireMm[iPic]) iPic = i;
    }
    final heurePic = p.debut.add(Duration(hours: iPic));
    final semaine = p.quotidienMm.fold<double>(0, (s, v) => s + v);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('vigilance-pluie'),
        onTap: () => context.push('/pluie'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: _Mesure('24 h', _mm(h24))),
                  Expanded(child: _Mesure('48 h', _mm(p.cumul48hMm))),
                  Expanded(
                    child: _Mesure(
                      'Pic horaire',
                      p.horaireMm.isEmpty ? '—' : _mm(p.horaireMm[iPic]),
                      detail: p.horaireMm.isEmpty || p.horaireMm[iPic] == 0 ? null : 'vers ${heurePic.hour}h',
                    ),
                  ),
                  Expanded(child: _Mesure('7 jours', _mm(semaine))),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Source('$mentionNonOfficielle · ${p.source} · mis à jour le ${formatDate(p.dateMaj)}'),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.texteSecondaire),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Une mesure : la valeur en bleu (donnée météo), son libellé dessous.
class _Mesure extends StatelessWidget {
  const _Mesure(this.libelle, this.valeur, {this.detail});
  final String libelle;
  final String valeur;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(valeur,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.donneeTexte, height: 1.1)),
        const SizedBox(height: 2),
        Text(libelle, style: Theme.of(context).textTheme.bodySmall),
        if (detail != null) Text(detail!, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

/// 4. Le risque près de chez vous : points à surveiller (pendant une
/// vigilance) et informations publiées après un capteur (jamais une alerte
/// officielle, RM02).
class _RisqueLocal extends StatelessWidget {
  const _RisqueLocal({required this.points, required this.informations});
  final List<PointASurveiller> points;
  final List<InformationPubliee> informations;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final i in informations) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.sensors_rounded, size: 20, color: i.critique ? AppColors.vigilanceRougeTexte : AppColors.vigilanceOrangeTexte),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Information capteur', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                        Text(i.message, style: const TextStyle(fontSize: 13)),
                        Text(
                          'Publiée le ${formatDate(i.publieeLe)} · ce n\'est pas une vigilance SODEXAM${i.simulee ? ' · données simulées' : ''}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            if (points.isNotEmpty) ...[
              Row(
                children: [
                  const Icon(Icons.visibility_outlined, size: 20, color: AppColors.vigilanceOrangeTexte),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${points.length} caniveau${points.length > 1 ? 'x' : ''} à surveiller',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              for (final p in points.take(3))
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => context.push('/ouvrage/${p.ouvrage.id}'),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(30, 6, 0, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('${p.ouvrage.type} · ${p.ouvrage.nom}',
                              style: const TextStyle(fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.texteSecondaire),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              const Source('Calcul FloodCi à partir des signalements : information, pas une alerte officielle.'),
            ],
          ],
        ),
      ),
    );
  }
}

/// 5. L'échelle des 4 niveaux, compacte : une ligne par niveau, le niveau du
/// jour mis en avant. Toucher une ligne déplie ce qu'il faut faire.
class _Echelle extends StatelessWidget {
  const _Echelle({required this.actuel});
  final NiveauVigilance actuel;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, info) in InfoNiveau.tous.indexed) ...[
            if (i > 0) const Divider(),
            _NiveauLigne(info: info, actif: info.niveau == actuel),
          ],
        ],
      ),
    );
  }
}

class _NiveauLigne extends StatelessWidget {
  const _NiveauLigne({required this.info, required this.actif});
  final InfoNiveau info;
  final bool actif;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: Key('niveau-${info.niveau.name}'),
        initiallyExpanded: actif,
        backgroundColor: actif ? info.clair : null,
        collapsedBackgroundColor: actif ? info.clair : null,
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(54, 0, 14, 12),
        leading: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(color: info.couleur, shape: BoxShape.circle),
          child: Icon(info.icone, size: 18, color: info.niveau == NiveauVigilance.jaune ? AppColors.texte : Colors.white),
        ),
        // Wrap : le badge passe à la ligne plutôt que de déborder sur petit écran.
        title: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(info.nom, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: info.texte)),
            if (actif) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: info.couleur, borderRadius: BorderRadius.circular(99)),
                child: Text('Maintenant',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: info.niveau == NiveauVigilance.jaune ? AppColors.texte : Colors.white,
                    )),
              ),
            ],
          ],
        ),
        subtitle: Text(info.devise, style: Theme.of(context).textTheme.bodySmall),
        children: [
          Align(alignment: Alignment.centerLeft, child: Text(info.sens, style: const TextStyle(fontSize: 13))),
          const SizedBox(height: 4),
          for (final g in info.gestes)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_rounded, size: 16, color: info.texte),
                  const SizedBox(width: 6),
                  Expanded(child: Text(g, style: const TextStyle(fontSize: 13))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
