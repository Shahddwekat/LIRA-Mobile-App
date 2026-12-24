import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/live_reading.dart';
import '../data/models/session_models.dart';
import '../data/repositories/mock_station_repository.dart';
import '../data/repositories/station_repository.dart';

final stationRepositoryProvider = Provider<StationRepository>((ref) {
  final repo = MockStationRepository(simulateDropouts: false);
  // Later: PiStationRepository(baseUrl: 'http://<pi-ip>:8000');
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
