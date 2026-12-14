import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_dialer_phone/models/dialer_models.dart';

void main() {
  test('CallLogEntry formats displayName properly', () {
    const named = CallLogEntry(
      id: '1',
      number: '+919876543210',
      name: 'Rajat',
      type: 'incoming',
      timestamp: 0,
      durationSec: 42,
      accountId: '',
    );
    expect(named.displayName, 'Rajat');

    const unnamed = CallLogEntry(
      id: '2',
      number: '+919876543210',
      name: '',
      type: 'outgoing',
      timestamp: 0,
      durationSec: 12,
      accountId: '',
    );
    expect(unnamed.displayName, '+919876543210');
  });
}
