import 'dart:convert';

import 'package:flutter_hbb/desktop/widgets/dolphindesk_update_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final endpoint = Uri.parse('https://dolphindesk.ir/last-version');
  Map<String, dynamic> release() => {
        'schema_version': 1,
        'app': 'dolphindesk',
        'version': '1.10.0',
        'platform': 'windows',
        'arch': 'x86_64',
        'url':
            'https://dolphindesk.ir/downloads/windows/1.10.0/dolphindesk.exe',
        'size': 24000000,
        'sha256': List.filled(64, 'a').join(),
      };
  DolphinUpdateManifest parse(Map<String, dynamic> data) =>
      DolphinUpdateManifest.parse(jsonEncode(data), endpoint, 'x86_64');

  test('offers only a newer version using numeric version comparison', () {
    final manifest = parse(release());
    expect(manifest.isNewerThan('1.9.9'), isTrue);
    expect(manifest.isNewerThan('1.10.0+69'), isFalse);
    expect(manifest.isNewerThan('2.0.0'), isFalse);
  });

  test('rejects insecure URLs, other publishers and incompatible releases', () {
    for (final change in [
      {'url': 'http://dolphindesk.ir/dolphindesk.exe'},
      {'url': 'https://other.example/dolphindesk.exe'},
      {'url': 'https://user@dolphindesk.ir/dolphindesk.exe'},
      {'url': 'https://dolphindesk.ir/another.exe'},
      {'app': 'rustdesk'},
      {'arch': 'aarch64'},
      {'platform': 'linux'},
    ]) {
      expect(() => parse(release()..addAll(change)), throwsFormatException);
    }
  });

  test('rejects missing integrity information and invalid versions', () {
    for (final change in [
      {'size': 0},
      {'size': 513 * 1024 * 1024},
      {'sha256': ''},
      {'version': 'latest'},
      {'version': '1.10.0-beta'},
    ]) {
      expect(() => parse(release()..addAll(change)), throwsFormatException);
    }
  });
}
