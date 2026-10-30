class AdminMonitoringStation {
  const AdminMonitoringStation({
    required this.id,
    required this.name,
    required this.area,
    required this.stationType,
    required this.latitude,
    required this.longitude,
    required this.status,
    required this.thresholdsCm,
    required this.waterLevel,
    required this.rainfall,
    required this.waterLevelHistory,
    required this.rainfallHistory,
    this.streetName,
    this.sourceName,
    this.waterLevelReference,
    this.waterLevelReferenceSource,
    this.waterLevelReferenceVerifiedAt,
    this.thresholdSourceName,
    this.measurementStaleAfterMinutes,
  });

  final String id;
  final String name;
  final String area;
  final String? streetName;
  final String stationType;
  final double latitude;
  final double longitude;
  final String? sourceName;
  final String? waterLevelReference;
  final String? waterLevelReferenceSource;
  final DateTime? waterLevelReferenceVerifiedAt;
  final String? thresholdSourceName;
  final int? measurementStaleAfterMinutes;
  final String? status;
  final Map<String, double>? thresholdsCm;
  final StationMeasurement? waterLevel;
  final StationMeasurement? rainfall;
  final List<StationMeasurement> waterLevelHistory;
  final List<StationMeasurement> rainfallHistory;

  bool get supportsWaterLevel =>
      stationType == 'awlr' || stationType == 'awlr_arr';
  bool get supportsRainfall =>
      stationType == 'arr' || stationType == 'awlr_arr';

  factory AdminMonitoringStation.fromJson(Object? value) {
    if (value is! Map ||
        value['id'] is! String ||
        value['name'] is! String ||
        value['area'] is! String ||
        value['station_type'] is! String ||
        value['latitude'] is! num ||
        value['longitude'] is! num) {
      throw const FormatException('Format data pos tidak valid.');
    }
    final stationType = value['station_type'] as String;
    final latitude = (value['latitude'] as num).toDouble();
    final longitude = (value['longitude'] as num).toDouble();
    if (!const {'awlr', 'arr', 'awlr_arr', 'cctv'}.contains(stationType) ||
        !latitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        !longitude.isFinite ||
        longitude < -180 ||
        longitude > 180) {
      throw const FormatException('Tipe atau koordinat pos tidak valid.');
    }
    final thresholdsValue = value['thresholds_cm'];
    Map<String, double>? thresholds;
    if (thresholdsValue is Map) {
      final waspada = thresholdsValue['waspada'];
      final siaga = thresholdsValue['siaga'];
      final bahaya = thresholdsValue['bahaya'];
      if (waspada is! num || siaga is! num || bahaya is! num) {
        throw const FormatException('Format ambang pos tidak valid.');
      }
      thresholds = {
        'waspada': waspada.toDouble(),
        'siaga': siaga.toDouble(),
        'bahaya': bahaya.toDouble(),
      };
    } else if (thresholdsValue != null) {
      throw const FormatException('Format ambang pos tidak valid.');
    }

    return AdminMonitoringStation(
      id: value['id'] as String,
      name: value['name'] as String,
      area: value['area'] as String,
      streetName: value['street_name'] is String
          ? value['street_name'] as String
          : null,
      stationType: stationType,
      latitude: latitude,
      longitude: longitude,
      sourceName: value['source_name'] is String
          ? value['source_name'] as String
          : null,
      waterLevelReference: value['water_level_reference'] is String
          ? value['water_level_reference'] as String
          : null,
      waterLevelReferenceSource:
          value['water_level_reference_source'] is String
          ? value['water_level_reference_source'] as String
          : null,
      waterLevelReferenceVerifiedAt:
          value['water_level_reference_verified_at'] is String
          ? DateTime.tryParse(value['water_level_reference_verified_at'] as String)
          : null,
      thresholdSourceName: value['threshold_source_name'] is String
          ? value['threshold_source_name'] as String
          : null,
      measurementStaleAfterMinutes:
          value['measurement_stale_after_minutes'] is num
          ? (value['measurement_stale_after_minutes'] as num).toInt()
          : null,
      status: value['status'] is String ? value['status'] as String : null,
      thresholdsCm: thresholds,
      waterLevel: StationMeasurement.fromJson(
        value['latest_water_level'],
        'value_cm',
      ),
      rainfall: StationMeasurement.fromJson(
        value['latest_rainfall'],
        'value_mm',
      ),
      waterLevelHistory: _readHistory(
        value['water_level_history_24h'],
        'value_cm',
      ),
      rainfallHistory: _readHistory(value['rainfall_history_24h'], 'value_mm'),
    );
  }

  static List<StationMeasurement> _readHistory(Object? value, String key) {
    if (value == null) {
      return const [];
    }
    if (value is! List) {
      throw const FormatException('Format riwayat pos tidak valid.');
    }
    return value.map((row) => StationMeasurement.fromJson(row, key)!).toList();
  }
}

class StationMeasurement {
  const StationMeasurement({
    required this.value,
    required this.measuredAt,
    this.id,
    this.recordedAt,
    this.sourceName,
    this.dataClassification,
    this.periodStart,
    this.periodEnd,
  });

  final int? id;
  final double value;
  final DateTime measuredAt;
  final DateTime? recordedAt;
  final String? sourceName;
  final String? dataClassification;
  final DateTime? periodStart;
  final DateTime? periodEnd;

  static StationMeasurement? fromJson(Object? value, String valueKey) {
    if (value == null) return null;
    if (value is! Map ||
        value[valueKey] is! num ||
        value['measured_at'] is! String) {
      throw const FormatException('Format pengukuran pos tidak valid.');
    }
    final timestamp = DateTime.tryParse(value['measured_at'] as String);
    if (timestamp == null) {
      throw const FormatException('Waktu pengukuran pos tidak valid.');
    }
    return StationMeasurement(
      id: value['id'] is num ? (value['id'] as num).toInt() : null,
      value: (value[valueKey] as num).toDouble(),
      measuredAt: timestamp,
      recordedAt: value['recorded_at'] is String
          ? DateTime.tryParse(value['recorded_at'] as String)
          : null,
      sourceName: value['source_name'] is String
          ? value['source_name'] as String
          : null,
      dataClassification: value['data_classification'] is String
          ? value['data_classification'] as String
          : null,
      periodStart: value['period_start'] is String
          ? DateTime.tryParse(value['period_start'] as String)
          : null,
      periodEnd: value['period_end'] is String
          ? DateTime.tryParse(value['period_end'] as String)
          : null,
    );
  }
}
