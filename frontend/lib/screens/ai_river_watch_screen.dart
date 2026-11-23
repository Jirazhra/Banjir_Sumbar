import 'dart:async';

import 'package:flutter/material.dart';

import '../models/ai_river_watch_reading.dart';
import '../services/ai_river_watch_api_client.dart';
import '../theme/app_theme.dart';

class AiRiverWatchScreen extends StatefulWidget {
  const AiRiverWatchScreen({super.key, this.apiClient});
  final AiRiverWatchApiClient? apiClient;

  @override
  State<AiRiverWatchScreen> createState() => _AiRiverWatchScreenState();
}

class _AiRiverWatchScreenState extends State<AiRiverWatchScreen> {
  late final AiRiverWatchApiClient _api =
      widget.apiClient ?? AiRiverWatchApiClient();
  AiRiverWatchSnapshot? _snapshot;
  String? _error;
  bool _loading = true;
  bool _requesting = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_requesting) return;
    _requesting = true;
    try {
      final result = await _api.fetchSnapshot();
      if (!mounted) return;
      setState(() {
        _snapshot = result;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    } finally {
      _requesting = false;
    }
  }

  String _time(DateTime value) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(value.day)}/${two(value.month)}/${value.year} '
        '${two(value.hour)}:${two(value.minute)}:${two(value.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final latest = _snapshot?.latest;
    final fresh = _snapshot?.fresh == true;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FD),
      appBar: AppBar(
        title: const Text('AI River Watch'),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Perbarui data',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF159CE5), Color(0xFF0756A8)],
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(color: Color(0x22005291), blurRadius: 16, offset: Offset(0, 7)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.water_drop_outlined, color: Colors.white),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text('Pemantauan Tinggi Air',
                            style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                      ),
                      _ConnectionPill(connected: fresh),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    latest == null ? '--' : '${latest.heightCm.toStringAsFixed(1)} cm',
                    style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    latest == null
                        ? 'Belum ada pembacaan tersimpan'
                        : fresh
                            ? 'Pembacaan terbaru diterima'
                            : 'Data terakhir sudah tidak diperbarui',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  const Divider(color: Colors.white38),
                  Row(
                    children: [
                      const Icon(Icons.camera_alt_outlined, color: Colors.white70, size: 18),
                      const SizedBox(width: 7),
                      const Expanded(child: Text('Sumber: webcam laptop + OpenCV', style: TextStyle(color: Colors.white, fontSize: 12))),
                      Text(latest == null ? '—' : _time(latest.measuredAt), style: const TextStyle(color: Colors.white, fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),
            if (_loading && _snapshot == null)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_error != null)
              Card(
                color: const Color(0xFFFFF1EF),
                child: ListTile(
                  leading: const Icon(Icons.cloud_off, color: Color(0xFFD93427)),
                  title: const Text('Koneksi belum tersedia'),
                  subtitle: Text(_error!),
                  trailing: IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
                ),
              ),
            const SizedBox(height: 18),
            const Text('Grafik pembacaan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Container(
              height: 190,
              padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
              child: _snapshot == null || _snapshot!.readings.isEmpty
                  ? const Center(child: Text('Grafik akan muncul setelah data tersedia.'))
                  : CustomPaint(
                      painter: _ReadingChartPainter(_snapshot!.readings.reversed.toList()),
                      child: const SizedBox.expand(),
                    ),
            ),
            const SizedBox(height: 22),
            const Text('Riwayat pengukuran', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (_snapshot?.readings.isEmpty ?? true)
              const Card(child: Padding(padding: EdgeInsets.all(18), child: Text('Belum ada riwayat pembacaan.')))
            else
              ..._snapshot!.readings.map((reading) => Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const CircleAvatar(backgroundColor: Color(0xFFE3F3FF), child: Icon(Icons.water, color: Color(0xFF0876C9))),
                      title: Text('${reading.heightCm.toStringAsFixed(1)} cm', style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(_time(reading.measuredAt)),
                      trailing: Text('#${reading.id}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                    ),
                  )),
            const SizedBox(height: 10),
            const Text(
              'Pengukuran ini berasal dari wadah air untuk demonstrasi prototipe, bukan pengukuran kondisi sungai.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, fontSize: 11, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConnectionPill extends StatelessWidget {
  const _ConnectionPill({required this.connected});
  final bool connected;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: connected ? const Color(0x3325D366) : const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(30)),
        child: Text(connected ? 'Terhubung' : 'Tidak aktif', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}

class _ReadingChartPainter extends CustomPainter {
  _ReadingChartPainter(this.readings);
  final List<AiRiverWatchReading> readings;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 8.0;
    const top = 8.0;
    final chart = Rect.fromLTWH(left, top, size.width - left * 2, size.height - top * 2);
    final gridPaint = Paint()..color = const Color(0xFFE8EEF5)..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = chart.top + chart.height * i / 3;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
    }
    if (readings.isEmpty) return;
    final values = readings.map((e) => e.heightCm).toList();
    final minValue = values.reduce((a, b) => a < b ? a : b);
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final range = (maxValue - minValue).abs() < 0.1 ? 1.0 : maxValue - minValue;
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = chart.left + (values.length == 1 ? chart.width / 2 : chart.width * i / (values.length - 1));
      final y = chart.bottom - ((values[i] - minValue) / range) * (chart.height * 0.78) - chart.height * 0.1;
      points.add(Offset(x, y));
    }
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) { line.lineTo(point.dx, point.dy); }
    final paint = Paint()..color = const Color(0xFF0876C9)..strokeWidth = 2.8..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
    canvas.drawPath(line, paint);
    final dot = Paint()..color = const Color(0xFF0876C9);
    for (final point in points) { canvas.drawCircle(point, 3.2, dot); }
  }

  @override
  bool shouldRepaint(covariant _ReadingChartPainter oldDelegate) => oldDelegate.readings != readings;
}
