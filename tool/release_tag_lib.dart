import 'dart:convert';
import 'dart:io';

import 'rename_lib.dart';

final _semver = RegExp(r'^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?$');

/// The package folder (relative to [root], `/` separators) that a release
/// [tag] publishes. Throws [FormatException] when the tag is not releasable.
String releaseDirFor(Directory root, String tag) {
  final yaml = File('${root.path}/product.yaml');
  if (!yaml.existsSync()) throw const FormatException('Missing product.yaml.');
  // The release runner invokes this script before pub get. Accept only the
  // flat, single-token fields used by product.yaml, without a YAML dependency.
  const invalidIdentity =
      FormatException('Expected name and current to both be eron.');
  final field = RegExp(r'^([a-z_]+):[ \t]+([a-zA-Z0-9_./+-]+)$');
  final identity = <String, String>{};
  for (final line in yaml.readAsLinesSync()) {
    final text = line.replaceFirst(RegExp(r'(^|\s)#.*$'), '').trimRight();
    if (text.isEmpty) continue;
    final match = field.firstMatch(text);
    if (match == null || identity.containsKey(match[1])) throw invalidIdentity;
    identity[match[1]!] = match[2]!;
  }
  final o = identity['current'];
  if (o == null) {
    throw const FormatException('product.yaml has no current: field.');
  }
  // A partial rename must never route tags into an unintended package.
  if (o != 'eron' || identity['name'] != o) throw invalidIdentity;
  final p = RegExp.escape(o);
  // The private engine is distributed only as a compiled release.
  final rows = [
    ('${o}_cli-v', 'packages/${o}_cli', 'pubspec.yaml', r'^version:\s*(\S+)'),
    ('${o}_sdk-v', 'packages/${o}_sdk', 'pubspec.yaml', r'^version:\s*(\S+)'),
    (
      '$o-android-v',
      'android/$o-android',
      'build.gradle.kts',
      r'^val libraryVersion = "([^"]+)"',
    ),
    (
      '$o-native-v',
      'cpp',
      'CMakeLists.txt',
      // `[^\s)]` so a one-line `project(x VERSION 1.0.0)` drops the paren.
      'project\\(${p}_native VERSION ([^\\s)]+)'
    ),
  ];
  String folder, version, file, pattern;
  final bare = RegExp(r'^\d').hasMatch(tag);
  if (bare) {
    (folder, version, file, pattern) = (
      'ios',
      tag,
      '../${pascalCase(o)}Apple.podspec',
      r"s\.version\s*=\s*'([^']+)'"
    );
  } else {
    final row = rows.where((r) => tag.startsWith(r.$1)).firstOrNull;
    if (row == null) throw FormatException('Unknown release tag "$tag".');
    (folder, version, file, pattern) =
        (row.$2, tag.substring(row.$1.length), row.$3, row.$4);
  }
  if (!_semver.hasMatch(version)) {
    throw FormatException('"$version" is not a semantic version.');
  }
  // The podspec lives at the repo root, beside the `ios/` folder.
  final versionPath =
      file.startsWith('../') ? file.substring(3) : '$folder/$file';
  final versionFile = File('${root.path}/$versionPath');
  if (!versionFile.existsSync()) {
    throw FormatException('Missing $versionPath.');
  }
  final found = RegExp(pattern, multiLine: true)
      .firstMatch(versionFile.readAsStringSync())
      ?.group(1);
  if (found != version) {
    throw FormatException(
      'Tag says $version but $versionPath says ${found ?? 'no version'}.',
    );
  }
  final changelog = File('${root.path}/$folder/CHANGELOG.md');
  if (!changelog.existsSync() ||
      !const LineSplitter()
          .convert(changelog.readAsStringSync())
          .contains('## $version')) {
    throw FormatException('$folder/CHANGELOG.md has no "## $version" entry.');
  }
  return folder;
}
