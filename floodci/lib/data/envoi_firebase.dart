import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'connexion_firebase.dart';
import 'contribution.dart';
import 'file_attente.dart';
import 'suivi_demandes.dart';

/// Les champs du document `signalements/{id}` (contrat §2.1), tels que les
/// règles Firestore les acceptent à la création. `recuLe` est l'heure du
/// serveur (FieldValue.serverTimestamp() en vrai).
Map<String, Object?> champsSignalement(Contribution c, {required String appareil, required Object recuLe}) {
  // Le formulaire garde tout en texte ; le contrat veut des nombres et des booléens.
  final details = <String, Object>{
    for (final e in c.donnees.entries)
      e.key: switch (e.key) {
        'nb_personnes' => int.tryParse(e.value) ?? 1,
        'personne_vulnerable' => e.value == 'oui' || e.value == 'true',
        _ => e.value,
      },
  };
  return {
    'id': c.id,
    'type': c.type.name,
    'details': details,
    'position': GeoPoint(c.latitude, c.longitude),
    'zone_id': (c.zoneId == null || c.zoneId!.isEmpty) ? 'inconnue' : c.zoneId,
    'cree_le': Timestamp.fromDate(c.creeLe),
    'recu_le': recuLe,
    'appareil': appareil,
    // Les photos attendent Firebase Storage (forfait Blaze) : pas encore envoyées.
    'photo': null,
    'statut': 'en_attente',
    'confirmations': 0,
  };
}

/// Envoi réel dans Firestore. Si Firebase n'est pas démarré (ordinateur de
/// bureau), l'envoi reste simulé comme avant.
class EnvoiFirebase implements ServiceEnvoi {
  EnvoiFirebase({ServiceEnvoi? secours}) : _secours = secours ?? EnvoiSimule();
  final ServiceEnvoi _secours;

  @override
  Future<void> envoyer(Contribution c) async {
    final uid = await uidAppareil();
    if (uid == null) {
      if (demarrageFirebase == null || await demarrageFirebase == EtatFirebase.nonDemarre) return _secours.envoyer(c);
      throw StateError('Session anonyme indisponible'); // on réessaiera
    }
    final ref = FirebaseFirestore.instance.collection('signalements').doc(c.id);
    // Déjà reçu (envoi répété après une coupure) : rien à refaire (GE09).
    // Les règles interdisent de réécrire un signalement : on vérifie d'abord.
    try {
      if ((await ref.get(const GetOptions(source: Source.server))).exists) return;
    } on FirebaseException catch (e) {
      // Document absent ou d'un autre appareil : la lecture est refusée, on tente la création.
      if (e.code != 'permission-denied') rethrow;
    }
    await ref.set(champsSignalement(c, appareil: uid, recuLe: FieldValue.serverTimestamp())).timeout(const Duration(seconds: 20));
  }
}

/// Écoute les demandes d'aide de cet appareil : statut, service et suivi
/// arrivent dans l'app dès que l'équipe ou le service les change (§2.9).
class SourceRetoursFirebase implements SourceRetours {
  @override
  Stream<Map<String, RetourDemande>> ecouter() async* {
    final String? uid;
    try {
      uid = await uidAppareil();
    } catch (_) {
      return;
    }
    if (uid == null) return;
    yield* FirebaseFirestore.instance
        .collection('signalements')
        .where('appareil', isEqualTo: uid)
        .snapshots()
        .map((snap) => {
              for (final d in snap.docs)
                if (d.data()['type'] == 'assistance')
                  d.id: RetourDemande(
                    statut: d.data()['statut'] as String? ?? 'en_attente',
                    service: d.data()['service'] as String?,
                    suivi: d.data()['suivi'] as String?,
                  ),
            });
  }
}
