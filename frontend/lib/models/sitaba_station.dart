import 'package:flutter/material.dart';

class SitabaStation {
  const SitabaStation({
    required this.id,
    required this.name,
    required this.manager,
    required this.longitude,
    required this.latitude,
    required this.waterLevel,
    required this.status,
    required this.measuredAt,
    required this.sourceRetrievedAt,
    required this.measurementStale,
    required this.statusColor,
  });

  final String id;
  final String name;
  final String manager;
  final double longitude;
  final double latitude;
  final double? waterLevel;
  final String? status;
  final DateTime? measuredAt;
  final DateTime? sourceRetrievedAt;
  final bool measurementStale;
  final Color? statusColor;

  factory SitabaStation.fromJson(Object? value) {
    if (value is! Map ||
        value['id'] is! String ||
        value['name'] is! String ||
        value['manager'] is! String ||
        value['longitude'] is! num ||
        value['latitude'] is! num ||
        value['measurement_stale'] is! bool) {
      throw const FormatException('Format data SITABA tidak valid.');
    }
    final longitude = (value['longitude'] as num).toDouble();
    final latitude = (value['latitude'] as num).toDouble();
    final levelValue = value['water_level'];
    final statusValue = value['status'];
    final measuredAt = _date(value['measured_at']);
    final sourceRetrievedAt = _date(value['source_retrieved_at']);
    if (!longitude.isFinite ||
        longitude < 98 ||
        longitude > 103 ||
        !latitude.isFinite ||
        latitude < -4 ||
        latitude > 2 ||
        (levelValue != null && levelValue is! num) ||
        (statusValue != null && statusValue is! String) ||
        (value['measured_at'] != null && measuredAt == null) ||
        (value['source_retrieved_at'] != null && sourceRetrievedAt == null)) {
      throw const FormatException(
        'Koordinat atau pengukuran SITABA tidak valid.',
      );
    }
    return SitabaStation(
      id: value['id'] as String,
      name: value['name'] as String,
      manager: value['manager'] as String,
      longitude: longitude,
      latitude: latitude,
      waterLevel: levelValue is num ? levelValue.toDouble() : null,
      status: statusValue is String ? statusValue : null,
      measuredAt: measuredAt,
      sourceRetrievedAt: sourceRetrievedAt,
      measurementStale: value['measurement_stale'] as bool,
      statusColor: _color(value['status_color']),
    );
  }

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;

  static Color? _color(Object? value) {
    if (value is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
      return null;
    }
    return Color(int.parse(value.substring(1), radix: 16) | 0xFF000000);
  }
}

class SitabaStationsResponse {
  const SitabaStationsResponse({
    required this.manager,
    required this.fetchedAt,
    required this.cacheStale,
    required this.stations,
  });

  final String manager;
  final DateTime fetchedAt;
  final bool cacheStale;
  final List<SitabaStation> stations;

  factory SitabaStationsResponse.fromJson(Map<String, dynamic> value) {
    final rows = value['stations'];
    final fetchedAt = SitabaStation._date(value['fetched_at']);
    if (value['success'] != true ||
        value['source'] != 'SITABA' ||
        value['manager'] is! String ||
        value['cache_stale'] is! bool ||
        fetchedAt == null ||
        rows is! List) {
      throw const FormatException('Respons daftar SITABA tidak valid.');
    }
    return SitabaStationsResponse(
      manager: value['manager'] as String,
      fetchedAt: fetchedAt,
      cacheStale: value['cache_stale'] as bool,
      stations: rows.map(SitabaStation.fromJson).toList(growable: false),
    );
  }
}
