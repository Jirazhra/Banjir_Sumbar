class DonationCampaign {
  const DonationCampaign({
    required this.id,
    required this.title,
    required this.description,
    required this.organizer,
    required this.totalCollectedRupiah,
    required this.status,
    this.location = '',
    this.targetRupiah,
    this.startsAt,
    this.endsAt,
    this.imageUrl,
    this.hasUploadedImage = false,
  });

  final String id, title, description, organizer, status;
  final String location;
  final int totalCollectedRupiah;
  final int? targetRupiah;
  final DateTime? startsAt, endsAt;
  final String? imageUrl;
  final bool hasUploadedImage;

  double? get percentage => targetRupiah == null || targetRupiah! <= 0
      ? null
      : totalCollectedRupiah / targetRupiah! * 100;
  double? get progress =>
      percentage == null ? null : (percentage! / 100).clamp(0, 1).toDouble();

  factory DonationCampaign.fromJson(Object? value, {Uri? baseUri}) {
    if (value is! Map ||
        value['id'] is! String ||
        value['title'] is! String ||
        value['description'] is! String ||
        value['organizer'] is! String ||
        value['location'] is! String ||
        value['total_verified_rupiah'] is! num ||
        (value['target_rupiah'] != null && value['target_rupiah'] is! num) ||
        (value['starts_at'] != null && value['starts_at'] is! String) ||
        (value['ends_at'] != null && value['ends_at'] is! String) ||
        (value['image_url'] != null && value['image_url'] is! String) ||
        !['draft', 'published', 'closed'].contains(value['status'])) {
      throw const FormatException('Format kampanye donasi tidak valid.');
    }
    final raw = value['image_url'] as String?;
    String? image;
    if (raw != null && raw.isNotEmpty) {
      final parsed = Uri.tryParse(raw);
      image = parsed?.isAbsolute == true
          ? raw
          : baseUri?.resolve(raw).toString();
      final uri = image == null ? null : Uri.tryParse(image);
      if (uri == null ||
          !uri.isAbsolute ||
          !['http', 'https'].contains(uri.scheme) ||
          uri.host.isEmpty) {
        throw const FormatException('URL gambar kampanye tidak valid.');
      }
    }
    DateTime? date(String key) {
      final rawDate = value[key] as String?;
      return rawDate == null ? null : DateTime.tryParse(rawDate);
    }

    final starts = date('starts_at'), ends = date('ends_at');
    if ((value['starts_at'] != null && starts == null) ||
        (value['ends_at'] != null && ends == null)) {
      throw const FormatException('Periode kampanye tidak valid.');
    }
    return DonationCampaign(
      id: value['id'] as String,
      title: value['title'] as String,
      description: value['description'] as String,
      organizer: value['organizer'] as String,
      location: value['location'] as String,
      totalCollectedRupiah: (value['total_verified_rupiah'] as num).toInt(),
      targetRupiah: (value['target_rupiah'] as num?)?.toInt(),
      startsAt: starts,
      endsAt: ends,
      imageUrl: image,
      hasUploadedImage:
          raw?.startsWith('/api/donation-campaign-image.php?') ?? false,
      status: value['status'] as String,
    );
  }
}

class DonationPaymentAccount {
  const DonationPaymentAccount({
    required this.bankName,
    required this.accountName,
    required this.accountNumber,
    this.instructions = '',
  });
  final String bankName, accountName, accountNumber, instructions;
  factory DonationPaymentAccount.fromJson(Object? value) {
    if (value is! Map ||
        value['bank_name'] is! String ||
        value['account_name'] is! String ||
        value['account_number'] is! String ||
        (value['instructions'] != null && value['instructions'] is! String)) {
      throw const FormatException('Informasi rekening tidak valid.');
    }
    return DonationPaymentAccount(
      bankName: value['bank_name'] as String,
      accountName: value['account_name'] as String,
      accountNumber: value['account_number'] as String,
      instructions: (value['instructions'] as String?) ?? '',
    );
  }
}

class DonationConfirmation {
  const DonationConfirmation({
    required this.id,
    required this.campaignId,
    required this.campaignTitle,
    required this.amountRupiah,
    required this.status,
    required this.submittedAt,
    required this.donorName,
    required this.donorContact,
    required this.isAnonymous,
    required this.proofUrl,
    required this.history,
  });
  final String id, campaignId, campaignTitle, status, submittedAt;
  final int amountRupiah;
  final String? donorName, donorContact, proofUrl;
  final bool isAnonymous;
  final List<Map<String, Object?>> history;
  factory DonationConfirmation.fromJson(Object? value, {Uri? baseUri}) {
    if (value is! Map ||
        value['id'] is! String ||
        value['campaign_id'] is! String ||
        value['campaign_title'] is! String ||
        value['amount_rupiah'] is! num ||
        value['status'] is! String ||
        value['submitted_at'] is! String ||
        value['is_anonymous'] is! bool ||
        value['proof_url'] is! String ||
        !['pending', 'verified', 'rejected'].contains(value['status']) ||
        (value['donor_name'] != null && value['donor_name'] is! String) ||
        (value['donor_contact'] != null && value['donor_contact'] is! String)) {
      throw const FormatException('Data konfirmasi donasi tidak valid.');
    }
    final rows = value['history'];
    return DonationConfirmation(
      id: value['id'] as String,
      campaignId: value['campaign_id'] as String,
      campaignTitle: value['campaign_title'] as String,
      amountRupiah: (value['amount_rupiah'] as num).toInt(),
      status: value['status'] as String,
      submittedAt: value['submitted_at'] as String,
      donorName: value['donor_name'] as String?,
      donorContact: value['donor_contact'] as String?,
      isAnonymous: value['is_anonymous'] as bool,
      proofUrl: baseUri?.resolve(value['proof_url'] as String).toString(),
      history: rows is List
          ? rows
                .whereType<Map>()
                .map((r) => Map<String, Object?>.from(r))
                .toList()
          : const [],
    );
  }
}

String formatDonationDate(DateTime? date) {
  if (date == null) return 'Periode belum ditentukan';
  final d = date.toUtc().add(const Duration(hours: 7));
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}
