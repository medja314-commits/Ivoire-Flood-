import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Position de l'appareil, demandée seulement quand l'habitant touche un
/// bouton (RM10, ENF06). Lève [PositionIndisponible] si refusée ou introuvable.
Future<LatLng> maPosition() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) throw const PositionIndisponible();
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw const PositionIndisponible();
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
    );
    return LatLng(p.latitude, p.longitude);
  } on PositionIndisponible {
    rethrow;
  } catch (_) {
    throw const PositionIndisponible();
  }
}

class PositionIndisponible implements Exception {
  const PositionIndisponible();
}

/// Position pour la saisie : demandée dès l'ouverture de « Signaler » (c'est
/// déjà l'intention de contribuer, RM10) pour éviter une étape « Où ? ».
/// `ref.invalidate` pour réessayer.
/// Pas de relance automatique : le GPS ne s'acharne pas en tâche de fond,
/// l'habitant place le point sur la carte ou touche « Réessayer ».
final positionSaisieProvider = FutureProvider<LatLng>((ref) => maPosition(), retry: (_, _) => null);

const _distance = Distance();

/// Distance en mètres entre deux points.
double distanceM(LatLng a, LatLng b) => _distance.as(LengthUnit.Meter, a, b);

/// « 350 m » ou « 1,2 km ».
String formatDistance(double m) =>
    m < 1000 ? '${(m / 50).round() * 50} m' : '${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
