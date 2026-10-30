import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

export 'titik_evakuasi_screen_v2.dart'
    show
        TitikEvakuasiScreen,
        EvacuationOriginProvider,
        EvacuationLocationException,
        DeviceEvacuationOriginProvider;

enum _PlaceType { titik, jalur, posko }

class _Place {
  const _Place({required this.name, required this.area, required this.type});
  final String name;
  final String area;
  final _PlaceType type;
}

const _places = <_Place>[
  _Place(
    name: 'Contoh titik simulasi',
    area: 'Kota Padang',
    type: _PlaceType.titik,
  ),
  _Place(
    name: 'Contoh titik simulasi',
    area: 'Kota Bukittinggi',
    type: _PlaceType.titik,
  ),
  _Place(
    name: 'Contoh jalur simulasi',
    area: 'Kota Pariaman',
    type: _PlaceType.jalur,
  ),
  _Place(
    name: 'Contoh posko simulasi',
    area: 'Kabupaten Pesisir Selatan',
    type: _PlaceType.posko,
  ),
  _Place(
    name: 'Contoh titik simulasi',
    area: 'Kota Solok',
    type: _PlaceType.titik,
  ),
];

class LegacyTitikEvakuasiScreen extends StatefulWidget {
  const LegacyTitikEvakuasiScreen({super.key});

  @override
  State<LegacyTitikEvakuasiScreen> createState() =>
      _LegacyTitikEvakuasiScreenState();
}

class _LegacyTitikEvakuasiScreenState extends State<LegacyTitikEvakuasiScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  int _filter = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_Place> get _visiblePlaces => _places.where((place) {
    final matchesType = _filter == 0 || place.type.index == _filter - 1;
    final matchesQuery = '${place.name} ${place.area}'.toLowerCase().contains(
      _query.toLowerCase(),
    );
    return matchesType && matchesQuery;
  }).toList();

  @override
  Widget build(BuildContext context) {
    final places = _visiblePlaces;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('evacuation-back'),
          tooltip: 'Kembali ke beranda',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Titik Evakuasi'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Informasi peta dan lokasi',
            icon: const Icon(Icons.info_outline),
            onPressed: () => _showUnavailableInfo(context),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
            children: [
              const _SimulationNotice(),
              const SizedBox(height: 16),
              SegmentedButton<int>(
                key: const Key('evacuation-filter'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('Semua')),
                  ButtonSegment(value: 1, label: Text('Titik')),
                  ButtonSegment(value: 2, label: Text('Jalur')),
                  ButtonSegment(value: 3, label: Text('Posko')),
                ],
                selected: {_filter},
                onSelectionChanged: (selection) =>
                    setState(() => _filter = selection.first),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('evacuation-search'),
                controller: _searchController,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Cari wilayah',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 16),
              _MapUnavailableCard(onTap: () => _showUnavailableInfo(context)),
              const SizedBox(height: 16),
              const Text(
                'Daftar contoh wilayah',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 5),
              const Text(
                'Pilih kartu untuk melihat informasi detail dan data yang belum tersedia.',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 10),
              if (places.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Tidak ada contoh wilayah yang cocok dengan pencarian.',
                    ),
                  ),
                )
              else
                ...places.map(
                  (place) => _PlaceCard(
                    place: place,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            _TitikEvakuasiDetailScreen(place: place),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showUnavailableInfo(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Peta dan navigasi'),
        content: const Text(
          'Integrasi peta, GPS, dan rute belum tersedia. Daftar ini hanya contoh simulasi dan tidak boleh digunakan sebagai panduan evakuasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }
}

class _TitikEvakuasiDetailScreen extends StatelessWidget {
  const _TitikEvakuasiDetailScreen({required this.place});
  final _Place place;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('evacuation-detail-back'),
        tooltip: 'Kembali ke daftar',
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: const Text('Detail Evakuasi'),
      centerTitle: true,
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const _SimulationNotice(),
            const SizedBox(height: 16),
            Card(
              color: const Color(0xFFD7E9FC),
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _iconFor(place.type),
                      color: AppTheme.primary,
                      size: 42,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      place.name,
                      key: const Key('evacuation-detail-title'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(place.area, style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 12),
                    Chip(label: Text(_labelFor(place.type))),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            const _DetailRow(
              icon: Icons.pin_drop_outlined,
              label: 'Alamat / koordinat',
              value: 'Belum tersedia',
            ),
            const _DetailRow(
              icon: Icons.straighten,
              label: 'Jarak dan rute',
              value: 'Belum tersedia — GPS dan peta belum terintegrasi',
            ),
            const _DetailRow(
              icon: Icons.people_outline,
              label: 'Kapasitas',
              value: 'Belum tersedia',
            ),
            const _DetailRow(
              icon: Icons.phone_outlined,
              label: 'Kontak lokasi',
              value: 'Belum tersedia',
            ),
            const SizedBox(height: 14),
            const Text(
              'Nama dan wilayah pada halaman ini hanya data contoh, bukan fasilitas atau titik evakuasi yang telah diverifikasi.',
              style: TextStyle(color: AppTheme.textSecondary, height: 1.5),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('evacuation-route-unavailable'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Rute belum tersedia'),
                  content: const Text(
                    'Fungsi peta, GPS, jarak, dan rute belum terintegrasi. Hubungi petugas berwenang untuk informasi evakuasi.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Tutup'),
                    ),
                  ],
                ),
              ),
              icon: const Icon(Icons.directions_outlined),
              label: const Text('Rute belum tersedia'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SimulationNotice extends StatelessWidget {
  const _SimulationNotice();

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('evacuation-simulation-label'),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF1C2),
      borderRadius: BorderRadius.circular(14),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.warning_amber_rounded, color: Color(0xFF8A5A00)),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'Simulasi — bukan titik evakuasi resmi. Jangan gunakan daftar ini sebagai panduan evakuasi.',
            style: TextStyle(fontWeight: FontWeight.w700, height: 1.4),
          ),
        ),
      ],
    ),
  );
}

class _MapUnavailableCard extends StatelessWidget {
  const _MapUnavailableCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: Container(
      height: 170,
      decoration: BoxDecoration(
        color: const Color(0xFFE6EEF6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF9FB4C9)),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.map_outlined, size: 48, color: AppTheme.primary),
          SizedBox(height: 8),
          Text(
            'Peta belum tersedia',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 4),
          Text(
            'GPS dan rute belum terintegrasi',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ],
      ),
    ),
  );
}

class _PlaceCard extends StatelessWidget {
  const _PlaceCard({required this.place, required this.onTap});
  final _Place place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: CircleAvatar(
        backgroundColor: const Color(0xFFE2F1FF),
        child: Icon(_iconFor(place.type), color: AppTheme.primary),
      ),
      title: Text(
        place.name,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text('${place.area}\n${_labelFor(place.type)} • Simulasi'),
      isThreeLine: true,
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(icon, color: AppTheme.primary),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(value),
    ),
  );
}

IconData _iconFor(_PlaceType type) => switch (type) {
  _PlaceType.titik => Icons.place_outlined,
  _PlaceType.jalur => Icons.route_outlined,
  _PlaceType.posko => Icons.home_work_outlined,
};

String _labelFor(_PlaceType type) => switch (type) {
  _PlaceType.titik => 'Titik evakuasi contoh',
  _PlaceType.jalur => 'Jalur evakuasi contoh',
  _PlaceType.posko => 'Posko contoh',
};
