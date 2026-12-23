// The old counter test referred to a MyApp that no longer exists.
// These test the account and rehab-target logic, which needs no Firebase.

import 'package:flutter_test/flutter_test.dart';
import 'package:lira_app/data/models/patient.dart';
import 'package:lira_app/data/repositories/auth_repository.dart';

void main() {
  group('patient usernames', () {
    test('valid usernames', () {
      expect(AuthRepository.isValidUsername('ahmad.k'), isTrue);
      expect(AuthRepository.isValidUsername('  Sara_22 '), isTrue); // trimmed + lower-cased
    });

    test('invalid usernames', () {
      expect(AuthRepository.isValidUsername('ab'), isFalse); // too short
      expect(AuthRepository.isValidUsername('أحمد'), isFalse); // Arabic letters
      expect(AuthRepository.isValidUsername('a b c'), isFalse); // spaces
    });

    test('username becomes a hidden email', () {
      expect(AuthRepository.patientEmail(' Ahmad.K '), 'ahmad.k@patients.lira.app');
    });
  });

  group('rehab target as left-foot %', () {
    Patient p(InjuredLeg leg, int target) => Patient(
          id: 'x',
          name: 'Test',
          username: 'test',
          therapistId: 't',
          therapistName: 'T',
          injuredLeg: leg,
          targetPct: target,
        );

    test('left leg injured', () => expect(p(InjuredLeg.left, 30).targetLeftPct, 30));
    test('right leg injured', () => expect(p(InjuredLeg.right, 30).targetLeftPct, 70));
    test('no injured leg = 50/50', () => expect(p(InjuredLeg.none, 30).targetLeftPct, 50));
  });
}
