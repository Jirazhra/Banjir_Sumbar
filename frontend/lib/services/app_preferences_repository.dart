import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_preferences.dart';

abstract interface class AppPreferencesRepository {
  Future<AppPreferences> load();
  Future<void> save(AppPreferences preferences);
}

class SharedAppPreferencesRepository implements AppPreferencesRepository {
  SharedAppPreferencesRepository({Future<SharedPreferences> Function()? preferencesProvider}) : _preferencesProvider = preferencesProvider ?? SharedPreferences.getInstance;

  static const _key = 'banjir_sumbar.app_preferences.v1';
  final Future<SharedPreferences> Function() _preferencesProvider;

  @override
  Future<AppPreferences> load() async {
    final preferences = await _preferencesProvider();
    final saved = preferences.getString(_key);
    if (saved == null) return const AppPreferences();
    try {
      final json = jsonDecode(saved);
      if (json is Map<String, Object?>) return AppPreferences.fromJson(json);
      if (json is Map) return AppPreferences.fromJson(Map<String, Object?>.from(json));
    } catch (_) {
      // Ignore a malformed local settings value and use safe defaults.
    }
    return const AppPreferences();
  }

  @override
  Future<void> save(AppPreferences preferences) async {
    final store = await _preferencesProvider();
    await store.setString(_key, jsonEncode(preferences.toJson()));
  }
}

class AppPreferencesController extends ChangeNotifier {
  AppPreferencesController(this.repository);

  final AppPreferencesRepository repository;
  AppPreferences _value = const AppPreferences();
  AppPreferences get value => _value;
  late final Future<void> initialized = load();

  Future<void> load() async {
    try {
      _value = await repository.load();
      notifyListeners();
    } catch (_) {
      // Settings remain usable with defaults when local storage is unavailable.
    }
  }

  Future<void> update(AppPreferences next) async {
    final previous = _value;
    _value = next.copyWith(language: 'Indonesia');
    notifyListeners();
    try {
      await repository.save(_value);
    } catch (_) {
      _value = previous;
      notifyListeners();
      rethrow;
    }
  }
}

class AppPreferencesScope extends InheritedNotifier<AppPreferencesController> {
  const AppPreferencesScope({required AppPreferencesController controller, required super.child, super.key}) : super(notifier: controller);

  static AppPreferencesController? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppPreferencesScope>()?.notifier;

  static AppPreferencesController of(BuildContext context) => maybeOf(context) ?? (throw StateError('AppPreferencesScope is missing above this context.'));
}
