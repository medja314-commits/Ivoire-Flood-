import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/composants.dart';

/// Sources et licences (TR08, test T29) : d'où vient chaque donnée affichée,
/// sous quelle licence, et les attributions obligatoires (OSM, Copernicus,
/// CC BY). Textes à faire valider par le responsable données avant le rendu.
class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key});

  static const _sources = [
    _Src(
      icone: Icons.map_rounded,
      nom: 'OpenStreetMap',
      usage: 'Fond de carte, routes, cours d\'eau',
      attribution: '© les contributeurs d\'OpenStreetMap',
      licence: 'Open Database License (ODbL) 1.0',
      utilisee: true,
    ),
    _Src(
      icone: Icons.water_drop_rounded,
      nom: 'Open-Meteo',
      usage: 'Prévisions de pluie (prévision de modèle, non officielle)',
      attribution: 'Weather data by Open-Meteo.com',
      licence: 'CC BY 4.0, usage non commercial gratuit',
      utilisee: true,
    ),
    _Src(
      icone: Icons.campaign_rounded,
      nom: 'SODEXAM',
      usage: 'Vigilances officielles, relayées avec la référence du bulletin',
      attribution: 'Bulletins de vigilance de la SODEXAM',
      licence: 'Relais fidèle ; FloodCi n\'émet aucune vigilance',
      utilisee: true,
    ),
    _Src(
      icone: Icons.groups_rounded,
      nom: 'Habitants (FloodCi)',
      usage: 'État des caniveaux, marques de crue, signalements',
      attribution: 'Contributions anonymes, confirmées par d\'autres habitants',
      licence: 'Données de démonstration dans ce prototype',
      utilisee: true,
    ),
    _Src(
      icone: Icons.waves_rounded,
      nom: 'GloFAS (Copernicus)',
      usage: 'Débits prévus des cours d\'eau',
      attribution: 'Copernicus Emergency Management Service, via Open-Meteo',
      licence: 'CC BY 4.0',
      utilisee: false,
    ),
    _Src(
      icone: Icons.terrain_rounded,
      nom: 'Copernicus DEM GLO-30',
      usage: 'Relief, pour le diagnostic d\'exposition',
      attribution: 'Produit à partir de Copernicus WorldDEM-30 © DLR e.V. 2010-2014 et '
          '© Airbus Defence and Space GmbH 2014-2018, fourni dans le cadre de COPERNICUS '
          'par l\'Union européenne et l\'ESA',
      licence: 'Licence Copernicus DEM (usage libre, attribution obligatoire)',
      utilisee: false,
    ),
    _Src(
      icone: Icons.landscape_rounded,
      nom: 'FABDEM',
      usage: 'Relief sans bâtiments ni végétation',
      attribution: 'Hawker et al. (2022), University of Bristol',
      licence: 'CC BY-NC-SA 4.0 (non commercial)',
      utilisee: false,
    ),
    _Src(
      icone: Icons.border_all_rounded,
      nom: 'HDX (OCHA, CNTIG)',
      usage: 'Limites des communes et quartiers',
      attribution: 'Humanitarian Data Exchange',
      licence: 'Licence de la fiche HDX, à reporter',
      utilisee: false,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final utilisees = _sources.where((s) => s.utilisee);
    final prevues = _sources.where((s) => !s.utilisee);
    return Scaffold(
      appBar: AppBar(title: const Text('Sources et licences')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          const Text('D\'où viennent les informations affichées, et sous quelles conditions.',
              style: TextStyle(fontSize: 14, color: AppColors.texteSecondaire)),
          const SizedBox(height: 16),
          Text('Utilisées dans l\'application', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final s in utilisees) _CarteSource(s),
          const SizedBox(height: 16),
          Text('Prévues', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final s in prevues) _CarteSource(s),
          const SizedBox(height: 12),
          const Source('FloodCi ne prédit pas les inondations et n\'émet aucune alerte officielle.'),
        ],
      ),
    );
  }
}

class _Src {
  const _Src({
    required this.icone,
    required this.nom,
    required this.usage,
    required this.attribution,
    required this.licence,
    required this.utilisee,
  });
  final IconData icone;
  final String nom;
  final String usage;
  final String attribution;
  final String licence;
  final bool utilisee;
}

class _CarteSource extends StatelessWidget {
  const _CarteSource(this.s);
  final _Src s;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Picto(s.icone, taille: 40, couleur: s.utilisee ? AppColors.primaire : AppColors.texteSecondaire),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.nom, style: Theme.of(context).textTheme.titleMedium),
                  Text(s.usage, style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 6),
                  Text(s.attribution, style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                  Text('Licence : ${s.licence}',
                      style: const TextStyle(fontSize: 12, color: AppColors.texteSecondaire)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
