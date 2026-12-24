import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/live_reading.dart';
import '../data/models/session_models.dart';
import '../data/repositories/camera_repository.dart';
import '../data/repositories/esp_station_repository.dart';
import '../data/repositories/mock_station_repository.dart';
import '../data/repositories/station_repository.dart';

/// Which station the app talks to: the simulator (demo) or the real ESP32.
class StationSettings {
  const StationSettings({this.useRealStation = false, this.host = 'lira.local'});

  final bool useRealStation;

  /// IP address of the ESP (shown in its Serial Monitor), or lira.local.
  final String host;
}

class StationSettingsNotifier extends StateNotifier<StationSettings> {
  StationSettingsNotifier() : super(const StationSettings()) {
    _load();
  }

  static const _kReal = 'lira_station_real';
  static const _kHost = 'lira_station_host';

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    state = StationSettings(
      useRealStation: p.getBool(_kReal) ?? false,
      host: p.getString(_kHost) ?? 'lira.local',
    );
  }

  Future<void> save(StationSettings s) async {
    state = s;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kReal, s.useRealStation);
    await p.setString(_kHost, s.host);
  }
}

final stationSettingsProvider =
    StateNotifierProvider<StationSettingsNotifier, StationSettings>((ref) => StationSettingsNotifier());

final stationRepositoryProvider = Provider<StationRepository>((ref) {
  final settings = ref.watch(stationSettingsProvider);
  final StationRepository repo = settings.useRealStation
      ? EspStationRepository(host: settings.host.trim())
      : MockStationRepository(simulateDropouts: false);
  ref.onDispose(repo.dispose);
  return repo;
});

/// Live platform/station readings, all the time (not only during the motor).
final liveReadingProvider = StreamProvider.autoDispose<LiveReading>(
  (ref) => ref.watch(stationRepositoryProvider).readings,
);

/// Station connection state.
final stationConnectionProvider = StreamProvider.autoDispose<ConnectionStatus>(
  (ref) => ref.watch(stationRepositoryProvider).connectionStatus,
);

/// Camera program on the laptop (lira_camera.py). Only alive while a screen uses it.
final cameraRepositoryProvider = Provider.autoDispose<CameraRepository>((ref) {
  final repo = CameraRepository();
  ref.onDispose(repo.dispose);
  return repo;
});

final cameraStatusProvider = StreamProvider.autoDispose<CameraStatus>(
  (ref) => ref.watch(cameraRepositoryProvider).status,
);
