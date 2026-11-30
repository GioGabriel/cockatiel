import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('release build number upgrades the published Cockatiel v1 APK', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version =
        RegExp(r'^version:\s*\d+\.\d+\.\d+\+(\d+)\s*$', multiLine: true)
            .firstMatch(pubspec);
    expect(version, isNotNull,
        reason: 'Android releases need an explicit build number.');
    expect(int.parse(version!.group(1)!), greaterThan(8),
        reason:
            'The published Cockatiel Revised Release v1 APK has versionCode 8.');
  });
}
