import 'package:flutter/material.dart';

import '../models/app_preferences.dart';
import '../models/weather_forecast.dart';
import '../services/app_preferences_repository.dart';
import '../services/settings_navigation.dart';
import '../services/weather_api_client.dart';
import '../theme/app_theme.dart';
import 'curah_hujan_screen.dart';
import 'donation_screen.dart';

class PrakiraanCuacaScreen extends StatefulWidget {
  const PrakiraanCuacaScreen({super.key, this.apiClient});
  final WeatherApiClient? apiClient;
  @override
  State<PrakiraanCuacaScreen> createState() => _PrakiraanCuacaScreenState();
}

class _PrakiraanCuacaScreenState extends State<PrakiraanCuacaScreen> {
  late final WeatherApiClient _api = widget.apiClient ?? WeatherApiClient();
  WeatherForecastResponse? _result;
  List<WeatherLocation> _cities = [], _districts = [], _villages = [];
  WeatherLocation? _city, _district, _village;
  DateTime? _selectedDay;
  WeatherForecastSlot? _selectedSlot;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load({String? code}) async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final preferences =
          AppPreferencesScope.maybeOf(context)?.value ?? const AppPreferences();
      final cities = await _api.fetchLocations();
      final selectedCode = code ?? preferences.weatherLocationCode;
      var chain = await _api.fetchLocationHierarchy(selectedCode);
      if (chain.length < 3 || chain.last.level != 'village') {
        throw const WeatherApiException('Lokasi tersimpan tidak valid.');
      }
      final city = chain[0], district = chain[1], selected = chain[2];
      final districts = await _api.fetchLocations(parentCode: city.code);
      final villages = await _api.fetchLocations(parentCode: district.code);
      if (!mounted) return;
      setState(() {
        _cities = cities;
        _city = city;
        _districts = districts;
        _district = district;
        _villages = villages;
        _village = selected;
      });
      final result = await _api.fetchForecast(selected.code);
      if (!mounted) return;
      setState(() {
        _result = result;
        _selectedDay = _initialDay(result);
        _selectedSlot = _slotsForDay(result.slots, _selectedDay!).firstOrNull;
      });
    } on WeatherApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _result = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Prakiraan cuaca belum dapat dimuat.';
          _result = null;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static DateTime _wibToday() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    return DateTime(now.year, now.month, now.day);
  }

  static DateTime _dayKey(DateTime value) =>
      DateTime(value.year, value.month, value.day);
  static List<WeatherForecastSlot> _slotsForDay(
    List<WeatherForecastSlot> slots,
    DateTime day,
  ) => slots.where((slot) => _dayKey(slot.localDateTime) == day).toList();
  List<DateTime> get _days {
    final today = _wibToday();
    return List<DateTime>.generate(
      7,
      (index) => today.add(Duration(days: index)),
    );
  }

  DateTime _initialDay(WeatherForecastResponse result) {
    return result.slots.isEmpty
        ? _wibToday()
        : _dayKey(result.slots.first.localDateTime);
  }

  WeatherForecastSlot? _representativeSlot(
    WeatherForecastResponse result,
    DateTime day,
  ) {
    final slots = _slotsForDay(result.slots, day);
    if (slots.isEmpty) return null;
    return slots.reduce(
      (a, b) =>
          (a.localDateTime.hour - 12).abs() <= (b.localDateTime.hour - 12).abs()
          ? a
          : b,
    );
  }

  Future<void> _selectDay(DateTime day) async {
    setState(() {
      _selectedDay = day;
      _selectedSlot = _representativeSlot(_result!, day);
    });
  }

  Future<void> _selectLocation(String code) async {
    final location = _villages.where((item) => item.code == code).firstOrNull;
    if (location == null) return;
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
      _selectedSlot = null;
      _village = location;
    });
    try {
      final controller = AppPreferencesScope.maybeOf(context);
      if (controller != null) {
        await controller.update(
          controller.value.copyWith(
            weatherLocationCode: location.code,
            weatherLocationName: _fullName(location),
          ),
        );
      }
      final result = await _api.fetchForecast(code);
      if (!mounted) return;
      setState(() {
        _village = location;
        _result = result;
        _selectedDay = _initialDay(result);
        _selectedSlot = _slotsForDay(result.slots, _selectedDay!).firstOrNull;
      });
    } on WeatherApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _result = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Lokasi pilihan tidak dapat disimpan atau prakiraan gagal dimuat.';
          _result = null;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fullName(WeatherLocation village) =>
      '${village.name}, ${_district?.name ?? ''}, ${_city?.name ?? ''}, Sumatera Barat';
  static String _dateLabel(DateTime date) {
    const weekdays = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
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
    return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final slot = _selectedSlot;
    final result = _result;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('forecast-back'),
          tooltip: 'Kembali ke beranda',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Prakiraan Cuaca'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            key: const Key('forecast-refresh'),
            tooltip: 'Muat ulang prakiraan',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : () => _load(code: _village?.code),
          ),
          IconButton(
            key: const Key('forecast-settings'),
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
            onPressed: () => SettingsNavigation.open(context),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 26),
            children: [
              _locationSelectors(),
              const SizedBox(height: 16),
              if (_loading)
                const Center(
                  key: Key('forecast-loading'),
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_error != null)
                Card(
                  key: const Key('forecast-error'),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Text(_error!),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => _load(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (result == null)
                const Card(
                  key: Key('forecast-empty'),
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('Belum ada slot prakiraan yang akan datang.'),
                  ),
                )
              else ...[
                if (result.stale)
                  Text(
                    'Data tersimpan; terakhir diperbarui ${_formatWibTime(result.fetchedAt)} WIB.',
                    key: const Key('forecast-stale'),
                    style: const TextStyle(color: Colors.deepOrange),
                  ),
                SizedBox(
                  height: 190,
                  child: ListView(
                    key: const Key('forecast-week-list'),
                    scrollDirection: Axis.horizontal,
                    children: [for (final day in _days) _dayCard(day)],
                  ),
                ),
                if (slot == null)
                  Card(
                    key: const Key('forecast-selected-day-empty'),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'Belum tersedia untuk ${_dateLabel(_selectedDay ?? _wibToday())}.',
                      ),
                    ),
                  )
                else ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 92,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final item in _slotsForDay(
                          result.slots,
                          _selectedDay!,
                        ))
                          _timeCard(item),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _mainCard(result, slot),
                  const SizedBox(height: 10),
                  Text(
                    slot.source == 'BMKG'
                        ? 'Diterbitkan BMKG: ${_formatTime(result.sourcePublishedAt)} UTC · diperbarui ${_formatWibTime(result.fetchedAt)} WIB'
                        : 'Prakiraan Open-Meteo · diperbarui ${_formatWibTime(result.fetchedAt)} WIB',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'Sumber prakiraan: ${slot.source}',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        key: const Key('forecast-navigation'),
        currentIndex: 0,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppTheme.primary,
        unselectedItemColor: AppTheme.textPrimary,
        onTap: (index) {
          if (index == 0) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          }
          if (index == 1) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CurahHujanScreen()),
            );
          }
          if (index == 2) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DonationScreen()),
            );
          }
          if (index == 3) {
            Navigator.of(context).pushNamed('/reports');
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.water_drop_outlined),
            label: 'Curah hujan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.volunteer_activism_outlined),
            label: 'Donasi',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_outlined),
            label: 'Laporan',
          ),
        ],
      ),
    );
  }

  Widget _locationSelectors() => Row(
    children: [
      Expanded(
        child: DropdownButtonFormField<String>(
          key: const Key('weather-city'),
          initialValue: _city?.code,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Kota/Kabupaten'),
          items: _cities
              .map(
                (item) => DropdownMenuItem(
                  value: item.code,
                  child: Text(item.name, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: _loading ? null : (code) => _changeCity(code),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: KeyedSubtree(
          key: ValueKey('weather-district-parent-${_city?.code ?? 'none'}'),
          child: DropdownButtonFormField<String>(
            key: const Key('weather-district'),
            initialValue: _district?.code,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Kecamatan'),
            items: _districts
                .map(
                  (item) => DropdownMenuItem(
                    value: item.code,
                    child: Text(item.name, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: _loading ? null : (code) => _changeDistrict(code),
          ),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: KeyedSubtree(
          key: ValueKey('weather-village-parent-${_district?.code ?? 'none'}'),
          child: DropdownButtonFormField<String>(
            key: const Key('weather-village'),
            initialValue: _village?.code,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Desa/Kelurahan'),
            items: _villages
                .map(
                  (item) => DropdownMenuItem(
                    value: item.code,
                    child: Text(item.name, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: _loading
                ? null
                : (code) {
                    if (code != null) _selectLocation(code);
                  },
          ),
        ),
      ),
    ],
  );

  Future<void> _changeCity(String? code) async {
    if (code == null) return;
    setState(() {
      _city = _cities.where((item) => item.code == code).firstOrNull;
      _district = null;
      _village = null;
      _districts = [];
      _villages = [];
      _result = null;
      _selectedDay = null;
      _selectedSlot = null;
      _error = null;
    });
    try {
      final districts = await _api.fetchLocations(parentCode: code);
      if (!mounted || _city?.code != code) return;
      setState(() => _districts = districts);
    } on WeatherApiException catch (error) {
      if (mounted && _city?.code == code) {
        setState(() => _error = error.message);
      }
    }
  }

  Future<void> _changeDistrict(String? code) async {
    if (code == null) return;
    setState(() {
      _district = _districts.where((item) => item.code == code).firstOrNull;
      _villages = [];
      _village = null;
      _result = null;
      _selectedDay = null;
      _selectedSlot = null;
      _error = null;
    });
    try {
      final villages = await _api.fetchLocations(parentCode: code);
      if (!mounted || _district?.code != code) return;
      setState(() => _villages = villages);
    } on WeatherApiException catch (error) {
      if (mounted && _district?.code == code) {
        setState(() => _error = error.message);
      }
    }
  }

  Widget _dayCard(DateTime day) {
    final slots = _slotsForDay(_result!.slots, day);
    if (slots.isEmpty) {
      final selected = day == _selectedDay;
      return InkWell(
        key: Key('weather-day-${day.toIso8601String()}'),
        onTap: () => _selectDay(day),
        child: Container(
          width: 160,
          margin: const EdgeInsets.only(right: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFB5D2F2) : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.primary),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_outlined, size: 54, color: Colors.grey),
              Text(
                _dateLabel(day),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const Text('Belum tersedia'),
            ],
          ),
        ),
      );
    }
    final temps = slots
        .expand(
          (slot) => [
            slot.temperatureMinCelsius ?? slot.temperatureCelsius,
            slot.temperatureMaxCelsius ?? slot.temperatureCelsius,
          ],
        )
        .whereType<num>()
        .toList();
    final summarySlot = slots.reduce(
      (a, b) =>
          (a.localDateTime.hour - 12).abs() <= (b.localDateTime.hour - 12).abs()
          ? a
          : b,
    );
    final selected = day == _selectedDay;
    return InkWell(
      key: Key('weather-day-${day.toIso8601String()}'),
      onTap: () => _selectDay(day),
      child: Container(
        width: 160,
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFB5D2F2) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.primary),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              weatherConditionAsset(summarySlot.condition),
              width: 54,
              height: 54,
            ),
            Text(
              _dateLabel(day),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              '${temps.isEmpty ? '–' : temps.reduce((a, b) => a < b ? a : b).round()}° – ${temps.isEmpty ? '–' : temps.reduce((a, b) => a > b ? a : b).round()}°C',
            ),
            Text(summarySlot.source, style: const TextStyle(fontSize: 10)),
            Text(
              'Perkiraan ${_formatTime(summarySlot.localDateTime)} WIB',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _timeCard(WeatherForecastSlot item) {
    final selected = identical(item, _selectedSlot);
    return InkWell(
      key: Key('weather-slot-${item.localDateTime.toIso8601String()}'),
      onTap: () => setState(() => _selectedSlot = item),
      child: Container(
        width: 108,
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFB5D2F2) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.primary),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${_two(item.localDateTime.hour)}:${_two(item.localDateTime.minute)} WIB',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 5),
            Text(
              '${item.temperatureCelsius?.toString() ?? '–'}° · ${item.description}',
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _mainCard(
    WeatherForecastResponse result,
    WeatherForecastSlot slot,
  ) => Container(
    key: const Key('main-forecast-card'),
    padding: const EdgeInsets.fromLTRB(22, 18, 20, 22),
    decoration: BoxDecoration(
      color: const Color(0xFF2184E6),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: const Color(0xFF1568BE)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 6,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.location_on_outlined,
              color: Colors.white,
              size: 30,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                _fullName(result.location),
                key: const Key('forecast-selected-location'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${_dateLabel(slot.localDateTime)} · ${_formatTime(slot.localDateTime)} WIB',
          key: const Key('forecast-date-label'),
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _temperatureLabel(slot),
                    key: const Key('forecast-temperature'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 38,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    slot.description,
                    key: const Key('forecast-condition'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Sumber: ${slot.source}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            Image.asset(
              weatherConditionAsset(slot.condition),
              key: const Key('forecast-condition-icon'),
              width: 128,
              height: 128,
              fit: BoxFit.contain,
            ),
          ],
        ),
        const Divider(color: Colors.white70),
        Wrap(
          spacing: 20,
          runSpacing: 8,
          children: [
            _metric('Kelembapan', slot.humidityPercent, '%'),
            _metric('Angin', slot.windSpeedKph, 'km/j'),
            if (slot.windDirection != null)
              Text(
                'Arah ${slot.windDirection}',
                style: const TextStyle(color: Colors.white),
              ),
            _metric('Tutupan awan', slot.cloudCoverPercent, '%'),
            if (slot.visibilityKm != null)
              Text(
                'Jarak pandang ${slot.visibilityKm}',
                style: const TextStyle(color: Colors.white),
              ),
          ],
        ),
      ],
    ),
  );
  Widget _metric(String label, num? value, String unit) => Text(
    '$label: ${value?.toString() ?? '–'}$unit',
    style: const TextStyle(color: Colors.white),
  );
  String _temperatureLabel(WeatherForecastSlot slot) {
    final min = slot.temperatureMinCelsius;
    final max = slot.temperatureMaxCelsius;
    if (min != null && max != null) {
      return '${min.round()}° – ${max.round()}° C';
    }
    return slot.temperatureCelsius == null
        ? '– °C'
        : '${slot.temperatureCelsius}° C';
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
  static String _formatTime(DateTime value) =>
      '${_two(value.hour)}:${_two(value.minute)}';
  static String _formatWibTime(DateTime value) =>
      _formatTime(value.toUtc().add(const Duration(hours: 7)));
}
