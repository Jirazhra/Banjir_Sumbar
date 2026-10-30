import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:latlong2/latlong.dart' as ll;

import '../models/admin_monitoring_station.dart';
import '../models/monitoring_station.dart';
import '../models/station_affected_area.dart';
import '../services/monitoring_station_api_client.dart';
import '../theme/app_theme.dart';
import '../services/settings_navigation.dart';
import 'donation_screen.dart';

class DetailPosScreen extends StatefulWidget {
  const DetailPosScreen({required this.station, super.key});
  final MonitoringStation station;

  @override
  State<DetailPosScreen> createState() => _DetailPosScreenState();
}

class _DetailPosScreenState extends State<DetailPosScreen> {
  int _selectedTab = 0;
  static const _tabs = ['Grafik', 'Peta', 'CCTV', 'Daerah Terdampak'];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('station-detail-back'),
        tooltip: 'Kembali ke Curah Hujan',
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Text(widget.station.area, overflow: TextOverflow.ellipsis),
      centerTitle: true,
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          key: const Key('station-detail-settings'),
          tooltip: 'Pengaturan pos',
          icon: const Icon(Icons.settings),
          onPressed: () => SettingsNavigation.open(context),
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          children: [
            _DataNoticeBanner(station: widget.station),
            const SizedBox(height: 16),
            _DetailTabs(
              selectedIndex: _selectedTab,
              onChanged: (index) => setState(() => _selectedTab = index),
            ),
            const SizedBox(height: 22),
            if (_selectedTab == 0)
              _GraphContent(station: widget.station)
            else if (_selectedTab == 1)
              _StationMap(station: widget.station)
            else if (_selectedTab == 2)
              const _CctvUnavailable()
            else
              const _AffectedAreasUnavailable(),
          ],
        ),
      ),
    ),
    bottomNavigationBar: BottomNavigationBar(
      key: const Key('station-detail-navigation'),
      currentIndex: 1,
      type: BottomNavigationBarType.fixed,
      selectedItemColor: AppTheme.primary,
      unselectedItemColor: AppTheme.textPrimary,
      onTap: (index) {
        if (index == 0) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
        if (index == 1) Navigator.of(context).pop();
        if (index == 2) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const DonationScreen()),
          );
        }
        if (index == 3) Navigator.of(context).pushNamed('/reports');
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

class _DataNoticeBanner extends StatelessWidget {
  const _DataNoticeBanner({required this.station});
  final MonitoringStation station;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('station-simulation-banner'),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xFFE2F1FF),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: AppTheme.primary),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            'Data demonstrasi untuk pengujian. Sumber: data contoh lokal aplikasi. Waktu data: ${station.updatedAt}.',
            style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4),
          ),
        ),
      ],
    ),
  );
}

class _DetailTabs extends StatelessWidget {
  const _DetailTabs({required this.selectedIndex, required this.onChanged});
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 52,
    decoration: BoxDecoration(
      color: const Color(0xFFB9D2EC),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF9BB7D4)),
    ),
    child: Row(
      children: List.generate(_DetailPosScreenState._tabs.length, (index) {
        final selected = selectedIndex == index;
        return Expanded(
          child: Semantics(
            button: true,
            selected: selected,
            label: _DetailPosScreenState._tabs[index],
            child: InkWell(
              key: Key('station-tab-$index'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => onChanged(index),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppTheme.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Text(
                  _DetailPosScreenState._tabs[index],
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? Colors.white : AppTheme.textPrimary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    ),
  );
}

class _GraphContent extends StatelessWidget {
  const _GraphContent({required this.station});
  final MonitoringStation station;

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(station.status);
    final next = station.nextThresholdCm;
    final nextStatus = _nextStatusLabel(station.status);
    final centimetersToNext = next == null
        ? null
        : (next - station.waterLevelCm).round();
    final trend = station.readings.last.heightCm.compareTo(
      station.readings[station.readings.length - 2].heightCm,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Grafik tinggi muka air 24 jam terakhir',
          key: const Key('station-graph-title'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 5),
        Text(
          'Pembaruan ${station.updatedAt}',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 18),
        _SummaryCard(
          station: station,
          statusColor: statusColor,
          trend: trend,
          centimetersToNext: centimetersToNext,
          nextStatus: nextStatus,
        ),
        const SizedBox(height: 18),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Tinggi muka air (cm)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 270,
                  child: CustomPaint(
                    key: const Key('station-water-level-chart'),
                    painter: _WaterLevelChartPainter(station: station),
                  ),
                ),
                const SizedBox(height: 4),
                const Center(
                  child: Text(
                    'Waktu pengukuran (WIB)',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const _ChartLegend(),
        const SizedBox(height: 22),
        Text(
          'Ambang status pos ini',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 5),
        const Text(
          'Konfigurasi ambang untuk pos ini • satuan tinggi muka air: cm',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 10),
        _ThresholdTile(
          color: const Color(0xFF2E9D5B),
          title: 'Normal',
          threshold: '< ${_formatNumber(station.thresholds.waspadaCm)} cm',
        ),
        _ThresholdTile(
          color: const Color(0xFFE6B800),
          title: 'Waspada',
          threshold: '≥ ${_formatNumber(station.thresholds.waspadaCm)} cm',
        ),
        _ThresholdTile(
          color: const Color(0xFFE96512),
          title: 'Siaga',
          threshold: '≥ ${_formatNumber(station.thresholds.siagaCm)} cm',
        ),
        _ThresholdTile(
          color: const Color(0xFFD93636),
          title: 'Bahaya',
          threshold: '≥ ${_formatNumber(station.thresholds.bahayaCm)} cm',
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.station,
    required this.statusColor,
    required this.trend,
    required this.centimetersToNext,
    required this.nextStatus,
  });
  final MonitoringStation station;
  final Color statusColor;
  final int trend;
  final int? centimetersToNext;
  final String nextStatus;

  @override
  Widget build(BuildContext context) => Card(
    key: const Key('station-summary-card'),
    margin: EdgeInsets.zero,
    child: Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 48, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${station.area} • ${station.name}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                station.updatedAt,
                style: const TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Text(
                    '${_formatNumber(station.waterLevelCm)} cm',
                    key: const Key('station-summary-level'),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    trend > 0
                        ? Icons.north_east
                        : trend < 0
                        ? Icons.south_east
                        : Icons.east,
                    color: statusColor,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LinearProgressIndicator(
                  value: station.progressToNextThreshold,
                  minHeight: 12,
                  color: statusColor,
                  backgroundColor: const Color(0xFFE5E9EF),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  centimetersToNext == null
                      ? 'Sudah melewati ambang Bahaya'
                      : '$centimetersToNext cm lagi menuju $nextStatus',
                  key: const Key('station-next-threshold'),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: statusColor,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(12),
                bottomLeft: Radius.circular(18),
              ),
            ),
            child: Text(
              _statusLabel(station.status),
              style: TextStyle(
                color: station.status == StationStatus.waspada
                    ? Colors.black
                    : Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _WaterLevelChartPainter extends CustomPainter {
  const _WaterLevelChartPainter({required this.station});
  final MonitoringStation station;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 48.0;
    const right = 12.0;
    const top = 14.0;
    const bottom = 36.0;
    final chart = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );
    final maxReading = station.readings
        .map((reading) => reading.heightCm)
        .reduce((a, b) => a > b ? a : b);
    final maxCm = station.thresholds.bahayaCm > maxReading
        ? station.thresholds.bahayaCm
        : maxReading;
    final maxY = ((maxCm * 1.12 / 100).ceil() * 100).toDouble();
    double yFor(double value) => chart.bottom - (value / maxY) * chart.height;
    final bands = [
      (0.0, station.thresholds.waspadaCm, const Color(0xFF2E9D5B)),
      (
        station.thresholds.waspadaCm,
        station.thresholds.siagaCm,
        const Color(0xFFE6B800),
      ),
      (
        station.thresholds.siagaCm,
        station.thresholds.bahayaCm,
        const Color(0xFFE96512),
      ),
      (station.thresholds.bahayaCm, maxY, const Color(0xFFD93636)),
    ];
    for (final band in bands) {
      final topY = yFor(math.min(band.$2, maxY));
      final bottomY = yFor(math.min(band.$1, maxY));
      canvas.drawRect(
        Rect.fromLTRB(chart.left, topY, chart.right, bottomY),
        Paint()..color = band.$3.withValues(alpha: 0.09),
      );
      if (band.$1 > 0 && band.$1 <= maxY) {
        final linePaint = Paint()
          ..color = band.$3
          ..strokeWidth = 1.3;
        _drawDashedLine(
          canvas,
          Offset(chart.left, yFor(band.$1)),
          Offset(chart.right, yFor(band.$1)),
          linePaint,
        );
      }
    }
    final tick = maxY / 4;
    for (var index = 0; index <= 4; index++) {
      final value = tick * index;
      final y = yFor(value);
      _drawDashedLine(
        canvas,
        Offset(chart.left, y),
        Offset(chart.right, y),
        Paint()
          ..color = const Color(0xFFCDD4DC)
          ..strokeWidth = 0.8,
      );
      _drawText(
        canvas,
        _formatNumber(value),
        Offset(0, y - 8),
        const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
        width: left - 6,
        align: TextAlign.right,
      );
    }
    final axisPaint = Paint()
      ..color = const Color(0xFF9AA7B5)
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(chart.left, chart.top),
      Offset(chart.left, chart.bottom),
      axisPaint,
    );
    canvas.drawLine(
      Offset(chart.left, chart.bottom),
      Offset(chart.right, chart.bottom),
      axisPaint,
    );
    final xStep = chart.width / (station.readings.length - 1);
    for (var index = 0; index < station.readings.length; index++) {
      final x = chart.left + xStep * index;
      _drawDashedLine(
        canvas,
        Offset(x, chart.top),
        Offset(x, chart.bottom),
        Paint()
          ..color = const Color(0xFFDFE4EA)
          ..strokeWidth = 0.6,
      );
      _drawText(
        canvas,
        station.readings[index].timeLabel,
        Offset(x - 27, chart.bottom + 8),
        const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
        width: 54,
        align: TextAlign.center,
      );
    }
    final points = <Offset>[];
    for (var index = 0; index < station.readings.length; index++) {
      points.add(
        Offset(
          chart.left + xStep * index,
          yFor(station.readings[index].heightCm),
        ),
      );
    }
    final graphPaint = Paint()
      ..color = AppTheme.primary
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final graph = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      graph.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(graph, graphPaint);
    final pointPaint = Paint()..color = AppTheme.primary;
    final pointBorder = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final point in points) {
      canvas.drawCircle(point, 4.5, pointPaint);
      canvas.drawCircle(point, 4.5, pointBorder);
    }
  }

  @override
  bool shouldRepaint(covariant _WaterLevelChartPainter oldDelegate) =>
      oldDelegate.station != station;
}

void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
  const dashLength = 5.0;
  const gapLength = 4.0;
  final vector = end - start;
  final distance = vector.distance;
  final unit = vector / distance;
  var progress = 0.0;
  while (progress < distance) {
    final nextDash = progress + dashLength;
    final dashEnd = nextDash < distance ? nextDash : distance;
    canvas.drawLine(start + unit * progress, start + unit * dashEnd, paint);
    progress += dashLength + gapLength;
  }
}

void _drawText(
  Canvas canvas,
  String text,
  Offset offset,
  TextStyle style, {
  required double width,
  TextAlign align = TextAlign.left,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textAlign: align,
    maxLines: 1,
  )..layout(maxWidth: width);
  painter.paint(canvas, offset);
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend();

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 12,
    runSpacing: 8,
    children: const [
      _LegendItem(color: Color(0xFF2E9D5B), label: 'Normal'),
      _LegendItem(color: Color(0xFFE6B800), label: 'Waspada'),
      _LegendItem(color: Color(0xFFE96512), label: 'Siaga'),
      _LegendItem(color: Color(0xFFD93636), label: 'Bahaya'),
      _LegendItem(color: AppTheme.primary, label: 'Tinggi muka air'),
    ],
  );
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 12)),
    ],
  );
}

class _ThresholdTile extends StatelessWidget {
  const _ThresholdTile({
    required this.color,
    required this.title,
    required this.threshold,
  });
  final Color color;
  final String title;
  final String threshold;

  @override
  Widget build(BuildContext context) => Card(
    color: color,
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$title • $threshold',
              style: TextStyle(
                color: title == 'Waspada' ? Colors.black : Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _StationMap extends StatelessWidget {
  const _StationMap({required this.station});
  final MonitoringStation station;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Lokasi pos', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 10),
      SizedBox(
        height: 380,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: fm.FlutterMap(
            key: const Key('station-detail-map'),
            options: fm.MapOptions(
              initialCenter: ll.LatLng(station.latitude, station.longitude),
              initialZoom: 13,
            ),
            children: [
              fm.TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.banjir_sumbar',
                maxNativeZoom: 19,
              ),
              fm.MarkerLayer(
                markers: [
                  fm.Marker(
                    point: ll.LatLng(station.latitude, station.longitude),
                    width: 180,
                    height: 76,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 4),
                            ],
                          ),
                          child: Text(
                            station.area,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const Icon(
                          Icons.location_on,
                          color: AppTheme.primary,
                          size: 36,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              fm.RichAttributionWidget(
                attributions: [
                  fm.TextSourceAttribution('© OpenStreetMap contributors'),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 9),
      Text(
        '${station.area} • ${station.latitude.toStringAsFixed(4)}, ${station.longitude.toStringAsFixed(4)}',
        style: const TextStyle(color: AppTheme.textSecondary),
      ),
      const SizedBox(height: 6),
      const Text(
        'Koordinat demonstrasi untuk tugas kuliah; lokasi belum diverifikasi sebagai stasiun resmi.',
        style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
      ),
    ],
  );
}

class _CctvUnavailable extends StatelessWidget {
  const _CctvUnavailable();

  @override
  Widget build(BuildContext context) => const _UnavailableCard(
    icon: Icons.videocam_outlined,
    title: 'CCTV belum tersedia di lokasi ini',
    body: 'Belum ada sumber tayangan kamera yang terhubung dengan pos ini.',
  );
}

class _LiveAffectedAreasContent extends StatefulWidget {
  const _LiveAffectedAreasContent({
    required this.stationId,
    required this.apiClient,
    super.key,
  });

  final String stationId;
  final MonitoringStationApiClient apiClient;

  @override
  State<_LiveAffectedAreasContent> createState() =>
      _LiveAffectedAreasContentState();
}

class _LiveAffectedAreasContentState extends State<_LiveAffectedAreasContent> {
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
      final areas = await widget.apiClient.fetchAffectedAreas(widget.stationId);
      if (!mounted) return;
      setState(() {
        _areas = areas;
        _loading = false;
      });
    } on MonitoringStationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Informasi daerah terdampak gagal dimuat.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: CircularProgressIndicator(key: Key('affected-areas-loading')),
        ),
      );
    }
    if (_error != null) {
      return Column(
        children: [
          const Icon(Icons.cloud_off_outlined, color: AppTheme.primary),
          const SizedBox(height: 8),
          Text(_error!, key: const Key('affected-areas-error')),
          TextButton.icon(
            key: const Key('affected-areas-retry'),
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      );
    }
    if (_areas.isEmpty) {
      return const Card(
        key: Key('affected-areas-empty'),
        child: Padding(
          padding: EdgeInsets.all(18),
          child: Text(
            'Belum ada informasi daerah terdampak yang disimpan untuk pos ini.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final area in _areas)
          Card(
            key: Key('affected-area-${area.id}'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    area.areaName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(area.conditionDescription),
                  const SizedBox(height: 10),
                  Text(
                    'Sumber: ${area.sourceName}',
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                  Text(
                    'Diperbarui ${_liveFormatWib(area.updatedAt)}',
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _AffectedAreasUnavailable extends StatelessWidget {
  const _AffectedAreasUnavailable();

  @override
  Widget build(BuildContext context) => const _UnavailableCard(
    icon: Icons.location_city_outlined,
    title: 'Data daerah terdampak belum tersedia',
    body: 'Wilayah terdampak belum dapat ditampilkan tanpa data yang terverifikasi.',
  );
}

class _UnavailableCard extends StatelessWidget {
  const _UnavailableCard({
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Column(
        children: [
          Icon(icon, size: 48, color: AppTheme.primary),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.textSecondary, height: 1.5),
          ),
        ],
      ),
    ),
  );
}

Color _statusColor(StationStatus status) => switch (status) {
  StationStatus.normal => const Color(0xFF2E9D5B),
  StationStatus.waspada => const Color(0xFFE6B800),
  StationStatus.siaga => const Color(0xFFE96512),
  StationStatus.bahaya => const Color(0xFFD93636),
};

String _statusLabel(StationStatus status) => switch (status) {
  StationStatus.normal => 'Normal',
  StationStatus.waspada => 'Waspada',
  StationStatus.siaga => 'Siaga',
  StationStatus.bahaya => 'Bahaya',
};

String _nextStatusLabel(StationStatus status) => switch (status) {
  StationStatus.normal => 'Waspada',
  StationStatus.waspada => 'Siaga',
  StationStatus.siaga => 'Bahaya',
  StationStatus.bahaya => 'Bahaya',
};

String _formatNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);

/// Detail view for a station selected from the live server-backed station map.
/// The legacy [DetailPosScreen] remains in place for the other demo-only pages.
class LiveDetailPosScreen extends StatefulWidget {
  const LiveDetailPosScreen({
    required this.stationId,
    required this.initialStation,
    required this.apiClient,
    super.key,
  });

  final String stationId;
  final AdminMonitoringStation initialStation;
  final MonitoringStationApiClient apiClient;

  @override
  State<LiveDetailPosScreen> createState() => _LiveDetailPosScreenState();
}

class _LiveDetailPosScreenState extends State<LiveDetailPosScreen> {
  AdminMonitoringStation? _station;
  String? _error;
  int _selectedTab = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _station = widget.initialStation;
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final station = await widget.apiClient.fetchStationDetail(
        widget.stationId,
      );
      if (!mounted) return;
      setState(() {
        _station = station;
        _loading = false;
      });
    } on MonitoringStationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Detail pos gagal dimuat. Periksa koneksi lalu coba lagi.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('live-station-detail-back'),
        tooltip: 'Kembali ke peta stasiun',
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Text(
        _station?.area ?? 'Detail Pos',
        overflow: TextOverflow.ellipsis,
      ),
      centerTitle: true,
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          key: const Key('live-station-detail-refresh'),
          tooltip: 'Muat ulang detail pos',
          onPressed: _loading ? null : _loadDetail,
          icon: const Icon(Icons.refresh),
        ),
        IconButton(
          tooltip: 'Pengaturan',
          icon: const Icon(Icons.settings),
          onPressed: () => SettingsNavigation.open(context),
        ),
      ],
    ),
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(
              key: Key('live-station-detail-loading'),
            ),
          )
        : _error != null
        ? Center(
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
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    key: const Key('live-station-detail-error'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const Key('live-station-detail-retry'),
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
        : _buildContent(_station!),
    bottomNavigationBar: BottomNavigationBar(
      currentIndex: 1,
      type: BottomNavigationBarType.fixed,
      selectedItemColor: AppTheme.primary,
      unselectedItemColor: AppTheme.textPrimary,
      onTap: (index) {
        if (index == 0) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
        if (index == 1) Navigator.of(context).pop();
        if (index == 2) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const DonationScreen()),
          );
        }
        if (index == 3) Navigator.of(context).pushNamed('/reports');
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

  Widget _buildContent(AdminMonitoringStation station) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        children: [
          _LiveStationNotice(station: station),
          const SizedBox(height: 16),
          _LiveDetailTabs(
            selectedIndex: _selectedTab,
            onChanged: (index) => setState(() => _selectedTab = index),
          ),
          const SizedBox(height: 22),
          if (_selectedTab == 0)
            _LiveMeasurementsContent(station: station)
          else if (_selectedTab == 1)
            _LiveStationMap(station: station)
          else if (_selectedTab == 2)
            _LiveCctvUnavailable(station: station)
          else
            _LiveAffectedAreasContent(
              key: ValueKey('affected-${widget.stationId}'),
              stationId: widget.stationId,
              apiClient: widget.apiClient,
            ),
        ],
      ),
    ),
  );
}

class _LiveStationNotice extends StatelessWidget {
  const _LiveStationNotice({required this.station});
  final AdminMonitoringStation station;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('live-station-source-banner'),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xFFE2F1FF),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: AppTheme.primary),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            'Data pos dari server. Sumber: ${station.sourceName ?? 'belum dicantumkan'}.',
            style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4),
          ),
        ),
      ],
    ),
  );
}

class _LiveDetailTabs extends StatelessWidget {
  const _LiveDetailTabs({required this.selectedIndex, required this.onChanged});
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  static const labels = ['Grafik', 'Peta', 'CCTV', 'Daerah Terdampak'];

  @override
  Widget build(BuildContext context) => Container(
    height: 52,
    decoration: BoxDecoration(
      color: const Color(0xFFB9D2EC),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF9BB7D4)),
    ),
    child: Row(
      children: List.generate(labels.length, (index) {
        final selected = selectedIndex == index;
        return Expanded(
          child: Semantics(
            button: true,
            selected: selected,
            label: labels[index],
            child: InkWell(
              key: Key('live-station-tab-$index'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => onChanged(index),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppTheme.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Text(
                  labels[index],
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? Colors.white : AppTheme.textPrimary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    ),
  );
}

class _LiveMeasurementsContent extends StatelessWidget {
  const _LiveMeasurementsContent({required this.station});
  final AdminMonitoringStation station;

  @override
  Widget build(BuildContext context) {
    if (station.stationType == 'cctv') {
      return const _UnavailableCard(
        icon: Icons.sensors_off_outlined,
        title: 'Pengukuran tidak tersedia',
        body: 'Pos CCTV ini tidak menyediakan pengukuran muka air atau curah hujan.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (station.supportsWaterLevel)
          _LiveMeasurementSection(
            title: 'Grafik tinggi muka air 24 jam terakhir',
            unit: 'cm',
            latest: station.waterLevel,
            history: station.waterLevelHistory,
            thresholdsCm: station.thresholdsCm,
            status: station.status,
            isRainfall: false,
          ),
        if (station.supportsRainfall) ...[
          if (station.supportsWaterLevel) const SizedBox(height: 14),
          _LiveMeasurementSection(
            title: 'Pengamatan curah hujan',
            unit: 'mm',
            latest: station.rainfall,
            history: station.rainfallHistory,
            isRainfall: true,
          ),
        ],
      ],
    );
  }
}

class _LiveMeasurementSection extends StatelessWidget {
  const _LiveMeasurementSection({
    required this.title,
    required this.unit,
    required this.latest,
    required this.history,
    required this.isRainfall,
    this.thresholdsCm,
    this.status,
  });

  final String title;
  final String unit;
  final StationMeasurement? latest;
  final List<StationMeasurement> history;
  final bool isRainfall;
  final Map<String, double>? thresholdsCm;
  final String? status;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 5),
      Text(
        isRainfall
            ? 'Satuan mm. Periode pengamatan belum ditentukan.'
            : 'Satuan tinggi muka air: cm.',
        style: const TextStyle(color: AppTheme.textSecondary),
      ),
      const SizedBox(height: 14),
      Card(
        key: Key(isRainfall ? 'live-rainfall-summary' : 'live-water-summary'),
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isRainfall ? 'Pengukuran terbaru' : 'Status pos'),
              const SizedBox(height: 6),
              if (!isRainfall)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _liveStatusColor(status),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _liveStatusLabel(status),
                    key: const Key('live-station-status'),
                    style: TextStyle(
                      color: status == 'waspada'
                          ? const Color(0xFF242000)
                          : Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                latest == null
                    ? 'Belum ada pengukuran.'
                    : '${_liveNumber(latest!.value)} $unit • ${_liveFormatWib(latest!.measuredAt)}',
                key: Key(
                  isRainfall ? 'live-latest-rainfall' : 'live-latest-water',
                ),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
      if (!isRainfall) ...[
        const SizedBox(height: 18),
        Text(
          'Ambang status pos ini',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (thresholdsCm == null)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Ambang status belum dikonfigurasi. Status tidak dapat dihitung tanpa acuan ambang.',
                key: Key('live-thresholds-empty'),
              ),
            ),
          )
        else ...[
          _LiveThresholdTile(
            color: const Color(0xFFE6B800),
            title: 'Waspada',
            value: thresholdsCm!['waspada']!,
          ),
          _LiveThresholdTile(
            color: const Color(0xFFE96512),
            title: 'Siaga',
            value: thresholdsCm!['siaga']!,
          ),
          _LiveThresholdTile(
            color: const Color(0xFFD93636),
            title: 'Bahaya',
            value: thresholdsCm!['bahaya']!,
          ),
        ],
      ],
      const SizedBox(height: 16),
      if (history.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              isRainfall ? 'Riwayat pengamatan hujan 24 jam belum tersedia.' : 'Riwayat tinggi muka air 24 jam belum tersedia; grafik belum dapat ditampilkan.',
              key: Key(
                isRainfall
                    ? 'live-rainfall-history-empty'
                    : 'live-water-history-empty',
              ),
            ),
          ),
        )
      else
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isRainfall
                      ? 'Riwayat pengamatan yang tersedia (24 jam)'
                      : 'Tinggi muka air ($unit)',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 250,
                  child: CustomPaint(
                    key: Key(
                      isRainfall ? 'live-rainfall-chart' : 'live-water-chart',
                    ),
                    painter: _LiveMeasurementsChart(
                      readings: history,
                      unit: unit,
                      color: isRainfall
                          ? const Color(0xFF287BB9)
                          : AppTheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                const Center(
                  child: Text(
                    'Waktu pengukuran (WIB)',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                ExpansionTile(
                  key: Key(
                    isRainfall
                        ? 'live-rainfall-history-list'
                        : 'live-water-history-list',
                  ),
                  tilePadding: EdgeInsets.zero,
                  title: Text('Lihat ${history.length} catatan'),
                  children: history
                      .map(
                        (reading) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text('${_liveNumber(reading.value)} $unit'),
                          trailing: Text(_liveFormatWib(reading.measuredAt)),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class _LiveThresholdTile extends StatelessWidget {
  const _LiveThresholdTile({
    required this.color,
    required this.title,
    required this.value,
  });
  final Color color;
  final String title;
  final double value;

  @override
  Widget build(BuildContext context) => Card(
    color: color,
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Text(
        '$title • ≥ ${_liveNumber(value)} cm',
        style: TextStyle(
          color: title == 'Waspada' ? Colors.black : Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

class _LiveMeasurementsChart extends CustomPainter {
  _LiveMeasurementsChart({
    required this.readings,
    required this.unit,
    required this.color,
  });
  final List<StationMeasurement> readings;
  final String unit;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (readings.isEmpty || size.width <= 0 || size.height <= 0) return;
    const left = 48.0;
    const right = 12.0;
    const top = 14.0;
    const bottom = 36.0;
    final chart = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );
    if (chart.width <= 0 || chart.height <= 0) return;
    final values = readings.map((reading) => reading.value).toList();
    var minimum = values.reduce((a, b) => a < b ? a : b);
    var maximum = values.reduce((a, b) => a > b ? a : b);
    if (minimum == maximum) {
      final padding = minimum == 0 ? 1.0 : minimum.abs() * 0.1;
      minimum = (minimum - padding).clamp(0, double.infinity).toDouble();
      maximum += padding;
    } else {
      final padding = (maximum - minimum) * 0.12;
      minimum = (minimum - padding).clamp(0, double.infinity).toDouble();
      maximum += padding;
    }
    if (maximum <= minimum) maximum = minimum + 1;
    double yFor(double value) =>
        chart.bottom - ((value - minimum) / (maximum - minimum)) * chart.height;

    for (var tick = 0; tick <= 4; tick++) {
      final value = minimum + (maximum - minimum) * tick / 4;
      final y = yFor(value);
      canvas.drawLine(
        Offset(chart.left, y),
        Offset(chart.right, y),
        Paint()
          ..color = const Color(0xFFCDD4DC)
          ..strokeWidth = 0.8,
      );
      _liveDrawText(
        canvas,
        _liveNumber(value),
        Offset(0, y - 8),
        const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
        left - 6,
        TextAlign.right,
      );
    }
    final axis = Paint()
      ..color = const Color(0xFF9AA7B5)
      ..strokeWidth = 1.1;
    canvas.drawLine(
      Offset(chart.left, chart.top),
      Offset(chart.left, chart.bottom),
      axis,
    );
    canvas.drawLine(
      Offset(chart.left, chart.bottom),
      Offset(chart.right, chart.bottom),
      axis,
    );

    final denominator = readings.length > 1 ? readings.length - 1 : 1;
    final points = <Offset>[];
    for (var index = 0; index < readings.length; index++) {
      final x = chart.left + chart.width * index / denominator;
      points.add(Offset(x, yFor(readings[index].value)));
      final label = _liveFormatHour(readings[index].measuredAt);
      _liveDrawText(
        canvas,
        label,
        Offset(x - 24, chart.bottom + 8),
        const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
        48,
        TextAlign.center,
      );
    }
    final line = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    if (points.length > 1) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path, line);
    }
    for (final point in points) {
      canvas.drawCircle(point, 4.5, Paint()..color = color);
      canvas.drawCircle(
        point,
        4.5,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LiveMeasurementsChart oldDelegate) =>
      oldDelegate.readings != readings ||
      oldDelegate.unit != unit ||
      oldDelegate.color != color;
}

void _liveDrawText(
  Canvas canvas,
  String text,
  Offset offset,
  TextStyle style,
  double width,
  TextAlign align,
) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textAlign: align,
    maxLines: 1,
  )..layout(maxWidth: width);
  painter.paint(canvas, offset);
}

class _LiveStationMap extends StatefulWidget {
  const _LiveStationMap({required this.station});
  final AdminMonitoringStation station;

  @override
  State<_LiveStationMap> createState() => _LiveStationMapState();
}

class _LiveStationMapState extends State<_LiveStationMap> {
  final _mapController = fm.MapController();

  @override
  void didUpdateWidget(covariant _LiveStationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final station = widget.station;
    if (station.latitude != oldWidget.station.latitude ||
        station.longitude != oldWidget.station.longitude) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          _mapController.move(
            ll.LatLng(station.latitude, station.longitude),
            _mapController.camera.zoom,
          );
        } catch (_) {
          // The detail map may not be attached during its first data update.
        }
      });
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final station = widget.station;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Lokasi pos', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        SizedBox(
          height: 380,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: fm.FlutterMap(
              key: const Key('live-station-detail-map'),
              mapController: _mapController,
              options: fm.MapOptions(
                initialCenter: ll.LatLng(station.latitude, station.longitude),
                initialZoom: 13,
              ),
              children: [
                fm.TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.banjir_sumbar',
                  maxNativeZoom: 19,
                ),
                fm.MarkerLayer(
                  markers: [
                    fm.Marker(
                      point: ll.LatLng(station.latitude, station.longitude),
                      width: 180,
                      height: 76,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: const [
                                BoxShadow(color: Colors.black26, blurRadius: 4),
                              ],
                            ),
                            child: Text(
                              station.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.location_on,
                            color: AppTheme.primary,
                            size: 36,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                fm.RichAttributionWidget(
                  attributions: [
                    fm.TextSourceAttribution('© OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 9),
        Text(
          '${station.area} • ${station.latitude.toStringAsFixed(5)}, ${station.longitude.toStringAsFixed(5)}',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}

class _LiveCctvUnavailable extends StatelessWidget {
  const _LiveCctvUnavailable({required this.station});
  final AdminMonitoringStation station;

  @override
  Widget build(BuildContext context) => _UnavailableCard(
    icon: Icons.videocam_outlined,
    title: 'Tayangan CCTV belum tersedia',
    body: station.stationType == 'cctv'
        ? 'Belum ada alamat tayangan CCTV yang terhubung dengan pos ini.'
        : 'Pos ini tidak menyediakan data CCTV.',
  );
}

Color _liveStatusColor(String? status) => switch (status) {
  'normal' => const Color(0xFF2E9D5B),
  'waspada' => const Color(0xFFE6B800),
  'siaga' => const Color(0xFFE96512),
  'bahaya' => const Color(0xFFD93636),
  _ => const Color(0xFF687780),
};

String _liveStatusLabel(String? status) => switch (status) {
  'normal' => 'Normal',
  'waspada' => 'Waspada',
  'siaga' => 'Siaga',
  'bahaya' => 'Bahaya',
  _ => 'Status belum tersedia',
};

String _liveNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');

String _liveFormatWib(DateTime instant) {
  final value = instant.toUtc().add(const Duration(hours: 7));
  return '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year} ${_liveFormatHour(value)} WIB';
}

String _liveFormatHour(DateTime instant) {
  final value = instant.toUtc().add(const Duration(hours: 7));
  return '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}
