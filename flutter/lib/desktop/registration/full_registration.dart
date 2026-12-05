import 'dart:async';
import 'dart:io' show exit;

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/lite/lite_config.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:window_manager/window_manager.dart';

import 'registration_service.dart';
import 'registration_config.dart';
import 'registration_gate.dart';
import 'registration_session.dart';

Future<void> requireFullRegistration({int? windowId}) async {
  if (!isWindows ||
      isDolphinDeskLite ||
      bind.mainGetAppNameSync() != 'DolphinDesk') return;
  final ready = Completer<void>();
  final service = RegistrationService();
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('fa'),
    supportedLocales: const [Locale('fa')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: MyTheme.lightTheme.copyWith(
      textTheme: MyTheme.lightTheme.textTheme.apply(fontFamily: 'Vazirmatn'),
      primaryTextTheme:
          MyTheme.lightTheme.primaryTextTheme.apply(fontFamily: 'Vazirmatn'),
    ),
    darkTheme: MyTheme.darkTheme.copyWith(
      textTheme: MyTheme.darkTheme.textTheme.apply(fontFamily: 'Vazirmatn'),
      primaryTextTheme:
          MyTheme.darkTheme.primaryTextTheme.apply(fontFamily: 'Vazirmatn'),
    ),
    themeMode: MyTheme.currentThemeMode(),
    home: FullRegistrationGate(
      service: service,
      loadProfile: loadRegistrationProfile,
      saveProfile: saveRegistrationProfile,
      settings: fullRegistrationSms,
      onDragStart: () {
        if (windowId == null) {
          windowManager.startDragging();
        } else {
          WindowController.fromWindowId(windowId).startDragging();
        }
      },
      onVerified: () {
        if (!ready.isCompleted) ready.complete();
      },
      onExit: () => exit(0),
    ),
  ));
  if (windowId == null) {
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(
          size: Size(600, 760),
          center: true,
          title: 'DolphinDesk',
          titleBarStyle: TitleBarStyle.hidden),
      () async {
        await windowManager.setAsFrameless();
        await windowManager.show();
        await windowManager.focus();
        await windowManager.setOpacity(1);
      },
    );
  } else {
    await WindowController.fromWindowId(windowId).show();
  }
  await ready.future;
  service.close();
}
