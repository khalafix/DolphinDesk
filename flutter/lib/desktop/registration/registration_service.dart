import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

const defaultSmsUrl =
    'https://console.melipayamak.com/api/send/shared/{APITOKEN}';

String registrationDigits(String value) {
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  const ar = '٠١٢٣٤٥٦٧٨٩';
  return value.split('').map((c) {
    final digit = fa.indexOf(c);
    final arabicDigit = ar.indexOf(c);
    return digit >= 0 ? '$digit' : (arabicDigit >= 0 ? '$arabicDigit' : c);
  }).join();
}

class RegistrationException implements Exception {
  final String code;
  const RegistrationException(this.code);
}

class SmsSettings {
  final String url;
  final String token;
  final int bodyId;

  const SmsSettings(
      {this.url = defaultSmsUrl, required this.token, this.bodyId = 201207});

  bool get isValid {
    final uri = Uri.tryParse(url.replaceAll('{APITOKEN}', 'token'));
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host == 'console.melipayamak.com' &&
        uri.port == 443 &&
        uri.userInfo.isEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment &&
        '{APITOKEN}'.allMatches(url).length == 1 &&
        uri.path.contains('/token') &&
        token.trim().isNotEmpty &&
        !token.contains(RegExp(r'\s')) &&
        bodyId > 0;
  }
}

class RegistrationProfile {
  final String name;
  final String mobile;
  const RegistrationProfile(this.name, this.mobile);

  Map<String, dynamic> toJson() => {'name': name, 'mobile': mobile};

  factory RegistrationProfile.fromJson(Map<String, dynamic> data) =>
      RegistrationProfile(data['name'] as String, data['mobile'] as String);
}

class RegistrationService {
  final http.Client _client;
  final Random _random = Random.secure();
  final Stopwatch _clock = Stopwatch()..start();
  String captcha = '';
  String? _otp;
  RegistrationProfile? _pending;
  Duration? _expires;
  Duration? _retryAt;
  int _attempts = 0;

  RegistrationService({http.Client? client})
      : _client = client ?? http.Client() {
    refreshCaptcha();
  }

  void refreshCaptcha() {
    const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    const digits = '23456789';
    final characters = [
      ...List.generate(4, (_) => letters[_random.nextInt(letters.length)]),
      ...List.generate(2, (_) => digits[_random.nextInt(digits.length)]),
    ]..shuffle(_random);
    captcha = characters.join();
  }

  int get retryAfter {
    final milliseconds =
        (_retryAt ?? Duration.zero).inMilliseconds - _clock.elapsedMilliseconds;
    return milliseconds > 0 ? (milliseconds / 1000).ceil() : 0;
  }

  Future<void> send(
      SmsSettings settings, String name, String mobile, String answer) async {
    if (!settings.isValid) throw const RegistrationException('configuration');
    if (name.trim().length < 2 ||
        name.trim().length > 100 ||
        !RegExp(r'^09[0-9]{9}$').hasMatch(mobile)) {
      throw const RegistrationException('input');
    }
    final matches = answer.trim().toUpperCase() == captcha;
    refreshCaptcha();
    if (!matches) throw const RegistrationException('captcha');
    if (retryAfter > 0) throw const RegistrationException('rate_limit');
    _otp = null;
    _pending = null;
    _retryAt = _clock.elapsed + const Duration(seconds: 60);
    final otp = '${100000 + _random.nextInt(900000)}';
    try {
      await (() async {
        final uri = Uri.parse(settings.url
            .replaceAll('{APITOKEN}', Uri.encodeComponent(settings.token)));
        final request = http.Request('POST', uri)
          ..followRedirects = false
          ..headers['Content-Type'] = 'application/json'
          ..body = jsonEncode({
            'bodyId': settings.bodyId,
            'to': mobile,
            'args': [otp]
          });
        final response = await _client.send(request);
        if (response.statusCode != 200) {
          throw const RegistrationException('sms');
        }
        final bytes = <int>[];
        await for (final chunk in response.stream) {
          bytes.addAll(chunk);
          if (bytes.length > 16384) throw const RegistrationException('sms');
        }
        final data = jsonDecode(utf8.decode(bytes));
        final recId = data is Map ? int.tryParse('${data['recId']}') : null;
        if (recId == null || recId <= 0) {
          throw const RegistrationException('sms');
        }
      })()
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      // Transport errors can include the secret URL. Never return or log them.
      throw const RegistrationException('sms');
    }
    _otp = otp;
    _pending = RegistrationProfile(name.trim(), mobile);
    _expires = _clock.elapsed + const Duration(minutes: 3);
    _attempts = 0;
  }

  RegistrationProfile verify(String value) {
    final otp = _otp;
    final profile = _pending;
    if (otp == null ||
        profile == null ||
        _expires == null ||
        _clock.elapsed >= _expires!) {
      _otp = null;
      _pending = null;
      throw const RegistrationException('otp');
    }
    _attempts++;
    final valid = registrationDigits(value.trim()) == otp;
    if (_attempts >= 5 || valid) {
      _otp = null;
      _pending = null;
    }
    if (!valid) throw const RegistrationException('otp');
    return profile;
  }

  void cancel() {
    _otp = null;
    _pending = null;
  }

  void close() {
    cancel();
    _client.close();
    _clock.stop();
  }
}
