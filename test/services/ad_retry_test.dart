// A failed rewarded load is tried again on its own (no tap needed), quickly
// at first and then every five minutes, so an ad is ready again soon after
// the network comes back without hammering the ad network meanwhile.
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/services/ads_service.dart';

void main() {
  test('retries after 15 s, then 60 s, then every 5 min', () {
    expect(
      [for (var n = 0; n <= 4; n++) AdRetry.delay(n)],
      const [
        Duration(seconds: 15),
        Duration(seconds: 60),
        Duration(minutes: 5),
        Duration(minutes: 5),
        Duration(minutes: 5),
      ],
    );
    expect(AdRetry.delay(100), const Duration(minutes: 5), reason: 'never slower than every 5 min');
  });
}
