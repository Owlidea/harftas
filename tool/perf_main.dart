// Frame-time probe for a real phone (not shipped). Starts the app as usual and
// prints a summary of frame build and raster times every few seconds:
//   flutter run --profile -t tool/perf_main.dart --dart-define=FAKE_SERVICES=true -d <phone>
// A frame is "slow" when its build or raster takes longer than one 60 Hz frame
// (16.7 ms).
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:harfblok/main.dart' as app;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final build = <int>[];
  final raster = <int>[];
  var total = 0, slowTotal = 0;
  var last = DateTime.now();

  String stats(List<int> us) {
    final s = [...us]..sort();
    double at(double q) => s[((s.length - 1) * q).round()] / 1000;
    final avg = s.reduce((a, b) => a + b) / s.length / 1000;
    return 'avg ${avg.toStringAsFixed(1)} p90 ${at(.9).toStringAsFixed(1)} '
        'p99 ${at(.99).toStringAsFixed(1)} max ${at(1).toStringAsFixed(1)}';
  }

  SchedulerBinding.instance.addTimingsCallback((timings) {
    for (final t in timings) {
      build.add(t.buildDuration.inMicroseconds);
      raster.add(t.rasterDuration.inMicroseconds);
    }
    final now = DateTime.now();
    if (now.difference(last).inMilliseconds < 4000 || build.isEmpty) return;
    var slow = 0;
    for (var i = 0; i < build.length; i++) {
      if (build[i] > 16700 || raster[i] > 16700) slow++;
    }
    total += build.length;
    slowTotal += slow;
    // ignore: avoid_print
    print('PERF frames ${build.length} slow $slow (all $total / $slowTotal) | '
        'build ${stats(build)} | raster ${stats(raster)}');
    build.clear();
    raster.clear();
    last = now;
  });
  app.main();
}
