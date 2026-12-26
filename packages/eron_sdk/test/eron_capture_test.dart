import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eron_sdk/src/eron_event.dart';
import 'package:eron_sdk/src/eron_capture.dart';
import 'package:eron_sdk/src/eron_queue.dart';

void main() {
  late Directory tmp;
  late EronQueue queue;
  late FlutterExceptionHandler? originalOnError;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('eron_capture_test');
    queue = EronQueue(dir: tmp);
    originalOnError = FlutterError.onError;
  });

  tearDown(() {
    FlutterError.onError = originalOnError;
    tmp.deleteSync(recursive: true);
  });

  test('captures a framework error into the queue', () {
    // Swallow the default presentation so the test output stays clean.
    FlutterError.onError = (_) {};
    EronCapture(queue: queue).install();

    FlutterError.onError!(FlutterErrorDetails(
      exception: Exception('checkout blew up'),
      stack: StackTrace.current,
      context: ErrorDescription('building CheckoutScreen'),
    ));

    final pending = queue.pending();
    expect(pending, hasLength(1));
    expect(pending.single.error, contains('checkout blew up'));
    expect(pending.single.errorContext, contains('CheckoutScreen'));
    expect(pending.single.source, EronSource.flutterError);
  });

  test('chains to a handler installed before us', () {
    var previousCalled = false;
    FlutterError.onError = (_) => previousCalled = true;

    EronCapture(queue: queue).install();
    FlutterError.onError!(FlutterErrorDetails(exception: Exception('x')));

    expect(previousCalled, isTrue,
        reason: 'we must not silently swallow another SDK\'s reporting');
    expect(queue.length, 1);
  });

  test('manual report reaches the queue', () {
    EronCapture(queue: queue).report(
        Exception('payment declined'), StackTrace.current,
        context: 'PaymentService');

    expect(queue.pending().single.source, EronSource.manual);
    expect(queue.pending().single.errorContext, 'PaymentService');
  });

  test('a recovered UI stall is its own source, not a manual report', () {
    EronCapture(queue: queue).reportStall(const Duration(seconds: 8));

    final event = queue.pending().single;
    expect(event.source, EronSource.uiStall,
        reason: 'a backend must not have to regex the error string to tell a '
            'freeze apart from a developer-filed ticket');
    expect(event.context[uiStallContextKey], {'duration_ms': 8000});
    expect(event.error, contains('8000'),
        reason: 'the human-readable ticket title still needs the number');
  });

  test('EronSource.uiStall survives a JSON round trip', () {
    EronCapture(queue: queue)
        .reportStall(const Duration(milliseconds: 1234));
    final captured = queue.pending().single;

    final restored = EronEvent.fromJson(
        jsonDecode(captured.encode()) as Map<String, dynamic>);

    expect(restored.source, EronSource.uiStall);
    expect(restored.context[uiStallContextKey], {'duration_ms': 1234});
  });

  test('a source this build does not know reads back as manual', () {
    final json = jsonDecode(EronEvent(
      id: '1',
      capturedAt: DateTime.now(),
      source: EronSource.manual,
      error: 'e',
      stackTrace: '',
      appVersion: '1',
      commitSha: 'abc',
      platform: 'android',
    ).encode()) as Map<String, dynamic>;
    json['source'] = 'somethingInventedLater';

    expect(EronEvent.fromJson(json).source, EronSource.manual,
        reason: 'an unreadable source must not lose the event, and must '
            'not invent a hook that never fired');
  });

  test('a collector cannot overwrite the stall duration', () {
    EronCapture(
      queue: queue,
      collectContext: () => {uiStallContextKey: 'hijacked'},
    ).reportStall(const Duration(seconds: 3));

    expect(queue.pending().single.context[uiStallContextKey],
        {'duration_ms': 3000});
  });

  test('onEventQueued fires with the id of the event just written', () {
    final ids = <String>[];
    EronCapture(queue: queue, onEventQueued: ids.add)
        .report(Exception('x'), StackTrace.current);

    expect(ids.single, queue.pending().single.id,
        reason: 'the late-arriving screenshot has to name the right event');
  });

  test('a throwing onEventQueued does not cost the queued event', () {
    EronCapture(
      queue: queue,
      onEventQueued: (_) => throw StateError('screenshot exploded'),
    ).report(Exception('x'), StackTrace.current);

    expect(queue.pending(), hasLength(1));
  });

  test('a throwing context collector does not cost us the event', () {
    FlutterError.onError = (_) {};
    EronCapture(
      queue: queue,
      collectContext: () => throw StateError('collector is broken'),
    ).install();

    FlutterError.onError!(FlutterErrorDetails(exception: Exception('boom')));

    final pending = queue.pending();
    expect(pending, hasLength(1), reason: 'the event must still be stored');
    expect(pending.single.context['_collector_error'], isTrue);
  });

  test('ids stay ordered when errors land in the same millisecond', () {
    FlutterError.onError = (_) {};
    final capture = EronCapture(queue: queue)..install();

    for (var i = 0; i < 5; i++) {
      capture.report(Exception('crash loop $i'), StackTrace.current);
    }

    final ids = queue.pending().map((i) => i.id).toList();
    expect(ids, equals([...ids]..sort()),
        reason: 'a crash loop must not '
            'scramble event order');
    expect(ids.toSet(), hasLength(5), reason: 'ids must be unique');
  });
}
