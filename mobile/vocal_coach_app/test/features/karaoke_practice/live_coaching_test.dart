import 'package:flutter_test/flutter_test.dart';
import 'package:vocal_coach_app/features/karaoke_practice/domain/live_coaching.dart';

void main() {
  test('maps flat and sharp pitch around the target center', () {
    expect(karaokePitchPosition(-50), .25);
    expect(karaokePitchPosition(0), .5);
    expect(karaokePitchPosition(50), .75);
    expect(karaokePitchPosition(240), 1);
    expect(karaokePitchPosition(double.nan), isNull);
    expect(karaokePitchPosition(null), isNull);
  });
}
