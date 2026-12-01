import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// État de la connexion au projet Firebase, pour le journal et les tests.
enum EtatFirebase { nonDemarre, connecte, horsLigne }

/// Démarre Firebase et ouvre une session anonyme (la population n'a pas de
/// compte, contrat §5). Ne bloque jamais l'application : FloodCi reste
/// utilisable sans réseau, les envois attendent dans la file locale.
Future<EtatFirebase> demarrerFirebase() => _demarrage ??= _demarrer();

Future<EtatFirebase>? _demarrage;

/// Le démarrage en cours ou fini ; null si Firebase n'a jamais été lancé
/// (tests, ordinateur de bureau) : l'envoi reste alors simulé.
Future<EtatFirebase>? get demarrageFirebase => _demarrage;

/// uid anonyme de l'appareil, en ouvrant la session si besoin (retour du
/// réseau après un démarrage hors ligne). null si Firebase n'est pas démarré.
Future<String?> uidAppareil() async {
  final demarrage = _demarrage;
  if (demarrage == null || await demarrage == EtatFirebase.nonDemarre) return null;
  final auth = FirebaseAuth.instance;
  return auth.currentUser?.uid ?? (await auth.signInAnonymously().timeout(const Duration(seconds: 15))).user?.uid;
}

Future<EtatFirebase> _demarrer() async {
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    debugPrint('Firebase non démarré : $e');
    return EtatFirebase.nonDemarre;
  }
  try {
    final auth = FirebaseAuth.instance;
    final utilisateur = auth.currentUser ?? (await auth.signInAnonymously().timeout(const Duration(seconds: 15))).user;
    debugPrint('Firebase connecté : projet ${Firebase.app().options.projectId}, session anonyme ${utilisateur?.uid}');
    return EtatFirebase.connecte;
  } catch (e) {
    // Pas de réseau au démarrage : la session sera ouverte au prochain envoi.
    debugPrint('Firebase démarré, session anonyme non ouverte : $e');
    return EtatFirebase.horsLigne;
  }
}
