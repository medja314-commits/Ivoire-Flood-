import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:floodci/data/contenus.dart';
import 'package:floodci/data/demo_data.dart';
import 'package:floodci/data/models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';

class _SourceFixe implements SourceContenus {
  _SourceFixe(this.donnees);
  final Map<String, List<Map<String, Object?>>> donnees;
  @override
  Stream<List<Map<String, Object?>>> ecouter(String collection) => Stream.value(donnees[collection] ?? const []);
}

Future<T> _lire<T>(ProviderContainer c, ProviderListenable<T> p, bool Function(T) pret) async {
  final ecoute = c.listen(p, (_, _) {});
  for (var i = 0; i < 10 && !pret(ecoute.read()); i++) {
    await Future<void>.delayed(Duration.zero);
  }
  return ecoute.read();
}

void main() {
  group('Contenus publiés depuis le tableau de bord (TR07)', () {
    test('un numéro non vérifié n’est pas appelable ; un numéro vérifié l’est', () {
      final n = numeroDepuisFirestore({'service': 'SAMU', 'numero': '185', 'source': 'Ministère', 'verifie_le': null})!;
      expect(n.appelable, isFalse);
      final v = numeroDepuisFirestore({'service': 'SAMU', 'numero': '185', 'source': 'Ministère', 'verifie_le': Timestamp.now()})!;
      expect(v.appelable, isTrue);
      expect(numeroDepuisFirestore({'numero': '185', 'source': 'x'}), isNull);
    });

    test('les consignes sont rangées par phase ; sans source, elles ne s’affichent pas (PR07)', () {
      final f = fichesDepuisFirestore([
        {'id': 'c2', 'phase': 'pendant', 'titre': 'Monter', 'texte': 'À l’étage.', 'source': 'ONPC'},
        {'id': 'c1', 'phase': 'avant', 'titre': 'Sac', 'texte': 'Papiers.', 'source': 'ONPC'},
        {'id': 'c3', 'phase': 'apres', 'titre': 'Sans source', 'texte': 'x', 'source': ' '},
      ]);
      expect(f['Avant']!.single.titre, 'Sac');
      expect(f['Pendant']!.single.titre, 'Monter');
      expect(f['Après'], isEmpty);
    });

    test('l’app affiche les contenus de la base ; le 180 reste à part', () async {
      final c = ProviderContainer.test(overrides: [
        sourceContenusProvider.overrideWithValue(_SourceFixe({
          'numeros_urgence': [
            {'id': 'n1', 'service': 'Sapeurs-pompiers', 'numero': '180', 'source': 'GSPM', 'verifie_le': Timestamp.now()},
            {'id': 'n2', 'service': 'SAMU', 'numero': '185', 'source': 'Ministère', 'verifie_le': null},
          ],
          'consignes': [
            {'id': 'c9', 'phase': 'pendant', 'titre': 'Monter en hauteur', 'texte': 'Rejoindre un étage.', 'source': 'ONPC'},
          ],
        })),
      ]);
      final numeros = await _lire<List<NumeroUrgence>>(c, numerosUrgenceProvider, (l) => l.length == 1);
      expect(numeros.single.service, 'SAMU');
      final fiches = await _lire<Map<String, List<FicheConseil>>>(c, fichesProvider, (f) => f['Pendant']!.length == 1);
      expect(fiches['Pendant']!.single.titre, 'Monter en hauteur');
    });

    test('base vide ou injoignable : l’app garde ses textes intégrés', () {
      final c = ProviderContainer.test(overrides: [sourceContenusProvider.overrideWithValue(null)]);
      expect(c.read(numerosUrgenceProvider), numerosUrgence);
      expect(c.read(fichesProvider)['Avant'], isNotEmpty);
    });
  });
}
