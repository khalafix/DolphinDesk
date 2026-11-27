import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/utils/multi_window_manager.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'dolphindesk_update_handoff.dart';
import 'dolphindesk_update_manifest.dart';

const _manifestUrl = String.fromEnvironment('DOLPHINDESK_UPDATE_URL',
    defaultValue: 'https://dolphindesk.ir/last-version');
const _certificate = String.fromEnvironment('DOLPHINDESK_UPDATE_CERT_SHA256');

String _text(String en, String fa) {
  final lang = bind.mainGetLocalOption(key: kCommConfKeyLang);
  return (lang == 'fa' ||
          ((lang.isEmpty || lang == 'default') &&
              Platform.localeName.startsWith('fa')))
      ? fa
      : en;
}

Future<bool> _canUpdate() async =>
    (await rustDeskWinManager.getAllSubWindowIds()).isEmpty &&
    await bind.mainGetCommon(key: 'dolphindesk-can-update') == 'true';

Future<HttpClientResponse> _get(HttpClient client, Uri uri) async {
  final request = await client.getUrl(uri).timeout(const Duration(seconds: 20));
  request.followRedirects = false;
  final response = await request.close().timeout(const Duration(seconds: 20));
  if (response.statusCode != HttpStatus.ok) {
    throw HttpException('Update server returned HTTP ${response.statusCode}');
  }
  return response;
}

Future<void> checkDolphinDeskUpdate(bool Function() isMounted) async {
  if (!isWindows ||
      bind.mainGetAppNameSync() != 'DolphinDesk' ||
      bind.mainGetLocalOption(key: kOptionEnableCheckUpdate) == 'N' ||
      _manifestUrl.isEmpty) return;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  DolphinUpdateManifest manifest;
  try {
    await Future<void>.delayed(const Duration(seconds: 3));
    if (!isMounted() || !await _canUpdate()) return;
    final uri = dolphinUpdateUri(_manifestUrl);
    final response = await _get(client, uri);
    final bytes = BytesBuilder();
    await for (final chunk in response.timeout(const Duration(seconds: 20))) {
      if (bytes.length + chunk.length > 64 * 1024) {
        throw const FormatException('Update manifest is too large');
      }
      bytes.add(chunk);
    }
    final arch = Abi.current() == Abi.windowsX64
        ? 'x86_64'
        : Abi.current() == Abi.windowsArm64
            ? 'aarch64'
            : 'x86';
    manifest =
        DolphinUpdateManifest.parse(utf8.decode(bytes.takeBytes()), uri, arch);
    if (!manifest.isNewerThan(version) || !isMounted() || !await _canUpdate()) {
      return;
    }
  } catch (error) {
    debugPrint('DolphinDesk update check failed: $error');
    return;
  } finally {
    client.close(force: true);
  }
  final approved = await gFFI.dialogManager.show<bool>(
    (setState, close, context) => CustomAlertDialog(
      title: Text('DolphinDesk ${manifest.version}'),
      content: Text(_text(
        'A new version is available. Download it and restart DolphinDesk now?',
        'نسخهٔ جدید آماده است. دانلود شود و DolphinDesk با نسخهٔ جدید دوباره اجرا شود؟',
      )),
      actions: [
        dialogButton('Cancel', onPressed: () => close(false), isOutline: true),
        dialogButton('Update', onPressed: () => close(true)),
      ],
      onCancel: () => close(false),
    ),
    tag: 'dolphindesk-update-consent',
  );
  if (approved == true && isMounted()) {
    await _downloadAndLaunch(manifest, isMounted);
  }
}

Future<void> _downloadAndLaunch(
    DolphinUpdateManifest manifest, bool Function() isMounted) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  final progress = ValueNotifier<double?>(0);
  var cancelled = false;
  Directory? staging;
  Process? helper;
  var handedOff = false;
  gFFI.dialogManager.show<void>(
    (setState, close, context) => CustomAlertDialog(
      title: Text(translate('Downloading {$appName}')),
      content: ValueListenableBuilder<double?>(
        valueListenable: progress,
        builder: (_, value, __) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(value: value),
            const SizedBox(height: 12),
            Text(value == null
                ? translate('Preparing for installation ...')
                : '${(value * 100).floor()}%'),
          ],
        ),
      ),
      actions: [
        dialogButton('Cancel', onPressed: () {
          cancelled = true;
          client.close(force: true);
          close();
        }, isOutline: true)
      ],
      onCancel: () {
        cancelled = true;
        client.close(force: true);
        close();
      },
    ),
    tag: 'dolphindesk-update-download',
  );
  try {
    if (!await _canUpdate()) throw StateError('A remote session is active');
    final support = await getApplicationSupportDirectory();
    final updateDir = Directory(path.join(support.path, 'updates'));
    await updateDir.create(recursive: true);
    staging = await updateDir.createTemp('download-');
    final file = File(path.join(staging.path, 'dolphindesk.exe'));
    final response = await _get(client, manifest.url);
    var received = 0;
    final output = await file.open(mode: FileMode.writeOnly);
    try {
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        if (cancelled) return;
        received += chunk.length;
        if (received > manifest.size) {
          throw const FormatException('Update exceeds expected size');
        }
        await output.writeFrom(chunk);
        progress.value = received / manifest.size;
      }
    } finally {
      await output.close();
    }
    if (received != manifest.size) {
      throw const FormatException('Incomplete update download');
    }
    if (cancelled || !isMounted()) return;
    progress.value = null;
    if (!await _canUpdate()) throw StateError('A remote session is active');
    final installed = bind.mainIsInstalled();
    final target = Platform.environment['DOLPHINDESK_PORTABLE_EXE'];
    if (!installed && (target == null || !await File(target).exists())) {
      throw StateError(
          'Please run the packaged dolphindesk.exe to update the portable application');
    }
    if (_certificate.isNotEmpty &&
        !_certificate
            .split(',')
            .every((pin) => RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(pin))) {
      throw const FormatException('Invalid publisher certificate fingerprint');
    }
    final encodedScript = base64Encode(dolphinUpdateHandoff.codeUnits
        .expand((unit) => [unit & 255, unit >> 8])
        .toList());
    final job = base64Encode(utf8.encode(jsonEncode({
      'file': file.path,
      'size': manifest.size,
      'sha256': manifest.sha256,
      'certificate': _certificate,
      'installed': installed,
      'target': target,
      'pid': pid,
    })));
    final systemRoot = Platform.environment['SystemRoot'];
    if (systemRoot == null) {
      throw StateError('Windows system directory is unavailable');
    }
    helper = await Process.start(
      path.join(systemRoot, 'System32', 'WindowsPowerShell', 'v1.0',
          'powershell.exe'),
      [
        '-NoProfile',
        '-NonInteractive',
        '-WindowStyle',
        'Hidden',
        '-EncodedCommand',
        encodedScript
      ],
      environment: {'DOLPHINDESK_UPDATE_JOB': job},
      mode: ProcessStartMode.detachedWithStdio,
    );
    helper.stderr.transform(utf8.decoder).listen(debugPrint);
    final lines = StreamIterator(
        helper.stdout.transform(utf8.decoder).transform(const LineSplitter()));
    if (!await lines.moveNext().timeout(const Duration(minutes: 2)) ||
        lines.current != 'ready') {
      throw StateError(lines.current);
    }
    if (cancelled || !isMounted() || !await _canUpdate()) {
      helper.stdin.writeln('cancel');
      await helper.stdin.close();
      await lines.cancel();
      return;
    }
    if (installed) {
      final result = await bind.mainGetCommon(
          key: 'dolphindesk-apply-update:${jsonEncode([
            file.path,
            manifest.sha256,
            manifest.size
          ])}');
      helper.stdin.writeln('cancel');
      await helper.stdin.close();
      await lines.cancel();
      if (result.isNotEmpty) throw StateError(result);
      handedOff = true;
      return;
    }
    helper.stdin.writeln('apply');
    await helper.stdin.flush();
    handedOff = true;
    exit(0);
  } catch (error) {
    helper?.kill();
    debugPrint('DolphinDesk update failed: $error');
    if (!cancelled && isMounted()) {
      gFFI.dialogManager.dismissByTag('dolphindesk-update-download');
      await gFFI.dialogManager.show<void>(
        (setState, close, context) => CustomAlertDialog(
          title: Text(translate('Error')),
          content: Text(_text(
            'The update could not be applied. Your current version is still available.\n$error',
            'به‌روزرسانی انجام نشد. نسخهٔ فعلی همچنان قابل استفاده است.\n$error',
          )),
          actions: [dialogButton('Close', onPressed: close)],
          onCancel: close,
        ),
      );
    }
  } finally {
    client.close(force: true);
    gFFI.dialogManager.dismissByTag('dolphindesk-update-download');
    if (!handedOff && staging != null) {
      try {
        await staging.delete(recursive: true);
      } catch (error) {
        debugPrint('Failed to remove incomplete update: $error');
      }
    }
  }
}
