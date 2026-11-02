import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/sitaba_station.dart';
import '../services/settings_navigation.dart';
import '../theme/app_theme.dart';
import '../utils/sitaba_demo_data.dart';
import '../utils/sitaba_station_presentation.dart';
import '../widgets/app_bottom_navigation_bar.dart';
import 'curah_hujan_screen.dart';
import 'donation_screen.dart';

class SitabaDetailPosScreen extends StatefulWidget {
  const SitabaDetailPosScreen({
    required this.station,
    required this.cacheStale,
    super.key,
  });
  final SitabaStation station;
  final bool cacheStale;
  @override
  State<SitabaDetailPosScreen> createState() => _SitabaDetailPosScreenState();
}

class _SitabaDetailPosScreenState extends State<SitabaDetailPosScreen> {
  int _tab = 0;
  static const _labels = ['Grafik', 'Peta', 'CCTV', 'Daerah Terdampak'];
  static const _green = Color(0xFF219653);
  static const _yellow = Color(0xFFF2C94C);
  static const _orange = Color(0xFFF97316);
  static const _red = Color(0xFFEB5757);

  @override
  Widget build(BuildContext context) {
    final station = widget.station;
    return Scaffold(
      key: Key('sitaba-detail-${station.id}'),
      appBar: AppBar(
        leading: IconButton(
          key: const Key('sitaba-detail-back'),
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          sitabaDisplayName(station.name),
          key: const Key('sitaba-detail-title'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            key: const Key('sitaba-detail-settings'),
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
            onPressed: () => SettingsNavigation.open(context),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Column(
            children: [
              Container(
                key: const Key('sitaba-detail-source'),
                margin: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE2F1FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: AppTheme.primary),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Sumber pos: SITABA',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                key: const Key('sitaba-detail-tabs'),
                height: 46,
                margin: const EdgeInsets.symmetric(horizontal: 14),
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: const Color(0xFFB9D2EC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: List.generate(
                    4,
                    (index) => Expanded(
                      child: InkWell(
                        key: Key('sitaba-detail-tab-$index'),
                        onTap: () => setState(() => _tab = index),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _tab == index
                                ? AppTheme.primary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _labels[index],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: _tab == index
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: _tab == index
                                  ? Colors.white
                                  : AppTheme.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: IndexedStack(
                  index: _tab,
                  children: [
                    _graphTab(),
                    _mapTab(),
                    _cctvTab(),
                    _affectedTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNavigationBar(
        key: const Key('sitaba-detail-navigation'),
        currentIndex: 0,
        onTap: (index) {
          if (index == 0) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          } else if (index == 1) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CurahHujanScreen()),
            );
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

  Widget _graphTab() {
    final station = widget.station;
    final demo = sitabaDemoFor(station);
    if (demo == null) {
      return const Center(
        child: Text('Data simulasi untuk pos ini belum tersedia.'),
      );
    }
    final stale = widget.cacheStale || station.measurementStale;
    final values = demo.history;
    final maxValue =
        math.max(values.reduce(math.max), demo.thresholds.last) + 30;
    return ListView(
      key: const Key('sitaba-detail-graph-tab'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        Text(
          'Grafik tinggi muka air 24 jam terakhir',
          key: const Key('sitaba-detail-graph-heading'),
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 3),
        const Text(
          'Grafik simulasi akademik · bukan data pengukuran langsung',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 14),
        Card(
          key: const Key('sitaba-detail-summary'),
          margin: EdgeInsets.zero,
          color: Colors.white,
          elevation: 1.5,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE1E5EA)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        sitabaDisplayName(station.name),
                        key: const Key('sitaba-detail-summary-name'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Container(
                      key: const Key('sitaba-detail-status'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: sitabaStatusColor(station.status),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        station.status ?? 'Status tidak tersedia',
                        style: TextStyle(
                          color: sitabaStatusTextColor(station.status),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  demo.area,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      '${demo.cm} cm',
                      key: const Key('sitaba-detail-level'),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(demo.trendIcon, color: demo.trendColor),
                    const SizedBox(width: 3),
                    Text(
                      demo.trend,
                      style: TextStyle(
                        color: demo.trendColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (demo.cm / maxValue).clamp(0.0, 1.0),
                    minHeight: 10,
                    backgroundColor: const Color(0xFFE4ECF4),
                    color: sitabaStatusColor(station.status),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Nilai, tren, dan grafik merupakan simulasi untuk tugas kuliah.',
                  style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                  textAlign: TextAlign.end,
                ),
                if (stale) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Data SITABA lama; angka simulasi tidak mewakili kondisi saat ini.',
                    key: Key('sitaba-detail-stale'),
                    style: TextStyle(color: Color(0xFF985A11), fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          key: const Key('sitaba-detail-history'),
          margin: EdgeInsets.zero,
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tinggi muka air (cm)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 210,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _DemoChartPainter(
                      values: values,
                      thresholds: demo.thresholds,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('24 jam lalu', style: TextStyle(fontSize: 11)),
                    Text('12 jam lalu', style: TextStyle(fontSize: 11)),
                    Text('Sekarang', style: TextStyle(fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 8),
                const Center(
                  child: Text(
                    '● Tinggi muka air (simulasi)',
                    style: TextStyle(color: AppTheme.primary, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Ambang pos ini',
          key: const Key('sitaba-detail-threshold-heading'),
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'Ambang contoh untuk visualisasi, bukan ambang resmi SITABA.',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 10),
        _thresholdBar('Normal · < ${demo.thresholds[0]} cm', _green),
        _thresholdBar(
          'Waspada · ≥ ${demo.thresholds[0]} cm',
          _yellow,
          dark: true,
        ),
        _thresholdBar('Siaga · ≥ ${demo.thresholds[1]} cm', _orange),
        _thresholdBar('Bahaya · ≥ ${demo.thresholds[2]} cm', _red),
      ],
    );
  }

  Widget _thresholdBar(String label, Color color, {bool dark = false}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: dark ? Colors.black87 : Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      );

  Widget _mapTab() {
    final station = widget.station;
    final valid =
        station.latitude.isFinite &&
        station.longitude.isFinite &&
        station.latitude >= -90 &&
        station.latitude <= 90 &&
        station.longitude >= -180 &&
        station.longitude <= 180;
    if (!valid) {
      return const Center(child: Text('Koordinat pos tidak tersedia.'));
    }
    final point = LatLng(station.latitude, station.longitude);
    return ListView(
      key: const Key('sitaba-detail-map-tab'),
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          'Lokasi ${sitabaDisplayName(station.name)}',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 370,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: FlutterMap(
              key: const Key('sitaba-detail-map'),
              options: MapOptions(initialCenter: point, initialZoom: 12),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.banjir_sumbar',
                  maxNativeZoom: 19,
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: point,
                      width: 48,
                      height: 48,
                      child: const Icon(
                        Icons.location_on,
                        color: AppTheme.primary,
                        size: 42,
                      ),
                    ),
                  ],
                ),
                RichAttributionWidget(
                  attributions: const [
                    TextSourceAttribution('© OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Koordinat SITABA: ${station.latitude}, ${station.longitude}',
          key: const Key('sitaba-detail-map-coordinates'),
        ),
        Text(
          'Pengelola: ${station.manager}',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
      ],
    );
  }

  Widget _cctvTab() => ListView(
    key: const Key('sitaba-detail-cctv-tab'),
    padding: const EdgeInsets.all(14),
    children: [
      Text(
        'CCTV ${sitabaDisplayName(widget.station.name)}',
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 12),
      Container(
        key: const Key('sitaba-detail-cctv-empty'),
        height: 240,
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.videocam_off_outlined, color: Colors.white70, size: 54),
            SizedBox(height: 10),
            Text(
              'CCTV belum terhubung',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 5),
            Text(
              'Tidak ada siaran langsung terverifikasi untuk pos ini.',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        'Rekaman demonstrasi dapat ditambahkan kemudian. Video demo tidak boleh diberi label LIVE.',
        style: TextStyle(color: AppTheme.textSecondary),
      ),
    ],
  );

  Widget _affectedTab() {
    final demo = sitabaDemoFor(widget.station);
    return ListView(
      key: const Key('sitaba-detail-affected-tab'),
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          'Daerah terdampak',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 7),
        const Text(
          'Contoh skenario akademik, bukan laporan kejadian banjir yang terverifikasi.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 12),
        Card(
          key: const Key('sitaba-detail-affected-demo'),
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pos: ${sitabaDisplayName(widget.station.name)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text('Wilayah contoh: ${demo?.area ?? 'Belum ditentukan'}'),
                const SizedBox(height: 8),
                const Text(
                  'Belum ada data kejadian atau kelurahan terdampak yang terverifikasi. Peta lokasi pos tersedia pada tab Peta.',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DemoChartPainter extends CustomPainter {
  const _DemoChartPainter({required this.values, required this.thresholds});
  final List<int> values;
  final List<int> thresholds;
  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final maxValue = math.max(values.reduce(math.max), thresholds.last) + 30.0;
    final bandPaint = Paint();
    final cuts = [0.0, ...thresholds.map((v) => v.toDouble()), maxValue];
    final colors = [
      const Color(0x22219653),
      const Color(0x22F2C94C),
      const Color(0x22F97316),
      const Color(0x22EB5757),
    ];
    for (var i = 0; i < 4; i++) {
      bandPaint.color = colors[i];
      final top = size.height * (1 - cuts[i + 1] / maxValue);
      final bottom = size.height * (1 - cuts[i] / maxValue);
      canvas.drawRect(Rect.fromLTRB(0, top, size.width, bottom), bandPaint);
    }
    final grid = Paint()
      ..color = const Color(0xFFD5DEE7)
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final path = ui.Path();
    for (var i = 0; i < values.length; i++) {
      final point = Offset(
        size.width * i / (values.length - 1),
        size.height * (1 - values[i] / maxValue),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    final line = Paint()
      ..color = const Color(0xFF1976D2)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, line);
    final dot = Paint()..color = const Color(0xFF1976D2);
    final white = Paint()..color = Colors.white;
    for (var i = 0; i < values.length; i++) {
      final point = Offset(
        size.width * i / (values.length - 1),
        size.height * (1 - values[i] / maxValue),
      );
      canvas.drawCircle(point, 5, white);
      canvas.drawCircle(point, 3.5, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _DemoChartPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.thresholds != thresholds;
}
