import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

const _sumbarCenter = LatLng(-0.7399, 100.8000);

class ReportLocationPicker extends StatefulWidget {
  const ReportLocationPicker({
    super.key,
    required this.point,
    this.recenterToken = 0,
    required this.onPointChanged,
  });

  final LatLng? point;
  final int recenterToken;
  final ValueChanged<LatLng> onPointChanged;

  @override
  State<ReportLocationPicker> createState() => _ReportLocationPickerState();
}

class _ReportLocationPickerState extends State<ReportLocationPicker> {
  final _mapKey = GlobalKey();
  late final MapController _controller;
  MapCamera? _camera;
  double _zoom = 7;
  bool _tileError = false;

  @override
  void initState() {
    super.initState();
    _controller = MapController();
  }

  @override
  void didUpdateWidget(covariant ReportLocationPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.point != null &&
        (oldWidget.point == null ||
            widget.recenterToken != oldWidget.recenterToken)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.move(widget.point!, 15);
      });
    }
  }

  void _moveTo(LatLng point) {
    widget.onPointChanged(point);
    _controller.move(point, 15);
  }

  void _dragPin(DragUpdateDetails details) {
    final point = widget.point;
    final render = _mapKey.currentContext?.findRenderObject();
    if (point == null) return;
    if (render is RenderBox && _camera != null) {
      widget.onPointChanged(
        _camera!.screenOffsetToLatLng(
          render.globalToLocal(details.globalPosition),
        ),
      );
      return;
    }
    final cosine = math.max(.01, math.cos(point.latitude * math.pi / 180));
    final metersPerPixel = 156543.03392 * cosine / math.pow(2, _zoom);
    widget.onPointChanged(
      LatLng(
        point.latitude - details.delta.dy * metersPerPixel / 111320,
        point.longitude + details.delta.dx * metersPerPixel / (111320 * cosine),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        key: _mapKey,
        height: 260,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCenter: widget.point ?? _sumbarCenter,
              initialZoom: widget.point == null ? 7 : 15,
              minZoom: 5,
              maxZoom: 19,
              onPositionChanged: (camera, _) {
                _camera = camera;
                _zoom = camera.zoom;
              },
              onTap: (_, point) => _moveTo(point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.banjir_sumbar',
                maxNativeZoom: 19,
                errorTileCallback: (_, _, _) {
                  if (mounted && !_tileError) setState(() => _tileError = true);
                },
              ),
              if (widget.point != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: widget.point!,
                      width: 52,
                      height: 56,
                      child: Draggable<LatLng>(
                        key: const Key('report-location-pin'),
                        data: widget.point,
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
                        onDragUpdate: _dragPin,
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
      const SizedBox(height: 6),
      Text(
        widget.point == null
            ? 'Ketuk peta untuk menandai lokasi kejadian (opsional).'
            : 'Titik yang ditandai: ${widget.point!.latitude.toStringAsFixed(6)}, ${widget.point!.longitude.toStringAsFixed(6)}',
        key: const Key('report-location-coordinate-label'),
        style: Theme.of(context).textTheme.bodySmall,
      ),
      if (_tileError)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text(
            'Peta tidak dapat dimuat. Isian tetap aman; coba lagi atau isi alamat secara manual.',
            key: Key('report-map-error'),
            style: TextStyle(color: Color(0xFFB3261E), fontSize: 12),
          ),
        ),
    ],
  );
}

class ReportLocationMap extends StatelessWidget {
  const ReportLocationMap({
    super.key,
    required this.latitude,
    required this.longitude,
  });
  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(latitude, longitude);
    return SizedBox(
      key: const Key('report-location-detail-map'),
      height: 220,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: FlutterMap(
          options: MapOptions(
            initialCenter: point,
            initialZoom: 14,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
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
                  height: 52,
                  child: const Icon(
                    Icons.location_pin,
                    color: Color(0xFFD32F2F),
                    size: 44,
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
    );
  }
}
