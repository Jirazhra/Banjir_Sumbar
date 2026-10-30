import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'admin_auth_client.dart';

abstract interface class AdminMapLocationProvider {
  Future<LatLng> currentPosition();
}

class DeviceAdminMapLocationProvider implements AdminMapLocationProvider {
  const DeviceAdminMapLocationProvider();

  @override
  Future<LatLng> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const AdminAuthException('Layanan lokasi perangkat tidak aktif.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const AdminAuthException('Izin lokasi perangkat ditolak.');
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );
    return LatLng(position.latitude, position.longitude);
  }
}
