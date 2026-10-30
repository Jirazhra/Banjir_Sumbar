class MonitoringStation {
  const MonitoringStation({
    required this.id,
    required this.name,
    required this.area,
    this.streetName,
    required this.latitude,
    required this.longitude,
    required this.rainfallMm,
    required this.updatedAt,
    required this.thresholds,
    required this.readings,
  });

  final String id;
  final String name;
  final String area;
  /// Optional street label; null while the approximate sample coordinates lack a verified street.
  final String? streetName;
  /// Approximate example coordinates; these are not verified official sites.
  final double latitude;
  final double longitude;
  final double rainfallMm;
  final String updatedAt;
  final StationThresholds thresholds;
  final List<WaterLevelReading> readings;

  double get waterLevelCm => readings.isEmpty ? 0 : readings.last.heightCm;

  StationStatus get status => thresholds.statusFor(waterLevelCm);

  StationTrend get trend {
    if (readings.length < 2) return StationTrend.unavailable;
    final previous = readings[readings.length - 2].heightCm;
    final latest = readings.last.heightCm;
    if (latest > previous) return StationTrend.rising;
    if (latest < previous) return StationTrend.falling;
    return StationTrend.stable;
  }

  double? get nextThresholdCm => thresholds.nextThresholdAfter(waterLevelCm);

  double get progressToNextThreshold {
    final next = nextThresholdCm;
    if (next == null) return 1;
    final lower = switch (status) {
      StationStatus.normal => 0.0,
      StationStatus.waspada => thresholds.waspadaCm,
      StationStatus.siaga => thresholds.siagaCm,
      StationStatus.bahaya => thresholds.bahayaCm,
    };
    return ((waterLevelCm - lower) / (next - lower)).clamp(0.0, 1.0);
  }
}

class StationThresholds {
  const StationThresholds({required this.waspadaCm, required this.siagaCm, required this.bahayaCm})
      : assert(waspadaCm <= siagaCm && siagaCm <= bahayaCm);

  final double waspadaCm;
  final double siagaCm;
  final double bahayaCm;

  StationStatus statusFor(double heightCm) {
    if (heightCm >= bahayaCm) return StationStatus.bahaya;
    if (heightCm >= siagaCm) return StationStatus.siaga;
    if (heightCm >= waspadaCm) return StationStatus.waspada;
    return StationStatus.normal;
  }

  double? nextThresholdAfter(double heightCm) {
    if (heightCm < waspadaCm) return waspadaCm;
    if (heightCm < siagaCm) return siagaCm;
    if (heightCm < bahayaCm) return bahayaCm;
    return null;
  }
}

class WaterLevelReading {
  const WaterLevelReading({required this.timeLabel, required this.heightCm});

  final String timeLabel;
  final double heightCm;
}

enum StationStatus { normal, waspada, siaga, bahaya }
enum StationTrend { rising, stable, falling, unavailable }

const simulatedMonitoringStations = <MonitoringStation>[
  MonitoringStation(
    id: 'sumbar-padang-01',
    name: 'Lubuk Begalung',
    area: 'Kota Padang',
    latitude: -0.9471,
    longitude: 100.4172,
    rainfallMm: 24,
    updatedAt: '07:45 WIB',
    thresholds: StationThresholds(waspadaCm: 150, siagaCm: 270, bahayaCm: 350),
    readings: [
      WaterLevelReading(timeLabel: '07:45', heightCm: 102),
      WaterLevelReading(timeLabel: '13:45', heightCm: 135),
      WaterLevelReading(timeLabel: '19:45', heightCm: 190),
      WaterLevelReading(timeLabel: '01:45', heightCm: 205),
      WaterLevelReading(timeLabel: '07:45', heightCm: 214),
    ],
  ),
  MonitoringStation(
    id: 'sumbar-bukittinggi-02',
    name: 'Guguk Panjang',
    area: 'Kota Bukittinggi',
    latitude: -0.3050,
    longitude: 100.3692,
    rainfallMm: 12.5,
    updatedAt: '07:45 WIB',
    thresholds: StationThresholds(waspadaCm: 110, siagaCm: 220, bahayaCm: 300),
    readings: [
      WaterLevelReading(timeLabel: '07:45', heightCm: 172),
      WaterLevelReading(timeLabel: '13:45', heightCm: 190),
      WaterLevelReading(timeLabel: '19:45', heightCm: 205),
      WaterLevelReading(timeLabel: '01:45', heightCm: 225),
      WaterLevelReading(timeLabel: '07:45', heightCm: 225),
    ],
  ),
  MonitoringStation(
    id: 'sumbar-pariaman-03',
    name: 'Pariaman Tengah',
    area: 'Kota Pariaman',
    latitude: -0.6265,
    longitude: 100.1200,
    rainfallMm: 4,
    updatedAt: '07:45 WIB',
    thresholds: StationThresholds(waspadaCm: 160, siagaCm: 280, bahayaCm: 360),
    readings: [
      WaterLevelReading(timeLabel: '07:45', heightCm: 205),
      WaterLevelReading(timeLabel: '13:45', heightCm: 230),
      WaterLevelReading(timeLabel: '19:45', heightCm: 248),
      WaterLevelReading(timeLabel: '01:45', heightCm: 282),
      WaterLevelReading(timeLabel: '07:45', heightCm: 276),
    ],
  ),
  MonitoringStation(
    id: 'sumbar-solok-04',
    name: 'Lubuk Sikarah',
    area: 'Kota Solok',
    latitude: -0.8030,
    longitude: 100.6570,
    rainfallMm: 0,
    updatedAt: '07:45 WIB',
    thresholds: StationThresholds(waspadaCm: 140, siagaCm: 250, bahayaCm: 340),
    readings: [
      WaterLevelReading(timeLabel: '07:45', heightCm: 84),
      WaterLevelReading(timeLabel: '13:45', heightCm: 91),
      WaterLevelReading(timeLabel: '19:45', heightCm: 89),
      WaterLevelReading(timeLabel: '01:45', heightCm: 102),
      WaterLevelReading(timeLabel: '07:45', heightCm: 98),
    ],
  ),
  MonitoringStation(
    id: 'sumbar-payakumbuh-05',
    name: 'Payakumbuh Selatan',
    area: 'Kota Payakumbuh',
    latitude: -0.2200,
    longitude: 100.6300,
    rainfallMm: 0,
    updatedAt: '07:45 WIB',
    thresholds: StationThresholds(waspadaCm: 130, siagaCm: 240, bahayaCm: 330),
    readings: [
      WaterLevelReading(timeLabel: '07:45', heightCm: 180),
      WaterLevelReading(timeLabel: '13:45', heightCm: 220),
      WaterLevelReading(timeLabel: '19:45', heightCm: 270),
      WaterLevelReading(timeLabel: '01:45', heightCm: 342),
      WaterLevelReading(timeLabel: '07:45', heightCm: 336),
    ],
  ),
];
