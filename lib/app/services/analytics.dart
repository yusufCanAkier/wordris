import 'package:flutter/foundation.dart';

/// Where the app reports what happened. Nothing leaves the device yet.
abstract class Analytics {
  void log(String event, [Map<String, Object?> parameters = const {}]);
}

/// Prints the events in debug builds and keeps the latest ones in memory.
class DebugAnalytics implements Analytics {
  static const _kept = 200;

  final List<String> events = [];

  @override
  void log(String event, [Map<String, Object?> parameters = const {}]) {
    final line = parameters.isEmpty ? event : '$event $parameters';
    events.add(line);
    if (events.length > _kept) events.removeAt(0);
    if (kDebugMode) debugPrint('analytics: $line');
  }
}
