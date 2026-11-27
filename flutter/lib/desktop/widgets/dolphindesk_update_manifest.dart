import 'dart:convert';

Uri dolphinUpdateUri(String value) {
  final uri = Uri.parse(value);
  if (uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment) {
    throw const FormatException(
        'Update URL must use HTTPS without credentials');
  }
  return uri;
}

List<int> _versionParts(String value) {
  if (!RegExp(r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$').hasMatch(value)) {
    throw const FormatException('Update version must be major.minor.patch');
  }
  return value.split('.').map(int.parse).toList();
}

class DolphinUpdateManifest {
  final String version;
  final Uri url;
  final int size;
  final String sha256;

  DolphinUpdateManifest.parse(String source, Uri manifestUrl, String arch)
      : this._(jsonDecode(source) as Map<String, dynamic>, manifestUrl, arch);

  DolphinUpdateManifest._(
      Map<String, dynamic> data, Uri manifestUrl, String arch)
      : version = data['version'] as String,
        url = dolphinUpdateUri(data['url'] as String),
        size = data['size'] as int,
        sha256 = data['sha256'] as String {
    _versionParts(version);
    if (data['schema_version'] != 1 ||
        data['app'] != 'dolphindesk' ||
        data['platform'] != 'windows' ||
        data['arch'] != arch) {
      throw const FormatException('Update does not match this application');
    }
    if (url.origin != manifestUrl.origin ||
        !url.path.endsWith('/dolphindesk.exe')) {
      throw const FormatException(
          'Update must be dolphindesk.exe on the update host');
    }
    if (size <= 0 ||
        size > 512 * 1024 * 1024 ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha256)) {
      throw const FormatException('Invalid update size or SHA-256');
    }
  }

  bool isNewerThan(String current) {
    final latest = _versionParts(version);
    final installed = _versionParts(current.split('+').first);
    for (var i = 0; i < latest.length; i++) {
      if (latest[i] != installed[i]) return latest[i] > installed[i];
    }
    return false;
  }
}
