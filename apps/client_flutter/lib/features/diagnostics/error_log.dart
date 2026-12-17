import 'dart:io';

import 'package:flutter/foundation.dart';

/// Writes the errors the app runs into to a file in its support directory.
///
/// Flutter reports errors only to the console, which nobody sees when the app
/// is started from Finder. The file keeps them, most importantly the first
/// one: in a debug build a single error in a mouse handler can leave every
/// later click failing, and only that first error tells why.
///
/// The file stays on this device. An error that repeats, such as one thrown
/// on every frame, is written once a minute together with how often it
/// occurred in between, so the file does not fill with copies.
class ErrorLog {
  ErrorLog(
    this.file, {
    this.maxBytes = 1024 * 1024,
    this.repeatInterval = const Duration(minutes: 1),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Opens `logs/errors.log` in [supportDirectory].
  factory ErrorLog.inDirectory(Directory supportDirectory) =>
      ErrorLog(File('${supportDirectory.path}/logs/errors.log'));

  final File file;

  /// Size above which the file is moved to `errors.log.1` before the next
  /// entry, which replaces an older `errors.log.1`.
  final int maxBytes;

  /// How long an error that repeats is only counted, not written again.
  final Duration repeatInterval;

  final DateTime Function() _clock;

  final Map<String, _Repeats> _repeats = {};

  /// Most stack frames written per entry.
  static const maxStackLines = 60;

  /// Records every error Flutter or the root zone reports from now on,
  /// keeping the handlers that were installed before.
  void install({required String version}) {
    record(
      'MAICENTA $version started (${kReleaseMode ? 'release' : 'debug'})',
      null,
      session: true,
    );
    final previousFlutterError = FlutterError.onError;
    FlutterError.onError = (details) {
      recordFlutterError(details);
      (previousFlutterError ?? FlutterError.presentError)(details);
    };
    final dispatcher = PlatformDispatcher.instance;
    final previousPlatformError = dispatcher.onError;
    dispatcher.onError = (error, stack) {
      record('Uncaught error: $error', stack);
      return previousPlatformError?.call(error, stack) ?? false;
    };
  }

  /// Records an error caught by the Flutter framework.
  void recordFlutterError(FlutterErrorDetails details) {
    final context = details.context?.toDescription();
    final library = details.library;
    final source = [
      if (library != null && library.isNotEmpty) library,
      if (context != null && context.isNotEmpty) context,
    ].join(', ');
    record(
      [
        'Flutter error${source.isEmpty ? '' : ' ($source)'}:',
        details.exceptionAsString(),
      ].join('\n'),
      details.stack,
    );
  }

  /// Appends [message] and [stack]. Never throws: the log must not cause
  /// errors of its own.
  void record(String message, StackTrace? stack, {bool session = false}) {
    try {
      final now = _clock();
      final key = message;
      final repeats = _repeats[key];
      if (!session && repeats != null) {
        if (now.difference(repeats.lastWritten) < repeatInterval) {
          repeats.suppressed += 1;
          return;
        }
      }
      final suppressed = repeats?.suppressed ?? 0;
      // Keeps the memory of distinct errors bounded.
      if (_repeats.length >= 200 && repeats == null) _repeats.clear();
      _repeats[key] = _Repeats(now);
      final entry = StringBuffer()
        ..writeln('=== ${now.toIso8601String()}${session ? ' ===' : ''}')
        ..writeln(message.trimRight());
      if (suppressed > 0) {
        entry.writeln(
          '(occurred $suppressed more times since '
          '${repeats!.lastWritten.toIso8601String()})',
        );
      }
      if (stack != null) {
        final lines = stack
            .toString()
            .trimRight()
            .split('\n')
            .where((line) => line.trim().isNotEmpty)
            .toList(growable: false);
        for (final line in lines.take(maxStackLines)) {
          entry.writeln(line);
        }
        if (lines.length > maxStackLines) {
          entry.writeln('… ${lines.length - maxStackLines} more frames');
        }
      }
      entry.writeln();
      _rotateIfFull();
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        entry.toString(),
        mode: FileMode.append,
        flush: true,
      );
    } on Object {
      // Writing the log is best effort.
    }
  }

  void _rotateIfFull() {
    if (!file.existsSync() || file.lengthSync() < maxBytes) return;
    final previous = File('${file.path}.1');
    if (previous.existsSync()) previous.deleteSync();
    file.renameSync(previous.path);
  }
}

class _Repeats {
  _Repeats(this.lastWritten);

  final DateTime lastWritten;
  int suppressed = 0;
}
