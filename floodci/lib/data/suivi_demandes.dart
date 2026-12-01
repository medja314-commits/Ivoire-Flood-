import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'contrat.dart';
import 'envoi_firebase.dart';

/// Ce que le serveur renvoie sur une demande d'aide envoyée (contrat §2.9) :
/// la modération la vérifie, la transmet à un service, et ce service la suit.
/// Le danger immédiat ne passe jamais par ce circuit : l'habitant appelle le 180.
class RetourDemande {
  const RetourDemande({this.statut = 'en_attente', this.service, this.suivi});

  /// `statut_moderation` du contrat : en_attente, valide, rejete, fusionne.
  final String statut;

  /// Service qui a reçu la demande (gspm, onpc, mairie, samu, police).
  final String? service;

  /// transmis, pris_en_charge, resolu.
  final String? suivi;
}

/// Étape atteinte, de 0 (pas encore partie) à 4 (résolue).
enum EtapeDemande { enAttenteReseau, envoyee, verifiee, priseEnCharge, resolue, nonRetenue }

EtapeDemande etapeDemande({required bool envoyee, RetourDemande? retour}) {
  if (!envoyee) return EtapeDemande.enAttenteReseau;
  if (retour == null || retour.statut == 'en_attente') return EtapeDemande.envoyee;
  if (retour.statut == 'rejete') return EtapeDemande.nonRetenue;
  return switch (retour.suivi) {
    'resolu' => EtapeDemande.resolue,
    'pris_en_charge' => EtapeDemande.priseEnCharge,
    _ => EtapeDemande.verifiee,
  };
}

/// Nom du service, sous deux formes : « transmise aux … », « prise en charge par les … ».
const libelleService = {
  'gspm': (a: 'aux sapeurs-pompiers (GSPM)', par: 'les sapeurs-pompiers (GSPM)'),
  'onpc': (a: 'à la protection civile (ONPC)', par: 'la protection civile (ONPC)'),
  'mairie': (a: 'à la mairie', par: 'la mairie'),
  'samu': (a: 'au SAMU', par: 'le SAMU'),
  'police': (a: 'à la police', par: 'la police'),
};

/// Phrase affichée sous la barre de suivi.
String messageDemande(EtapeDemande e, RetourDemande? r) {
  final service = libelleService[r?.service];
  return switch (e) {
    EtapeDemande.enAttenteReseau => 'En attente du réseau : elle partira toute seule.',
    EtapeDemande.envoyee => 'Envoyée. Un modérateur la vérifie.',
    EtapeDemande.verifiee => service == null
        ? 'Vérifiée. Elle va être transmise au service concerné.'
        : 'Vérifiée et transmise ${service.a}.',
    EtapeDemande.priseEnCharge => service == null ? 'Prise en charge.' : 'Prise en charge par ${service.par}.',
    EtapeDemande.resolue => 'Résolue.',
    EtapeDemande.nonRetenue => 'Demande non retenue. En cas de danger, appelez le 180.',
  };
}

/// D'où viennent les retours : Firestore en vrai, rien dans les tests.
abstract class SourceRetours {
  Stream<Map<String, RetourDemande>> ecouter();
}

final sourceRetoursProvider = Provider<SourceRetours?>((ref) => SourceRetoursFirebase());

/// Retours du serveur, par identifiant de demande, reçus en écoutant les
/// documents `signalements` de cet appareil (champs statut, service, suivi).
/// Vide en démonstration ou si Firebase n'est pas démarré.
final retoursDemandesProvider = NotifierProvider<RetoursDemandes, Map<String, RetourDemande>>(RetoursDemandes.new);

class RetoursDemandes extends Notifier<Map<String, RetourDemande>> {
  @override
  Map<String, RetourDemande> build() {
    final source = ref.watch(sourceRetoursProvider);
    if (source != null) {
      final abonnement = source.ecouter().listen((retours) {
        for (final e in retours.entries) {
          // Une valeur inconnue (contrat plus récent) est ignorée plutôt que d'arrêter l'écoute.
          if (Contrat.statutModeration.contains(e.value.statut)) recevoir(e.key, e.value);
        }
      }, onError: (_) {});
      ref.onDispose(abonnement.cancel);
    }
    return const {};
  }

  /// Appelé par le service Firebase à chaque mise à jour d'un document.
  void recevoir(String id, RetourDemande r) {
    assert(Contrat.statutModeration.contains(r.statut));
    assert(r.service == null || Contrat.service.contains(r.service));
    assert(r.suivi == null || Contrat.suivi.contains(r.suivi));
    state = {...state, id: r};
  }
}
