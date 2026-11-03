enum WeatherCondition {
  thunderstorm,
  lightRain,
  rain,
  cloudy,
  partlyCloudy,
  sunny,
  unknown,
}

class WeatherLocation {
  const WeatherLocation({
    required this.code,
    required this.name,
    required this.level,
    this.parentCode,
  });
  final String code;
  final String name;
  final String level;
  final String? parentCode;

  factory WeatherLocation.fromJson(Map<String, dynamic> json) =>
      WeatherLocation(
        code: json['code'] as String,
        name: json['name'] as String,
        level: json['level'] as String,
        parentCode: json['parent_code'] as String?,
      );
}

class WeatherForecastSlot {
  const WeatherForecastSlot({
    required this.localDateTime,
    required this.weatherCode,
    required this.description,
    this.source = 'BMKG',
    this.temperatureCelsius,
    this.temperatureMinCelsius,
    this.temperatureMaxCelsius,
    this.humidityPercent,
    this.windSpeedKph,
    this.windDirection,
    this.cloudCoverPercent,
    this.visibilityKm,
  });
  final DateTime localDateTime;
  final int? weatherCode;
  final String description;
  final String source;
  final num? temperatureCelsius;
  final num? temperatureMinCelsius;
  final num? temperatureMaxCelsius;
  final num? humidityPercent;
  final num? windSpeedKph;
  final String? windDirection;
  final num? cloudCoverPercent;
  final String? visibilityKm;

  WeatherCondition get condition => source == 'Open-Meteo'
      ? weatherConditionForOpenMeteoCode(weatherCode)
      : weatherConditionForCode(weatherCode);

  factory WeatherForecastSlot.fromJson(Map<String, dynamic> json) =>
      WeatherForecastSlot(
        localDateTime: _parseBmkgLocalTime(json['local_datetime'] as String),
        weatherCode: (json['weather'] as num?)?.toInt(),
        description:
            json['weather_desc'] as String? ?? 'Kondisi cuaca tidak tersedia',
        source: json['source'] as String? ?? 'BMKG',
        temperatureCelsius: json['t'] as num?,
        temperatureMinCelsius: json['temperature_min'] as num?,
        temperatureMaxCelsius: json['temperature_max'] as num?,
        humidityPercent: json['hu'] as num?,
        windSpeedKph: json['ws'] as num?,
        windDirection: json['wd'] as String?,
        cloudCoverPercent: json['tcc'] as num?,
        visibilityKm: json['vs_text'] as String?,
      );
}

/// BMKG provides the local wall-clock value with a +07 offset. Keep its clock
/// fields as WIB rather than converting them to the handset's current zone.
DateTime _parseBmkgLocalTime(String value) {
  if (value.length < 19) {
    throw const FormatException('Waktu prakiraan tidak valid.');
  }
  return DateTime.parse('${value.substring(0, 19)}Z');
}

class WeatherForecastResponse {
  const WeatherForecastResponse({
    required this.location,
    required this.slots,
    required this.sourcePublishedAt,
    required this.fetchedAt,
    required this.stale,
  });
  final WeatherLocation location;
  final List<WeatherForecastSlot> slots;
  final DateTime sourcePublishedAt;
  final DateTime fetchedAt;
  final bool stale;

  factory WeatherForecastResponse.fromJson(Map<String, dynamic> json) {
    final locationJson = json['location'];
    final forecastJson = json['forecasts'];
    if (locationJson is! Map || forecastJson is! List) {
      throw const FormatException('Struktur prakiraan cuaca tidak valid.');
    }
    final slots =
        forecastJson
            .whereType<Map>()
            .map(
              (item) =>
                  WeatherForecastSlot.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList()
          ..sort((a, b) => a.localDateTime.compareTo(b.localDateTime));
    return WeatherForecastResponse(
      location: WeatherLocation.fromJson(
        Map<String, dynamic>.from(locationJson),
      ),
      slots: slots,
      sourcePublishedAt: DateTime.parse(json['source_published_at'] as String),
      fetchedAt: DateTime.parse(json['fetched_at'] as String),
      stale: json['stale'] == true,
    );
  }
}

WeatherCondition weatherConditionForCode(int? code) => switch (code) {
  95 || 97 => WeatherCondition.thunderstorm,
  60 || 61 || 80 => WeatherCondition.lightRain,
  62 ||
  63 ||
  64 ||
  65 ||
  81 ||
  82 ||
  83 ||
  84 ||
  85 ||
  86 => WeatherCondition.rain,
  3 || 4 || 5 || 45 || 48 => WeatherCondition.cloudy,
  1 || 2 => WeatherCondition.partlyCloudy,
  0 => WeatherCondition.sunny,
  _ => WeatherCondition.unknown,
};

WeatherCondition weatherConditionForOpenMeteoCode(int? code) => switch (code) {
  0 => WeatherCondition.sunny,
  1 || 2 => WeatherCondition.partlyCloudy,
  3 || 45 || 48 => WeatherCondition.cloudy,
  51 || 53 || 55 || 56 || 57 || 61 || 80 => WeatherCondition.lightRain,
  63 || 65 || 66 || 67 || 81 || 82 => WeatherCondition.rain,
  71 || 73 || 75 || 77 || 85 || 86 => WeatherCondition.cloudy,
  95 || 96 || 99 => WeatherCondition.thunderstorm,
  _ => WeatherCondition.unknown,
};

String weatherConditionLabel(WeatherCondition condition) => switch (condition) {
  WeatherCondition.thunderstorm => 'Hujan petir',
  WeatherCondition.lightRain => 'Hujan ringan',
  WeatherCondition.rain => 'Hujan',
  WeatherCondition.cloudy => 'Berawan',
  WeatherCondition.partlyCloudy => 'Cerah berawan',
  WeatherCondition.sunny => 'Cerah',
  WeatherCondition.unknown => 'Kondisi cuaca',
};

String weatherConditionAsset(WeatherCondition condition) => switch (condition) {
  WeatherCondition.thunderstorm =>
    'assets/images/emojione_cloud-with-lightning-and-rain.png',
  WeatherCondition.lightRain =>
    'assets/images/emojione_sun-behind-rain-cloud.png',
  WeatherCondition.rain => 'assets/images/emojione_cloud-with-rain.png',
  WeatherCondition.cloudy => 'assets/images/emojione-v1_cloud.png',
  WeatherCondition.partlyCloudy =>
    'assets/images/emojione-v1_sun-behind-cloud.png',
  WeatherCondition.sunny => 'assets/images/emojione_sun-behind-small-cloud.png',
  WeatherCondition.unknown => 'assets/images/emojione-v1_cloud.png',
};

/// Asset mapping for the eight supplied home icons. Codes are interpreted by
/// their source because BMKG codes and Open-Meteo WMO codes are not equivalent.
/// Unsupported/ambiguous codes use a plain overcast icon rather than implying
/// rain, sun, or a thunderstorm that the available assets cannot show.
String weatherForecastAsset(WeatherForecastSlot slot) {
  final code = slot.weatherCode;
  if (slot.source == 'Open-Meteo') {
    return switch (code) {
      0 => 'assets/weather/cerah.png',
      1 || 2 => 'assets/weather/berawan.png',
      3 => 'assets/weather/mendung.png',
      45 || 48 => 'assets/weather/udara_kabur.png',
      51 || 53 => 'assets/weather/gerimis.png',
      55 => 'assets/weather/gerimis_lebat.png',
      61 || 80 => 'assets/weather/hujan_ringan.png',
      63 || 81 => 'assets/weather/gerimis_lebat.png',
      65 || 82 => 'assets/weather/hujan_lebat.png',
      _ => 'assets/weather/mendung.png',
    };
  }
  if (slot.source != 'BMKG') return 'assets/weather/mendung.png';

  return switch (code) {
    0 => 'assets/weather/cerah.png',
    1 => 'assets/weather/cerah.png',
    2 => 'assets/weather/berawan.png',
    3 => 'assets/weather/berawan.png',
    4 => 'assets/weather/mendung.png',
    5 || 10 || 45 => 'assets/weather/udara_kabur.png',
    60 || 61 || 80 => 'assets/weather/hujan_ringan.png',
    62 => 'assets/weather/gerimis_lebat.png',
    63 || 64 || 65 => 'assets/weather/hujan_lebat.png',
    _ => 'assets/weather/mendung.png',
  };
}

String weatherConditionIconLabel(WeatherCondition condition) =>
    switch (condition) {
      WeatherCondition.thunderstorm => 'Awan dengan petir dan hujan',
      WeatherCondition.lightRain => 'Awan dan matahari dengan hujan ringan',
      WeatherCondition.rain => 'Awan dengan hujan',
      WeatherCondition.cloudy => 'Awan berawan',
      WeatherCondition.partlyCloudy => 'Matahari di balik awan',
      WeatherCondition.sunny => 'Matahari cerah',
      WeatherCondition.unknown => 'Ikon cuaca netral',
    };
