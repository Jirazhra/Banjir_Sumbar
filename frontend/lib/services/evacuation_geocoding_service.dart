import 'package:latlong2/latlong.dart';

class EvacuationPlaceMatch {
  const EvacuationPlaceMatch({
    required this.name,
    required this.displayName,
    required this.point,
  });

  final String name;
  final String displayName;
  final LatLng point;

  factory EvacuationPlaceMatch.fromJson(Object? value) {
    if (value is! Map ||
        value['name'] is! String ||
        value['display_name'] is! String ||
        value['latitude'] is! num ||
        value['longitude'] is! num) {
      throw const FormatException('Format hasil pencarian tempat tidak valid.');
    }
    final latitude = (value['latitude'] as num).toDouble();
    final longitude = (value['longitude'] as num).toDouble();
    if (!latitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        !longitude.isFinite ||
        longitude < -180 ||
        longitude > 180) {
      throw const FormatException('Koordinat hasil pencarian tidak valid.');
    }
    return EvacuationPlaceMatch(
      name: value['name'] as String,
      displayName: value['display_name'] as String,
      point: LatLng(latitude, longitude),
    );
  }
}

abstract interface class EvacuationGeocodingService {
  Future<List<EvacuationPlaceMatch>> search(String query);
  Future<String> reverse(LatLng point);
}
