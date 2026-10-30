import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/admin_monitoring_station.dart';
import '../models/station_affected_area.dart';
import '../services/admin_auth_client.dart';
import '../services/admin_map_location_provider.dart';
import '../services/evacuation_geocoding_service.dart';
import '../theme/app_theme.dart';

class AdminStationsScreen extends StatefulWidget {
  const AdminStationsScreen({
    super.key,
    required this.client,
    required this.onSessionExpired,
  });

  final AdminAuthClient client;
  final VoidCallback onSessionExpired;

  @override
  State<AdminStationsScreen> createState() => _AdminStationsScreenState();
}

class _AdminStationsScreenState extends State<AdminStationsScreen> {
  final _search = TextEditingController();
  List<AdminMonitoringStation> _stations = const [];
  String _query = '';
  String? _error;
  bool _loading = true;
  bool _sessionExpired = false;

  @override
  void initState() {
    super.initState();
    _loadStations();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadStations() async {
    if (_sessionExpired) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final stations = await widget.client.fetchStations();
      if (!mounted) return;
      setState(() {
        _stations = stations;
        _loading = false;
      });
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        setState(() {
          _sessionExpired = true;
          _loading = false;
          _error = 'Sesi admin berakhir. Login kembali untuk melanjutkan.';
        });
        widget.onSessionExpired();
        return;
      }
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Daftar pos gagal dimuat. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  List<AdminMonitoringStation> get _visibleStations {
    final query = _query.trim().toLowerCase();
    return _stations.where((station) {
      return query.isEmpty ||
          '${station.name} ${station.area} ${station.streetName ?? ''}'
              .toLowerCase()
              .contains(query);
    }).toList();
  }

  Future<void> _addStation() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AdminStationFormScreen(
          client: widget.client,
          onSessionExpired: widget.onSessionExpired,
        ),
      ),
    );
    if (saved == true) await _loadStations();
  }

  Future<void> _openStation(AdminMonitoringStation station) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AdminStationDetailScreen(
          client: widget.client,
          stationId: station.id,
          onSessionExpired: widget.onSessionExpired,
        ),
      ),
    );
    if (mounted) await _loadStations();
  }

  @override
  Widget build(BuildContext context) {
    final stations = _visibleStations;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1050),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final search = TextField(
                    key: const Key('admin-station-search'),
                    controller: _search,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      labelText: 'Cari nama pos atau wilayah',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  );
                  final actions = Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                        key: const Key('admin-station-refresh'),
                        tooltip: 'Muat ulang',
                        onPressed: _loading ? null : _loadStations,
                        icon: const Icon(Icons.refresh),
                      ),
                      const SizedBox(width: 6),
                      FilledButton.icon(
                        key: const Key('admin-station-add'),
                        onPressed: _loading ? null : _addStation,
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah Pos'),
                      ),
                    ],
                  );
                  if (constraints.maxWidth < 560) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [search, const SizedBox(height: 8), actions],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: search),
                      const SizedBox(width: 10),
                      actions,
                    ],
                  );
                },
              ),
            ),
            Expanded(child: _buildContent(stations)),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(List<AdminMonitoringStation> stations) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(key: Key('admin-stations-loading')),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 46,
                color: AppTheme.primary,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                key: const Key('admin-stations-error'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              if (!_sessionExpired)
                OutlinedButton.icon(
                  key: const Key('admin-stations-retry'),
                  onPressed: _loadStations,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
            ],
          ),
        ),
      );
    }
    if (_stations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.sensors_outlined,
                size: 56,
                color: AppTheme.primary,
              ),
              const SizedBox(height: 12),
              const Text(
                'Belum ada pos pemantauan.',
                key: Key('admin-stations-empty'),
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tambahkan pos yang sudah memiliki data terverifikasi.',
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('admin-stations-empty-add'),
                onPressed: _addStation,
                icon: const Icon(Icons.add),
                label: const Text('Tambah Pos'),
              ),
            ],
          ),
        ),
      );
    }
    if (stations.isEmpty) {
      return const Center(
        child: Text(
          'Tidak ada pos yang cocok dengan pencarian.',
          key: Key('admin-stations-search-empty'),
        ),
      );
    }
    return ListView.builder(
      key: const Key('admin-stations-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: stations.length,
      itemBuilder: (context, index) => _AdminStationCard(
        station: stations[index],
        onTap: () => _openStation(stations[index]),
      ),
    );
  }
}

class _AdminStationCard extends StatelessWidget {
  const _AdminStationCard({required this.station, required this.onTap});
  final AdminMonitoringStation station;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final latest = <String>[];
    if (station.waterLevel != null) {
      latest.add('Muka air ${_number(station.waterLevel!.value)} cm');
    }
    if (station.rainfall != null) {
      latest.add('Hujan ${_number(station.rainfall!.value)} mm');
    }
    return Card(
      key: Key('admin-station-${station.id}'),
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFE2F1FF),
          child: Icon(Icons.sensors_outlined, color: AppTheme.primary),
        ),
        title: Text(
          station.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${station.area} • ${_stationTypeLabel(station.stationType)}\n${latest.isEmpty ? 'Belum ada pengukuran' : latest.join('  •  ')}',
        ),
        isThreeLine: true,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _statusLabel(station.status),
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class AdminStationFormScreen extends StatefulWidget {
  const AdminStationFormScreen({
    super.key,
    required this.client,
    required this.onSessionExpired,
    this.station,
    this.locationProvider = const DeviceAdminMapLocationProvider(),
  });
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;
  final AdminMonitoringStation? station;
  final AdminMapLocationProvider locationProvider;

  @override
  State<AdminStationFormScreen> createState() => _AdminStationFormScreenState();
}

class _AdminStationFormScreenState extends State<AdminStationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mapController = MapController();
  final _mapKey = GlobalKey();
  final _placeQuery = TextEditingController();
  late final _name = TextEditingController(text: widget.station?.name ?? '');
  late final _area = TextEditingController(text: widget.station?.area ?? '');
  late final _street = TextEditingController(
    text: widget.station?.streetName ?? '',
  );
  late final _latitude = TextEditingController(
    text: widget.station?.latitude.toString() ?? '',
  );
  late final _longitude = TextEditingController(
    text: widget.station?.longitude.toString() ?? '',
  );
  late final _source = TextEditingController(
    text: widget.station?.sourceName ?? '',
  );
  late final _waterReference = TextEditingController(
    text: widget.station?.waterLevelReference ?? '',
  );
  late final _waterReferenceSource = TextEditingController(
    text: widget.station?.waterLevelReferenceSource ?? '',
  );
  late final _referenceVerifiedAt = TextEditingController(
    text:
        widget.station?.waterLevelReferenceVerifiedAt?.toIso8601String() ?? '',
  );
  late final _thresholdSource = TextEditingController(
    text: widget.station?.thresholdSourceName ?? '',
  );
  late final _staleAfter = TextEditingController(
    text: widget.station?.measurementStaleAfterMinutes?.toString() ?? '',
  );
  late final _waspada = TextEditingController(
    text: widget.station?.thresholdsCm?['waspada']?.toString() ?? '',
  );
  late final _siaga = TextEditingController(
    text: widget.station?.thresholdsCm?['siaga']?.toString() ?? '',
  );
  late final _bahaya = TextEditingController(
    text: widget.station?.thresholdsCm?['bahaya']?.toString() ?? '',
  );
  late LatLng? _selectedPoint = _validSavedPoint();
  bool _pointSelected = false;
  bool _searchingPlaces = false;
  bool _reverseGeocoding = false;
  LatLng? _pendingCameraPoint;
  MapCamera? _mapCamera;
  double _mapZoom = 7.1;
  String? _searchError;
  String? _locationError;
  String? _suggestedAddress;
  List<EvacuationPlaceMatch> _placeResults = const [];
  int _reverseRequestSequence = 0;
  late String _type = widget.station?.stationType ?? 'awlr';
  late bool _hasThresholds = widget.station?.thresholdsCm != null;
  bool _removeThresholds = false;
  Map<String, String> _serverErrors = const {};
  bool _saving = false;

  bool get _editing => widget.station != null;

  static const _initialMapCenter = LatLng(-0.7, 100.35);

  LatLng? _validSavedPoint() {
    final station = widget.station;
    if (station == null ||
        !station.latitude.isFinite ||
        station.latitude < -90 ||
        station.latitude > 90 ||
        !station.longitude.isFinite ||
        station.longitude < -180 ||
        station.longitude > 180) {
      return null;
    }
    return LatLng(station.latitude, station.longitude);
  }

  EvacuationGeocodingService get _geocoder => widget.client;

  String _geocodingFailureMessage(AdminAuthException error) {
    if (error.statusCode == 401) {
      return 'Sesi admin berakhir. Login kembali sebelum mencari alamat.';
    }
    if (error.statusCode == 429) {
      return 'Layanan geocoding membatasi permintaan. ${error.message}';
    }
    if (error.statusCode == 404) {
      return 'Alamat untuk titik ini tidak ditemukan. Alamat tetap dapat diisi manual.';
    }
    if (error.statusCode == null) {
      return 'Tidak dapat menjangkau server geocoding. Periksa koneksi dan CORS.';
    }
    return error.message;
  }

  void _moveMapTo(LatLng point) {
    _pendingCameraPoint = point;
    try {
      _mapController.move(point, 15);
      _pendingCameraPoint = null;
    } catch (_) {
      // A form can be scrolled before the map attaches to the widget tree.
    }
  }

  void _mapPositionChanged(MapCamera camera) {
    _mapCamera = camera;
    _mapZoom = camera.zoom;
    final pending = _pendingCameraPoint;
    if (pending != null) {
      _pendingCameraPoint = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _moveMapTo(pending);
      });
    }
  }

  void _setPointFields(LatLng point) {
    if (!point.latitude.isFinite ||
        point.latitude < -90 ||
        point.latitude > 90 ||
        !point.longitude.isFinite ||
        point.longitude < -180 ||
        point.longitude > 180) {
      return;
    }
    _selectedPoint = point;
    _pointSelected = true;
    _latitude.text = point.latitude.toStringAsFixed(7);
    _longitude.text = point.longitude.toStringAsFixed(7);
  }

  Future<void> _selectPoint(LatLng point) async {
    _setPointFields(point);
    final sequence = ++_reverseRequestSequence;
    setState(() {
      _locationError = null;
      _suggestedAddress = null;
      _reverseGeocoding = true;
    });
    try {
      final address = await _geocoder.reverse(point);
      if (!mounted || sequence != _reverseRequestSequence) return;
      setState(() {
        _suggestedAddress = address;
        _reverseGeocoding = false;
      });
    } on AdminAuthException catch (error) {
      if (!mounted || sequence != _reverseRequestSequence) return;
      if (error.statusCode == 401) widget.onSessionExpired();
      setState(() {
        _locationError =
            'Alamat otomatis tidak tersedia. ${_geocodingFailureMessage(error)}';
        _reverseGeocoding = false;
      });
    } catch (_) {
      if (!mounted || sequence != _reverseRequestSequence) return;
      setState(() {
        _locationError =
            'Alamat otomatis tidak tersedia. Alamat tetap dapat diisi manual.';
        _reverseGeocoding = false;
      });
    }
  }

  Future<void> _searchPlaces() async {
    final query = _placeQuery.text.trim();
    if (query.length < 3) {
      setState(() {
        _searchError = 'Masukkan minimal 3 karakter nama tempat atau alamat.';
        _placeResults = const [];
      });
      return;
    }
    setState(() {
      _searchingPlaces = true;
      _searchError = null;
      _placeResults = const [];
    });
    try {
      final results = await _geocoder.search(query);
      if (!mounted) return;
      setState(() {
        _placeResults = results;
        _searchError = results.isEmpty
            ? 'Tidak ada hasil di Sumatera Barat. Coba kata kunci lain atau pilih titik di peta.'
            : null;
        _searchingPlaces = false;
      });
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) widget.onSessionExpired();
      setState(() {
        _searchError =
            'Pencarian gagal. ${_geocodingFailureMessage(error)} Kata kunci tetap tersimpan; pilih titik di peta atau isi alamat manual.';
        _searchingPlaces = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searchError = 'Pencarian gagal. Kata kunci tetap tersimpan; pilih titik di peta atau isi alamat manual.';
        _searchingPlaces = false;
      });
    }
  }

  Future<void> _useCurrentLocation() async {
    if (_pointSelected) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Ganti titik terpilih?'),
          content: const Text(
            'Lokasi perangkat akan menggantikan titik pos yang dipilih.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Ganti titik'),
            ),
          ],
        ),
      );
      if (replace != true || !mounted) return;
    }
    setState(() => _locationError = null);
    try {
      final point = await widget.locationProvider.currentPosition();
      if (!mounted) return;
      _moveMapTo(point);
      await _selectPoint(point);
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) widget.onSessionExpired();
      setState(() => _locationError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _locationError =
            'Lokasi perangkat tidak tersedia. Pilih titik pada peta.',
      );
    }
  }

  void _dragSelectedPin(DragUpdateDetails details) {
    final renderObject = _mapKey.currentContext?.findRenderObject();
    final current = _selectedPoint;
    if (current == null) return;
    final camera = _mapCamera;
    late final LatLng point;
    if (renderObject is RenderBox && camera != null) {
      point = camera.screenOffsetToLatLng(
        renderObject.globalToLocal(details.globalPosition),
      );
    } else {
      final radians = current.latitude * math.pi / 180;
      final cosine = math.max(0.01, math.cos(radians));
      final metersPerPixel = 156543.03392 * cosine / math.pow(2, _mapZoom);
      point = LatLng(
        current.latitude - details.delta.dy * metersPerPixel / 111320,
        current.longitude +
            details.delta.dx * metersPerPixel / (111320 * cosine),
      );
    }
    _setPointFields(point);
    if (mounted) setState(() {});
  }

  Future<void> _finishPinDrag(DraggableDetails details) async {
    final point = _selectedPoint;
    if (point != null) await _selectPoint(point);
  }

  @override
  void initState() {
    super.initState();
    final point = _selectedPoint;
    if (point != null) {
      _pointSelected = true;
      _mapZoom = 15;
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _area,
      _street,
      _placeQuery,
      _latitude,
      _longitude,
      _source,
      _waterReference,
      _waterReferenceSource,
      _referenceVerifiedAt,
      _thresholdSource,
      _staleAfter,
      _waspada,
      _siaga,
      _bahaya,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _required(String? value, String label, {int max = 160}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return '$label wajib diisi.';
    if (trimmed.length > max) return '$label maksimal $max karakter.';
    return null;
  }

  String? _coordinate(String? value, {required bool latitude}) {
    if (!_pointSelected) {
      return 'Pilih titik pos pada peta.';
    }
    final number = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
    if (number == null || !number.isFinite) {
      return 'Masukkan koordinat yang valid.';
    }
    if (latitude
        ? number < -90 || number > 90
        : number < -180 || number > 180) {
      return latitude
          ? 'Lintang harus antara -90 dan 90.'
          : 'Bujur harus antara -180 dan 180.';
    }
    return null;
  }

  String? _threshold(String? value, String label) {
    final parsed = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
    if (parsed == null || parsed <= 0) {
      return '$label harus berupa angka positif.';
    }
    final parts = (value ?? '').trim().replaceAll(',', '.').split('.');
    if (parts.length > 1 && parts[1].length > 2) {
      return 'Gunakan maksimal dua angka desimal.';
    }
    return null;
  }

  bool get _thresholdConfigurationChanged {
    final station = widget.station;
    if (station == null || _removeThresholds) return true;
    final thresholds = station.thresholdsCm;
    return _hasThresholds != (thresholds != null) ||
        (_hasThresholds &&
            (double.tryParse(_waspada.text.trim().replaceAll(',', '.')) !=
                    thresholds?['waspada'] ||
                double.tryParse(_siaga.text.trim().replaceAll(',', '.')) !=
                    thresholds?['siaga'] ||
                double.tryParse(_bahaya.text.trim().replaceAll(',', '.')) !=
                    thresholds?['bahaya'] ||
                _thresholdSource.text.trim() !=
                    (station.thresholdSourceName ?? '') ||
                _waterReference.text.trim() !=
                    (station.waterLevelReference ?? '') ||
                _waterReferenceSource.text.trim() !=
                    (station.waterLevelReferenceSource ?? '') ||
                _referenceVerifiedAt.text.trim() !=
                    (station.waterLevelReferenceVerifiedAt?.toIso8601String() ??
                        '')));
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final latitude = double.parse(_latitude.text.trim().replaceAll(',', '.'));
    final longitude = double.parse(_longitude.text.trim().replaceAll(',', '.'));
    final payload = <String, Object?>{
      'name': _name.text.trim(),
      'area': _area.text.trim(),
      'street_name': _street.text.trim().isEmpty ? null : _street.text.trim(),
      'station_type': _type,
      'latitude': latitude,
      'longitude': longitude,
      'source_name': _source.text.trim().isEmpty ? null : _source.text.trim(),
      'measurement_stale_after_minutes': _staleAfter.text.trim().isEmpty
          ? null
          : int.tryParse(_staleAfter.text.trim()),
    };
    if (!_editing) {
      payload.addAll({
        'water_level_reference': _waterReference.text.trim().isEmpty
            ? null
            : _waterReference.text.trim(),
        'water_level_reference_source':
            _waterReferenceSource.text.trim().isEmpty
            ? null
            : _waterReferenceSource.text.trim(),
        'water_level_reference_verified_at':
            _referenceVerifiedAt.text.trim().isEmpty
            ? null
            : _referenceVerifiedAt.text.trim(),
        'threshold_source_name':
            _hasThresholds && _thresholdSource.text.trim().isNotEmpty
            ? _thresholdSource.text.trim()
            : null,
        'threshold_waspada_cm': _hasThresholds
            ? double.parse(_waspada.text.trim().replaceAll(',', '.'))
            : null,
        'threshold_siaga_cm': _hasThresholds
            ? double.parse(_siaga.text.trim().replaceAll(',', '.'))
            : null,
        'threshold_bahaya_cm': _hasThresholds
            ? double.parse(_bahaya.text.trim().replaceAll(',', '.'))
            : null,
      });
    } else if (_removeThresholds) {
      payload.addAll({
        'threshold_waspada_cm': null,
        'threshold_siaga_cm': null,
        'threshold_bahaya_cm': null,
        'threshold_source_name': null,
      });
    } else if (_hasThresholds && _thresholdConfigurationChanged) {
      payload.addAll({
        'water_level_reference': _waterReference.text.trim().isEmpty
            ? null
            : _waterReference.text.trim(),
        'water_level_reference_source':
            _waterReferenceSource.text.trim().isEmpty
            ? null
            : _waterReferenceSource.text.trim(),
        'water_level_reference_verified_at':
            _referenceVerifiedAt.text.trim().isEmpty
            ? null
            : _referenceVerifiedAt.text.trim(),
        'threshold_source_name': _thresholdSource.text.trim().isEmpty
            ? null
            : _thresholdSource.text.trim(),
        'threshold_waspada_cm': double.tryParse(
          _waspada.text.trim().replaceAll(',', '.'),
        ),
        'threshold_siaga_cm': double.tryParse(
          _siaga.text.trim().replaceAll(',', '.'),
        ),
        'threshold_bahaya_cm': double.tryParse(
          _bahaya.text.trim().replaceAll(',', '.'),
        ),
      });
    }
    if (_editing) {
      payload['id'] = widget.station!.id;
      payload['is_active'] = true;
    }
    setState(() {
      _saving = true;
      _serverErrors = const {};
    });
    try {
      late final String id;
      if (_editing) {
        await widget.client.updateStation(payload);
        id = widget.station!.id;
      } else {
        id = await widget.client.createStation(payload);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _editing
                ? 'Pos berhasil diperbarui.'
                : 'Pos berhasil dibuat ($id).',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        widget.onSessionExpired();
      } else {
        setState(() {
          _serverErrors = error.fieldErrors;
          _saving = false;
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pos gagal disimpan. Periksa koneksi lalu coba lagi.'),
        ),
      );
    }
  }

  InputDecoration _decoration(String label, String key) => InputDecoration(
    labelText: label,
    border: const OutlineInputBorder(),
    errorText: _serverErrors[key],
  );

  Widget _buildLocationPicker() {
    final point = _selectedPoint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Pilih lokasi pos',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('station-place-query'),
                controller: _placeQuery,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _searchPlaces(),
                decoration: const InputDecoration(
                  labelText: 'Cari nama tempat atau alamat di Sumatera Barat',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const Key('station-place-search'),
              tooltip: 'Cari tempat',
              onPressed: _searchingPlaces ? null : _searchPlaces,
              icon: _searchingPlaces
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search),
            ),
          ],
        ),
        if (_searchError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _searchError!,
              key: const Key('station-place-search-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (_placeResults.isNotEmpty)
          Card(
            key: const Key('station-place-results'),
            child: Column(
              children: _placeResults
                  .map(
                    (result) => ListTile(
                      leading: const Icon(Icons.place_outlined),
                      title: Text(
                        result.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        result.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        setState(() => _placeResults = const []);
                        _moveMapTo(result.point);
                        _selectPoint(result.point);
                      },
                    ),
                  )
                  .toList(),
            ),
          ),
        const SizedBox(height: 10),
        SizedBox(
          key: _mapKey,
          height: 300,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: FlutterMap(
              key: const Key('station-location-map'),
              mapController: _mapController,
              options: MapOptions(
                initialCenter: point ?? _initialMapCenter,
                initialZoom: point == null ? 7.1 : 15,
                minZoom: 5,
                maxZoom: 19,
                onPositionChanged: (camera, _) => _mapPositionChanged(camera),
                onTap: (_, tappedPoint) => _selectPoint(tappedPoint),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.banjir_sumbar',
                  maxNativeZoom: 19,
                ),
                if (point != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: point,
                        width: 54,
                        height: 58,
                        child: Draggable<LatLng>(
                          key: const Key('station-location-map-pin'),
                          data: point,
                          feedback: const Icon(
                            Icons.location_pin,
                            color: Color(0xFFD32F2F),
                            size: 46,
                          ),
                          childWhenDragging: const Icon(
                            Icons.location_pin,
                            color: Color(0xFFD32F2F),
                            size: 46,
                          ),
                          onDragUpdate: _dragSelectedPin,
                          onDragEnd: _finishPinDrag,
                          child: const Icon(
                            Icons.location_pin,
                            color: Color(0xFFD32F2F),
                            size: 46,
                          ),
                        ),
                      ),
                    ],
                  ),
                RichAttributionWidget(
                  alignment: AttributionAlignment.bottomRight,
                  attributions: [
                    TextSourceAttribution('© OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 5),
          child: Text(
            'Peta © OpenStreetMap contributors. Hasil pencarian alamat bukan bukti status pos resmi; periksa lokasi dan isi nama pos berdasarkan verifikasi admin.',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          key: const Key('station-use-current-location'),
          onPressed: _saving ? null : _useCurrentLocation,
          icon: const Icon(Icons.my_location),
          label: const Text('Gunakan lokasi saya'),
        ),
        if (point != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Titik terpilih: ${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}',
              key: const Key('station-selected-coordinate'),
            ),
          )
        else
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Titik belum dipilih. Ketuk peta sebelum menyimpan.',
              key: Key('station-point-required'),
            ),
          ),
        if (_reverseGeocoding)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Mencoba mencari alamat untuk pin…'),
          ),
        if (_suggestedAddress != null)
          Card(
            child: ListTile(
              key: const Key('station-address-suggestion'),
              leading: const Icon(Icons.place),
              title: const Text('Saran alamat dari OpenStreetMap'),
              subtitle: Text(_suggestedAddress!),
              trailing: TextButton(
                key: const Key('station-use-suggested-address'),
                onPressed: () =>
                    setState(() => _street.text = _suggestedAddress!),
                child: const Text('Gunakan'),
              ),
            ),
          ),
        if (_locationError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _locationError!,
              key: const Key('station-location-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_editing ? 'Edit Pos' : 'Tambah Pos'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                key: const Key('station-name'),
                controller: _name,
                decoration: _decoration('Nama pos', 'name'),
                validator: (value) => _required(value, 'Nama pos'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('station-area'),
                controller: _area,
                decoration: _decoration('Wilayah / kabupaten / kota', 'area'),
                validator: (value) => _required(value, 'Wilayah'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('station-street'),
                controller: _street,
                maxLength: 200,
                decoration: _decoration(
                  'Alamat / nama jalan (opsional)',
                  'street_name',
                ),
              ),
              const SizedBox(height: 14),
              _buildLocationPicker(),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                key: const Key('station-type'),
                initialValue: _type,
                decoration: _decoration('Tipe stasiun', 'station_type'),
                items: const [
                  DropdownMenuItem(
                    value: 'awlr',
                    child: Text('AWLR — tinggi muka air'),
                  ),
                  DropdownMenuItem(
                    value: 'arr',
                    child: Text('ARR — curah hujan'),
                  ),
                  DropdownMenuItem(
                    value: 'awlr_arr',
                    child: Text('AWLR dan ARR — keduanya'),
                  ),
                  DropdownMenuItem(
                    value: 'cctv',
                    child: Text('CCTV — tanpa pengukuran hidrologi'),
                  ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _type = value ?? _type),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final latitude = TextFormField(
                    key: const Key('station-latitude'),
                    controller: _latitude,
                    readOnly: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: _decoration('Lintang (latitude)', 'latitude'),
                    validator: (value) => _coordinate(value, latitude: true),
                  );
                  final longitude = TextFormField(
                    key: const Key('station-longitude'),
                    controller: _longitude,
                    readOnly: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: _decoration('Bujur (longitude)', 'longitude'),
                    validator: (value) => _coordinate(value, latitude: false),
                  );
                  if (constraints.maxWidth < 520) {
                    return Column(
                      children: [
                        latitude,
                        const SizedBox(height: 14),
                        longitude,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: latitude),
                      const SizedBox(width: 12),
                      Expanded(child: longitude),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('station-source'),
                controller: _source,
                decoration: _decoration(
                  'Sumber data / ambang (opsional)',
                  'source_name',
                ),
              ),
              if (_type == 'awlr' || _type == 'awlr_arr') ...[
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('station-water-level-reference'),
                  controller: _waterReference,
                  decoration:
                      _decoration(
                        'Acuan tinggi muka air (opsional)',
                        'water_level_reference',
                      ).copyWith(
                        helperText: 'Jelaskan titik nol/patok sesuai dokumen pos. Biarkan kosong jika belum diketahui.',
                      ),
                  maxLength: 255,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  key: const Key('station-water-level-reference-source'),
                  controller: _waterReferenceSource,
                  decoration: _decoration(
                    'Sumber dokumen acuan',
                    'water_level_reference_source',
                  ),
                  maxLength: 255,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  key: const Key('station-water-level-reference-verified'),
                  controller: _referenceVerifiedAt,
                  decoration: _decoration(
                    'Waktu verifikasi acuan (ISO 8601 +07:00)',
                    'water_level_reference_verified_at',
                  ).copyWith(helperText: 'Kosongkan bila belum diverifikasi.'),
                ),
                const SizedBox(height: 10),
              ],
              TextFormField(
                key: const Key('station-freshness-minutes'),
                controller: _staleAfter,
                keyboardType: TextInputType.number,
                decoration:
                    _decoration(
                      'Batas kesegaran (menit, opsional)',
                      'measurement_stale_after_minutes',
                    ).copyWith(
                      helperText:
                          'Kosong berarti status tidak diklaim terkini.',
                    ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      key: const Key('station-threshold-toggle'),
                      value: _hasThresholds,
                      onChanged: _saving
                          ? null
                          : (value) => setState(() {
                              _hasThresholds = value;
                              if (value) _removeThresholds = false;
                            }),
                      title: const Text('Atur ambang status (opsional)'),
                      subtitle: const Text(
                        'Isi hanya berdasarkan acuan resmi pos.',
                      ),
                    ),
                    if (_editing &&
                        !_hasThresholds &&
                        widget.station?.thresholdsCm != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: CheckboxListTile(
                          key: const Key('station-threshold-delete'),
                          contentPadding: EdgeInsets.zero,
                          value: _removeThresholds,
                          title: const Text('Hapus ambang yang tersimpan'),
                          subtitle: const Text(
                            'Tanpa pilihan ini, ambang lama tetap dipertahankan.',
                          ),
                          onChanged: _saving
                              ? null
                              : (value) => setState(
                                  () => _removeThresholds = value ?? false,
                                ),
                        ),
                      ),
                    if (_hasThresholds)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          children: [
                            TextFormField(
                              key: const Key('station-threshold-source'),
                              controller: _thresholdSource,
                              decoration: _decoration(
                                'Sumber resmi ambang',
                                'threshold_source_name',
                              ),
                              validator: (value) =>
                                  _thresholdConfigurationChanged &&
                                      (value ?? '').trim().isEmpty
                                  ? 'Cantumkan sumber resmi ambang.'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              key: const Key('station-threshold-waspada'),
                              controller: _waspada,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: _decoration(
                                'Waspada (cm)',
                                'threshold_waspada_cm',
                              ),
                              validator: (value) =>
                                  _thresholdConfigurationChanged
                                  ? _threshold(value, 'Ambang Waspada')
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              key: const Key('station-threshold-siaga'),
                              controller: _siaga,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: _decoration(
                                'Siaga (cm)',
                                'threshold_siaga_cm',
                              ),
                              validator: (value) =>
                                  _thresholdConfigurationChanged
                                  ? _threshold(value, 'Ambang Siaga')
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              key: const Key('station-threshold-bahaya'),
                              controller: _bahaya,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: _decoration(
                                'Bahaya (cm)',
                                'threshold_bahaya_cm',
                              ),
                              validator: (value) =>
                                  _thresholdConfigurationChanged
                                  ? _threshold(value, 'Ambang Bahaya')
                                  : null,
                            ),
                            if (_serverErrors['thresholds_cm'] != null)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    _serverErrors['thresholds_cm']!,
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error,
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 8),
                            const Text(
                              'Urutan: Waspada ≤ Siaga ≤ Bahaya. Sumber resmi wajib dicantumkan.',
                              style: TextStyle(color: AppTheme.textSecondary),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                key: const Key('station-save'),
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_saving ? 'Menyimpan…' : 'Simpan Pos'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AdminAffectedAreasPanel extends StatefulWidget {
  const _AdminAffectedAreasPanel({
    required this.stationId,
    required this.client,
    required this.onSessionExpired,
  });

  final String stationId;
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;

  @override
  State<_AdminAffectedAreasPanel> createState() =>
      _AdminAffectedAreasPanelState();
}

class _AdminAffectedAreasPanelState extends State<_AdminAffectedAreasPanel> {
  bool _loading = true;
  String? _error;
  List<StationAffectedArea> _areas = const [];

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
      final areas = await widget.client.fetchStationAffectedAreas(
        widget.stationId,
      );
      if (!mounted) return;
      setState(() {
        _areas = areas;
        _loading = false;
      });
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) widget.onSessionExpired();
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Daerah terdampak gagal dimuat.';
        _loading = false;
      });
    }
  }

  Future<void> _edit([StationAffectedArea? area]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _AffectedAreaFormDialog(
        client: widget.client,
        stationId: widget.stationId,
        area: area,
        onSessionExpired: widget.onSessionExpired,
      ),
    );
    if (saved == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Card(
    key: const Key('admin-affected-areas-panel'),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Daerah terdampak',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              FilledButton.icon(
                key: const Key('admin-affected-area-add'),
                onPressed: () => _edit(),
                icon: const Icon(Icons.add),
                label: const Text('Tambah'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_error != null)
            Row(
              children: [
                Expanded(
                  child: Text(_error!, key: const Key('admin-affected-error')),
                ),
                IconButton(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Coba lagi',
                ),
              ],
            )
          else if (_areas.isEmpty)
            const Text('Belum ada informasi daerah terdampak untuk pos ini.')
          else
            for (final area in _areas)
              ListTile(
                key: Key('admin-affected-area-${area.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(area.areaName),
                subtitle: Text(
                  '${area.conditionDescription}\nSumber: ${area.sourceName}\nDiperbarui ${_adminFormatWib(area.updatedAt)}',
                ),
                isThreeLine: true,
                trailing: IconButton(
                  tooltip: 'Ubah informasi wilayah',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _edit(area),
                ),
              ),
        ],
      ),
    ),
  );
}

class _AffectedAreaFormDialog extends StatefulWidget {
  const _AffectedAreaFormDialog({
    required this.client,
    required this.stationId,
    required this.onSessionExpired,
    this.area,
  });

  final AdminAuthClient client;
  final String stationId;
  final StationAffectedArea? area;
  final VoidCallback onSessionExpired;

  @override
  State<_AffectedAreaFormDialog> createState() =>
      _AffectedAreaFormDialogState();
}

class _AffectedAreaFormDialogState extends State<_AffectedAreaFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _condition;
  late final TextEditingController _source;
  final Map<String, String> _errors = {};
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.area?.areaName ?? '');
    _condition = TextEditingController(
      text: widget.area?.conditionDescription ?? '',
    );
    _source = TextEditingController(text: widget.area?.sourceName ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _condition.dispose();
    _source.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
      _errors.clear();
    });
    try {
      await widget.client.saveStationAffectedArea(
        stationId: widget.stationId,
        id: widget.area?.id,
        areaName: _name.text.trim(),
        conditionDescription: _condition.text.trim(),
        sourceName: _source.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) widget.onSessionExpired();
      setState(() {
        _saving = false;
        _error = error.fieldErrors.isEmpty ? error.message : null;
        _errors.addAll(error.fieldErrors);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Informasi gagal disimpan. Isian tetap tersedia; coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.area == null ? 'Tambah daerah terdampak' : 'Ubah daerah terdampak',
    ),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('affected-area-name'),
              controller: _name,
              maxLength: 180,
              decoration: InputDecoration(
                labelText: 'Nama wilayah',
                errorText: _errors['area_name'],
              ),
            ),
            TextField(
              key: const Key('affected-area-condition'),
              controller: _condition,
              maxLength: 4000,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: 'Keterangan kondisi',
                errorText: _errors['condition_description'],
              ),
            ),
            TextField(
              key: const Key('affected-area-source'),
              controller: _source,
              maxLength: 180,
              decoration: InputDecoration(
                labelText: 'Sumber informasi',
                errorText: _errors['source_name'],
              ),
            ),
            if (widget.area != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Pembaruan terakhir: ${_adminFormatWib(widget.area!.updatedAt)}',
                ),
              ),
            if (_error != null)
              Text(_error!, key: const Key('affected-area-form-error')),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Simpan'),
      ),
    ],
  );
}

String _adminFormatWib(DateTime instant) {
  final value = instant.toUtc().add(const Duration(hours: 7));
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(value.day)}-${two(value.month)}-${value.year} ${two(value.hour)}:${two(value.minute)} WIB';
}

class AdminStationDetailScreen extends StatefulWidget {
  const AdminStationDetailScreen({
    super.key,
    required this.client,
    required this.stationId,
    required this.onSessionExpired,
  });
  final AdminAuthClient client;
  final String stationId;
  final VoidCallback onSessionExpired;

  @override
  State<AdminStationDetailScreen> createState() =>
      _AdminStationDetailScreenState();
}

class _AdminStationDetailScreenState extends State<AdminStationDetailScreen> {
  AdminMonitoringStation? _station;
  String? _error;
  bool _loading = true;
  bool _sessionExpired = false;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    if (_sessionExpired) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final station = await widget.client.fetchStationDetail(widget.stationId);
      if (mounted) {
        setState(() {
          _station = station;
          _loading = false;
        });
      }
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        _sessionExpired = true;
        widget.onSessionExpired();
        return;
      }
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Detail pos gagal dimuat.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _edit() async {
    final station = _station;
    if (station == null) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AdminStationFormScreen(
          client: widget.client,
          station: station,
          onSessionExpired: widget.onSessionExpired,
        ),
      ),
    );
    if (saved == true && mounted) await _loadDetail();
  }

  Future<void> _recordMeasurement(
    bool rainfall, {
    StationMeasurement? correction,
  }) async {
    final station = _station;
    if (station == null) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _StationMeasurementDialog(
        client: widget.client,
        stationId: station.id,
        rainfall: rainfall,
        correction: correction,
        onSessionExpired: widget.onSessionExpired,
      ),
    );
    if (saved == true && mounted) await _loadDetail();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        _station?.name ?? 'Detail Pos',
        overflow: TextOverflow.ellipsis,
      ),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          key: const Key('admin-station-detail-refresh'),
          tooltip: 'Muat ulang',
          onPressed: _loading ? null : _loadDetail,
          icon: const Icon(Icons.refresh),
        ),
        IconButton(
          key: const Key('admin-station-edit'),
          tooltip: 'Edit pos',
          onPressed: _loading || _station == null ? null : _edit,
          icon: const Icon(Icons.edit_outlined),
        ),
      ],
    ),
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(
              key: Key('admin-station-detail-loading'),
            ),
          )
        : _error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, key: const Key('admin-station-detail-error')),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _loadDetail,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          )
        : _station == null
        ? const Center(child: Text('Pos tidak ditemukan.'))
        : _buildDetail(_station!),
  );

  Widget _buildDetail(AdminMonitoringStation station) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 860),
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    station.area,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  _detailLine('Tipe', _stationTypeLabel(station.stationType)),
                  _detailLine(
                    'Lokasi',
                    [station.area, station.streetName]
                        .whereType<String>()
                        .where((item) => item.trim().isNotEmpty)
                        .join(', '),
                  ),
                  _detailLine(
                    'Koordinat',
                    '${station.latitude}, ${station.longitude}',
                  ),
                  _detailLine(
                    'Sumber',
                    station.sourceName ?? 'Belum dicantumkan',
                  ),
                  _detailLine('Status', _statusLabel(station.status)),
                  if (station.thresholdsCm != null)
                    _detailLine(
                      'Ambang (cm)',
                      'Waspada ${_number(station.thresholdsCm!['waspada']!)} • Siaga ${_number(station.thresholdsCm!['siaga']!)} • Bahaya ${_number(station.thresholdsCm!['bahaya']!)}',
                    ),
                  if (station.supportsWaterLevel)
                    _detailLine(
                      'Acuan muka air',
                      station.waterLevelReference == null
                          ? 'Belum diketahui / belum diverifikasi'
                          : '${station.waterLevelReference} • ${station.waterLevelReferenceSource ?? 'Sumber belum dicantumkan'}',
                    ),
                  _detailLine(
                    'Kesegaran',
                    station.measurementStaleAfterMinutes == null
                        ? 'Belum ditetapkan; waktu observasi saja yang ditampilkan'
                        : '${station.measurementStaleAfterMinutes} menit',
                  ),
                ],
              ),
            ),
          ),
          if (station.supportsWaterLevel) ...[
            _measurementSummary(
              title: 'Tinggi muka air',
              unit: 'cm',
              reading: station.waterLevel,
              history: station.waterLevelHistory,
              onAdd: () => _recordMeasurement(false),
              valueKey: 'value_cm',
            ),
          ],
          if (station.supportsRainfall) ...[
            _measurementSummary(
              title: 'Pengamatan curah hujan',
              unit: 'mm',
              reading: station.rainfall,
              history: station.rainfallHistory,
              onAdd: () => _recordMeasurement(true),
              valueKey: 'value_mm',
            ),
          ],
          if (station.stationType == 'cctv')
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Pos CCTV tidak memiliki formulir pengukuran muka air atau curah hujan.',
                ),
              ),
            ),
          _AdminAffectedAreasPanel(
            stationId: station.id,
            client: widget.client,
            onSessionExpired: widget.onSessionExpired,
          ),
        ],
      ),
    ),
  );

  Widget _detailLine(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );

  Widget _measurementSummary({
    required String title,
    required String unit,
    required StationMeasurement? reading,
    required List<StationMeasurement> history,
    required VoidCallback onAdd,
    required String valueKey,
  }) {
    final label = title == 'Tinggi muka air'
        ? 'Mencatat tinggi muka air'
        : 'Mencatat pengamatan hujan';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final addButton = FilledButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add),
                  label: Text(label),
                );
                final heading = Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                );
                if (constraints.maxWidth < 520) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      heading,
                      const SizedBox(height: 8),
                      Align(alignment: Alignment.centerRight, child: addButton),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: heading),
                    addButton,
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            Text(
              reading == null
                  ? 'Belum ada pengukuran.'
                  : 'Terbaru: ${_number(reading.value)} $unit • waktu pengamatan ${_formatWib(reading.measuredAt)}${reading.periodStart != null && reading.periodEnd != null ? ' • periode ${_formatWib(reading.periodStart!)}–${_formatWib(reading.periodEnd!)}' : ''}${reading.recordedAt == null ? '' : ' • dicatat ${_formatWib(reading.recordedAt!)}'}${reading.sourceName == null ? ' • sumber belum diketahui' : ' • sumber ${reading.sourceName}'}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ExpansionTile(
              key: Key('admin-history-$valueKey'),
              tilePadding: EdgeInsets.zero,
              title: Text('Riwayat 24 jam (${history.length})'),
              children: history.isEmpty
                  ? const [
                      Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('Belum ada riwayat untuk ditampilkan.'),
                      ),
                    ]
                  : history
                        .map(
                          (item) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('${_number(item.value)} $unit'),
                            subtitle: Text(
                              '${item.periodStart != null && item.periodEnd != null ? 'Periode ${_formatWib(item.periodStart!)}–${_formatWib(item.periodEnd!)} · ' : ''}${item.recordedAt == null ? 'Waktu pencatatan lama tidak diketahui' : 'Dicatat ${_formatWib(item.recordedAt!)}'} · ${item.sourceName ?? 'Sumber belum diketahui'}${item.dataClassification == 'unclassified_legacy' ? ' · data lama belum terklasifikasi' : ''}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_formatWib(item.measuredAt)),
                                if (item.id != null)
                                  IconButton(
                                    key: Key('station-correct-${item.id}'),
                                    tooltip: 'Koreksi pengukuran',
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                    ),
                                    onPressed: () => _recordMeasurement(
                                      title == 'Pengamatan curah hujan',
                                      correction: item,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _StationMeasurementDialog extends StatefulWidget {
  const _StationMeasurementDialog({
    required this.client,
    required this.stationId,
    required this.rainfall,
    this.correction,
    required this.onSessionExpired,
  });
  final AdminAuthClient client;
  final String stationId;
  final bool rainfall;
  final StationMeasurement? correction;
  final VoidCallback onSessionExpired;

  @override
  State<_StationMeasurementDialog> createState() =>
      _StationMeasurementDialogState();
}

class _StationMeasurementDialogState extends State<_StationMeasurementDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _value = TextEditingController(
    text: widget.correction?.value.toString() ?? '',
  );
  late final _source = TextEditingController(
    text: widget.correction?.sourceName ?? '',
  );
  final _correctionReason = TextEditingController();
  DateTime? _wibDateTime;
  DateTime? _periodStart;
  DateTime? _periodEnd;
  bool? _isTraining;
  Map<String, String> _serverErrors = const {};
  String? _timeError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    DateTime asWib(DateTime value) =>
        value.toUtc().add(const Duration(hours: 7));
    _wibDateTime = widget.correction == null
        ? null
        : asWib(widget.correction!.measuredAt);
    _periodStart = widget.correction?.periodStart == null
        ? null
        : asWib(widget.correction!.periodStart!);
    _periodEnd = widget.correction?.periodEnd == null
        ? null
        : asWib(widget.correction!.periodEnd!);
  }

  @override
  void dispose() {
    _value.dispose();
    _source.dispose();
    _correctionReason.dispose();
    super.dispose();
  }

  Future<void> _chooseDateTime() async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    final initial =
        _wibDateTime ??
        DateTime(now.year, now.month, now.day, now.hour, now.minute);
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: 'Pilih tanggal (WIB)',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
      helpText: 'Pilih waktu (WIB)',
    );
    if (time == null || !mounted) return;
    setState(() {
      _wibDateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _timeError = null;
      _serverErrors = {..._serverErrors}..remove('measured_at');
    });
  }

  Future<void> _choosePeriodTime(bool start) async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    final selected = start ? _periodStart : _periodEnd;
    final initial = selected ?? _wibDateTime ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: start
          ? 'Pilih awal periode (WIB)'
          : 'Pilih akhir periode (WIB)',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
      helpText: start
          ? 'Waktu awal periode (WIB)'
          : 'Waktu akhir periode (WIB)',
    );
    if (time == null || !mounted) return;
    setState(() {
      final value = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      if (start) {
        _periodStart = value;
      } else {
        _periodEnd = value;
      }
    });
  }

  String? _validateValue(String? input) {
    final value = double.tryParse((input ?? '').trim().replaceAll(',', '.'));
    if (value == null) return 'Masukkan nilai angka.';
    if (value < 0) return 'Nilai tidak boleh negatif.';
    final parts = (input ?? '').trim().replaceAll(',', '.').split('.');
    if (parts.length > 1 && parts[1].length > 2) {
      return 'Gunakan maksimal dua angka desimal.';
    }
    if (value > 99999999.99) return 'Nilai melebihi batas yang didukung.';
    return null;
  }

  String _isoWib(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}T${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}:00+07:00';

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final dateTime = _wibDateTime;
    if (dateTime == null) {
      setState(() => _timeError = 'Pilih waktu pencatatan dalam WIB.');
      return;
    }
    if (_source.text.trim().isEmpty) {
      setState(
        () => _serverErrors = {
          'source_name': 'Sumber/catatan sumber wajib diisi.',
        },
      );
      return;
    }
    if (_isTraining == null) {
      setState(
        () => _serverErrors = {'is_training': 'Pilih klasifikasi data.'},
      );
      return;
    }
    if (widget.rainfall && (_periodStart == null || _periodEnd == null)) {
      setState(
        () => _timeError = 'Pilih awal dan akhir periode akumulasi dalam WIB.',
      );
      return;
    }
    if (widget.rainfall && !_periodEnd!.isAfter(_periodStart!)) {
      setState(() => _timeError = 'Akhir periode harus setelah awal periode.');
      return;
    }
    final asUtc = DateTime.utc(
      dateTime.year,
      dateTime.month,
      dateTime.day,
      dateTime.hour,
      dateTime.minute,
    ).subtract(const Duration(hours: 7));
    if (asUtc.isAfter(DateTime.now().toUtc())) {
      setState(
        () => _timeError = 'Waktu pencatatan tidak boleh di masa depan.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _serverErrors = const {};
      _timeError = null;
    });
    final value = double.parse(_value.text.trim().replaceAll(',', '.'));
    try {
      if (widget.rainfall) {
        await widget.client.recordRainfall(
          stationId: widget.stationId,
          valueMm: value,
          measuredAt: _isoWib(dateTime),
          periodStart: _isoWib(_periodStart!),
          periodEnd: _isoWib(_periodEnd!),
          sourceName: _source.text.trim(),
          isTraining: _isTraining!,
          correctionOfId: widget.correction?.id,
          correctionReason: widget.correction == null
              ? null
              : _correctionReason.text.trim(),
        );
      } else {
        await widget.client.recordWaterLevel(
          stationId: widget.stationId,
          valueCm: value,
          measuredAt: _isoWib(dateTime),
          sourceName: _source.text.trim(),
          isTraining: _isTraining!,
          correctionOfId: widget.correction?.id,
          correctionReason: widget.correction == null
              ? null
              : _correctionReason.text.trim(),
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        Navigator.of(context).pop(false);
        widget.onSessionExpired();
      } else {
        setState(() {
          _saving = false;
          _serverErrors = error.fieldErrors;
          _timeError = error.fieldErrors['measured_at'];
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pengukuran gagal disimpan. Periksa koneksi lalu coba lagi.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rainfall = widget.rainfall;
    final label = rainfall ? 'Pengamatan curah hujan' : 'Tinggi muka air';
    final unit = rainfall ? 'mm' : 'cm';
    return AlertDialog(
      title: Text(
        widget.correction == null ? 'Catat $label' : 'Koreksi $label',
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('station-measurement-value'),
                controller: _value,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '$label ($unit)',
                  border: const OutlineInputBorder(),
                  errorText: _serverErrors[rainfall ? 'value_mm' : 'value_cm'],
                ),
                validator: _validateValue,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('station-measurement-source'),
                controller: _source,
                decoration: InputDecoration(
                  labelText: 'Sumber / catatan pengamatan',
                  border: const OutlineInputBorder(),
                  errorText: _serverErrors['source_name'],
                ),
                maxLength: 255,
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Sumber/catatan sumber wajib diisi.'
                    : null,
              ),
              DropdownButtonFormField<bool>(
                key: const Key('station-measurement-classification'),
                initialValue: _isTraining,
                decoration: InputDecoration(
                  labelText: 'Klasifikasi data',
                  border: const OutlineInputBorder(),
                  errorText: _serverErrors['is_training'],
                ),
                items: const [
                  DropdownMenuItem(value: false, child: Text('Operasional')),
                  DropdownMenuItem(value: true, child: Text('Latihan / tes')),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _isTraining = value),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                key: const Key('station-measurement-time'),
                onPressed: _saving ? null : _chooseDateTime,
                icon: const Icon(Icons.schedule),
                label: Text(
                  _wibDateTime == null
                      ? 'Pilih waktu pengamatan (WIB)'
                      : '${_formatWallTime(_wibDateTime!)} WIB',
                ),
              ),
              if (_timeError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _timeError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (rainfall) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  key: const Key('station-rain-period-start'),
                  onPressed: _saving ? null : () => _choosePeriodTime(true),
                  icon: const Icon(Icons.first_page),
                  label: Text(
                    _periodStart == null
                        ? 'Pilih awal periode (WIB)'
                        : 'Awal: ${_formatWallTime(_periodStart!)} WIB',
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('station-rain-period-end'),
                  onPressed: _saving ? null : () => _choosePeriodTime(false),
                  icon: const Icon(Icons.last_page),
                  label: Text(
                    _periodEnd == null
                        ? 'Pilih akhir periode (WIB)'
                        : 'Akhir: ${_formatWallTime(_periodEnd!)} WIB',
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Nilai adalah akumulasi mm untuk rentang yang dipilih.',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                ),
              ],
              if (widget.correction != null) ...[
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('station-measurement-correction-reason'),
                  controller: _correctionReason,
                  decoration: const InputDecoration(
                    labelText: 'Alasan koreksi',
                    border: OutlineInputBorder(),
                  ),
                  maxLength: 500,
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Alasan koreksi wajib diisi.'
                      : null,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('station-measurement-submit'),
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Simpan'),
        ),
      ],
    );
  }
}

String _stationTypeLabel(String type) => switch (type) {
  'awlr' => 'AWLR • tinggi muka air',
  'arr' => 'ARR • curah hujan',
  'awlr_arr' => 'AWLR dan ARR',
  'cctv' => 'CCTV',
  _ => type,
};

String _statusLabel(String? status) => switch (status) {
  'normal' => 'Normal',
  'waspada' => 'Waspada',
  'siaga' => 'Siaga',
  'bahaya' => 'Bahaya',
  _ => 'Status belum ditentukan',
};

String _number(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');

String _formatWib(DateTime instant) =>
    _formatWallTime(instant.toUtc().add(const Duration(hours: 7)));

String _formatWallTime(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
