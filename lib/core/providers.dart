import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/mock_station_repository.dart';
import '../data/repositories/station_repository.dart';

final stationRepositoryProvider = Provider<StationRepository>((ref) {
  final repo = MockStationRepository(simulateDropouts: false);
  // Later: PiStationRepository(baseUrl: 'http://<pi-ip>:8000');
  ref.onDispose(repo.dispose);
  return repo;
});