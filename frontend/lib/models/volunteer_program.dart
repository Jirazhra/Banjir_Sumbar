class VolunteerProgram {
  const VolunteerProgram({
    required this.id,
    required this.title,
    required this.description,
    required this.location,
    required this.schedule,
    required this.tasks,
    required this.requirements,
    required this.registrationStatus,
    required this.status,
    this.organizer = '',
    this.imageUrl,
    this.hasUploadedImage = false,
  });

  final String id, title, description, location, schedule, tasks, requirements;
  final String registrationStatus, status, organizer;
  final Uri? imageUrl;
  final bool hasUploadedImage;
  bool get registrationOpen => registrationStatus == 'open';

  factory VolunteerProgram.fromJson(Object? value, {Uri? baseUri}) {
    if (value is! Map ||
        value['id'] is! String ||
        value['title'] is! String ||
        value['description'] is! String ||
        value['location'] is! String ||
        value['schedule'] is! String ||
        value['tasks'] is! String ||
        value['requirements'] is! String ||
        !['draft', 'published'].contains(value['status']) ||
        !['open', 'closed'].contains(value['registration_status']) ||
        (value['organizer'] != null && value['organizer'] is! String) ||
        (value['image_url'] != null && value['image_url'] is! String)) {
      throw const FormatException('Data program volunteer tidak valid.');
    }
    Uri? image;
    final rawImage = value['image_url'] as String?;
    if (rawImage != null && rawImage.isNotEmpty) {
      final resolved = Uri.tryParse(rawImage)?.isAbsolute == true
          ? Uri.tryParse(rawImage)
          : baseUri?.resolve(rawImage);
      if (resolved == null ||
          !['http', 'https'].contains(resolved.scheme) ||
          resolved.host.isEmpty) {
        throw const FormatException('URL gambar program tidak valid.');
      }
      image = resolved;
    }
    return VolunteerProgram(
      id: value['id'] as String,
      title: value['title'] as String,
      description: value['description'] as String,
      location: value['location'] as String,
      schedule: value['schedule'] as String,
      tasks: value['tasks'] as String,
      requirements: value['requirements'] as String,
      status: value['status'] as String,
      registrationStatus: value['registration_status'] as String,
      organizer: value['organizer'] as String? ?? '',
      imageUrl: image,
      hasUploadedImage:
          rawImage?.startsWith('/api/volunteer-image.php?') ?? false,
    );
  }

  Map<String, Object?> toApiJson() => {
    'title': title,
    'description': description,
    'location': location,
    'schedule': schedule,
    'tasks': tasks,
    'requirements': requirements,
    'organizer': organizer,
    'image_url': imageUrl?.toString(),
    'status': status,
    'registration_status': registrationStatus,
  };
}

class VolunteerRegistration {
  const VolunteerRegistration({
    required this.id,
    required this.programId,
    required this.programTitle,
    required this.fullName,
    required this.whatsapp,
    required this.email,
    required this.domicile,
    required this.skills,
    required this.motivation,
    required this.status,
    required this.createdAt,
    this.statusHistory = const [],
    this.documents = const [],
    this.placeOfBirth = '',
    this.dateOfBirth = '',
    this.socialMedia = '',
  });
  final String id,
      programId,
      programTitle,
      fullName,
      whatsapp,
      email,
      domicile,
      skills,
      motivation,
      status,
      createdAt;
  final List<VolunteerStatusChange> statusHistory;
  final String placeOfBirth, dateOfBirth, socialMedia;
  final List<VolunteerRegistrationDocument> documents;
  String get statusLabel => volunteerStatusLabel(status);
  factory VolunteerRegistration.fromJson(Object? value) {
    if (value is! Map ||
        [
          'id',
          'program_id',
          'program_title',
          'full_name',
          'whatsapp',
          'email',
          'domicile',
          'skills',
          'motivation',
          'status',
          'created_at',
        ].any((key) => value[key] is! String)) {
      throw const FormatException('Data pendaftar volunteer tidak valid.');
    }
    final historyRaw = value['status_history'];
    if (historyRaw != null && historyRaw is! List) {
      throw const FormatException('Riwayat status pendaftar tidak valid.');
    }
    final documentsRaw = value['documents'];
    if (documentsRaw != null && documentsRaw is! List) {
      throw const FormatException('Dokumen pendaftar tidak valid.');
    }
    return VolunteerRegistration(
      id: value['id'] as String,
      programId: value['program_id'] as String,
      programTitle: value['program_title'] as String,
      fullName: value['full_name'] as String,
      whatsapp: value['whatsapp'] as String,
      email: value['email'] as String,
      domicile: value['domicile'] as String,
      skills: value['skills'] as String,
      motivation: value['motivation'] as String,
      status: value['status'] as String,
      createdAt: value['created_at'] as String,
      statusHistory: (historyRaw as List? ?? const [])
          .map(VolunteerStatusChange.fromJson)
          .toList(growable: false),
      placeOfBirth: value['place_of_birth'] as String? ?? '',
      dateOfBirth: value['date_of_birth'] as String? ?? '',
      socialMedia: value['social_media'] as String? ?? '',
      documents: (documentsRaw as List? ?? const [])
          .map(VolunteerRegistrationDocument.fromJson)
          .toList(growable: false),
    );
  }
}

class VolunteerRegistrationDocument {
  const VolunteerRegistrationDocument({
    required this.id,
    required this.type,
    required this.mimeType,
    required this.sizeBytes,
    required this.createdAt,
  });
  final String id, type, mimeType, createdAt;
  final int sizeBytes;
  factory VolunteerRegistrationDocument.fromJson(Object? value) {
    if (value is! Map ||
        [
          'id',
          'type',
          'mime_type',
          'created_at',
        ].any((key) => value[key] is! String) ||
        value['size_bytes'] is! num) {
      throw const FormatException('Metadata dokumen tidak valid.');
    }
    return VolunteerRegistrationDocument(
      id: value['id'] as String,
      type: value['type'] as String,
      mimeType: value['mime_type'] as String,
      createdAt: value['created_at'] as String,
      sizeBytes: (value['size_bytes'] as num).toInt(),
    );
  }
  String get label => switch (type) {
    'ktp' => 'KTP',
    'student_card' => 'Kartu mahasiswa/pelajar',
    'guardian_permission' => 'Izin orang tua/wali',
    'health_certificate' => 'Surat keterangan sehat',
    _ => 'Dokumen',
  };
}

String volunteerStatusLabel(String status) => switch (status) {
  'received' => 'Pendaftaran diterima sistem',
  'reviewing' => 'Sedang ditinjau',
  'accepted' => 'Lolos seleksi',
  'rejected' => 'Tidak lolos seleksi',
  _ => 'Status tidak dikenal',
};

class VolunteerStatusChange {
  const VolunteerStatusChange({
    required this.previousStatus,
    required this.newStatus,
    required this.changedAt,
    required this.adminName,
    this.reason,
  });
  final String previousStatus, newStatus, changedAt, adminName;
  final String? reason;
  factory VolunteerStatusChange.fromJson(Object? value) {
    if (value is! Map ||
        [
          'previous_status',
          'new_status',
          'changed_at',
          'admin_name',
        ].any((key) => value[key] is! String) ||
        (value['reason'] != null && value['reason'] is! String)) {
      throw const FormatException('Riwayat status pendaftar tidak valid.');
    }
    return VolunteerStatusChange(
      previousStatus: value['previous_status'] as String,
      newStatus: value['new_status'] as String,
      changedAt: value['changed_at'] as String,
      adminName: value['admin_name'] as String,
      reason: value['reason'] as String?,
    );
  }
}
