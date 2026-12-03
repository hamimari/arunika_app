import 'package:arunika_app/data/models/request/signup_request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('address and city are left out when empty (PRD R4.1)', () {
    final json = SignUpRequest(
      name: 'Rahma',
      phoneNumber: '0812',
      email: 'r@example.com',
      password: 'rahasia123',
      child: ChildRequest(name: 'Hamiz', gender: 'Laki-Laki', dateOfBirth: 'x'),
    ).toJson();

    expect(json.containsKey('address'), isFalse);
    expect(json.containsKey('city'), isFalse);
  });
}
