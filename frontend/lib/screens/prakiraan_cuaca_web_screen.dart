part of 'home_web_screen.dart';

class PrakiraanCuacaWebScreen extends StatefulWidget {
  const PrakiraanCuacaWebScreen({
    super.key,
    this.apiClient,
    this.onNavigate,
  });

  final WeatherApiClient? apiClient;
  final ValueChanged<String>? onNavigate;

  @override
  State<PrakiraanCuacaWebScreen> createState() =>
      _PrakiraanCuacaWebScreenState();
}

class _PrakiraanCuacaWebScreenState extends State<PrakiraanCuacaWebScreen> {
  late final WeatherApiClient _api = widget.apiClient ?? WeatherApiClient();
  final _searchController = TextEditingController();
  List<WeatherLocation> _cities = const [];
  List<WeatherLocation> _districts = const [];
  List<WeatherLocation> _villages = const [];
  WeatherLocation? _city;
  WeatherLocation? _district;
  WeatherLocation? _village;
  WeatherForecastResponse? _forecast;
  DateTime? _selectedDay;
  WeatherForecastSlot? _selectedSlot;
  bool _loading = true;
  String? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({String? code}) async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
      _forecast = null;
    });
    try {
      final preferences =
          AppPreferencesScope.maybeOf(context)?.value ?? const AppPreferences();
      final selectedCode = code ?? preferences.weatherLocationCode;
      final cities = await _api.fetchLocations();
      final hierarchy = await _api.fetchLocationHierarchy(selectedCode);
      if (hierarchy.length < 3 || hierarchy.last.level != 'village') {
        throw const WeatherApiException('Lokasi tersimpan tidak valid.');
      }
      final city = hierarchy[0];
      final district = hierarchy[1];
      final village = hierarchy[2];
      final districts = await _api.fetchLocations(parentCode: city.code);
      final villages = await _api.fetchLocations(parentCode: district.code);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _cities = cities;
        _city = city;
        _districts = districts;
        _district = district;
        _villages = villages;
        _village = village;
      });
      final forecast = await _api.fetchForecast(village.code);
      if (!mounted || requestId != _requestId) return;
      final selectedDay = _daysFor(forecast).firstOrNull;
      setState(() {
        _forecast = forecast;
        _selectedDay = selectedDay;
        _selectedSlot = selectedDay == null
            ? null
            : _slotsForDay(forecast, selectedDay).firstOrNull;
      });
    } on WeatherApiException catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error = error.message;
          _forecast = null;
        });
      }
    } on Object {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error = 'Prakiraan cuaca belum dapat dimuat.';
          _forecast = null;
        });
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _loading = false);
      }
    }
  }

  static DateTime _dayKey(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  List<DateTime> _daysFor(WeatherForecastResponse forecast) {
    final values = forecast.slots.map((slot) => _dayKey(slot.localDateTime));
    return values.toSet().toList()..sort();
  }

  List<WeatherForecastSlot> _slotsForDay(
    WeatherForecastResponse forecast,
    DateTime day,
  ) => forecast.slots
      .where((slot) => _dayKey(slot.localDateTime) == day)
      .toList();

  List<WeatherForecastSlot> _slotsForSelectedDay(
    [WeatherForecastResponse? forecast]
  ) {
    final value = forecast ?? _forecast;
    final day = _selectedDay;
    if (value == null || day == null) return const [];
    return _slotsForDay(value, day);
  }

  WeatherForecastSlot? _representativeSlot(
    WeatherForecastResponse forecast,
    DateTime day,
  ) {
    final slots = _slotsForDay(forecast, day);
    if (slots.isEmpty) return null;
    return slots.reduce(
      (a, b) => (a.localDateTime.hour - 12).abs() <=
              (b.localDateTime.hour - 12).abs()
          ? a
          : b,
    );
  }

  Future<void> _selectCity(String? code) async {
    if (code == null) return;
    final city = _cities.where((item) => item.code == code).firstOrNull;
    if (city == null) return;
    final requestId = ++_requestId;
    setState(() {
      _city = city;
      _district = null;
      _village = null;
      _districts = const [];
      _villages = const [];
      _forecast = null;
      _selectedDay = null;
      _selectedSlot = null;
      _loading = true;
      _error = null;
    });
    try {
      final districts = await _api.fetchLocations(parentCode: code);
      if (!mounted || requestId != _requestId) return;
      setState(() => _districts = districts);
    } on WeatherApiException catch (error) {
      if (mounted && requestId == _requestId) setState(() => _error = error.message);
    } finally {
      if (mounted && requestId == _requestId) setState(() => _loading = false);
    }
  }

  Future<void> _selectDistrict(String? code) async {
    if (code == null) return;
    final district = _districts.where((item) => item.code == code).firstOrNull;
    if (district == null) return;
    final requestId = ++_requestId;
    setState(() {
      _district = district;
      _village = null;
      _villages = const [];
      _forecast = null;
      _selectedDay = null;
      _selectedSlot = null;
      _loading = true;
      _error = null;
    });
    try {
      final villages = await _api.fetchLocations(parentCode: code);
      if (!mounted || requestId != _requestId) return;
      setState(() => _villages = villages);
    } on WeatherApiException catch (error) {
      if (mounted && requestId == _requestId) setState(() => _error = error.message);
    } finally {
      if (mounted && requestId == _requestId) setState(() => _loading = false);
    }
  }

  Future<void> _selectVillage(String? code) async {
    if (code == null) return;
    final village = _villages.where((item) => item.code == code).firstOrNull;
    if (village == null) return;
    final requestId = ++_requestId;
    setState(() {
      _village = village;
      _forecast = null;
      _selectedDay = null;
      _selectedSlot = null;
      _loading = true;
      _error = null;
    });
    try {
      final preferences = AppPreferencesScope.maybeOf(context);
      if (preferences != null) {
        await preferences.update(
          preferences.value.copyWith(
            weatherLocationCode: village.code,
            weatherLocationName: _fullLocationName(village),
          ),
        );
      }
      final forecast = await _api.fetchForecast(village.code);
      if (!mounted || requestId != _requestId) return;
      final selectedDay = _daysFor(forecast).firstOrNull;
      setState(() {
        _forecast = forecast;
        _selectedDay = selectedDay;
        _selectedSlot = selectedDay == null
            ? null
            : _slotsForDay(forecast, selectedDay).firstOrNull;
      });
    } on WeatherApiException catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() => _error = error.message);
      }
    } on Object {
      if (mounted && requestId == _requestId) {
        setState(() => _error = 'Lokasi pilihan tidak dapat disimpan atau prakiraan gagal dimuat.');
      }
    } finally {
      if (mounted && requestId == _requestId) setState(() => _loading = false);
    }
  }

  String _fullLocationName(WeatherLocation village) =>
      '${village.name}, ${_district?.name ?? ''}, ${_city?.name ?? ''}, Sumatera Barat';

  void _selectDay(DateTime day) {
    final forecast = _forecast;
    if (forecast == null) return;
    setState(() {
      _selectedDay = day;
      _selectedSlot = _representativeSlot(forecast, day);
    });
  }

  void _submitSearch(String query) {
    final value = query.trim().toLowerCase();
    final destination = switch (true) {
      _ when value.contains('prakiraan') || value.contains('cuaca') =>
        'Prakiraan Cuaca',
      _ when value.contains('kontak') || value.contains('telepon') =>
        'Kontak Penting',
      _ when value.contains('hujan') || value.contains('curah') =>
        'Curah Hujan',
      _ when value.contains('siaga') || value.contains('peringatan') =>
        'Status Siaga',
      _ when value.contains('stasiun') || value.contains('peta') =>
        'Peta Stasiun',
      _ when value.contains('evakuasi') || value.contains('posko') =>
        'Titik Evakuasi',
      _ when value.contains('donasi') || value.contains('relawan') =>
        'Donasi dan Volunteer',
      _ when value.contains('lapor') => 'Laporan',
      _ when value.contains('pengaturan') || value.contains('setelan') =>
        'Pengaturan',
      _ => null,
    };
    if (destination == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Menu atau informasi tidak ditemukan.')),
      );
      return;
    }
    _searchController.clear();
    if (destination != 'Prakiraan Cuaca') widget.onNavigate?.call(destination);
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  static String _formatDate(DateTime value) {
    const weekdays = [
      'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
    ];
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    return '${weekdays[value.weekday - 1]}, ${value.day} ${months[value.month - 1]}';
  }

  static String _formatWib(DateTime value) {
    final wib = value.toUtc().add(const Duration(hours: 7));
    return '${_two(wib.hour)}:${_two(wib.minute)} WIB';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('forecast-web-screen'),
    backgroundColor: Colors.white,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;
        final sidebarWidth = (constraints.maxWidth * .2).clamp(230.0, 315.0);
        final footer = _WebFooter(
          keyPrefix: 'forecast-web',
          onOpenContacts: () => widget.onNavigate?.call('Kontak Penting'),
        );
        return Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide)
                    SizedBox(
                      width: sidebarWidth,
                      child: _WebSidebar(
                        destinations: _HomeWebScreenState._navigation,
                        selectedTitle: 'Prakiraan Cuaca',
                        keyPrefix: 'forecast-web',
                        onSelect: (title) {
                          if (title != 'Prakiraan Cuaca') {
                            widget.onNavigate?.call(title);
                          }
                        },
                      ),
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        _WebSearchHeader(
                          controller: _searchController,
                          compact: !wide,
                          keyPrefix: 'forecast-web',
                          onSearch: _submitSearch,
                          onMenu: () => _showNavigation(context),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            key: const Key('forecast-web-scroll'),
                            padding: EdgeInsets.fromLTRB(
                              wide ? 36 : 16,
                              20,
                              wide ? 36 : 16,
                              28,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildContent(wide),
                                if (!wide) ...[
                                  const SizedBox(height: 24),
                                  footer,
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (wide) footer,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _buildContent(bool wide) {
    final forecast = _forecast;
    final slot = _selectedSlot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Prakiraan Cuaca',
          key: Key('forecast-web-title'),
          style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        const Text(
          'Prakiraan berdasarkan lokasi dan waktu yang diterbitkan sumber cuaca.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 20),
        _locationSelectors(wide),
        const SizedBox(height: 20),
        if (_loading)
          const Card(
            key: Key('forecast-web-loading'),
            color: Color(0xFFBCD7F2),
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else if (_error != null)
          Card(
            key: const Key('forecast-web-error'),
            color: const Color(0xFFFFF1EE),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 42),
                  const SizedBox(height: 10),
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const Key('forecast-web-retry'),
                    onPressed: () => _load(code: _village?.code),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          )
        else if (forecast == null || forecast.slots.isEmpty)
          const Card(
            key: Key('forecast-web-empty'),
            color: Color(0xFFE5F1F6),
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Belum ada slot prakiraan yang tersedia.'),
            ),
          )
        else ...[
          if (forecast.stale)
            Card(
              key: const Key('forecast-web-stale'),
              color: const Color(0xFFFFF5DF),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.history_toggle_off_outlined),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Data prakiraan tersimpan dari cache. Terakhir diperbarui ${_formatWib(forecast.fetchedAt)}.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          _sectionCard(
            key: const Key('forecast-web-days-card'),
            title: 'Pilih hari',
            child: SizedBox(
              height: 204,
              child: ListView.separated(
                key: const Key('forecast-web-days'),
                scrollDirection: Axis.horizontal,
                itemCount: _daysFor(forecast).length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) => _dayCard(
                  forecast,
                  _daysFor(forecast)[index],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (slot == null)
            Card(
              key: const Key('forecast-web-day-empty'),
              color: const Color(0xFFE5F1F6),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Belum tersedia untuk ${_selectedDay == null ? 'hari ini' : _formatDate(_selectedDay!)}.',
                ),
              ),
            )
          else ...[
            _sectionCard(
              key: const Key('forecast-web-hours-card'),
              title: 'Pilih waktu · WIB',
              child: SizedBox(
                height: 90,
                child: ListView.separated(
                  key: const Key('forecast-web-hours'),
                  scrollDirection: Axis.horizontal,
                  itemCount: _slotsForSelectedDay(forecast).length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) => _timeChip(
                    _slotsForSelectedDay(forecast)[index],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _detailCard(forecast, slot),
            const SizedBox(height: 10),
            _attribution(forecast, slot),
          ],
        ],
      ],
    );
  }

  Widget _locationSelectors(bool wide) {
    final city = _selector(
      key: const Key('forecast-web-city'),
      label: 'Kota/Kabupaten',
      selected: _city,
      options: _cities,
      enabled: !_loading && _cities.isNotEmpty,
      onChanged: _selectCity,
    );
    final district = _selector(
      key: const Key('forecast-web-district'),
      label: 'Kecamatan',
      selected: _district,
      options: _districts,
      enabled: !_loading && _districts.isNotEmpty,
      onChanged: _selectDistrict,
    );
    final village = _selector(
      key: const Key('forecast-web-village'),
      label: 'Desa/Kelurahan',
      selected: _village,
      options: _villages,
      enabled: !_loading && _villages.isNotEmpty,
      onChanged: _selectVillage,
    );
    final districtField = KeyedSubtree(
      key: ValueKey('forecast-web-district-parent-${_city?.code ?? 'none'}'),
      child: district,
    );
    final villageField = KeyedSubtree(
      key: ValueKey(
        'forecast-web-village-parent-${_district?.code ?? 'none'}',
      ),
      child: village,
    );
    return Card(
      key: const Key('forecast-web-location-card'),
      color: const Color(0xFFBCD7F2),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFF91AFCB)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: wide
            ? Row(
                children: [
                  Expanded(child: city),
                  const SizedBox(width: 12),
                  Expanded(child: districtField),
                  const SizedBox(width: 12),
                  Expanded(child: villageField),
                ],
              )
            : Column(
                children: [
                  city,
                  const SizedBox(height: 12),
                  districtField,
                  const SizedBox(height: 12),
                  villageField,
                ],
              ),
      ),
    );
  }

  Widget _selector({
    required Key key,
    required String label,
    required WeatherLocation? selected,
    required List<WeatherLocation> options,
    required bool enabled,
    required ValueChanged<String?> onChanged,
  }) => DropdownButtonFormField<String>(
    key: key,
    initialValue: options.any((item) => item.code == selected?.code)
        ? selected!.code
        : null,
    isExpanded: true,
    decoration: InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    items: [
      for (final item in options)
        DropdownMenuItem(
          value: item.code,
          child: Text(item.name, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: enabled ? onChanged : null,
  );

  Widget _sectionCard({
    required Key key,
    required String title,
    required Widget child,
  }) => Card(
    key: key,
    color: const Color(0xFFE5F1F6),
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: const BorderSide(color: Color(0xFF91AFCB)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    ),
  );

  Widget _dayCard(WeatherForecastResponse forecast, DateTime day) {
    final slots = _slotsForDay(forecast, day);
    final selected = day == _selectedDay;
    final summary = _representativeSlot(forecast, day);
    final temperatures = slots
        .expand((slot) => [
          slot.temperatureMinCelsius ?? slot.temperatureCelsius,
          slot.temperatureMaxCelsius ?? slot.temperatureCelsius,
        ])
        .whereType<num>()
        .toList();
    final keyDate = '${day.year}-${_two(day.month)}-${_two(day.day)}';
    return InkWell(
      key: Key('forecast-web-day-$keyDate'),
      borderRadius: BorderRadius.circular(18),
      onTap: () => _selectDay(day),
      child: Container(
        width: 168,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFBCD7F2) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF91AFCB)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (summary == null)
              const Icon(Icons.cloud_outlined, size: 48, color: Colors.grey)
            else
              Image.asset(
                weatherConditionAsset(summary.condition),
                width: 54,
                height: 54,
                fit: BoxFit.contain,
              ),
            const SizedBox(height: 5),
            Text(
              _formatDate(day),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (temperatures.isEmpty)
              const Text('Belum tersedia')
            else
              Text(
                '${temperatures.reduce((a, b) => a < b ? a : b).round()}° – ${temperatures.reduce((a, b) => a > b ? a : b).round()}° C',
              ),
            if (summary != null)
              Text(
                'Slot ${_two(summary.localDateTime.hour)}:${_two(summary.localDateTime.minute)} WIB',
                style: const TextStyle(fontSize: 11),
              ),
          ],
        ),
      ),
    );
  }

  Widget _timeChip(WeatherForecastSlot slot) {
    final selected = identical(slot, _selectedSlot);
    final keyTime = slot.localDateTime.toIso8601String();
    return InkWell(
      key: Key('forecast-web-slot-$keyTime'),
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _selectedSlot = slot),
      child: Container(
        width: 168,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFBCD7F2) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF91AFCB)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${_two(slot.localDateTime.hour)}:${_two(slot.localDateTime.minute)} WIB',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              slot.description,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailCard(WeatherForecastResponse forecast, WeatherForecastSlot slot) =>
      Card(
        key: const Key('forecast-web-detail'),
        color: const Color(0xFF2184E6),
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _fullLocationName(forecast.location),
                      key: const Key('forecast-web-selected-location'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                '${_formatDate(slot.localDateTime)} · ${_two(slot.localDateTime.hour)}:${_two(slot.localDateTime.minute)} WIB',
                key: const Key('forecast-web-selected-time'),
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 480;
                  final summary = Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              slot.temperatureCelsius == null
                                  ? 'Suhu tidak tersedia'
                                  : '${slot.temperatureCelsius}° C',
                              key: const Key('forecast-web-temperature'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 38,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              slot.description,
                              key: const Key('forecast-web-condition'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Image.asset(
                        weatherConditionAsset(slot.condition),
                        key: const Key('forecast-web-condition-icon'),
                        width: compact ? 88 : 120,
                        height: compact ? 88 : 120,
                        fit: BoxFit.contain,
                      ),
                    ],
                  );
                  return summary;
                },
              ),
              const Divider(color: Colors.white70),
              Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  _metric('Kelembapan', slot.humidityPercent, '%'),
                  _metric('Angin', slot.windSpeedKph, ' km/j'),
                  if (slot.windDirection != null)
                    _metricText('Arah angin', slot.windDirection!),
                  _metric('Tutupan awan', slot.cloudCoverPercent, '%'),
                  if (slot.visibilityKm != null)
                    _metricText('Jarak pandang', slot.visibilityKm!),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _metric(String label, num? value, String unit) =>
      _metricText(label, value == null ? 'Tidak tersedia' : '$value$unit');

  Widget _metricText(String label, String value) => Text(
    '$label: $value',
    style: const TextStyle(color: Colors.white),
  );

  Widget _attribution(
    WeatherForecastResponse forecast,
    WeatherForecastSlot slot,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        slot.source == 'BMKG'
            ? 'Sumber prakiraan: BMKG · diterbitkan ${_formatWib(forecast.sourcePublishedAt)} · diambil ${_formatWib(forecast.fetchedAt)}'
            : 'Sumber prakiraan: ${slot.source} · diperbarui ${_formatWib(forecast.fetchedAt)}',
        key: const Key('forecast-web-attribution'),
        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
      ),
      const SizedBox(height: 3),
      const Text(
        'Nilai ini merupakan prakiraan dari sumber data, bukan pengamatan cuaca aktual.',
        style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
      ),
    ],
  );

  void _showNavigation(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final item in _HomeWebScreenState._navigation)
              ListTile(
                leading: Icon(item.icon),
                title: Text(item.title),
                selected: item.title == 'Prakiraan Cuaca',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  if (item.title != 'Prakiraan Cuaca') {
                    widget.onNavigate?.call(item.title);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}
