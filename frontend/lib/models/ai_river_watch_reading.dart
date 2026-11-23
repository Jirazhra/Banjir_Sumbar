class AiRiverWatchReading {
  const AiRiverWatchReading({
    required this.id,
    required this.deviceId,
    required this.heightCm,
    required this.diagnosticScore,
    required this.measuredAt,
    required this.sourceMode,
  });

  final int id;
  final String deviceId;
  final double heightCm;
  final double diagnosticScore;
  final DateTime measuredAt;
  final String sourceMode;

  factory AiRiverWatchReading.fromJson(Map<String, dynamic> json) {
    final measured = json['measured_at_utc'];
    if (measured is! String) {
      throw const FormatException('Waktu pembacaan tidak valid.');
    }
    return AiRiverWatchReading(
      id: (json['id'] as num).toInt(),
      deviceId: json['device_id'] as String? ?? 'prototype-01',
      heightCm: (json['height_cm'] as num).toDouble(),
      diagnosticScore: (json['diagnostic_score'] as num?)?.toDouble() ?? 0,
      measuredAt: DateTime.parse(measured).toLocal(),
      sourceMode: json['source_mode'] as String? ?? 'camera_clear_v2',
    );
  }
}

class AiRiverWatchSnapshot {
  const AiRiverWatchSnapshot({
    required this.latest,
    required this.readings,
    required this.fresh,
    required this.ageSeconds,
  });

  final AiRiverWatchReading? latest;
  final List<AiRiverWatchReading> readings;
  final bool fresh;
  final int? ageSeconds;

  factory AiRiverWatchSnapshot.fromJson(Map<String, dynamic> json) {
    final latestJson = json['latest'];
    final rawReadings = json['readings'];
    if (rawReadings is! List) {
      throw const FormatException('Riwayat pembacaan tidak valid.');
    }
    return AiRiverWatchSnapshot(
      latest: latestJson is Map
          ? AiRiverWatchReading.fromJson(Map<String, dynamic>.from(latestJson))
          : null,
      readings: rawReadings
          .whereType<Map>()
          .map((item) => AiRiverWatchReading.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .toList(growable: false),
      fresh: json['fresh'] == true,
      ageSeconds: (json['age_seconds'] as num?)?.toInt(),
    );
  }
}
