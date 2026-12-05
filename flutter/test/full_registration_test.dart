import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/desktop/registration/registration_gate.dart';
import 'package:flutter_hbb/desktop/registration/registration_service.dart';
import 'package:flutter_hbb/desktop/registration/registration_session.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const settings = SmsSettings(token: 'test-token');
final registrationError = isA<RegistrationException>();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Windows stores the verified profile encrypted with DPAPI', () async {
    final directory =
        await Directory.systemTemp.createTemp('dolphindesk-registration-test-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      await directory.delete(recursive: true);
    });
    await saveRegistrationProfile(
        const RegistrationProfile('Test User', '09123456789'));
    expect((await loadRegistrationProfile())?.mobile, '09123456789');
    for (final entity in directory.listSync().whereType<File>()) {
      final content = latin1.decode(await entity.readAsBytes());
      expect(content, isNot(contains('09123456789')));
    }
  }, skip: !Platform.isWindows);

  test(
      'valid CAPTCHA sends the exact SMS payload; OTP is six digits and single-use',
      () async {
    var sent = 0;
    late String otp;
    final service = RegistrationService(client: MockClient((request) async {
      sent++;
      expect(request.method, 'POST');
      expect(request.url.toString(),
          defaultSmsUrl.replaceAll('{APITOKEN}', 'test-token'));
      expect(request.url.path, '/api/send/shared/test-token');
      expect(request.followRedirects, isFalse);
      expect(request.headers['content-type']?.split(';').first,
          'application/json');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      otp = (body['args'] as List).single as String;
      expect(otp, matches(r'^[1-9][0-9]{5}$'));
      expect(body, {
        'bodyId': 201207,
        'to': '09123456789',
        'args': [otp]
      });
      return http.Response(
          '{"recId":5448199707786250696,"status":"عملیات موفق"}', 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }));
    addTearDown(service.close);
    expect(service.captcha, matches(r'^(?=.*[A-Z])(?=.*[0-9])[A-Z0-9]{6}$'));
    await expectLater(
        service.send(settings, 'Test User', '09123456789', 'WRONG!'),
        throwsA(registrationError));
    expect(sent, 0);
    await service.send(settings, 'Test User', '09123456789', service.captcha);
    expect(service.retryAfter, greaterThan(0));
    expect(() => service.verify('000000'), throwsA(registrationError));
    final profile = service.verify(otp);
    expect(profile.name, 'Test User');
    expect(profile.mobile, '09123456789');
    expect(() => service.verify(otp), throwsA(registrationError));
    expect(registrationDigits('۰۹۱۲٣٤٥٦٧٨٩'), '09123456789');
  });

  test(
      'five wrong attempts invalidate OTP and provider errors never enable verification',
      () async {
    late String otp;
    final service = RegistrationService(client: MockClient((request) async {
      otp = (jsonDecode(request.body)['args'] as List).single as String;
      return http.Response('{"recId":123456}', 200);
    }));
    addTearDown(service.close);
    await service.send(settings, 'Test User', '09123456789', service.captcha);
    for (var i = 0; i < 5; i++) {
      expect(() => service.verify('000000'), throwsA(registrationError));
    }
    expect(() => service.verify(otp), throwsA(registrationError));
    await expectLater(
        service.send(settings, 'Test User', '09123456789', service.captcha),
        throwsA(isA<RegistrationException>()
            .having((e) => e.code, 'code', 'rate_limit')));

    for (final response in [
      http.Response('{"recId":null,"status":"error"}', 200),
      http.Response('', 302)
    ]) {
      final failed =
          RegistrationService(client: MockClient((request) async => response));
      addTearDown(failed.close);
      await expectLater(
          failed.send(settings, 'Test User', '09123456789', failed.captcha),
          throwsA(isA<RegistrationException>()
              .having((e) => e.code, 'code', 'sms')));
      expect(() => failed.verify('123456'), throwsA(registrationError));
    }
    expect(
        const SmsSettings(
                url: 'http://console.melipayamak.com/{APITOKEN}',
                token: 'secret')
            .isValid,
        isFalse);
    expect(
        const SmsSettings(
                url: 'https://other.example/{APITOKEN}', token: 'secret')
            .isValid,
        isFalse);
  });

  testWidgets(
      'registration unlocks only after the SMS OTP is verified and saved',
      (tester) async {
    late String otp;
    var unlocked = false;
    var exited = false;
    var dragStarts = 0;
    var sent = 0;
    RegistrationProfile? saved;
    final service = RegistrationService(client: MockClient((request) async {
      sent++;
      otp = (jsonDecode(request.body)['args'] as List).single as String;
      expect(jsonDecode(request.body), {
        'bodyId': 201207,
        'to': '09123456789',
        'args': [otp],
      });
      return http.Response('{"recId":123456}', 200);
    }));
    addTearDown(service.close);
    await tester.pumpWidget(MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(fontFamily: 'Vazirmatn'),
        home: FullRegistrationGate(
          service: service,
          loadProfile: () async => null,
          saveProfile: (profile) async {
            saved = profile;
          },
          settings: settings,
          onVerified: () {
            unlocked = true;
          },
          onExit: () => exited = true,
          onDragStart: () => dragStarts++,
        )));
    await tester.pumpAndSettle();
    expect(find.text('تأیید شماره موبایل'), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsNothing);
    expect(find.text('APITOKEN'), findsNothing);
    expect(find.text('+98'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    await tester.drag(find.text('DolphinDesk'), const Offset(40, 0));
    expect(dragStarts, 1);
    expect(Directionality.of(tester.element(find.byType(Form))),
        TextDirection.rtl);
    expect(
        Theme.of(tester.element(find.byType(Form)))
            .textTheme
            .bodyMedium
            ?.fontFamily,
        'Vazirmatn');
    expect(
        (await rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'))
            .lengthInBytes,
        greaterThan(100000));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Test User');
    await tester.enterText(fields.at(1), '8123456789');
    await tester.enterText(fields.at(2), service.captcha);
    await tester.ensureVisible(find.text('دریافت کد تأیید'));
    await tester.tap(find.text('دریافت کد تأیید'));
    await tester.pumpAndSettle();
    expect(find.text('شماره باید با ۹ شروع شود؛ صفر اول را وارد نکنید.'),
        findsOneWidget);
    expect(sent, 0);
    await tester.enterText(fields.at(1), '912345678');
    await tester.tap(find.text('دریافت کد تأیید'));
    await tester.pumpAndSettle();
    expect(find.text('شماره موبایل باید دقیقاً ۱۰ رقم باشد.'), findsOneWidget);
    expect(sent, 0);
    await tester.enterText(fields.at(1), 'abc۹۱۲۳۴۵۶۷۸۹0');
    expect(find.text('9123456789'), findsOneWidget);
    await tester.tap(find.text('دریافت کد تأیید'));
    await tester.pumpAndSettle();
    expect(sent, 1);
    expect(find.textContaining('+989123456789'), findsOneWidget);
    expect(unlocked, isFalse);
    await tester.enterText(find.byType(TextFormField), '000000');
    await tester.tap(find.text('تأیید و ورود'));
    await tester.pumpAndSettle();
    expect(unlocked, isFalse);
    expect(saved, isNull);
    await tester.enterText(find.byType(TextFormField), otp);
    await tester.tap(find.text('تأیید و ورود'));
    await tester.pumpAndSettle();
    expect(unlocked, isTrue);
    expect(saved?.mobile, '09123456789');
    await tester.tap(find.byIcon(Icons.close));
    expect(exited, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
