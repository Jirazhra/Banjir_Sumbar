import 'dart:typed_data';

enum FloodReportStatus { pending, verified, rejected }

class FloodReport {
  const FloodReport({
    required this.id,
    required this.location,
    required this.description,
    required this.reportedAt,
    required this.status,
    required this.isSimulation,
    this.floodDepthCm,
    this.occurredAt,
    this.photoBytes,
    this.photoName,
    this.photoUrl,
    this.photoCredit,
    this.photoSourceUrl,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String location;
  final String description;
  final DateTime reportedAt;
  final DateTime? occurredAt;
  final double? floodDepthCm;
  final FloodReportStatus status;
  final bool isSimulation;
  final Uint8List? photoBytes;
  final String? photoName;
  final String? photoUrl;
  final String? photoCredit;
  final String? photoSourceUrl;
  final double? latitude;
  final double? longitude;

  FloodReport copyWith({FloodReportStatus? status}) => FloodReport(
    id: id,
    location: location,
    description: description,
    reportedAt: reportedAt,
    occurredAt: occurredAt,
    floodDepthCm: floodDepthCm,
    status: status ?? this.status,
    isSimulation: isSimulation,
    photoBytes: photoBytes,
    photoName: photoName,
    photoUrl: photoUrl,
    photoCredit: photoCredit,
    photoSourceUrl: photoSourceUrl,
    latitude: latitude,
    longitude: longitude,
  );
}
