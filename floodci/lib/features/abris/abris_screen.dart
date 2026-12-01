import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/position.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/bandeaux.dart';
import '../../core/widgets/composants.dart';
import '../../data/demo_data.dart';
import '../../data/models.dart';

/// Abris ouverts d'abord, du plus proche au plus loin ; puis pleins, puis fermés.
List<Abri> trierAbris(List<Abri> abris, LatLng depuis) {
  int rang(Abri a) => !a.ouvert ? 2 : (a.plein ? 1 : 0);
  return [...abris]
    ..sort((a, b) {
      final r = rang(a).compareTo(rang(b));
      return r != 0 ? r : distanceM(depuis, a.position).compareTo(distanceM(depuis, b.position));
    });
}

/// Sites de mise à l'abri (GE14) : seulement les lieux désignés par une
/// autorité (RM08), avec statut, places et besoins tenus par le gestionnaire.
/// Les distances partent du centre du quartier suivi : pas besoin de GPS.
class AbrisScreen extends ConsumerStatefulWidget {
  const AbrisScreen({super.key});

  @override
  ConsumerState<AbrisScreen> createState() => _AbrisScreenState();
}

class _AbrisScreenState extends ConsumerState<AbrisScreen> {
  LatLng? _maPosition;
  bool _recherche = false;

  Future<void> _localiser() async {
    setState(() => _recherche = true);
    try {
      final p = await maPosition();
      setState(() => _maPosition = p);
    } on PositionIndisponible {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Position introuvable : distances depuis votre quartier.')));
      }
    } finally {
      if (mounted) setState(() => _recherche = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final zone = ref.watch(zoneSuivieProvider);
    final depuis = _maPosition ?? zone.centre;
    final abris = trierAbris(ref.watch(abrisProvider), depuis);
    final ouverts = abris.where((a) => a.ouvert && !a.plein).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Abris')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Text(
            ouverts == 0 ? 'Aucun abri ouvert avec de la place pour le moment.' : '$ouverts abri${ouverts > 1 ? 's' : ''} ouvert${ouverts > 1 ? 's' : ''} avec de la place.',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  _maPosition == null ? 'Distances depuis ${zone.nom}' : 'Distances depuis votre position',
                  style: const TextStyle(color: AppColors.texteSecondaire),
                ),
              ),
              if (_maPosition == null)
                TextButton.icon(
                  onPressed: _recherche ? null : _localiser,
                  icon: const Icon(Icons.my_location, size: 18),
                  label: Text(_recherche ? 'Recherche…' : 'Ma position'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final a in abris) _CarteAbri(abri: a, distance: distanceM(depuis, a.position)),
          const SizedBox(height: 8),
          const Source('Seuls les lieux désignés par une autorité sont présentés comme abris.'),
          const SizedBox(height: 4),
          const Source('Danger immédiat : appelez le 180.', couleur: AppColors.urgence),
        ],
      ),
    );
  }
}

class _CarteAbri extends StatelessWidget {
  const _CarteAbri({required this.abri, required this.distance});
  final Abri abri;
  final double distance;

  Future<void> _itineraire() async {
    final p = abri.position;
    final geo = Uri.parse('geo:${p.latitude},${p.longitude}?q=${p.latitude},${p.longitude}(${Uri.encodeComponent(abri.nom)})');
    final ok = await launchUrl(geo).catchError((_) => false);
    if (!ok) {
      await launchUrl(Uri.parse('https://www.openstreetmap.org/?mlat=${p.latitude}&mlon=${p.longitude}#map=18/${p.latitude}/${p.longitude}'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final (statut, couleur) = !abri.ouvert
        ? ('Fermé', AppColors.texteSecondaire)
        : abri.plein
            ? ('Plein', AppColors.vigilanceOrange)
            : ('Ouvert', AppColors.calme);
    final taux = abri.capacite == 0 ? 0.0 : (abri.occupation / abri.capacite).clamp(0.0, 1.0);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Picto(Icons.night_shelter_rounded, couleur: couleur, taille: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(abri.nom, style: Theme.of(context).textTheme.titleMedium),
                      Text(formatDistance(distance), style: const TextStyle(color: AppColors.texteSecondaire)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: couleur.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
                  child: Text(statut, style: TextStyle(color: couleur, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            if (abri.ouvert) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: taux,
                  minHeight: 10,
                  color: couleur,
                  backgroundColor: AppColors.bordure,
                ),
              ),
              const SizedBox(height: 4),
              Text('${abri.occupation} personnes sur ${abri.capacite} places', style: const TextStyle(fontSize: 13)),
              if (abri.besoins.isNotEmpty)
                Text('Besoins : ${abri.besoins.join(', ')}', style: const TextStyle(fontSize: 13)),
            ],
            const SizedBox(height: 8),
            Source('Désigné par : ${abri.designePar} · mis à jour le ${formatDate(abri.majLe)}'),
            if (abri.ouvert && !abri.plein) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _itineraire,
                icon: const Icon(Icons.directions_walk_rounded),
                label: const Text('Y aller'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
