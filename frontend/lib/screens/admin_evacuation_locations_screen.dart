import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/evacuation_location.dart';
import '../services/admin_auth_client.dart';
import '../services/admin_map_location_provider.dart';
import '../services/evacuation_geocoding_service.dart';
import '../theme/app_theme.dart';

export '../services/admin_map_location_provider.dart'
    show AdminMapLocationProvider, DeviceAdminMapLocationProvider;

class AdminEvacuationLocationsScreen extends StatefulWidget {
  const AdminEvacuationLocationsScreen({
    super.key,
    required this.client,
    required this.onSessionExpired,
  });

  final AdminAuthClient client;
  final VoidCallback onSessionExpired;

  @override
  State<AdminEvacuationLocationsScreen> createState() =>
      _AdminEvacuationLocationsScreenState();
}

class _AdminEvacuationLocationsScreenState
    extends State<AdminEvacuationLocationsScreen> {
  final _search = TextEditingController();
  List<EvacuationLocation> _locations = const [];
  String _query = '';
  String? _error;
  bool _loading = true;
  bool _sessionExpired = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_sessionExpired) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final locations = await widget.client.fetchEvacuationLocations();
      if (!mounted) return;
      setState(() {
        _locations = locations;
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
        _error = 'Daftar lokasi evakuasi gagal dimuat. Coba lagi.';
      });
    }
  }

  List<EvacuationLocation> get _visible {
    final query = _query.trim().toLowerCase();
    return _locations
        .where(
          (location) =>
              query.isEmpty ||
              '${location.name} ${location.area} ${location.subdistrict ?? ''} ${location.address ?? ''}'
                  .toLowerCase()
                  .contains(query),
        )
        .toList();
  }

  Future<void> _openForm({EvacuationLocation? location}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AdminEvacuationLocationFormScreen(
          client: widget.client,
          onSessionExpired: widget.onSessionExpired,
          location: location,
        ),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final locations = _visible;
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
                    key: const Key('admin-evacuation-search'),
                    controller: _search,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      labelText: 'Cari lokasi atau wilayah',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  );
                  final actions = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                        key: const Key('admin-evacuation-refresh'),
                        tooltip: 'Muat ulang',
                        onPressed: _loading ? null : _load,
                        icon: const Icon(Icons.refresh),
                      ),
                      const SizedBox(width: 6),
                      FilledButton.icon(
                        key: const Key('admin-evacuation-add'),
                        onPressed: _loading ? null : () => _openForm(),
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah Lokasi'),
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
                      searchExpanded(search),
                      const SizedBox(width: 10),
                      actions,
                    ],
                  );
                },
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        key: Key('admin-evacuation-loading'),
                      ),
                    )
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error!,
                              key: const Key('admin-evacuation-error'),
                              textAlign: TextAlign.center,
                            ),
                            if (!_sessionExpired) ...[
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                key: const Key('admin-evacuation-retry'),
                                onPressed: _load,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Coba lagi'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : locations.isEmpty
                  ? Center(
                      child: Card(
                        key: const Key('admin-evacuation-empty'),
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Text(
                            _locations.isEmpty
                                ? 'Belum ada lokasi evakuasi yang dikelola.'
                                : 'Tidak ada lokasi yang cocok dengan pencarian.',
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      key: const Key('admin-evacuation-list'),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: locations.length,
                      itemBuilder: (context, index) {
                        final location = locations[index];
                        return Card(
                          key: Key('admin-evacuation-${location.id}'),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFFE2F1FF),
                              child: Icon(
                                _locationIcon(location.category),
                                color: AppTheme.primary,
                              ),
                            ),
                            title: Text(
                              location.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${location.area} • ${_locationTypeLabel(location.category)} • ${location.isActive ? 'Aktif' : 'Nonaktif'}',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _openForm(location: location),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget searchExpanded(Widget child) => Expanded(child: child);

class AdminEvacuationLocationFormScreen extends StatefulWidget {
  const AdminEvacuationLocationFormScreen({
    super.key,
    required this.client,
    required this.onSessionExpired,
    this.location,
    this.geocodingService,
    this.locationProvider = const DeviceAdminMapLocationProvider(),
  });

  final AdminAuthClient client;
  final VoidCallback onSessionExpired;
  final EvacuationLocation? location;
  final EvacuationGeocodingService? geocodingService;
  final AdminMapLocationProvider locationProvider;

  @override
  State<AdminEvacuationLocationFormScreen> createState() =>
      _AdminEvacuationLocationFormScreenState();
}

typedef EvacuationPickerLocationProvider = AdminMapLocationProvider;
typedef DeviceEvacuationPickerLocationProvider = DeviceAdminMapLocationProvider;

class _AdminEvacuationLocationFormScreenState
    extends State<AdminEvacuationLocationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mapController = MapController();
  final _mapKey = GlobalKey();
  final _placeQuery = TextEditingController();
  late final _name = TextEditingController(text: widget.location?.name);
  late final _area = TextEditingController(text: widget.location?.area);
  late final _subdistrict = TextEditingController(
    text: widget.location?.subdistrict,
  );
  late final _address = TextEditingController(text: widget.location?.address);
  late final _latitude = TextEditingController(
    text: widget.location?.latitude.toString(),
  );
  late final _longitude = TextEditingController(
    text: widget.location?.longitude.toString(),
  );
  late final _facilities = TextEditingController(
    text: widget.location?.facilities?.join(', '),
  );
  late final _capacity = TextEditingController(
    text: widget.location?.capacity?.toString(),
  );
  late final _contact = TextEditingController(text: widget.location?.contact);
  late final _hours = TextEditingController(
    text: widget.location?.operatingHours,
  );
  late final _status = TextEditingController(
    text: widget.location?.operationalStatus,
  );
  late final _source = TextEditingController(text: widget.location?.source);
  late EvacuationCategory _category =
      widget.location?.category ?? EvacuationCategory.evacuationPoint;
  late bool _active = widget.location?.isActive ?? true;
  bool _saving = false;
  bool _searchingPlaces = false;
  bool _reverseGeocoding = false;
  bool _pointSelected = false;
  LatLng? _selectedPoint;
  LatLng? _pendingCameraPoint;
  MapCamera? _mapCamera;
  double _mapZoom = 7.1;
  String? _searchError;
  String? _locationError;
  String? _suggestedAddress;
  List<EvacuationPlaceMatch> _placeResults = const [];
  int _reverseRequestSequence = 0;
  String? _error;
  Map<String, String> _fieldErrors = const {};

  EvacuationGeocodingService get _geocoder =>
      widget.geocodingService ?? widget.client;

  static const _initialMapCenter = LatLng(-0.7, 100.35);

  void _moveMapTo(LatLng point) {
    _pendingCameraPoint = point;
    try {
      _mapController.move(point, 15);
      _pendingCameraPoint = null;
    } catch (_) {
      // The map may not be attached yet after the scroll layout changes.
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

  @override
  void dispose() {
    for (final controller in [
      _name,
      _area,
      _subdistrict,
      _address,
      _latitude,
      _longitude,
      _facilities,
      _capacity,
      _contact,
      _hours,
      _status,
      _source,
      _placeQuery,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final location = widget.location;
    if (location != null &&
        location.latitude.isFinite &&
        location.latitude >= -90 &&
        location.latitude <= 90 &&
        location.longitude.isFinite &&
        location.longitude >= -180 &&
        location.longitude <= 180) {
      _pointSelected = true;
      _selectedPoint = location.point;
      _mapZoom = 15;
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
    _fieldErrors = {..._fieldErrors}
      ..remove('latitude')
      ..remove('longitude');
  }

  Future<void> _selectPoint(LatLng point) async {
    _setPointFields(point);
    final sequence = ++_reverseRequestSequence;
    if (mounted) {
      setState(() {
        _locationError = null;
        _suggestedAddress = null;
        _reverseGeocoding = true;
      });
    }
    try {
      final address = await _geocoder.reverse(point);
      if (!mounted || sequence != _reverseRequestSequence) return;
      setState(() {
        _suggestedAddress = address;
        _reverseGeocoding = false;
      });
    } on AdminAuthException catch (error) {
      if (!mounted || sequence != _reverseRequestSequence) return;
      if (error.statusCode == 401) {
        widget.onSessionExpired();
      }
      setState(() {
        _locationError =
            'Alamat otomatis tidak tersedia. Alamat tetap dapat diisi manual.';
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
        _searchError = 'Pencarian gagal. Kata kunci tetap tersimpan; pilih titik di peta atau isi alamat manual.';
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
            'Lokasi perangkat akan menggantikan titik yang dipilih pada peta.',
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
    final camera = _mapCamera;
    final current = _selectedPoint;
    if (current == null) return;
    LatLng point;
    if (renderObject is RenderBox && camera != null) {
      final offset = renderObject.globalToLocal(details.globalPosition);
      point = camera.screenOffsetToLatLng(offset);
    } else {
      final latitudeRadians = current.latitude * math.pi / 180;
      final cosine = math.max(0.01, math.cos(latitudeRadians));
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

  String? _requiredText(String? value, String field) =>
      value == null || value.trim().isEmpty ? '$field wajib diisi.' : null;

  String? _coordinate(
    String? value, {
    required double min,
    required double max,
    required String label,
  }) {
    if (!_pointSelected) return 'Pilih titik lokasi pada peta.';
    final parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || !parsed.isFinite || parsed < min || parsed > max) {
      return '$label harus antara $min dan $max.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
      _fieldErrors = const {};
    });
    final payload = <String, Object?>{
      if (widget.location != null) 'id': widget.location!.id,
      'name': _name.text.trim(),
      'location_type': _category == EvacuationCategory.post
          ? 'post'
          : 'evacuation_point',
      'area': _area.text.trim(),
      'subdistrict': _emptyToNull(_subdistrict.text),
      'address': _emptyToNull(_address.text),
      'latitude': double.parse(_latitude.text.trim()),
      'longitude': double.parse(_longitude.text.trim()),
      'facilities': _facilities.text.trim().isEmpty
          ? null
          : _facilities.text
                .split(',')
                .map((item) => item.trim())
                .where((item) => item.isNotEmpty)
                .toList(),
      'capacity': _capacity.text.trim().isEmpty
          ? null
          : int.parse(_capacity.text.trim()),
      'contact': _emptyToNull(_contact.text),
      'operating_hours': _emptyToNull(_hours.text),
      'operational_status': _emptyToNull(_status.text),
      'source_name': _emptyToNull(_source.text),
      'is_active': _active,
    };
    try {
      if (widget.location == null) {
        await widget.client.createEvacuationLocation(payload..remove('id'));
      } else {
        await widget.client.updateEvacuationLocation(payload);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        widget.onSessionExpired();
        return;
      }
      setState(() {
        _error = error.message;
        _fieldErrors = error.fieldErrors;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Lokasi gagal disimpan. Periksa isian dan coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _serverError(String field) => _fieldErrors[field];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('admin-evacuation-form-back'),
        tooltip: 'Kembali',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: Text(
        widget.location == null
            ? 'Tambah Lokasi Evakuasi'
            : 'Edit Lokasi Evakuasi',
      ),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              DropdownButtonFormField<EvacuationCategory>(
                key: const Key('admin-evacuation-type'),
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Jenis lokasi',
                  border: OutlineInputBorder(),
                ).copyWith(errorText: _serverError('location_type')),
                items: const [
                  DropdownMenuItem(
                    value: EvacuationCategory.evacuationPoint,
                    child: Text('Titik Evakuasi'),
                  ),
                  DropdownMenuItem(
                    value: EvacuationCategory.post,
                    child: Text('Posko'),
                  ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _category = value ?? _category),
              ),
              const SizedBox(height: 12),
              _field(
                _name,
                'Nama lokasi',
                'admin-evacuation-name',
                validator: (value) => _requiredText(value, 'Nama lokasi'),
                serverError: _serverError('name'),
              ),
              const SizedBox(height: 12),
              _field(
                _area,
                'Kota/Kabupaten',
                'admin-evacuation-area',
                validator: (value) => _requiredText(value, 'Kota/kabupaten'),
                serverError: _serverError('area'),
              ),
              const SizedBox(height: 12),
              _field(
                _subdistrict,
                'Kecamatan / nagari / kelurahan (opsional)',
                'admin-evacuation-subdistrict',
                serverError: _serverError('subdistrict'),
              ),
              const SizedBox(height: 12),
              _field(
                _address,
                'Alamat (opsional)',
                'admin-evacuation-address',
                serverError: _serverError('address'),
              ),
              const SizedBox(height: 18),
              _buildLocationPicker(),
              const SizedBox(height: 12),
              _field(
                _latitude,
                'Lintang',
                'admin-evacuation-latitude',
                readOnly: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                validator: (value) =>
                    _coordinate(value, min: -90, max: 90, label: 'Lintang'),
                serverError: _serverError('latitude'),
              ),
              const SizedBox(height: 12),
              _field(
                _longitude,
                'Bujur',
                'admin-evacuation-longitude',
                readOnly: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                validator: (value) =>
                    _coordinate(value, min: -180, max: 180, label: 'Bujur'),
                serverError: _serverError('longitude'),
              ),
              const SizedBox(height: 12),
              _field(
                _facilities,
                'Fasilitas terverifikasi (pisahkan dengan koma)',
                'admin-evacuation-facilities',
                serverError: _serverError('facilities'),
              ),
              const SizedBox(height: 12),
              _field(
                _capacity,
                'Kapasitas (opsional)',
                'admin-evacuation-capacity',
                keyboardType: TextInputType.number,
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) return null;
                  final n = int.tryParse(value!.trim());
                  return n == null || n < 0
                      ? 'Kapasitas harus bilangan bulat nonnegatif.'
                      : null;
                },
                serverError: _serverError('capacity'),
              ),
              const SizedBox(height: 12),
              _field(
                _contact,
                'Kontak (opsional)',
                'admin-evacuation-contact',
                keyboardType: TextInputType.phone,
                serverError: _serverError('contact'),
              ),
              const SizedBox(height: 12),
              _field(
                _hours,
                'Jam operasional (opsional)',
                'admin-evacuation-hours',
                serverError: _serverError('operating_hours'),
              ),
              const SizedBox(height: 12),
              _field(
                _status,
                'Status operasional terverifikasi (opsional)',
                'admin-evacuation-status',
                serverError: _serverError('operational_status'),
              ),
              const SizedBox(height: 12),
              _field(
                _source,
                'Sumber informasi (opsional)',
                'admin-evacuation-source',
                serverError: _serverError('source_name'),
              ),
              if (widget.location != null)
                SwitchListTile(
                  key: const Key('admin-evacuation-active'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tampilkan pada daftar publik'),
                  value: _active,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _active = value),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    key: const Key('admin-evacuation-form-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              FilledButton(
                key: const Key('admin-evacuation-save'),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Simpan Lokasi'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label,
    String key, {
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    String? serverError,
    bool readOnly = false,
  }) => TextFormField(
    key: Key(key),
    controller: controller,
    keyboardType: keyboardType,
    readOnly: readOnly,
    validator: validator ?? (serverError == null ? null : (_) => serverError),
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      errorText: serverError,
    ),
  );

  Widget _buildLocationPicker() {
    final point = _selectedPoint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Pilih lokasi pada peta',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        const Text(
          'Cari tempat di Sumatera Barat atau ketuk peta. Geser pin untuk menyesuaikan titik. Nama lokasi tetap Anda isi dan konfirmasi.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('admin-evacuation-place-query'),
                controller: _placeQuery,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _searchPlaces(),
                decoration: const InputDecoration(
                  labelText: 'Nama tempat atau alamat',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const Key('admin-evacuation-place-search'),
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
              key: const Key('admin-evacuation-place-search-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (_placeResults.isNotEmpty)
          Card(
            key: const Key('admin-evacuation-place-results'),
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
              key: const Key('admin-evacuation-map'),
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
                          key: const Key('admin-evacuation-map-pin'),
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
            'Peta © OpenStreetMap contributors. Pencarian alamat memakai OpenStreetMap Nominatim; hasilnya perlu diperiksa admin.',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          key: const Key('admin-evacuation-use-current-location'),
          onPressed: _saving ? null : _useCurrentLocation,
          icon: const Icon(Icons.my_location),
          label: const Text('Gunakan lokasi saya'),
        ),
        if (point != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Titik terpilih: ${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}',
              key: const Key('admin-evacuation-selected-coordinate'),
            ),
          )
        else
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Titik belum dipilih. Ketuk peta sebelum menyimpan.',
              key: Key('admin-evacuation-point-required'),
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
              key: const Key('admin-evacuation-address-suggestion'),
              leading: const Icon(Icons.place),
              title: const Text('Saran alamat dari OpenStreetMap'),
              subtitle: Text(_suggestedAddress!),
              trailing: TextButton(
                key: const Key('admin-evacuation-use-suggested-address'),
                onPressed: () =>
                    setState(() => _address.text = _suggestedAddress!),
                child: const Text('Gunakan'),
              ),
            ),
          ),
        if (_locationError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _locationError!,
              key: const Key('admin-evacuation-location-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}

String? _emptyToNull(String value) =>
    value.trim().isEmpty ? null : value.trim();

IconData _locationIcon(EvacuationCategory category) => switch (category) {
  EvacuationCategory.evacuationPoint => Icons.place_outlined,
  EvacuationCategory.evacuationRoute => Icons.route_outlined,
  EvacuationCategory.post => Icons.home_work_outlined,
};

String _locationTypeLabel(EvacuationCategory category) => switch (category) {
  EvacuationCategory.evacuationPoint => 'Titik Evakuasi',
  EvacuationCategory.evacuationRoute => 'Jalur Evakuasi',
  EvacuationCategory.post => 'Posko',
};
