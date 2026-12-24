import '../models/live_reading.dart';
import '../models/session_models.dart';

abstract class StationRepository {
  Stream<ConnectionStatus> get connectionStatus;
  Stream<LiveReading> get readings;

  Future<void> startSession(SessionConfig config);
  Future<void> stopSession();
  Future<void> estop();

  /// Zero the platform scales (nobody on it).
  Future<void> tare();

  void dispose();
}