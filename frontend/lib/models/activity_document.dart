class ActivityDocument {
  const ActivityDocument({
    required this.id,
    required this.title,
    required this.summary,
    required this.content,
    required this.location,
    required this.eventDate,
    required this.sourceName,
    required this.status,
    required this.imageUrl,
    this.organizer = '',
    this.volunteerProgramId,
    this.hasUploadedImage = false,
  });

  final String id, title, summary, content, location, sourceName, status;
  final DateTime eventDate;
  final String? imageUrl;
  final String organizer;
  final String? volunteerProgramId;
  final bool hasUploadedImage;

  factory ActivityDocument.fromJson(Object? value, {Uri? baseUri}) {
    if (value is! Map ||
        value['id'] is! String ||
        value['title'] is! String ||
        value['summary'] is! String ||
        value['content'] is! String ||
        value['location'] is! String ||
        value['event_date'] is! String ||
        value['source_name'] is! String ||
        (value['organizer'] != null && value['organizer'] is! String) ||
        (value['volunteer_program_id'] != null &&
            value['volunteer_program_id'] is! String) ||
        (value['image_url'] != null && value['image_url'] is! String) ||
        !['draft', 'published'].contains(value['status'])) {
      throw const FormatException('Format kegiatan tidak valid.');
    }
    final date = DateTime.tryParse(value['event_date'] as String);
    if (date == null) {
      throw const FormatException('Tanggal kegiatan tidak valid.');
    }
    final rawImage = value['image_url'] as String?;
    String? image;
    if (rawImage != null && rawImage.isNotEmpty) {
      final parsed = Uri.tryParse(rawImage);
      image = parsed?.isAbsolute == true
          ? rawImage
          : baseUri?.resolve(rawImage).toString();
      final uri = image == null ? null : Uri.tryParse(image);
      if (uri == null ||
          !uri.isAbsolute ||
          !['http', 'https'].contains(uri.scheme) ||
          uri.host.isEmpty) {
        throw const FormatException('URL gambar kegiatan tidak valid.');
      }
    }
    return ActivityDocument(
      id: value['id'] as String,
      title: value['title'] as String,
      summary: value['summary'] as String,
      content: value['content'] as String,
      location: value['location'] as String,
      eventDate: date,
      imageUrl: image,
      sourceName: value['source_name'] as String,
      organizer: value['organizer'] as String? ?? '',
      volunteerProgramId: value['volunteer_program_id'] as String?,
      status: value['status'] as String,
      hasUploadedImage:
          rawImage?.startsWith('/api/activity-image.php?') ?? false,
    );
  }

  Map<String, Object?> toApiJson() => {
    'volunteer_program_id': volunteerProgramId,
    'title': title,
    'summary': summary,
    'content': content,
    'location': location,
    'event_date': eventDate.toIso8601String(),
    'image_url': imageUrl ?? '',
    'source_name': sourceName,
    'organizer': organizer,
    'status': status,
  };
}

String formatActivityDate(DateTime date) {
  final local = date.toUtc().add(const Duration(hours: 7));
  String two(int n) => n.toString().padLeft(2, '0');
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return '${local.day} ${months[local.month - 1]} ${local.year}, ${two(local.hour)}:${two(local.minute)} WIB';
}
