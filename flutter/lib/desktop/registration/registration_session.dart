import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:path_provider/path_provider.dart';
import 'package:win32/win32.dart';

import 'registration_service.dart';

Uint8List _protect(List<int> bytes, bool encrypt) {
  const cryptprotectUiForbidden = 0x1;
  final input = calloc<CRYPT_INTEGER_BLOB>();
  final output = calloc<CRYPT_INTEGER_BLOB>();
  final data = calloc<Uint8>(bytes.length);
  try {
    data.asTypedList(bytes.length).setAll(0, bytes);
    input.ref
      ..cbData = bytes.length
      ..pbData = data;
    final result = encrypt
        ? CryptProtectData(input, nullptr, nullptr, nullptr, nullptr,
            cryptprotectUiForbidden, output)
        : CryptUnprotectData(input, nullptr, nullptr, nullptr, nullptr,
            cryptprotectUiForbidden, output);
    if (result == 0) {
      throw const FormatException('Protected registration data is unavailable');
    }
    return Uint8List.fromList(output.ref.pbData.asTypedList(output.ref.cbData));
  } finally {
    if (output.ref.pbData != nullptr) LocalFree(output.ref.pbData);
    data.asTypedList(bytes.length).fillRange(0, bytes.length, 0);
    calloc.free(data);
    calloc.free(input);
    calloc.free(output);
  }
}

Future<File> _file(String name) async {
  final support = await getApplicationSupportDirectory();
  return File('${support.path}/full-registration.$name');
}

Future<Map<String, dynamic>?> _load(String name) async {
  final file = await _file(name);
  if (!await file.exists()) return null;
  try {
    return jsonDecode(utf8.decode(_protect(await file.readAsBytes(), false)))
        as Map<String, dynamic>;
  } on FormatException {
    // DPAPI also rejects a file copied from another Windows account.
    await file.delete();
    return null;
  }
}

Future<void> _save(String name, Map<String, dynamic> data) async {
  final file = await _file(name);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(_protect(utf8.encode(jsonEncode(data)), true),
      flush: true);
}

Future<RegistrationProfile?> loadRegistrationProfile() async {
  final data = await _load('profile');
  return data == null ? null : RegistrationProfile.fromJson(data);
}

Future<void> saveRegistrationProfile(RegistrationProfile profile) =>
    _save('profile', profile.toJson());
