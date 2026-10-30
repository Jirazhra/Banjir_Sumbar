class StationAffectedArea {
  const StationAffectedArea({
    required this.id,
    required this.stationId,
    required this.areaName,
    required this.conditionDescription,
    required this.sourceName,
    required this.updatedAt,
  });

  final int id;
  final String stationId;
  final String areaName;
  final String conditionDescription;
  final String sourceName;
  final DateTime updatedAt;

  factory StationAffectedArea.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! num ||
        value['station_id'] is! String ||
        value['area_name'] is! String ||
        value['condition_description'] is! String ||
        value['source_name'] is! String ||
        value['updated_at'] is! String) {
      throw const FormatException('Data daerah terdampak tidak valid.');
    }
    final updatedAt = DateTime.tryParse(value['updated_at'] as String);
    if (updatedAt == null) {
      throw const FormatException('Waktu pembaruan tidak valid.');
    }
    return StationAffectedArea(
      id: (value['id'] as num).toInt(),
      stationId: value['station_id'] as String,
      areaName: value['area_name'] as String,
      conditionDescription: value['condition_description'] as String,
      sourceName: value['source_name'] as String,
      updatedAt: updatedAt,
    );
  }
}
