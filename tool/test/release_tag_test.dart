import 'dart:io';

import 'package:test/test.dart';

import '../release_tag_lib.dart';

void main() {
  late Directory root;

  void w(String p, String s) => File('${root.path}/$p')
    ..createSync(recursive: true)
    ..writeAsStringSync(s);

  void fixture({String product = 'eron', String v = '1.2.3'}) {
    w('product.yaml', 'name: $product\ncurrent: $product\n');
    for (final k in ['cli', 'sdk']) {
      w('packages/eron_$k/pubspec.yaml', 'name: eron_$k\nversion: $v\n');
      w('packages/eron_$k/CHANGELOG.md', '# Changelog\n\n## $v\n- x\n');
    }
    w('android/eron-android/build.gradle.kts', 'val libraryVersion = "$v"\n');
    w('android/eron-android/CHANGELOG.md', '## $v\n');
    w('cpp/CMakeLists.txt', 'project(eron_native VERSION $v LANGUAGES C)\n');
    w('cpp/CHANGELOG.md', '## $v\n');
    w('EronApple.podspec', "Pod::Spec.new do |s|\n  s.version = '$v'\nend\n");
    w('ios/CHANGELOG.md', '## $v\n');
  }

  void refuses(String tag, String message) => expect(
        () => releaseDirFor(root, tag),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', message)),
      );

  setUp(() {
    root = Directory.systemTemp.createTempSync('release_tag_');
    fixture();
  });
  tearDown(() => root.deleteSync(recursive: true));

  test('each tag form returns its package folder', () {
    expect(releaseDirFor(root, 'eron_cli-v1.2.3'), 'packages/eron_cli');
    expect(releaseDirFor(root, 'eron_sdk-v1.2.3'), 'packages/eron_sdk');
    expect(releaseDirFor(root, 'eron-android-v1.2.3'), 'android/eron-android');
    expect(releaseDirFor(root, 'eron-native-v1.2.3'), 'cpp');
    expect(releaseDirFor(root, '1.2.3'), 'ios');
  });

  test('a prerelease tag passes when version and changelog agree', () {
    fixture(v: '0.2.0-beta.1');
    expect(releaseDirFor(root, 'eron_sdk-v0.2.0-beta.1'), 'packages/eron_sdk');
  });

  test('requires the approved identity in both product fields', () {
    for (final pair in [
      'name: eron\ncurrent: demo',
      'name: demo\ncurrent: eron',
      'name: demo\ncurrent: demo',
      'current: eron',
      'name: eron demo\ncurrent: eron',
      'name: eron\ncurrent: eron extra',
      'name: eron\nname: demo\ncurrent: eron',
      'name: eron\ncurrent: eron\ncurrent: demo',
      'name: eron\ncurrent: eron\n  demo',
    ]) {
      w('product.yaml', '$pair\n');
      refuses('eron_sdk-v1.2.3', 'Expected name and current to both be eron.');
    }
  });

  test('reads a CMake version with no LANGUAGES clause', () {
    w('cpp/CMakeLists.txt', 'project(eron_native VERSION 1.2.3)\n');
    expect(releaseDirFor(root, 'eron-native-v1.2.3'), 'cpp');
  });

  test('refuses a missing product.yaml', () {
    File('${root.path}/product.yaml').deleteSync();
    refuses('eron_sdk-v1.2.3', 'Missing product.yaml.');
  });

  test('refuses a product.yaml with no current: field', () {
    w('product.yaml', 'name: eron\n');
    refuses('eron_sdk-v1.2.3', 'product.yaml has no current: field.');
  });

  test('refuses an unknown tag', () {
    refuses('other-v1.2.3', 'Unknown release tag "other-v1.2.3".');
  });

  test('refuses a non-semantic version', () {
    refuses('eron_sdk-v1.2', '"1.2" is not a semantic version.');
    refuses('1.2.x', '"1.2.x" is not a semantic version.');
  });

  test('refuses a path-like version', () {
    refuses('eron_sdk-v../../x', '"../../x" is not a semantic version.');
  });

  test('refuses a missing version file', () {
    File('${root.path}/packages/eron_sdk/pubspec.yaml').deleteSync();
    refuses('eron_sdk-v1.2.3', 'Missing packages/eron_sdk/pubspec.yaml.');
    File('${root.path}/EronApple.podspec').deleteSync();
    refuses('1.2.3', 'Missing EronApple.podspec.');
  });

  test('refuses a version mismatch', () {
    refuses(
      'eron_sdk-v1.2.4',
      'Tag says 1.2.4 but packages/eron_sdk/pubspec.yaml says 1.2.3.',
    );
    refuses('1.2.4', 'Tag says 1.2.4 but EronApple.podspec says 1.2.3.');
  });

  test('refuses a changelog without the entry', () {
    w('packages/eron_sdk/CHANGELOG.md', '## 1.2.30\n');
    refuses(
      'eron_sdk-v1.2.3',
      'packages/eron_sdk/CHANGELOG.md has no "## 1.2.3" entry.',
    );
    File('${root.path}/ios/CHANGELOG.md').deleteSync();
    refuses('1.2.3', 'ios/CHANGELOG.md has no "## 1.2.3" entry.');
  });
}
