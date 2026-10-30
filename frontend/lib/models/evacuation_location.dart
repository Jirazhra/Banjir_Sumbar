import 'package:latlong2/latlong.dart';

enum EvacuationCategory { evacuationPoint, evacuationRoute, post }

class EvacuationLocation {
  const EvacuationLocation({
    required this.id,
    required this.name,
    required this.category,
    required this.area,
    required this.latitude,
    required this.longitude,
    this.subdistrict,
    this.address,
    this.facilities,
    this.capacity,
    this.contact,
    this.operatingHours,
    this.operationalStatus,
    this.source,
    this.updatedAt,
    this.isActive = true,
  });

  final String id;
  final String name;
  final EvacuationCategory category;
  final String area;
  final String? subdistrict;
  final double latitude;
  final double longitude;
  final String? address;
  final List<String>? facilities;
  final int? capacity;
  final String? contact;
  final String? operatingHours;
  final String? operationalStatus;
  final String? source;
  final String? updatedAt;
  final bool isActive;

  LatLng get point => LatLng(latitude, longitude);

  factory EvacuationLocation.fromJson(Object? value) {
    if (value is! Map ||
        value['id'] is! String ||
        value['name'] is! String ||
        value['location_type'] is! String ||
        value['area'] is! String ||
        value['latitude'] is! num ||
        value['longitude'] is! num) {
      throw const FormatException('Format lokasi evakuasi tidak valid.');
    }
    final category = switch (value['location_type']) {
      'evacuation_point' => EvacuationCategory.evacuationPoint,
      'evacuation_route' => EvacuationCategory.evacuationRoute,
      'post' => EvacuationCategory.post,
      _ => throw const FormatException('Jenis lokasi evakuasi tidak valid.'),
    };
    final latitude = (value['latitude'] as num).toDouble();
    final longitude = (value['longitude'] as num).toDouble();
    if (!latitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        !longitude.isFinite ||
        longitude < -180 ||
        longitude > 180) {
      throw const FormatException('Koordinat lokasi evakuasi tidak valid.');
    }
    final facilitiesValue = value['facilities'];
    List<String>? facilities;
    if (facilitiesValue is List) {
      if (facilitiesValue.any((item) => item is! String)) {
        throw const FormatException('Format fasilitas lokasi tidak valid.');
      }
      facilities = facilitiesValue.cast<String>();
    } else if (facilitiesValue != null) {
      throw const FormatException('Format fasilitas lokasi tidak valid.');
    }
    final capacityValue = value['capacity'];
    if (capacityValue != null &&
        (capacityValue is! num ||
            capacityValue < 0 ||
            capacityValue % 1 != 0)) {
      throw const FormatException('Format kapasitas lokasi tidak valid.');
    }
    final activeValue = value['is_active'];
    if (activeValue != null &&
        activeValue is! bool &&
        activeValue != 0 &&
        activeValue != 1) {
      throw const FormatException('Format keaktifan lokasi tidak valid.');
    }
    return EvacuationLocation(
      id: value['id'] as String,
      name: value['name'] as String,
      category: category,
      area: value['area'] as String,
      subdistrict: _optionalString(value['subdistrict']),
      latitude: latitude,
      longitude: longitude,
      address: _optionalString(value['address']),
      facilities: facilities,
      capacity: capacityValue == null ? null : (capacityValue as num).toInt(),
      contact: _optionalString(value['contact']),
      operatingHours: _optionalString(value['operating_hours']),
      operationalStatus: _optionalString(value['operational_status']),
      source: _optionalString(value['source_name']),
      updatedAt: _optionalString(value['updated_at']),
      isActive: activeValue == null || activeValue == true || activeValue == 1,
    );
  }

  Map<String, Object?> toApiJson() => {
    'id': id,
    'name': name,
    'location_type': switch (category) {
      EvacuationCategory.evacuationPoint => 'evacuation_point',
      EvacuationCategory.evacuationRoute => 'evacuation_route',
      EvacuationCategory.post => 'post',
    },
    'area': area,
    'subdistrict': subdistrict,
    'address': address,
    'latitude': latitude,
    'longitude': longitude,
    'facilities': facilities,
    'capacity': capacity,
    'contact': contact,
    'operating_hours': operatingHours,
    'operational_status': operationalStatus,
    'source_name': source,
    'is_active': isActive,
  };

  static String? _optionalString(Object? value) {
    if (value == null) return null;
    if (value is! String) {
      throw const FormatException('Format informasi lokasi tidak valid.');
    }
    return value;
  }
}
