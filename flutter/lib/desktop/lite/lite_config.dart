import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';

/// Build with `--dart-define=DOLPHINDESK_LITE=true` to get the customer-only UI.
const bool isDolphinDeskLite = bool.fromEnvironment('DOLPHINDESK_LITE');

/// Build-time default for the company page shown in the side panel; the
/// `dolphindesk-news-url` option (custom client settings or `--option`)
/// overrides it without a rebuild.
const String _kBuildNewsUrl = String.fromEnvironment('DOLPHINDESK_NEWS_URL',
    defaultValue: 'https://dolphindesk.ir/news/app');
const String kOptionLiteNewsUrl = 'dolphindesk-news-url';

Uri? liteNewsUrl() {
  final configured = bind.mainGetOptionSync(key: kOptionLiteNewsUrl).trim();
  return parseLiteNewsUrl(configured.isNotEmpty ? configured : _kBuildNewsUrl);
}

/// Only HTTPS is accepted so the page cannot be swapped in transit.
Uri? parseLiteNewsUrl(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
  return uri;
}

String liteLanguage() {
  var lang = bind.mainGetLocalOption(key: kCommConfKeyLang);
  if (lang.isEmpty || lang == 'default') lang = Platform.localeName;
  return lang.split(RegExp('[-_.]')).first.toLowerCase();
}

const _rtlLanguages = {'fa', 'ar', 'he', 'ur'};

TextDirection liteDirection(String lang) =>
    _rtlLanguages.contains(lang) ? TextDirection.rtl : TextDirection.ltr;

const _en = <String, String>{
  'subtitle': 'Remote support',
  'id_label': 'Your support ID',
  'id_hint':
      'Tell this ID to your support agent so they can send a connection request.',
  'copy_id': 'Copy ID',
  'copied': 'ID copied',
  'otp': 'One-time password',
  'copy': 'Copy',
  'otp_copied': 'Password copied',
  'online': 'Online',
  'connecting': 'Connecting…',
  'offline': 'Offline',
  'offline_hint': 'Check your internet connection.',
  'stopped': 'Service stopped',
  'start': 'Start',
  'secure_title': 'Your control, your approval',
  'secure_body':
      'Share these details only with our official support team. You can end a remote session at any time.',
  'install_body':
      'Install {} on this computer for a more reliable support connection.',
  'install': 'Install',
  'news': 'Dolphin News',
  'refresh': 'Refresh',
  'news_unavailable': 'The page couldn\'t be loaded',
  'news_unavailable_hint': 'Check your internet connection and try again.',
  'news_off': 'Dolphin news isn\'t set up yet',
  'retry': 'Try again',
  'back': 'Back',
  'open_in_browser': 'Open in browser',
  'webview_missing': 'This page can\'t be shown here',
  'webview_missing_hint':
      'Microsoft Edge WebView2 Runtime isn\'t installed. You can open the page in your browser.',
};

const _fa = <String, String>{
  'subtitle': 'پشتیبانی از راه دور',
  'id_label': 'شناسه پشتیبانی شما',
  'id_hint':
      'این شناسه را به کارشناس پشتیبانی اعلام کنید تا درخواست اتصال ارسال کند.',
  'copy_id': 'کپی شناسه',
  'copied': 'شناسه کپی شد',
  'otp': 'رمز یک‌بارمصرف',
  'copy': 'کپی',
  'otp_copied': 'رمز کپی شد',
  'online': 'آنلاین',
  'connecting': 'در حال اتصال…',
  'offline': 'آفلاین',
  'offline_hint': 'اتصال اینترنت خود را بررسی کنید.',
  'stopped': 'سرویس متوقف است',
  'start': 'راه‌اندازی',
  'secure_title': 'کنترل و تأیید با شماست',
  'secure_body':
      'این اطلاعات را فقط در اختیار تیم پشتیبانی رسمی ما قرار دهید. هر زمان بخواهید می‌توانید اتصال را قطع کنید.',
  'install_body':
      'برای اتصال پایدارتر پشتیبانی، {} را روی این رایانه نصب کنید.',
  'install': 'نصب',
  'news': 'اخبار شرکت',
  'refresh': 'به‌روزرسانی',
  'news_unavailable': 'صفحه بارگذاری نشد',
  'news_unavailable_hint': 'اتصال اینترنت را بررسی کنید و دوباره تلاش کنید.',
  'news_off': 'بخش اخبار هنوز تنظیم نشده است',
  'retry': 'تلاش دوباره',
  'back': 'بازگشت',
  'open_in_browser': 'باز کردن در مرورگر',
  'webview_missing': 'نمایش این صفحه در برنامه ممکن نیست',
  'webview_missing_hint':
      'Microsoft Edge WebView2 Runtime روی این رایانه نصب نیست. می‌توانید صفحه را در مرورگر باز کنید.',
};

String liteText(String lang, String key) =>
    (lang == 'fa' ? _fa[key] : null) ?? _en[key] ?? key;
