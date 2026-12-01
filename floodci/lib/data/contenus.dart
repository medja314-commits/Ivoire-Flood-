import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import 'connexion_firebase.dart';
import 'models.dart';

/// Contenus modifiables sans nouvelle version de l'app (TR07, contrat §2.6) :
/// consignes et numéros d'urgence, écrits par l'administrateur depuis le
/// tableau de bord. Tant que la base n'en a pas, l'app garde ses textes intégrés.

/// D'où viennent les contenus : Firestore en vrai, rien dans les tests.
abstract class SourceContenus {
  Stream<List<Map<String, Object?>>> ecouter(String collection);
}

class SourceContenusFirebase implements SourceContenus {
  @override
  Stream<List<Map<String, Object?>>> ecouter(String collection) async* {
    final demarrage = demarrageFirebase;
    if (demarrage == null || await demarrage == EtatFirebase.nonDemarre) return;
    yield* FirebaseFirestore.instance
        .collection(collection)
        .snapshots()
        .map((snap) => [for (final d in snap.docs) {...d.data(), 'id': d.id}]);
  }
}

final sourceContenusProvider = Provider<SourceContenus?>((ref) => SourceContenusFirebase());

/// Documents d'une collection de contenus (vide tant que rien n'est reçu).
final contenusProvider = StreamProvider.family<List<Map<String, Object?>>, String>((ref, collection) {
  final source = ref.watch(sourceContenusProvider);
  return source == null ? const Stream.empty() : source.ecouter(collection);
});

/// Document `numeros_urgence/{id}` → NumeroUrgence ; null s'il est incomplet.
NumeroUrgence? numeroDepuisFirestore(Map<String, Object?> d) {
  final service = d['service'];
  final source = d['source'];
  if (service is! String || service.trim().isEmpty || source is! String) return null;
  final verifie = d['verifie_le'];
  return NumeroUrgence(
    service: service.trim(),
    numero: (d['numero'] as String? ?? '').trim(),
    source: source,
    verifieLe: verifie is Timestamp ? verifie.toDate() : null,
  );
}

/// Document `zones/{code}` → Zone de l'app ; null s'il est incomplet.
Zone? zoneDepuisFirestore(Map<String, Object?> d) {
  final code = d['code'] ?? d['id'];
  final nom = d['nom'];
  final commune = d['commune'];
  final centre = d['centre'];
  if (code is! String || nom is! String || commune is! String || centre is! GeoPoint) return null;
  return Zone(id: 'z-$code', nom: nom, commune: commune, centre: LatLng(centre.latitude, centre.longitude));
}

const _phases = {'avant': 'Avant', 'pendant': 'Pendant', 'apres': 'Après'};

/// Consignes de la base, rangées par phase (Avant, Pendant, Après) ; une
/// consigne sans source officielle n'est jamais affichée (PR07).
Map<String, List<FicheConseil>> fichesDepuisFirestore(List<Map<String, Object?>> docs) {
  final fiches = {for (final p in _phases.values) p: <FicheConseil>[]};
  final tries = [...docs]..sort((a, b) => '${a['id']}'.compareTo('${b['id']}'));
  for (final d in tries) {
    final phase = _phases[d['phase']];
    final titre = d['titre'];
    final texte = d['texte'];
    final source = d['source'];
    if (phase == null || titre is! String || texte is! String || source is! String || source.trim().isEmpty) continue;
    fiches[phase]!.add(FicheConseil(titre: titre, texte: texte));
  }
  return fiches;
}
