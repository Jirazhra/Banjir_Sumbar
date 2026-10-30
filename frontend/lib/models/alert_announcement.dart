class AlertAnnouncement {
  const AlertAnnouncement({
    required this.id,
    required this.title,
    required this.message,
    required this.sourceName,
    required this.status,
    required this.isActive,
    required this.updatedAt,
    this.regionName,
    this.stationId,
    this.stationName,
    this.stationArea,
    this.publishedAt,
  });

  final String id;
  final String title;
  final String message;
  final String? regionName;
  final String? stationId;
  final String? stationName;
  final String? stationArea;
  final String sourceName;
  final String status;
  final bool isActive;
  final DateTime? publishedAt;
  final DateTime updatedAt;

  bool get isPublished => status == 'published';

  String? get locationLabel {
    final parts = [
      if (regionName != null && regionName!.trim().isNotEmpty)
        regionName!.trim(),
      if (stationName != null && stationName!.trim().isNotEmpty)
        stationName!.trim(),
      if (stationArea != null && stationArea!.trim().isNotEmpty)
        stationArea!.trim(),
    ];
    return parts.isEmpty ? null : parts.toSet().join(' · ');
  }

  factory AlertAnnouncement.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['title'] is! String ||
        value['message'] is! String ||
        value['source_name'] is! String ||
        !['draft', 'published'].contains(value['status']) ||
        value['is_active'] is! bool ||
        value['updated_at'] is! String ||
        (value['region_name'] != null && value['region_name'] is! String) ||
        (value['station_id'] != null && value['station_id'] is! String) ||
        (value['station_name'] != null && value['station_name'] is! String) ||
        (value['station_area'] != null && value['station_area'] is! String) ||
        (value['published_at'] != null && value['published_at'] is! String)) {
      throw const FormatException('Format peringatan tidak valid.');
    }
    final updatedAt = DateTime.tryParse(value['updated_at'] as String);
    final publishedAt = value['published_at'] == null
        ? null
        : DateTime.tryParse(value['published_at'] as String);
    if (updatedAt == null ||
        (value['published_at'] != null && publishedAt == null)) {
      throw const FormatException('Waktu peringatan tidak valid.');
    }
    return AlertAnnouncement(
      id: value['id'] as String,
      title: value['title'] as String,
      message: value['message'] as String,
      regionName: value['region_name'] as String?,
      stationId: value['station_id'] as String?,
      stationName: value['station_name'] as String?,
      stationArea: value['station_area'] as String?,
      sourceName: value['source_name'] as String,
      status: value['status'] as String,
      isActive: value['is_active'] as bool,
      publishedAt: publishedAt,
      updatedAt: updatedAt,
    );
  }
}
