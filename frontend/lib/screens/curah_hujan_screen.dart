import 'package:flutter/material.dart';

import '../models/sitaba_station.dart';
import '../services/monitoring_station_api_client.dart';
import '../services/settings_navigation.dart';
import '../services/sitaba_station_api_client.dart';
import '../theme/app_theme.dart';
import '../utils/sitaba_demo_data.dart';
import '../utils/sitaba_station_presentation.dart';
import '../widgets/app_bottom_navigation_bar.dart';
import 'donation_screen.dart';
import 'sitaba_detail_pos_screen.dart';

enum _RainView { today, extreme }

class CurahHujanScreen extends StatefulWidget {
  const CurahHujanScreen({super.key, this.sitabaClient, this.apiClient});

  final SitabaStationApiClient? sitabaClient;

  // Compatibility with existing tests/call sites using the old constructor.
  // The new rainfall demo reads SITABA stations instead.
  final MonitoringStationApiClient? apiClient;

  @override
  State<CurahHujanScreen> createState() => _CurahHujanScreenState();
}

class _CurahHujanScreenState extends State<CurahHujanScreen> {
  late final SitabaStationApiClient _client =
      widget.sitabaClient ?? SitabaStationApiClient();
  final TextEditingController _searchController = TextEditingController();

  SitabaStationsResponse? _response;
  String _search = '';
  String _area = 'Semua kota';
  _RainView _view = _RainView.today;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _client.fetchStations();
      if (!mounted) return;
      setState(() {
        _response = response;
        _loading = false;
      });
    } on SitabaStationApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Data lokasi belum dapat dimuat.';
        _loading = false;
      });
    }
  }

  // Skenario simulasi curah hujan terakumulasi 24 jam (cm),
  // bukan pengukuran resmi dan bukan tinggi muka air.
  // Identitas pos diambil dari SITABA; nilai ditetapkan secara eksplisit
  // agar konsisten, bukan diacak atau diturunkan dari hash nama.
  double _rainfallCm(SitabaStation station) {
    final name = sitabaDisplayName(station.name).toLowerCase();
    if (name.contains('kuranji')) return 3.2;
    if (name.contains('bungus')) return 2.8;
    if (name.contains('anai')) return 2.4;
    if (name.contains('antokan')) return 1.9;
    if (name.contains('mangor')) return 1.5;
    if (name.contains('bangko')) return 1.1;
    // Pos lain belum memiliki skenario simulasi yang disepakati.
    return 0;
  }

  List<SitabaStation> get _all => _response?.stations ?? <SitabaStation>[];

  String _stationArea(SitabaStation station) =>
      sitabaDemoFor(station)?.area ?? station.manager;

  List<String> get _areas {
    final areas = _all.map(_stationArea).toSet().toList()..sort();
    return ['Semua kota', ...areas];
  }

  List<SitabaStation> get _visible {
    final query = _search.trim().toLowerCase();
    final rows = _all.where((station) {
      final area = _stationArea(station);
      final matchesArea = _area == 'Semua kota' || area == _area;
      final matchesSearch =
          query.isEmpty ||
          '${sitabaDisplayName(station.name)} $area'.toLowerCase().contains(
            query,
          );
      final matchesView =
          _view == _RainView.today || _rainfallCm(station) >= 1.5;
      return matchesArea && matchesSearch && matchesView;
    }).toList();
    rows.sort((a, b) {
      final rainCompare = _rainfallCm(b).compareTo(_rainfallCm(a));
      return rainCompare != 0
          ? rainCompare
          : sitabaDisplayName(a.name).compareTo(sitabaDisplayName(b.name));
    });
    return rows;
  }

  void _openDetail(SitabaStation station) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SitabaDetailPosScreen(
          station: station,
          cacheStale: _response?.cacheStale ?? false,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _visible;
    return Scaffold(
      backgroundColor: const Color(0xFFF1F6FC),
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Curah Hujan'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
            onPressed: () => SettingsNavigation.open(context),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _tab('Hari Ini', _RainView.today, Icons.check),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _tab(
                      'Ekstrem',
                      _RainView.extreme,
                      Icons.thunderstorm_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              Text(
                'Intensitas Curah Hujan',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Intensitas pengukuran per lokasi · Sumatra Barat',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 18),
              TextField(
                key: const Key('rainfall-search'),
                controller: _searchController,
                onChanged: (value) => setState(() => _search = value),
                decoration: InputDecoration(
                  hintText: 'Cari lokasi',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _search = '');
                          },
                        ),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const Key('rainfall-city-filter'),
                initialValue: _area,
                decoration: const InputDecoration(
                  labelText: 'Wilayah',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: _areas
                    .map(
                      (area) => DropdownMenuItem(
                        value: area,
                        child: Text(area, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => _area = value ?? 'Semua kota'),
              ),
              const SizedBox(height: 18),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(36),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                _message(_error!)
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Menampilkan ${rows.length} dari ${_all.length} lokasi',
                        style: const TextStyle(color: AppTheme.textSecondary),
                      ),
                    ),
                    const Text(
                      'Urutan: tertinggi',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (rows.isEmpty)
                  _message(
                    _view == _RainView.extreme
                        ? 'Tidak ada lokasi yang masuk kategori ekstrem pada data simulasi.'
                        : 'Tidak ada lokasi yang sesuai pencarian.',
                  )
                else
                  ...rows.map((station) => _rainCard(station)),
                const SizedBox(height: 12),
                const Text(
                  'Data curah hujan dan kategori ekstrem adalah simulasi akademik, '
                  'bukan pengukuran resmi SITABA. Nama pos berasal dari SITABA. '
                  'Curah hujan berbeda dari tinggi muka air.',
                  style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNavigationBar(
        currentIndex: 1,
        onTap: (index) {
          if (index == 0) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          } else if (index == 2) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DonationScreen()),
            );
          } else if (index == 3) {
            Navigator.of(context).pushNamed('/reports');
          }
        },
      ),
    );
  }

  Widget _tab(String title, _RainView view, IconData icon) {
    final selected = _view == view;
    return OutlinedButton.icon(
      onPressed: () => setState(() => _view = view),
      icon: Icon(icon, size: 18),
      label: Text(title),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 13),
        backgroundColor: selected
            ? const Color(0xFFD8E5FA)
            : const Color(0xFFF1F6FC),
        foregroundColor: const Color(0xFF263747),
        side: BorderSide(color: selected ? AppTheme.primary : Colors.grey),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
    );
  }

  Widget _message(String message) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _load, child: const Text('Coba lagi')),
        ],
      ),
    ),
  );

  Widget _rainCard(SitabaStation station) {
    final rainfall = _rainfallCm(station);
    final isDry = rainfall == 0;
    final area = _stationArea(station);
    return Card(
      key: Key('rainfall-card-${station.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      color: const Color(0xFFD7E9FC),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openDetail(station),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: Colors.white,
                child: Icon(
                  isDry ? Icons.cloud_outlined : Icons.water_drop,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sitabaDisplayName(station.name),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      area,
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                    const Text(
                      'Simulasi · akumulasi 24 jam',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_formatRain(rainfall)} cm',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 3),
              const Icon(Icons.chevron_right, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatRain(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');
