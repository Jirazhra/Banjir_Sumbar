import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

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
            key: const Key('forecast-settings'),
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
            onPressed: () => SettingsNavigation.open(context),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFEAF5FF), Color(0xFFF7FBFF), Color(0xFFF2F8FD)],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(child: _ForecastSkyPainter()),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 980),
                child: ListView(
                  key: const Key('forecast-page-scroll'),
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                  children: [
                    _locationSelectors(),
                    const SizedBox(height: 22),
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
                          child: Text(
                            'Belum ada slot prakiraan yang akan datang.',
                          ),
                        ),
                      )
                    else ...[
                      if (result.stale)
                        Text(
                          'Data tersimpan; terakhir diperbarui ${_formatWibTime(result.fetchedAt)} WIB.',
                          key: const Key('forecast-stale'),
                          style: const TextStyle(color: Colors.deepOrange),
                        ),
                      _sectionTitle(
                        Icons.calendar_month_outlined,
                        'Prakiraan Harian',
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 270,
                        child: ScrollConfiguration(
                          behavior: const _ForecastScrollBehavior(),
                          child: ListView(
                            key: const Key('forecast-week-list'),
                            scrollDirection: Axis.horizontal,
                            children: [for (final day in _days) _dayCard(day)],
                          ),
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
                        _sectionTitle(
                          Icons.schedule_outlined,
                          'Prakiraan Per Jam',
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 210,
                          child: ScrollConfiguration(
                            behavior: const _ForecastScrollBehavior(),
                            child: ListView(
                              key: const Key('forecast-hour-list'),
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
                        ),
                        const SizedBox(height: 18),
                        _mainCard(result, slot),
                        const SizedBox(height: 10),
                        Text(
                          slot.source == 'BMKG'
                              ? 'Diterbitkan BMKG ${_formatDateTimeWib(result.sourcePublishedAt)} · diperbarui ${_formatDateTimeWib(result.fetchedAt)}'
                              : 'Prakiraan Open-Meteo · diperbarui ${_formatDateTimeWib(result.fetchedAt)}',
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          'Sumber prakiraan: ${slot.source}',
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ],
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

  Widget _sectionTitle(IconData icon, String title) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 9,
      children: [
        Icon(icon, color: AppTheme.primary, size: 25),
        Text(
          title,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    ),
  );

  Widget _locationSelectors() => LayoutBuilder(
    builder: (context, constraints) {
      final stacked = constraints.maxWidth < 620;
      final gap = stacked ? 8.0 : 12.0;
      final fields = <Widget>[
        DropdownButtonFormField<String>(
          key: const Key('weather-city'),
          initialValue: _city?.code,
          isExpanded: true,
          decoration: _locationDecoration('Kota/Kabupaten'),
          items: _cities
              .map(
                (item) => DropdownMenuItem(
                  value: item.code,
                  child: Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: _loading ? null : (code) => _changeCity(code),
        ),
        KeyedSubtree(
          key: ValueKey('weather-district-parent-${_city?.code ?? 'none'}'),
          child: DropdownButtonFormField<String>(
            key: const Key('weather-district'),
            initialValue: _district?.code,
            isExpanded: true,
            decoration: _locationDecoration('Kecamatan'),
            items: _districts
                .map(
                  (item) => DropdownMenuItem(
                    value: item.code,
                    child: Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: _loading ? null : (code) => _changeDistrict(code),
          ),
        ),
        KeyedSubtree(
          key: ValueKey('weather-village-parent-${_district?.code ?? 'none'}'),
          child: DropdownButtonFormField<String>(
            key: const Key('weather-village'),
            initialValue: _village?.code,
            isExpanded: true,
            decoration: _locationDecoration('Desa/Kelurahan'),
            items: _villages
                .map(
                  (item) => DropdownMenuItem(
                    value: item.code,
                    child: Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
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
      ];
      return Container(
        key: const Key('weather-location-panel'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .94),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFDCEAF7)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x140A4F89),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: stacked
            ? Column(
                children: [
                  for (var i = 0; i < fields.length; i++) ...[
                    if (i > 0) SizedBox(height: gap),
                    fields[i],
                  ],
                ],
              )
            : Row(
                children: [
                  for (var i = 0; i < fields.length; i++) ...[
                    if (i > 0) SizedBox(width: gap),
                    Expanded(child: fields[i]),
                  ],
                ],
              ),
      );
    },
  );

  InputDecoration _locationDecoration(String label) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(
      fontSize: 14,
      color: AppTheme.textSecondary,
      fontWeight: FontWeight.w600,
    ),
    filled: true,
    fillColor: const Color(0xFFF8FBFF),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: const BorderSide(color: Color(0xFFD7E4EF)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: const BorderSide(color: Color(0xFFD7E4EF)),
    ),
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
            color: selected ? const Color(0xFF1678CE) : const Color(0xFFE5F2FF),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected
                  ? const Color(0xFF1678CE)
                  : const Color(0xFFB9D8F4),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x180B5797),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 54,
                color: AppTheme.textSecondary,
              ),
              Text(
                _dateLabel(day),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppTheme.textPrimary,
                ),
              ),
              Text(
                'Belum tersedia',
                style: TextStyle(
                  fontSize: 13,
                  color: selected ? Colors.white : AppTheme.textSecondary,
                ),
              ),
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
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFF1688E4), Color(0xFF0864B7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : const LinearGradient(
                  colors: [Color(0xFFFFFFFF), Color(0xFFEAF5FF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? const Color(0xFF0F6FBF) : const Color(0xFFB9D8F4),
            width: selected ? 2 : 1,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1C0B5797),
              blurRadius: 11,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              weatherForecastAsset(summarySlot),
              width: 72,
              height: 72,
              cacheWidth: 216,
              cacheHeight: 144,
              fit: BoxFit.contain,
            ),
            Text(
              _dateLabel(day),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppTheme.textPrimary,
              ),
            ),
            Text(
              temps.isEmpty
                  ? '–'
                  : '${temps.reduce((a, b) => a < b ? a : b).round()}° – ${temps.reduce((a, b) => a > b ? a : b).round()}°C',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : const Color(0xFF123D66),
              ),
            ),
            Text(
              summarySlot.source,
              style: TextStyle(
                fontSize: 13,
                color: selected ? Colors.white : AppTheme.textSecondary,
              ),
            ),
            Text(
              '${_formatTime(summarySlot.localDateTime)} WIB',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: selected ? Colors.white : AppTheme.textSecondary,
              ),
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
        width: 128,
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFD9EDFF) : const Color(0xFFF8FBFF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.primary),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${_two(item.localDateTime.hour)}:${_two(item.localDateTime.minute)} WIB',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Image.asset(
              weatherForecastAsset(item),
              width: 46,
              height: 46,
              cacheWidth: 138,
              cacheHeight: 92,
              fit: BoxFit.contain,
            ),
            Text(
              '${item.temperatureCelsius?.toString() ?? '–'}°C',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            Text(
              item.description,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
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
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF1595E8), Color(0xFF0864B7)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: const Color(0xFF4DA8E9)),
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
        Text(
          _fullName(result.location),
          key: const Key('forecast-selected-location'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${_dateLabel(slot.localDateTime)} · ${_formatTime(slot.localDateTime)} WIB',
          key: const Key('forecast-date-label'),
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) => Row(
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
                        fontSize: 42,
                        height: 1.08,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      slot.description,
                      key: const Key('forecast-condition'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Sumber: ${slot.source}',
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ],
                ),
              ),
              Image.asset(
                weatherForecastAsset(slot),
                key: const Key('forecast-condition-icon'),
                width: constraints.maxWidth < 380 ? 86 : 112,
                height: constraints.maxWidth < 380 ? 86 : 112,
                cacheWidth: 336,
                cacheHeight: 224,
                fit: BoxFit.contain,
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white70),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: [
            _metric(
              Icons.water_drop_outlined,
              'Kelembapan',
              slot.humidityPercent,
              '%',
            ),
            _metric(Icons.air, 'Kecepatan angin', slot.windSpeedKph, ' km/j'),
            _metric(
              Icons.explore_outlined,
              'Arah angin',
              slot.windDirection,
              '',
            ),
            _metric(
              Icons.cloud_outlined,
              'Tutupan awan',
              slot.cloudCoverPercent,
              '%',
            ),
            if (slot.visibilityKm != null)
              _metric(
                Icons.visibility_outlined,
                'Jarak pandang',
                slot.visibilityKm,
                '',
              ),
          ],
        ),
      ],
    ),
  );
  Widget _metric(IconData icon, String label, Object? value, String unit) =>
      Container(
        constraints: const BoxConstraints(minWidth: 138),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(icon, size: 19, color: Colors.white),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              value == null ? '—' : '$value$unit',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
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

  static String _formatDateTimeWib(DateTime value) {
    final wib = value.toUtc().add(const Duration(hours: 7));
    return '${_dateLabel(wib)} ${_formatTime(wib)} WIB';
  }
}

class _ForecastScrollBehavior extends MaterialScrollBehavior {
  const _ForecastScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

class _ForecastSkyPainter extends StatelessWidget {
  const _ForecastSkyPainter();

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _SkyWavePainter());
}

class _SkyWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x1476B9EF);
    final path = Path()
      ..moveTo(0, size.height * .72)
      ..cubicTo(
        size.width * .25,
        size.height * .66,
        size.width * .53,
        size.height * .82,
        size.width,
        size.height * .69,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, paint);
    final second = Path()
      ..moveTo(0, size.height * .88)
      ..cubicTo(
        size.width * .32,
        size.height * .78,
        size.width * .68,
        size.height * .95,
        size.width,
        size.height * .83,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(second, Paint()..color = const Color(0x0E4F9BDD));
  }

  @override
  bool shouldRepaint(covariant _SkyWavePainter oldDelegate) => false;
}
