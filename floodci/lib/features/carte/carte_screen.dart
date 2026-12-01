import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/bandeaux.dart';
import '../../core/widgets/composants.dart';
import '../../data/capteurs.dart';
import '../../data/demo_data.dart';
import '../../data/models.dart';
import '../contribuer/widgets/saisie.dart';

/// Carte (PR01, PR02, PR04, GE14). Chaque objet touché montre sa source,
/// sa date et sa précision (critère T01).
class CarteScreen extends ConsumerStatefulWidget {
  const CarteScreen({super.key});

  @override
  ConsumerState<CarteScreen> createState() => _CarteScreenState();
}

const _couleurZone = Color(0xFF7B1FA2);
const _couleurRepere = AppColors.primaire;
const _couleurEpisode = AppColors.vigilanceRouge;

class _CarteScreenState extends ConsumerState<CarteScreen> {
  static const _couches = ['Caniveaux', 'Capteurs', 'Zones à risque', 'Marques de crue', 'Inondations passées', 'Abris'];
  final _actives = <String>{'Caniveaux', 'Capteurs', 'Zones à risque'};
  final _zoneTouchee = LayerHitNotifier<ZoneExposee>(null);

  @override
  void dispose() {
    _zoneTouchee.dispose();
    super.dispose();
  }

  static Color _couleur(EtatOuvrage e) => switch (e) {
        EtatOuvrage.bon => AppColors.ouvrageBon,
        EtatOuvrage.bouche => AppColors.ouvrageBouche,
        EtatOuvrage.cure => AppColors.ouvrageCure,
      };

  static LatLng _centre(List<LatLng> pts) => LatLng(
        pts.map((p) => p.latitude).reduce((a, b) => a + b) / pts.length,
        pts.map((p) => p.longitude).reduce((a, b) => a + b) / pts.length,
      );

  Marker _point(LatLng p, Color couleur, IconData icone, String bulle, VoidCallback onTap,
          {Key? key, double taille = 40, Alignment? alignement}) =>
      Marker(
        point: p,
        width: taille,
        height: taille,
        alignment: alignement,
        child: GestureDetector(
          key: key,
          onTap: onTap,
          child: Tooltip(
            message: bulle,
            child: CircleAvatar(backgroundColor: couleur, child: Icon(icone, color: Colors.white, size: taille / 2)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final ouvrages = ref.watch(ouvragesProvider);
    final abris = ref.watch(abrisProvider);
    final zones = ref.watch(zonesExposeesProvider);
    final reperes = ref.watch(reperesCrueProvider);
    final episodes = ref.watch(episodesHistoriquesProvider);
    final zone = ref.watch(zoneSuivieProvider);
    final capteurs = ref.watch(capteursProvider);
    // Même en-tête que les autres onglets : on sait toujours où l'on est.
    return Column(
      children: [
        EnTeteEcran(titre: zone.libelle, rubrique: 'Carte', icone: Icons.map_rounded, marge: false),
        Expanded(
          child: Stack(
      children: [
        FlutterMap(
          key: ValueKey(zone.id),
          options: MapOptions(initialCenter: zone.centre, initialZoom: 15),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'ci.esatic.floodci',
            ),
            if (_actives.contains('Zones à risque')) ...[
              // Toute la surface de la zone se touche, pas seulement son icône
              // (qu'un caniveau peut recouvrir).
              GestureDetector(
                onTap: () {
                  final z = _zoneTouchee.value?.hitValues.firstOrNull;
                  if (z != null) {
                    _fiche(context, z.nom, Icons.warning_amber_rounded, _couleurZone, [('Type', z.type)], z.source,
                        z.date, z.precision);
                  }
                },
                child: PolygonLayer<ZoneExposee>(
                  hitNotifier: _zoneTouchee,
                  polygons: [
                    for (final z in zones)
                      Polygon(
                        points: z.contour,
                        hitValue: z,
                        color: _couleurZone.withValues(alpha: 0.18),
                        borderColor: _couleurZone,
                        borderStrokeWidth: 2,
                      ),
                  ],
                ),
              ),
              MarkerLayer(markers: [
                for (final z in zones)
                  _point(_centre(z.contour), _couleurZone, Icons.warning_amber_rounded, '${z.type} · ${z.nom}',
                      () => _fiche(context, z.nom, Icons.warning_amber_rounded, _couleurZone, [('Type', z.type)],
                          z.source, z.date, z.precision),
                      key: Key('zone-${z.id}')),
              ]),
            ],
            if (_actives.contains('Inondations passées'))
              MarkerLayer(markers: [
                for (final e in episodes)
                  _point(e.position, _couleurEpisode, Icons.history_rounded, e.titre,
                      () => _fiche(context, e.titre, Icons.history_rounded, _couleurEpisode, [('Bilan', e.bilan)],
                          e.source, e.date, e.precision)),
              ]),
            if (_actives.contains('Marques de crue'))
              MarkerLayer(markers: [
                for (final r in reperes)
                  _point(r.position, _couleurRepere, Icons.straighten_rounded, 'Eau jusqu\'à : ${libelleHauteur(r.hauteur)}',
                      () => _fiche(context, 'Marque de crue', Icons.straighten_rounded, _couleurRepere,
                          [('Hauteur', libelleHauteur(r.hauteur)), ('Fiabilité', r.fiabilite)], r.source, r.date,
                          'Hauteur estimée (silhouette)')),
              ]),
            if (_actives.contains('Caniveaux'))
              MarkerLayer(markers: [
                for (final o in ouvrages)
                  _point(o.position, _couleur(o.etat), Icons.water, '${o.type} · ${o.etat.name}',
                      () => context.push('/ouvrage/${o.id}')),
              ]),
            if (_actives.contains('Capteurs'))
              MarkerLayer(markers: [
                for (final c in capteurs)
                  _point(c.position, couleurNiveauEau(c.niveau), Icons.sensors_rounded,
                      'Capteur · ${libelleNiveauEau(c.niveau)}', () => _ficheCapteur(context, c),
                      // Posé dans un caniveau : décalé en haut à droite pour ne pas le cacher.
                      key: Key('capteur-${c.id}'), taille: 32, alignement: Alignment.topRight),
              ]),
            if (_actives.contains('Abris'))
              MarkerLayer(markers: [
                for (final a in abris)
                  _point(
                    a.position,
                    a.ouvert ? (a.plein ? AppColors.vigilanceOrange : AppColors.calme) : AppColors.texteSecondaire,
                    Icons.night_shelter_rounded,
                    '${a.nom} · ${a.ouvert ? (a.plein ? 'plein' : 'ouvert') : 'fermé'}',
                    () => context.push('/abris'),
                  ),
              ]),
            const RichAttributionWidget(attributions: [TextSourceAttribution('© OpenStreetMap')]),
          ],
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final c in _couches)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(c),
                      selected: _actives.contains(c),
                      backgroundColor: Colors.white,
                      onSelected: (v) => setState(() => v ? _actives.add(c) : _actives.remove(c)),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Positioned(left: 12, bottom: 12, child: _Legende(actives: _actives)),
      ],
          ),
        ),
      ],
    );
  }
}

Color couleurNiveauEau(NiveauEau n) => switch (n) {
      NiveauEau.normal => AppColors.calme,
      NiveauEau.alerte => AppColors.vigilanceOrange,
      NiveauEau.critique => AppColors.urgence,
      NiveauEau.inconnu => AppColors.texteSecondaire,
    };

String libelleNiveauEau(NiveauEau n) => switch (n) {
      NiveauEau.normal => 'eau basse',
      NiveauEau.alerte => 'eau haute',
      NiveauEau.critique => 'déborde',
      NiveauEau.inconnu => 'sans nouvelles',
    };

/// Fiche d'un capteur : niveau d'eau, seuils, et toujours « simulé » si c'est le cas (RM16).
void _ficheCapteur(BuildContext context, CapteurNiveau c) {
  final details = <(String, String)>[
    ('Eau', c.niveau == NiveauEau.inconnu ? 'inconnue' : '${c.hauteurCm} cm · ${libelleNiveauEau(c.niveau)}'),
    ('Seuils', 'alerte ${c.seuilAlerteCm} cm · débordement ${c.seuilCritiqueCm} cm'),
    if (c.statut == 'muet') ('État', 'Aucune nouvelle du capteur depuis un moment'),
    if (c.statut == 'hors_service') ('État', 'Hors service'),
  ];
  _fiche(
    context,
    c.simule ? 'Capteur de niveau d\'eau (simulé)' : 'Capteur de niveau d\'eau',
    Icons.sensors_rounded,
    couleurNiveauEau(c.niveau),
    details,
    'capteur FloodCi ${c.id}${c.simule ? ' · données simulées' : ''}',
    c.derniereMesure ?? DateTime.now(),
    'Mesure toutes les 15 minutes',
  );
}

/// Fiche d'un objet de la carte : jamais sans source, date et précision.
void _fiche(BuildContext context, String titre, IconData icone, Color couleur, List<(String, String)> details,
    String source, DateTime date, String precision) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Picto(icone, couleur: couleur, taille: 44),
              const SizedBox(width: 12),
              Expanded(child: Text(titre, style: Theme.of(sheet).textTheme.titleLarge)),
            ]),
            const SizedBox(height: 12),
            for (final (l, v) in [...details, ('Date', formatDate(date).split(' à ').first), ('Précision', precision)])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  SizedBox(width: 90, child: Text(l, style: const TextStyle(color: AppColors.texteSecondaire))),
                  Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w700))),
                ]),
              ),
            const SizedBox(height: 8),
            Source('Source : $source', key: const Key('source-objet')),
          ],
        ),
      ),
    ),
  );
}

/// Légende repliable : fermée, elle laisse la carte visible ; un toucher l'ouvre.
class _Legende extends StatefulWidget {
  const _Legende({required this.actives});
  final Set<String> actives;

  @override
  State<_Legende> createState() => _LegendeState();
}

class _LegendeState extends State<_Legende> {
  bool _ouverte = false;

  @override
  Widget build(BuildContext context) {
    final actives = widget.actives;
    if (!_ouverte) {
      return ActionChip(
        key: const Key('ouvrir-legende'),
        avatar: const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.primaire),
        label: const Text('Légende', style: TextStyle(fontWeight: FontWeight.w700)),
        backgroundColor: Colors.white,
        elevation: 2,
        shape: const StadiumBorder(),
        onPressed: () => setState(() => _ouverte = true),
      );
    }
    Widget ligne(Color c, String t) => Row(children: [
          CircleAvatar(radius: 6, backgroundColor: c),
          const SizedBox(width: 6),
          Text(t, style: const TextStyle(fontSize: 12)),
        ]);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (actives.contains('Caniveaux')) ...[
              const Text('Caniveaux', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ligne(AppColors.ouvrageBouche, 'Bouché'),
              ligne(AppColors.ouvrageBon, 'En bon état'),
              ligne(AppColors.ouvrageCure, 'Nettoyé récemment'),
              const SizedBox(height: 4),
            ],
            if (actives.contains('Capteurs')) ...[
              const Text('Capteurs', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ligne(AppColors.calme, 'Eau basse'),
              ligne(AppColors.vigilanceOrange, 'Eau haute'),
              ligne(AppColors.urgence, 'Déborde'),
              const SizedBox(height: 4),
            ],
            if (actives.contains('Zones à risque')) ligne(_couleurZone, 'Zone à risque'),
            if (actives.contains('Marques de crue')) ligne(_couleurRepere, 'Marque de crue'),
            if (actives.contains('Inondations passées')) ligne(_couleurEpisode, 'Inondation passée'),
            const SizedBox(height: 4),
            const Text('Touchez un point pour en savoir plus',
                style: TextStyle(fontSize: 11, color: AppColors.texteSecondaire)),
            TextButton(
              onPressed: () => setState(() => _ouverte = false),
              child: const Text('Fermer la légende'),
            ),
          ],
        ),
      ),
    );
  }
}
