import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connexion_firebase.dart';
import 'models.dart';

/// Vigilances SODEXAM relayées par l'administrateur (contrat §2.3, GE03).
/// Lues dans Firestore : la collection est publique, aucun compte n'est requis.

/// Document `vigilances/{id}` → Vigilance ; null s'il est incomplet (jamais
/// d'affichage sans référence de bulletin, RM01).
Vigilance? vigilanceDepuisFirestore(Map<String, Object?> d) {
  DateTime? date(Object? v) => v is Timestamp ? v.toDate() : null;
  final niveau = NiveauVigilance.values.where((n) => n.name == d['niveau']).firstOrNull;
  final reference = d['reference_bulletin'];
  final debut = date(d['debut']);
  final fin = date(d['fin']);
  final zones = d['zones'];
  if (niveau == null || reference is! String || reference.trim().isEmpty || debut == null || fin == null || zones is! List) {
    return null;
  }
  return Vigilance(
    niveau: niveau,
    phenomene: (d['phenomene'] as String?)?.trim().isNotEmpty == true ? d['phenomene']! as String : 'Fortes pluies',
    zones: zones.whereType<String>().toList(),
    referenceBulletin: reference.trim(),
    debut: debut,
    fin: fin,
    // publiee_le est l'heure du serveur : un instant vide juste après l'écriture.
    publieeLe: date(d['publiee_le']) ?? debut,
  );
}

/// La vigilance à montrer : en cours, sur une commune suivie, la plus grave
/// (puis la plus récente). null s'il n'y en a aucune.
Vigilance? vigilanceApplicable(Iterable<Vigilance> vigilances, Set<String> communes, DateTime maintenant) {
  final candidates = vigilances
      .where((v) => !maintenant.isBefore(v.debut) && maintenant.isBefore(v.fin))
      .where((v) => v.zones.any(communes.contains))
      .toList()
    ..sort((a, b) {
      final parNiveau = b.niveau.index.compareTo(a.niveau.index);
      return parNiveau != 0 ? parNiveau : b.publieeLe.compareTo(a.publieeLe);
    });
  return candidates.firstOrNull;
}

/// D'où viennent les vigilances publiées : Firestore en vrai, rien dans les tests.
abstract class SourceVigilances {
  Stream<List<Vigilance>> ecouter();
}

class SourceVigilancesFirebase implements SourceVigilances {
  @override
  Stream<List<Vigilance>> ecouter() async* {
    final demarrage = demarrageFirebase;
    if (demarrage == null || await demarrage == EtatFirebase.nonDemarre) return;
    // Seules les vigilances pas encore terminées : l'historique reste au tableau de bord.
    yield* FirebaseFirestore.instance
        .collection('vigilances')
        .where('fin', isGreaterThan: Timestamp.now())
        .snapshots()
        .map((snap) => [for (final d in snap.docs) ?vigilanceDepuisFirestore(d.data())]);
  }
}

final sourceVigilancesProvider = Provider<SourceVigilances?>((ref) => SourceVigilancesFirebase());

/// Vigilances publiées et pas encore terminées (vide sans Firebase).
final vigilancesPublieesProvider = StreamProvider<List<Vigilance>>((ref) {
  final source = ref.watch(sourceVigilancesProvider);
  return source == null ? Stream.value(const []) : source.ecouter();
});
