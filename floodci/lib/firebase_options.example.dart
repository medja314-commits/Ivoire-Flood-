// MODÈLE : copier ce fichier en `firebase_options.dart` (même dossier) et
// remplacer chaque A_REMPLIR. Le vrai fichier n'est pas versionné.
//
// Configuration Firebase du projet « ivoireflood » (Android et web).
//
// Ces valeurs identifient le projet ; ce ne sont pas des secrets : elles
// finissent de toute façon dans l'APK et dans le site. La protection des
// données repose sur les règles de sécurité Firestore.
//
// Valeurs reprises de android/app/google-services.json et de l'application
// Web « FloodCi tableau de bord ». À régénérer avec `flutterfire configure`
// si le projet Firebase change.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    throw UnsupportedError('FloodCi ne cible que Android et le web.');
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'A_REMPLIR',
    appId: 'A_REMPLIR',
    messagingSenderId: 'A_REMPLIR',
    projectId: 'A_REMPLIR',
    storageBucket: 'A_REMPLIR',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'A_REMPLIR',
    appId: 'A_REMPLIR',
    messagingSenderId: 'A_REMPLIR',
    projectId: 'A_REMPLIR',
    authDomain: 'A_REMPLIR',
    storageBucket: 'A_REMPLIR',
    measurementId: 'A_REMPLIR',
  );
}
