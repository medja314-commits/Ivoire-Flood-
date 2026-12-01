import 'package:floodci/core/widgets/choix_quartiers.dart';
import 'package:floodci/data/demo_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Quartiers d\'Abidjan (TR03)', () {
    test('les 13 communes du District sont proposées, chaque quartier une seule fois', () {
      final communes = {for (final z in zonesDisponibles) z.commune};
      expect(communes, containsAll(['Abobo', 'Adjamé', 'Attécoubé', 'Cocody', 'Koumassi', 'Marcory', 'Plateau',
          'Port-Bouët', 'Treichville', 'Yopougon', 'Bingerville', 'Anyama', 'Songon']));
      expect({for (final z in zonesDisponibles) z.id}.length, zonesDisponibles.length);
      expect(zonesDisponibles.length, greaterThan(200));
    });

    test('les zones pilotes gardent leur code (Gesco, Banco, Riviera)', () {
      for (final id in ['z-gesco', 'z-banco', 'z-riviera']) {
        expect(zonesDisponibles.where((z) => z.id == id), hasLength(1), reason: id);
      }
      expect(zoneParDefaut.id, 'z-gesco');
    });

    test('la recherche ignore les accents et la casse ; elle trouve aussi par commune', () {
      expect(chercherQuartiers(zonesDisponibles, 'niangon').map((z) => z.commune).toSet(), {'Yopougon'});
      expect(chercherQuartiers(zonesDisponibles, 'ANGRE').any((z) => z.nom == 'Angré'), isTrue);
      expect(chercherQuartiers(zonesDisponibles, 'attecoube'), isNotEmpty);
      expect(chercherQuartiers(zonesDisponibles, '   '), isEmpty);
    });

    test('« Me localiser » propose le quartier le plus proche', () {
      final gesco = zonesDisponibles.firstWhere((z) => z.id == 'z-gesco');
      expect(zoneLaPlusProche(gesco.centre).id, 'z-gesco');
    });
  });
}
