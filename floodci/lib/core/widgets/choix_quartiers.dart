import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../data/demo_data.dart';
import '../../data/models.dart';
import '../position.dart';
import '../theme/app_colors.dart';

/// Ramène un texte à sa forme simple pour la recherche : « Attécoubé » et
/// « attecoube » se retrouvent.
String simplifier(String s) {
  const accents = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'î': 'i', 'ï': 'i', //
    'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', '-': ' ', "'": ' ',
  };
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    b.write(accents[c] ?? c);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Quartiers dont le nom ou la commune contient la recherche.
List<Zone> chercherQuartiers(List<Zone> zones, String recherche) {
  final q = simplifier(recherche);
  if (q.isEmpty) return const [];
  return zones.where((z) => simplifier('${z.nom} ${z.commune}').contains(q)).toList();
}

/// Choix de 1 à 3 quartiers parmi ceux d'Abidjan (TR03), de trois façons :
/// la recherche par nom, « Me localiser » (facultatif) ou un toucher sur la
/// carte ; et la liste des communes à déplier. Une fois 3 quartiers choisis,
/// les autres sont grisés ; on ne peut pas retirer le dernier.
class ChoixQuartiers extends ConsumerStatefulWidget {
  const ChoixQuartiers({super.key, required this.choisis, required this.onChange});
  final List<String> choisis;
  final ValueChanged<List<String>> onChange;

  @override
  ConsumerState<ChoixQuartiers> createState() => _ChoixQuartiersState();
}

class _ChoixQuartiersState extends ConsumerState<ChoixQuartiers> {
  final _champ = TextEditingController();
  String _recherche = '';
  bool _localisation = false;
  String? _messageLocalisation;

  List<String> get _choisis => widget.choisis;
  bool get _complet => _choisis.length >= maxZonesSuivies;

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  bool _modifiable(Zone z) {
    if (_choisis.contains(z.id)) return _choisis.length > 1; // au moins un quartier
    return !_complet;
  }

  void _basculer(Zone z) {
    if (!_modifiable(z)) return;
    widget.onChange(_choisis.contains(z.id) ? ([..._choisis]..remove(z.id)) : [..._choisis, z.id]);
  }

  /// Facultatif (TR03) : propose le quartier le plus proche, sans l'imposer.
  /// La position ne sort pas du téléphone.
  Future<void> _meLocaliser(List<Zone> zones) async {
    setState(() {
      _localisation = true;
      _messageLocalisation = null;
    });
    try {
      final zone = zoneLaPlusProche(await maPosition(), zones);
      if (!mounted) return;
      final deja = _choisis.contains(zone.id);
      final ajoute = !deja && !_complet;
      if (ajoute) widget.onChange([..._choisis, zone.id]);
      setState(() => _messageLocalisation = deja || ajoute
          ? 'Vous êtes à ${zone.libelle}${ajoute ? ' : ajouté à vos quartiers' : ''}.'
          : 'Vous êtes à ${zone.libelle}. Retirez un quartier pour l\'ajouter.');
    } on PositionIndisponible {
      if (mounted) setState(() => _messageLocalisation = 'Position introuvable. Cherchez votre quartier par son nom.');
    } finally {
      if (mounted) setState(() => _localisation = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final zones = ref.watch(zonesDisponiblesProvider);
    final parId = {for (final z in zones) z.id: z};
    final choisies = [for (final id in _choisis) ?parId[id]];
    final trouves = chercherQuartiers(zones, _recherche);
    final communes = <String, List<Zone>>{};
    for (final z in zones) {
      communes.putIfAbsent(z.commune, () => []).add(z);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Recherche par nom
        TextField(
          key: const Key('recherche-quartier'),
          controller: _champ,
          onChanged: (v) => setState(() => _recherche = v),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Tapez un quartier : Niangon, Angré…',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _recherche.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Effacer',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() {
                      _champ.clear();
                      _recherche = '';
                    }),
                  ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 10),

        // 2. Me localiser (facultatif)
        Material(
          color: AppColors.primaireClair,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: const Key('me-localiser'),
            borderRadius: BorderRadius.circular(16),
            onTap: _localisation ? null : () => _meLocaliser(zones),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  _localisation
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.my_location_rounded, color: AppColors.primaire),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _localisation ? 'Recherche de votre position…' : (_messageLocalisation ?? 'Me localiser'),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primaireFonce),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 4, left: 4),
          child: Text('Facultatif. Votre position sert seulement à trouver le quartier ; elle n\'est pas envoyée.',
              style: TextStyle(fontSize: 11, color: AppColors.texteSecondaire)),
        ),
        const SizedBox(height: 12),

        // 3. Carte : toucher un point choisit le quartier
        _CarteQuartiers(zones: zones, choisis: _choisis, onToucher: _basculer),
        const SizedBox(height: 14),

        // Quartiers choisis, toujours visibles
        Row(
          children: [
            Expanded(child: Text('Vos quartiers', style: Theme.of(context).textTheme.titleMedium)),
            Text('${_choisis.length} sur $maxZonesSuivies',
                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaire)),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final z in choisies) _Puce(zone: z, choisi: true, active: _modifiable(z), onTap: () => _basculer(z), cle: 'choisi')],
        ),
        const SizedBox(height: 6),
        Text(
          _complet
              ? '3 quartiers au plus : retirez-en un pour en choisir un autre.'
              : 'Jusqu\'à 3 quartiers : chez vous, au travail, chez un proche…',
          style: const TextStyle(fontSize: 12, color: AppColors.texteSecondaire),
        ),
        const SizedBox(height: 14),

        // Résultats de la recherche, ou toutes les communes à déplier
        if (_recherche.trim().isNotEmpty) ...[
          Text(
            trouves.isEmpty ? 'Aucun quartier ne correspond.' : '${trouves.length} quartier${trouves.length > 1 ? 's' : ''}',
            style: const TextStyle(fontSize: 12, color: AppColors.texteSecondaire),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final z in trouves.take(40))
                _Puce(zone: z, choisi: _choisis.contains(z.id), active: _modifiable(z), onTap: () => _basculer(z), avecCommune: true),
            ],
          ),
        ] else ...[
          Text('Toutes les communes', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final e in communes.entries)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                key: PageStorageKey('commune-${e.key}'),
                shape: const Border(),
                leading: const Icon(Icons.location_city_rounded, color: AppColors.primaire),
                title: Text(e.key, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                subtitle: Text(_resumeCommune(e.value)),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final z in e.value)
                          _Puce(zone: z, choisi: _choisis.contains(z.id), active: _modifiable(z), onTap: () => _basculer(z)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  String _resumeCommune(List<Zone> zones) {
    final n = zones.where((z) => _choisis.contains(z.id)).length;
    return '${zones.length} quartier${zones.length > 1 ? 's' : ''}${n > 0 ? ' · $n choisi${n > 1 ? 's' : ''}' : ''}';
  }
}

/// Un quartier à toucher : bleu plein quand il est choisi.
class _Puce extends StatelessWidget {
  const _Puce({
    required this.zone,
    required this.choisi,
    required this.active,
    required this.onTap,
    this.avecCommune = false,
    this.cle = 'quartier',
  });
  final Zone zone;
  final bool choisi;
  final bool active;
  final VoidCallback onTap;
  final bool avecCommune;
  final String cle;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      key: Key('$cle-${zone.id}'),
      selected: choisi,
      showCheckmark: true,
      checkmarkColor: Colors.white,
      selectedColor: AppColors.primaire,
      backgroundColor: Colors.white,
      side: BorderSide(color: choisi ? AppColors.primaire : AppColors.bordure),
      shape: const StadiumBorder(),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      label: Text(
        avecCommune ? '${zone.nom} · ${zone.commune}' : zone.nom,
        style: TextStyle(
          fontSize: 14,
          fontWeight: choisi ? FontWeight.w700 : FontWeight.w500,
          color: choisi ? Colors.white : (active ? AppColors.texte : AppColors.texteSecondaire),
        ),
      ),
      onSelected: active ? (_) => onTap() : null,
    );
  }
}

/// Petite carte d'Abidjan : un point par quartier, les quartiers choisis en
/// grand. Toucher un point le choisit (ou le retire).
class _CarteQuartiers extends StatelessWidget {
  const _CarteQuartiers({required this.zones, required this.choisis, required this.onToucher});
  final List<Zone> zones;
  final List<String> choisis;
  final ValueChanged<Zone> onToucher;

  @override
  Widget build(BuildContext context) {
    final centre = zones.where((z) => choisis.contains(z.id)).map((z) => z.centre).firstOrNull ??
        const LatLng(5.345, -4.02);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 190,
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: centre,
                initialZoom: 12,
                minZoom: 10,
                maxZoom: 16,
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'ci.esatic.floodci',
                ),
                MarkerLayer(
                  markers: [
                    for (final z in zones)
                      Marker(
                        point: z.centre,
                        width: choisis.contains(z.id) ? 30 : 18,
                        height: choisis.contains(z.id) ? 30 : 18,
                        child: GestureDetector(
                          onTap: () => onToucher(z),
                          child: Tooltip(
                            message: z.libelle,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: choisis.contains(z.id) ? AppColors.primaire : Colors.white,
                                border: Border.all(color: AppColors.primaire, width: choisis.contains(z.id) ? 3 : 2),
                              ),
                              child: choisis.contains(z.id)
                                  ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                                  : null,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            Positioned(
              left: 8,
              top: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: const Text('Touchez votre quartier sur la carte',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaireFonce)),
              ),
            ),
            const Positioned(
              right: 6,
              bottom: 4,
              child: Text('© OpenStreetMap', style: TextStyle(fontSize: 10, color: AppColors.texteSecondaire)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Feuille « Mes quartiers » ouverte depuis l'accueil : presque tout l'écran,
/// pour chercher et parcourir confortablement.
Future<void> ouvrirMesQuartiers(
  BuildContext context, {
  required List<String> actuels,
  required ValueChanged<List<String>> onValider,
}) =>
    showModalBottomSheet<void>(
      context: context,
      // Au-dessus de la coque à onglets : sinon le bouton Urgence masque la liste.
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.fond,
      builder: (sheet) {
        var choisis = [...actuels];
        return StatefulBuilder(
          builder: (context, setState) => SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.9,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Text('Mes quartiers', style: Theme.of(context).textTheme.headlineSmall),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [ChoixQuartiers(choisis: choisis, onChange: (v) => setState(() => choisis = v))],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: FilledButton(
                      key: const Key('valider-quartiers'),
                      onPressed: () {
                        onValider(choisis);
                        Navigator.pop(sheet);
                      },
                      child: Text('Valider mes ${choisis.length} quartier${choisis.length > 1 ? 's' : ''}'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
