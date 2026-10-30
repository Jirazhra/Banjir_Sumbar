enum ImportantContactKind { phone, email, social }

enum ImportantContactGroup { emergency, email, social }

class ImportantContact {
  const ImportantContact({required this.id, required this.name, required this.organization, required this.description, required this.kind, required this.group, required this.value, required this.uri, required this.source, required this.checkedAt});

  final String id;
  final String name;
  final String organization;
  final String description;
  final ImportantContactKind kind;
  final ImportantContactGroup group;
  final String value;
  final Uri? uri;
  final String source;
  final DateTime checkedAt;

  bool get isUsable => value.trim().isNotEmpty && uri != null;
}

class ImportantContactDirectory {
  const ImportantContactDirectory._();

  static const checkedAtLabel = '24 Oktober 2026';
  static const sourceNote = 'Identitas dan kontak diperiksa pada kanal resmi instansi pada $checkedAtLabel.';
  static final contacts = <ImportantContact>[
    ImportantContact(
      id: 'pcc-112-padang', name: 'Layanan Darurat Terintegrasi • PCC 112 Kota Padang',
      organization: 'Pusat Komando dan Pengendalian Kota Padang',
      description: 'Bebas pulsa untuk bencana, kebakaran, kecelakaan, dan keadaan darurat medis.',
      kind: ImportantContactKind.phone, group: ImportantContactGroup.emergency,
      value: '112', uri: Uri(scheme: 'tel', path: '112'),
      source: 'https://sigap.padang.go.id/', checkedAt: DateTime(2026, 10, 24),
    ),
    ImportantContact(
      id: 'bpbd-padang', name: 'Call Center BPBD Kota Padang',
      organization: 'Badan Penanggulangan Bencana Daerah Kota Padang',
      description: 'Nomor pengaduan dan informasi BPBD Kota Padang.',
      kind: ImportantContactKind.phone, group: ImportantContactGroup.emergency,
      value: '(0751) 778775', uri: Uri(scheme: 'tel', path: '0751778775'),
      source: 'https://bpbd.padang.go.id/kontak', checkedAt: DateTime(2026, 10, 24),
    ),
    ImportantContact(
      id: 'sdabk-sumbar', name: 'Dinas Sumber Daya Air dan Bina Konstruksi',
      organization: 'Pemerintah Provinsi Sumatera Barat',
      description: 'Alamat email resmi Dinas SDABK Sumbar.',
      kind: ImportantContactKind.email, group: ImportantContactGroup.email,
      value: 'sdabk@sumbarprov.go.id', uri: Uri(scheme: 'mailto', path: 'sdabk@sumbarprov.go.id'),
      source: 'https://sdabk.sumbarprov.go.id/', checkedAt: DateTime(2026, 10, 24),
    ),
    ImportantContact(
      id: 'diskominfotik-sumbar', name: 'Instagram Diskominfotik Sumbar',
      organization: 'Dinas Komunikasi, Informatika dan Statistik Provinsi Sumatera Barat',
      description: 'Akun informasi resmi Diskominfotik Sumbar.',
      kind: ImportantContactKind.social, group: ImportantContactGroup.social,
      value: '@kominfosumbar', uri: Uri(scheme: 'https', host: 'www.instagram.com', path: '/kominfosumbar/'),
      source: 'https://diskominfotik.sumbarprov.go.id/', checkedAt: DateTime(2026, 10, 24),
    ),
  ];

  static List<ImportantContact> inGroup(ImportantContactGroup group) => contacts.where((contact) => contact.group == group).toList(growable: false);
}
