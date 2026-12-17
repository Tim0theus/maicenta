import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/diagnostics/error_log.dart';

void main() {
  late Directory directory;
  late DateTime now;
  late ErrorLog log;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('maicenta-error-log');
    now = DateTime(2026, 12, 17, 17, 30);
    log = ErrorLog(File('${directory.path}/logs/errors.log'), clock: () => now);
  });

  tearDown(() => directory.deleteSync(recursive: true));

  FlutterErrorDetails mouseError() => FlutterErrorDetails(
    exception: StateError('hover failed'),
    stack: StackTrace.fromString(
      '#0      HoverState.onExit (package:maicenta/hover.dart:12:5)\n'
      '#1      MouseTracker._handleDeviceUpdate '
      '(package:flutter/src/rendering/mouse_tracker.dart:280:7)\n',
    ),
    library: 'rendering library',
    context: ErrorDescription('while dispatching a pointer event'),
  );

  test('writes the error with where it happened and its stack', () {
    log.recordFlutterError(mouseError());

    final text = log.file.readAsStringSync();
    expect(ErrorLog.inDirectory(directory).file.path, log.file.path);
    expect(text, contains('=== 2026-12-17T17:30:00.000'));
    expect(
      text,
      contains(
        'Flutter error (rendering library, '
        'while dispatching a pointer event):',
      ),
    );
    expect(text, contains('Bad state: hover failed'));
    expect(text, contains('HoverState.onExit (package:maicenta/hover.dart'));
  });

  test('counts an error that repeats instead of writing it again', () {
    for (var frame = 0; frame < 500; frame++) {
      log.recordFlutterError(mouseError());
    }
    expect('hover failed'.allMatches(log.file.readAsStringSync()).length, 1);

    now = now.add(const Duration(minutes: 1));
    log.recordFlutterError(mouseError());

    final text = log.file.readAsStringSync();
    expect('hover failed'.allMatches(text).length, 2);
    expect(
      text,
      contains('(occurred 499 more times since 2026-12-17T17:30:00.000)'),
    );
  });

  test('writes different errors each time', () {
    log
      ..record('first', null)
      ..record('second', null);

    final text = log.file.readAsStringSync();
    expect(text, contains('first'));
    expect(text, contains('second'));
  });

  test('moves a full file aside before writing on', () {
    log = ErrorLog(log.file, maxBytes: 200, clock: () => now);
    log.record('a' * 300, null);
    log.record('next', null);

    final previous = File('${log.file.path}.1');
    expect(previous.readAsStringSync(), contains('a' * 300));
    expect(log.file.readAsStringSync(), isNot(contains('a' * 300)));
    expect(log.file.readAsStringSync(), contains('next'));
  });

  test('records reported errors and keeps the earlier handlers', () {
    final previousFlutterError = FlutterError.onError;
    final previousPlatformError = PlatformDispatcher.instance.onError;
    final forwarded = <Object>[];
    FlutterError.onError = (details) => forwarded.add(details.exception);
    PlatformDispatcher.instance.onError = (error, stack) {
      forwarded.add(error);
      return true;
    };
    try {
      log.install(version: '1.2.3');
      FlutterError.reportError(mouseError());
      final handled = PlatformDispatcher.instance.onError!(
        StateError('lost future'),
        StackTrace.empty,
      );

      expect(handled, isTrue);
      expect(forwarded, hasLength(2));
      final text = log.file.readAsStringSync();
      expect(text, contains('MAICENTA 1.2.3 started (debug)'));
      expect(text, contains('Bad state: hover failed'));
      expect(text, contains('Uncaught error: Bad state: lost future'));
    } finally {
      FlutterError.onError = previousFlutterError;
      PlatformDispatcher.instance.onError = previousPlatformError;
    }
  });
  test('never throws when the file cannot be written', () {
    final blocked = File('${directory.path}/blocked')..writeAsStringSync('');
    final unwritable = ErrorLog(File('${blocked.path}/errors.log'));

    expect(
      () => unwritable.record('lost', StackTrace.current),
      returnsNormally,
    );
  });
}
