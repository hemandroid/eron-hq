import 'package:flutter_test/flutter_test.dart';
import 'package:eron_sdk/src/eron_event.dart';

void main() {
  test('serialises wire format v2 with runtime dart', () {
    final json = EronEvent(
      id: 'i1',
      capturedAt: DateTime.utc(2026, 1, 1),
      source: EronSource.manual,
      error: 'e',
      stackTrace: 's',
      appVersion: '1.0.0',
      commitSha: 'abc',
      platform: 'android',
    ).toJson();

    expect(json['schema'], 2);
    expect(json['runtime'], 'dart');
  });
}
