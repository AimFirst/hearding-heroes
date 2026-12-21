import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/state/state.dart';

void main() {
  test('AppBuildInfo falls back to defaults when unset', () {
    final AppBuildInfo info = AppBuildInfo.parse(
      rawVersion: '',
      rawBuildNumber: '',
    );

    expect(info.version, equals(AppBuildInfo.defaultVersion));
    expect(info.buildNumber, equals(AppBuildInfo.defaultBuildNumber));
    expect(info.shortBadge, equals('v0.1.0+dev'));
    expect(info.fullLabel, equals('Version 0.1.0 (Build dev)'));
    expect(info.isNumericBuild, isFalse);
  });

  test('AppBuildInfo parses numeric CI version and build metadata', () {
    final AppBuildInfo info = AppBuildInfo.parse(
      rawVersion: '0.5.0',
      rawBuildNumber: '142',
    );

    expect(info.version, equals('0.5.0'));
    expect(info.buildNumber, equals('142'));
    expect(info.shortBadge, equals('v0.5.0+142'));
    expect(info.fullLabel, equals('Version 0.5.0 (Build 142)'));
    expect(info.isNumericBuild, isTrue);
  });

  test('AppBuildInfo strips leading v prefix and parses combined +build string',
      () {
    final AppBuildInfo prefixed = AppBuildInfo.parse(
      rawVersion: 'v0.5.0',
      rawBuildNumber: '00107',
    );
    expect(prefixed.version, equals('0.5.0'));
    expect(prefixed.buildNumber, equals('107'));
    expect(prefixed.isNumericBuild, isTrue);

    final AppBuildInfo combined = AppBuildInfo.parse(
      rawVersion: 'V0.5.0+142',
      rawBuildNumber: '',
    );
    expect(combined.version, equals('0.5.0'));
    expect(combined.buildNumber, equals('142'));
    expect(combined.isNumericBuild, isTrue);
  });

  test('AppBuildInfo rejects out-of-range, invalid, and oversized values', () {
    final AppBuildInfo zeroBuild = AppBuildInfo.parse(
      rawVersion: '0.5.0',
      rawBuildNumber: '0',
    );
    expect(zeroBuild.buildNumber, equals(AppBuildInfo.defaultBuildNumber));

    final AppBuildInfo negativeBuild = AppBuildInfo.parse(
      rawVersion: '0.5.0',
      rawBuildNumber: '-5',
    );
    expect(negativeBuild.buildNumber, equals(AppBuildInfo.defaultBuildNumber));

    final AppBuildInfo hugeBuild = AppBuildInfo.parse(
      rawVersion: '0.5.0',
      rawBuildNumber: '2100000001',
    );
    expect(hugeBuild.buildNumber, equals(AppBuildInfo.defaultBuildNumber));

    final AppBuildInfo badChars = AppBuildInfo.parse(
      rawVersion: 'not a version!',
      rawBuildNumber: 'bad build!',
    );
    expect(badChars.version, equals(AppBuildInfo.defaultVersion));
    expect(badChars.buildNumber, equals(AppBuildInfo.defaultBuildNumber));

    final AppBuildInfo oversized = AppBuildInfo.parse(
      rawVersion: '1.2.3-${'a' * 40}',
      rawBuildNumber: 'b' * 20,
    );
    expect(oversized.version, equals(AppBuildInfo.defaultVersion));
    expect(oversized.buildNumber, equals(AppBuildInfo.defaultBuildNumber));
  });
}
