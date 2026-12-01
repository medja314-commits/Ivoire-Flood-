import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Petites valeurs gardées sur le téléphone : quartier suivi, date de la
/// dernière synchronisation. Lecture synchrone, pour démarrer sans attendre.
abstract class Preferences {
  String? lire(String cle);
  Future<void> ecrire(String cle, String valeur);
}

class PreferencesTelephone implements Preferences {
  PreferencesTelephone(this._p);
  final SharedPreferences _p;

  static Future<PreferencesTelephone> ouvrir() async => PreferencesTelephone(await SharedPreferences.getInstance());

  @override
  String? lire(String cle) => _p.getString(cle);

  @override
  Future<void> ecrire(String cle, String valeur) => _p.setString(cle, valeur);
}

/// Version en mémoire : tests, et valeur par défaut si rien n'est branché.
class PreferencesMemoire implements Preferences {
  PreferencesMemoire([Map<String, String>? initial]) : _v = {...?initial};
  final Map<String, String> _v;

  @override
  String? lire(String cle) => _v[cle];

  @override
  Future<void> ecrire(String cle, String valeur) async => _v[cle] = valeur;
}

/// Remplacé au démarrage par [PreferencesTelephone] (voir main.dart).
final preferencesProvider = Provider<Preferences>((ref) => PreferencesMemoire());

abstract final class Cles {
  /// Quartier actif, affiché sur l'accueil.
  static const zoneSuivie = 'zone_suivie';

  /// Quartiers suivis (1 à 3), identifiants séparés par des virgules.
  static const zonesSuivies = 'zones_suivies';
  static const derniereSynchro = 'derniere_synchro';
}
