import 'dart:convert';

import 'package:banjir_sumbar/models/evacuation_location.dart';
import 'package:banjir_sumbar/screens/admin_evacuation_locations_screen.dart';
import 'package:banjir_sumbar/services/admin_auth_client.dart';
import 'package:banjir_sumbar/services/evacuation_geocoding_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

class _Geocoder implements EvacuationGeocodingService {
  int searchCalls = 0;
  int reverseCalls = 0;
  bool failSearch = false;
  bool failReverse = false;

  @override
  Future<List<EvacuationPlaceMatch>> search(String query) async {
    searchCalls++;
    if (failSearch) throw const AdminAuthException('offline');
    return [
      const EvacuationPlaceMatch(
        name: 'Tempat hasil pencarian',
        displayName: 'Tempat hasil pencarian, Kabupaten DATA UJI, Sumatera Barat',
        point: LatLng(-0.8123456, 100.4234567),
      ),
    ];
  }

  @override
  Future<String> reverse(LatLng point) async {
    reverseCalls++;
    if (failReverse) throw const AdminAuthException('offline');
    return 'Saran alamat OSM untuk DATA UJI';
  }
}

class _LocationProvider implements EvacuationPickerLocationProvider {
  int calls = 0;
  bool denied = false;

  @override
  Future<LatLng> currentPosition() async {
    calls++;
    if (denied) throw const AdminAuthException('Izin lokasi perangkat ditolak.');
    return const LatLng(-0.8, 100.4);
  }
}

EvacuationLocation _savedLocation() => const EvacuationLocation(
  id: 'evac-data-uji',
  name: 'Lokasi DATA UJI',
  category: EvacuationCategory.evacuationPoint,
  area: 'Kota Padang',
  latitude: -0.95,
  longitude: 100.36,
  address: 'Alamat tersimpan DATA UJI',
);

Future<AdminAuthClient> _adminClient({
  required Future<http.Response> Function(http.Request) handler,
}) async {
  final client = AdminAuthClient(
    client: MockClient(handler),
    baseUrl: 'http://127.0.0.1:8000',
  );
  await client.login(email: 'admin@example.test', password: 'DATA-UJI-password');
  return client;
}

const _token = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

http.Response _loginResponse() => http.Response(
  jsonEncode({
    'success': true,
    'access_token': _token,
    'admin': {'id': 1, 'email': 'admin@example.test', 'display_name': 'Admin DATA UJI'},
  }),
  200,
);

Future<void> _pumpForm(
  WidgetTester tester, {
  required AdminAuthClient client,
  required _Geocoder geocoder,
  _LocationProvider? locationProvider,
  EvacuationLocation? location,
}) async {
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: AdminEvacuationLocationFormScreen(
        client: client,
        onSessionExpired: () {},
        location: location,
        geocodingService: geocoder,
        locationProvider: locationProvider ?? _LocationProvider(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

void _selectMapCenter(WidgetTester tester) {
  final finder = find.byKey(const Key('admin-evacuation-map'));
  final map = tester.widget<FlutterMap>(finder);
  final offset = tester.getCenter(finder);
  map.options.onTap!(TapPosition(offset, offset), const LatLng(-0.7, 100.35));
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 16 && target.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
  }
  expect(target, findsOneWidget);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('add selects a map pin and saves those same coordinates', (tester) async {
    Map<String, dynamic>? savedPayload;
    final client = await _adminClient(handler: (request) async {
      if (request.url.path.endsWith('/login.php')) return _loginResponse();
      expect(request.url.path, '/api/admin/evacuation-locations.php');
      savedPayload = jsonDecode(request.body) as Map<String, dynamic>;
      expect(request.headers['authorization'], 'Bearer $_token');
      return http.Response(jsonEncode({'success': true, 'location': {'id': 'evac-created'}}), 201);
    });
    final geocoder = _Geocoder();
    await _pumpForm(tester, client: client, geocoder: geocoder);
    await tester.enterText(find.byKey(const Key('admin-evacuation-name')), 'Nama dikonfirmasi admin');
    await tester.enterText(find.byKey(const Key('admin-evacuation-area')), 'Kota Padang');

    final map = find.byKey(const Key('admin-evacuation-map'));
    await _scrollTo(tester, map);
    _selectMapCenter(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(geocoder.reverseCalls, 1);
    expect(find.byKey(const Key('admin-evacuation-map-pin')), findsOneWidget);
    expect(find.text('Saran alamat OSM untuk DATA UJI'), findsOneWidget);

    final save = find.byKey(const Key('admin-evacuation-save'));
    await _scrollTo(tester, save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(savedPayload, isNotNull);
    expect(savedPayload!['name'], 'Nama dikonfirmasi admin');
    expect(savedPayload!['latitude'], closeTo(-0.7, 0.02));
    expect(savedPayload!['longitude'], closeTo(100.35, 0.02));
  });

  testWidgets('search failure keeps query and still allows manual pin selection', (tester) async {
    final client = AdminAuthClient(client: MockClient((_) async => _loginResponse()));
    final geocoder = _Geocoder()..failSearch = true..failReverse = true;
    await _pumpForm(tester, client: client, geocoder: geocoder);
    final query = find.byKey(const Key('admin-evacuation-place-query'));
    await tester.enterText(query, 'Balai Kota Padang');
    expect(geocoder.searchCalls, 0); // Searching is explicit, never autocomplete.
    await tester.tap(find.byKey(const Key('admin-evacuation-place-search')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pencarian gagal'), findsOneWidget);
    expect((tester.widget<TextField>(query).controller)!.text, 'Balai Kota Padang');

    final map = find.byKey(const Key('admin-evacuation-map'));
    await _scrollTo(tester, map);
    _selectMapCenter(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('admin-evacuation-map-pin')), findsOneWidget);
    expect(find.textContaining('Alamat otomatis tidak tersedia'), findsOneWidget);
    expect(find.byKey(const Key('admin-evacuation-address')), findsOneWidget);
  });

  testWidgets('edit starts at saved coordinates and permission denial preserves the pin', (tester) async {
    final client = AdminAuthClient(client: MockClient((_) async => _loginResponse()));
    final geocoder = _Geocoder();
    final locationProvider = _LocationProvider()..denied = true;
    await _pumpForm(
      tester,
      client: client,
      geocoder: geocoder,
      locationProvider: locationProvider,
      location: _savedLocation(),
    );
    expect(find.byKey(const Key('admin-evacuation-map-pin')), findsOneWidget);
    expect(find.text('Titik terpilih: -0.950000, 100.360000'), findsOneWidget);
    expect(locationProvider.calls, 0);

    final button = find.byKey(const Key('admin-evacuation-use-current-location'));
    await _scrollTo(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(locationProvider.calls, 0); // The existing pin needs explicit confirmation.
    await tester.tap(find.text('Ganti titik'));
    await tester.pumpAndSettle();
    expect(locationProvider.calls, 1);
    expect(find.text('Titik terpilih: -0.950000, 100.360000'), findsOneWidget);
    expect(find.text('Izin lokasi perangkat ditolak.'), findsOneWidget);
  });

  testWidgets('edit saves the moved map point and address to the existing ID', (tester) async {
    Map<String, dynamic>? savedPayload;
    final client = await _adminClient(handler: (request) async {
      if (request.url.path.endsWith('/login.php')) return _loginResponse();
      expect(request.url.path, '/api/admin/evacuation-locations/update.php');
      savedPayload = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(jsonEncode({'success': true}), 200);
    });
    await _pumpForm(tester, client: client, geocoder: _Geocoder(), location: _savedLocation());
    await tester.enterText(find.byKey(const Key('admin-evacuation-address')), 'Alamat dikonfirmasi admin');
    final map = find.byKey(const Key('admin-evacuation-map'));
    await _scrollTo(tester, map);
    _selectMapCenter(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final save = find.byKey(const Key('admin-evacuation-save'));
    await _scrollTo(tester, save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(savedPayload?['id'], 'evac-data-uji');
    expect(savedPayload?['address'], 'Alamat dikonfirmasi admin');
    expect(savedPayload?['latitude'], closeTo(-0.7, 0.02));
    expect(savedPayload?['longitude'], closeTo(100.35, 0.02));
  });

  testWidgets('search result selects coordinates without filling the admin name', (tester) async {
    final client = AdminAuthClient(client: MockClient((_) async => _loginResponse()));
    final geocoder = _Geocoder();
    await _pumpForm(tester, client: client, geocoder: geocoder);
    await tester.enterText(find.byKey(const Key('admin-evacuation-name')), 'Nama resmi dari admin');
    await tester.enterText(find.byKey(const Key('admin-evacuation-place-query')), 'Padang');
    await tester.tap(find.byKey(const Key('admin-evacuation-place-search')));
    await tester.pumpAndSettle();
    expect(geocoder.searchCalls, 1);
    await tester.tap(find.text('Tempat hasil pencarian'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<TextFormField>(find.byKey(const Key('admin-evacuation-name'))).controller!.text, 'Nama resmi dari admin');
    expect(find.textContaining('-0.812346, 100.423457'), findsOneWidget);
    expect(find.byKey(const Key('admin-evacuation-map-pin')), findsOneWidget);
  });

  testWidgets('dragging the selected pin changes the saved-coordinate fields', (tester) async {
    final client = AdminAuthClient(client: MockClient((_) async => _loginResponse()));
    final geocoder = _Geocoder();
    await _pumpForm(tester, client: client, geocoder: geocoder);
    final map = find.byKey(const Key('admin-evacuation-map'));
    await _scrollTo(tester, map);
    _selectMapCenter(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final pin = find.byKey(const Key('admin-evacuation-map-pin'));
    final before = find.textContaining('Titik terpilih:').evaluate().single.widget as Text;
    await tester.drag(pin, const Offset(30, 0));
    await tester.pumpAndSettle();
    final after = find.textContaining('Titik terpilih:').evaluate().single.widget as Text;
    expect(after.data, isNot(before.data));
    expect(geocoder.reverseCalls, 2);
  });

  testWidgets('create cannot save map center until admin selects a pin', (tester) async {
    var createCalls = 0;
    final client = await _adminClient(handler: (request) async {
      if (request.url.path.endsWith('/login.php')) return _loginResponse();
      createCalls++;
      return http.Response(jsonEncode({'success': true, 'location': {'id': 'evac-unexpected'}}), 201);
    });
    await _pumpForm(tester, client: client, geocoder: _Geocoder());
    await tester.enterText(find.byKey(const Key('admin-evacuation-name')), 'Nama admin DATA UJI');
    await tester.enterText(find.byKey(const Key('admin-evacuation-area')), 'Kota Padang');
    final save = find.byKey(const Key('admin-evacuation-save'));
    await _scrollTo(tester, save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(createCalls, 0);
    expect(find.text('Pilih titik lokasi pada peta.'), findsAtLeastNWidgets(1));
  });
}
