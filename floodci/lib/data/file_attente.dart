import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'contribution.dart';
import 'envoi_firebase.dart';

// File d'envoi hors connexion (GE09, INT03) : chaque contribution est d'abord
// écrite sur le téléphone, puis envoyée dès que le réseau revient.

/// Où sont gardées les contributions.
abstract class StockageLocal {
  Future<List<Contribution>> toutes();
  Future<void> enregistrer(Contribution c);
}

class StockageSqlite implements StockageLocal {
  Database? _db;

  Future<Database> _ouvrir() async => _db ??= await openDatabase(
        p.join(await getDatabasesPath(), 'floodci.db'),
        version: 1,
        onCreate: (db, _) => db.execute(
          'CREATE TABLE contributions (id TEXT PRIMARY KEY, type TEXT, statut TEXT, cree_le TEXT, json TEXT)',
        ),
      );

  @override
  Future<List<Contribution>> toutes() async {
    final lignes = await (await _ouvrir()).query('contributions', orderBy: 'cree_le');
    return lignes.map(Contribution.depuisLigne).toList();
  }

  @override
  Future<void> enregistrer(Contribution c) async => (await _ouvrir())
      .insert('contributions', c.versLigne(), conflictAlgorithm: ConflictAlgorithm.replace);
}

/// Version en mémoire : navigateur (maquettes) et tests.
class StockageMemoire implements StockageLocal {
  final _lignes = <String, Contribution>{};

  @override
  Future<List<Contribution>> toutes() async => _lignes.values.toList();

  @override
  Future<void> enregistrer(Contribution c) async => _lignes[c.id] = c;
}

/// Envoi au serveur : Firestore (envoi_firebase.dart), simulé sans Firebase.
abstract class ServiceEnvoi {
  /// Doit réussir aussi si le serveur a déjà reçu cet identifiant.
  Future<void> envoyer(Contribution c);
}

class EnvoiSimule implements ServiceEnvoi {
  @override
  Future<void> envoyer(Contribution c) => Future.delayed(const Duration(milliseconds: 600));
}

final stockageProvider = Provider<StockageLocal>((ref) => kIsWeb ? StockageMemoire() : StockageSqlite());

final serviceEnvoiProvider = Provider<ServiceEnvoi>((ref) => EnvoiFirebase());

/// true quand le téléphone n'a aucun réseau.
final horsConnexionProvider = StreamProvider<bool>((ref) async* {
  bool aucun(List<ConnectivityResult> r) => r.every((x) => x == ConnectivityResult.none);
  final connectivite = Connectivity();
  yield aucun(await connectivite.checkConnectivity());
  yield* connectivite.onConnectivityChanged.map(aucun);
});

final fileAttenteProvider =
    AsyncNotifierProvider<FileAttente, List<Contribution>>(FileAttente.new);

class FileAttente extends AsyncNotifier<List<Contribution>> {
  bool _envoiEnCours = false;

  @override
  Future<List<Contribution>> build() async {
    // Au retour du réseau, on vide la file.
    ref.listen(horsConnexionProvider, (_, suivant) {
      if (suivant.value == false) envoyerEnAttente();
    });
    return ref.read(stockageProvider).toutes();
  }

  /// Enregistre d'abord sur le téléphone, puis tente l'envoi.
  Future<void> ajouter(Contribution c) async {
    await ref.read(stockageProvider).enregistrer(c);
    state = AsyncData([...?state.value, c]);
    unawaited(envoyerEnAttente());
  }

  Future<void> envoyerEnAttente() async {
    if (_envoiEnCours || ref.read(horsConnexionProvider).value != false) return;
    _envoiEnCours = true;
    try {
      final stockage = ref.read(stockageProvider);
      for (final c in [...?state.value].where((c) => c.statut == StatutEnvoi.enAttente)) {
        try {
          await ref.read(serviceEnvoiProvider).envoyer(c);
        } catch (_) {
          return; // on réessaiera au prochain retour du réseau
        }
        final envoyee = c.copierAvec(statut: StatutEnvoi.envoye);
        await stockage.enregistrer(envoyee);
        state = AsyncData([
          for (final x in state.value ?? const <Contribution>[]) x.id == c.id ? envoyee : x,
        ]);
      }
    } finally {
      _envoiEnCours = false;
    }
  }
}
