# انتشار و به‌روزرسانی DolphinDesk در ویندوز

فایل قابل دانلود مشتری `dolphindesk.exe` است: بستهٔ پرتابل شامل Flutter، DLLها و داده‌ها. فایل کوچک هم‌نام داخل پوشهٔ `Release` به‌تنهایی قابل توزیع نیست. با نام جدید، اجرای عادی برنامه پرتابل است؛ کاربر در صورت نیاز از داخل برنامه نصب می‌کند.

## رفتار به‌روزرسانی

رابط اصلی ویندوز قبل از نمایش صفحهٔ Lite یا Full، نسخه را از URL ثبت‌شده در موتور Rust بررسی می‌کند. پیش‌فرض آن `https://dolphindesk.ir/last-version` است. این آدرس باید مستقیماً JSON برگرداند، نه HTML یا redirect. در نسخهٔ اجباری، تنظیم «بررسی به‌روزرسانی» آن را خاموش نمی‌کند و خطای شبکه نیز اجازهٔ ورود نمی‌دهد.

اگر نسخهٔ بالاتر منتشر شده باشد، کاربر برای ادامه باید آپدیت کند یا خارج شود. دانلود با انتخاب کاربر شروع می‌شود؛ لغو آن برنامه را در صفحهٔ اجباری نگه می‌دارد. اندازه و SHA-256 قبل از اجرا بررسی می‌شوند. فقط HTTPS، همان دامنه و پورت اطلاعات نسخه و نام `dolphindesk.exe` پذیرفته می‌شود؛ گواهی TLS نامعتبر پذیرفته نمی‌شود.

در حالت پرتابل، مسیر بستهٔ اصلی از launcher به برنامه داده می‌شود؛ فایل جدید ابتدا کنار همان بسته آماده می‌شود، سپس بعد از خروج برنامه جایگزین می‌شود و مجدداً اجرا می‌شود. در حالت نصب‌شده، بسته با `--update` و تأیید UAC ویندوز، نصب موجود را به‌روز می‌کند. موتور نصب فعلی مسئول راه‌اندازی مجدد نسخهٔ نصب‌شده است.

موتور Windows قبل از شروع هر اتصال ورودی و خروجی هم نسخه را بررسی می‌کند. هنگام باز بودن پنجره‌های اتصال، نصب آپدیت ممکن نیست و ابتدا باید آن‌ها بسته شوند. نشست‌های برقرارشده در میانه قطع نمی‌شوند. جزئیات انتشار و محدودیت نسخه‌های قدیمی در [راهنمای انتشار آپدیت](DolphinDesk_Publish_Update.md) آمده است.

## ساخت برنامه

ابتدا محیط ابزارها و Visual Studio را مطابق بخش محیط در راهنمای ساخت پروژه آماده کنید. Codegen بریج لازم نیست و نباید اجرا شود؛ این تغییر از API عمومی موجود بریج استفاده می‌کند.

```powershell
$env:DOLPHINDESK_UPDATE_URL='https://dolphindesk.ir/lite-version'
$env:FLUTTER_BUILD_ARGS='--dart-define=DOLPHINDESK_LITE=true'
python .\build.py --portable --flutter --skip-portable-pack
if ($LASTEXITCODE -ne 0) { throw 'Build failed' }
```

برای رابط کامل، `DOLPHINDESK_LITE=false` و `$env:DOLPHINDESK_UPDATE_URL='https://dolphindesk.ir/full-version'` را تنظیم و موتور را هم دوباره بسازید. URL خالی بررسی اجباری را غیرفعال نمی‌کند؛ موجب مسدودشدن ورود به‌علت تنظیم نامعتبر می‌شود. به‌روزرسان رسمی RustDesk برای DolphinDesk ویندوز غیرفعال است.

نسخه‌ها را در `Cargo.toml` اصلی، `flutter/pubspec.yaml` و `libs/portable/Cargo.toml` هماهنگ افزایش دهید و فایل‌های lock مرتبط را نیز هماهنگ نگه دارید. نسخهٔ منتشرشده را با فایل متفاوت دوباره جایگزین نکنید؛ هر انتشار باید شمارهٔ بالاتر داشته باشد.

نسخه‌های قبلی که این به‌روزرسان اجباری را ندارند، یک بار باید جایگزین شوند. نسخهٔ این تغییر `1.5.2` است؛ انتشار JSON به‌تنهایی کد نسخهٔ نصب‌شدهٔ `1.5.1` را اجباری نمی‌کند.

## بسته‌بندی برای انتشار

بدون گواهی، برای خروجی آزمایشی:

```powershell
python -m pip install -r .\libs\portable\requirements.txt
.\res\update\package_dolphindesk.ps1 -DownloadBaseUrl 'https://dolphindesk.ir/downloads/windows/lite'
```

در صورت استفاده از محیط مجازی Python، مسیر مفسر آن را با `-Python '.\path\to\python.exe'` به اسکریپت بدهید. وابستگی `brotli` فقط برای بسته‌بندی است؛ دستگاه مشتری به Python نیاز ندارد.

اسکریپت فعلاً برای Windows x64 است. خروجی:

```text
build/dolphindesk-release/latest.json
build/dolphindesk-release/1.5.2/dolphindesk.exe
```

فقط EXE را به مشتری بدهید. `latest.json` فایل سمت سرور است. اسکریپت فایل موجودِ همان نسخه را بازنویسی نمی‌کند. فایل موقت متادیتای packer را پس از ساخت به محتوای قبل برمی‌گرداند.

برای انتشار امضاشده، گواهی Code Signing معتبر و کلید خصوصی آن باید از certificate store کاربر جاری قابل استفاده باشد. `signtool.exe` از Windows SDK باید در PATH باشد یا مسیر کامل آن با پارامتر `-SignTool` داده شود:

```powershell
.\res\update\package_dolphindesk.ps1 -CertificateThumbprint 'SHA1_CERTIFICATE_THUMBPRINT' -DownloadBaseUrl 'https://dolphindesk.ir/downloads/windows/lite'
```

ابتدا EXE و DLLهای داخلی امضا و تأیید می‌شوند، سپس بسته ساخته و EXE نهایی امضا و تأیید می‌شود. اندازه و هش JSON پس از امضای نهایی محاسبه می‌شوند. اسکریپت رمز یا کلید خصوصی را در پروژه ذخیره نمی‌کند. برای گواهی سخت‌افزاری، provider گواهی باید به SignTool دسترسی بدهد.

اسکریپت اثرانگشت **SHA-256 گواهی** را چاپ می‌کند. این با thumbprint نوع SHA-1 مورد استفادهٔ SignTool فرق دارد. برای الزام امضای همین ناشر در آپدیت‌ها، این اثرانگشت را از اولین ساخت امضاشده به Dart بدهید و برنامه را دوباره بسازید و بسته‌بندی کنید:

```powershell
$env:FLUTTER_BUILD_ARGS='--dart-define=DOLPHINDESK_LITE=true --dart-define=DOLPHINDESK_UPDATE_CERT_SHA256=64_HEX_CHARACTERS'
```

برای تعویض گواهی، از قبل یک نسخه با دو اثرانگشت جداشده با ویرگول منتشر کنید. هیچ‌گاه pin را از JSON سرور دریافت نکنید. اگر pin تنظیم نشده باشد، اعتماد به منبع دانلود بر پایهٔ HTTPS دامنه و کنترل هش است و فایل بدون امضا نیز برای آپدیت آزمایشی پذیرفته می‌شود؛ هش به‌تنهایی جای امضای ناشر را نمی‌گیرد. با تنظیم pin، فایل بدون امضا یا با ناشر دیگر اجرا نمی‌شود.

## تنظیم سرور

فایل نسخه باید چنین محتوایی داشته باشد؛ اسکریپت مقادیر واقعی اندازه و هش را تولید می‌کند:

```json
{
  "schema_version": 1,
  "app": "dolphindesk",
  "version": "1.5.2",
  "platform": "windows",
  "arch": "x86_64",
  "url": "https://dolphindesk.ir/downloads/windows/lite/1.5.2/dolphindesk.exe",
  "size": 24000000,
  "sha256": "REPLACE_WITH_64_CHARACTER_SHA256_FROM_PACKAGING_SCRIPT"
}
```

برای نمونهٔ Lite در Nginx، اگر محتویات پوشهٔ خروجی در `/var/www/dolphindesk/releases/lite/` بارگذاری شود:

```nginx
location = /last-version {
    alias /var/www/dolphindesk/releases/lite/latest.json;
    default_type application/json;
    add_header Cache-Control "no-store";
}
location /downloads/windows/lite/ {
    alias /var/www/dolphindesk/releases/lite/;
    default_type application/octet-stream;
}
```

فایل EXE نسخهٔ جدید را اول بارگذاری کنید و JSON را آخر، به‌صورت اتمیک منتشر کنید. آدرس دریافت فایل اولیهٔ مشتری هم می‌تواند همان فایل نسخه‌دار باشد؛ نام فایل ذخیره‌شده همچنان `dolphindesk.exe` است. صفحهٔ وب فعلی سایت باید جداگانه برای این دو مسیر تنظیم شود؛ کد برنامه، سرور سایت را تغییر نمی‌دهد.

## محدودیت‌های انتشار و آزمون

- فایل‌های فعلی پروژه امضای معتبر عمومی ندارند. نام فایل، HTTPS و SHA-256 هشدار SmartScreen را حذف نمی‌کنند. گواهی معتبر، timestamp و اعتبار دانلود نزد مرورگر لازم‌اند؛ حتی امضای معتبر تضمین نمی‌کند هر نسخهٔ تازه بدون هشدار باشد. UAC نصب/آپدیتِ سیستمی نیز ممکن است نمایش داده شود.
- نسخهٔ پرتابل باید از بستهٔ نهایی اجرا شود و پوشهٔ فایل اصلی قابل نوشتن باشد. اجرای مستقیم EXE داخل `Release` قابلیت جایگزینی بستهٔ پرتابل را ندارد.
- بسته‌های دانلودشدهٔ موفق در پوشهٔ `updates` داده‌های برنامه باقی می‌مانند؛ پاک‌سازی نسخه‌های قدیمی خودکار نیست. دانلودهای ناقص و لغوشده حذف می‌شوند.
- قبل از انتشار عمومی، دانلود از دامنهٔ واقعی، لغو دانلود، هش نامعتبر، ردکردن UAC، نصب‌شده و پرتابل، راه‌اندازی مجدد و اتصال پشتیبانی روی Windows تمیز آزمایش شوند. تست واحد و ساخت محلی جای آزمون انتشار واقعی را نمی‌گیرند.
- اجرای هم‌زمان نسخهٔ پرتابل با نسخهٔ نصب‌شده، و سرویس پرتابلِ جداگانه پس از ارتقای دسترسی، در آزمون جایگزینی ساده پوشش داده نشده‌اند؛ این حالت‌ها به آزمون دستی نیاز دارند.

## دامنهٔ تغییر مسیرهای موجود

| فایل موجود | تغییر ضروری |
| --- | --- |
| `build.py` | نام بستهٔ نهایی DolphinDesk برابر `dolphindesk.exe`؛ نام بستهٔ سایر محصولات همان مسیر قبلی است. |
| `libs/portable/src/main.rs` | launcher ویندوز مسیر بستهٔ اصلی DolphinDesk را برای جایگزینی بعدی به فرزند می‌دهد. |
| `flutter/lib/desktop/pages/desktop_home_page.dart` | شروع بررسی نسخه در رابط اصلی؛ منطق جدید در فایل‌های مستقل قرار دارد. |
| `src/flutter_ffi.rs` | دو درخواست از API موجود برای بررسی اتصال‌ها و تحویل آپدیت تأییدشده به نصب‌کنندهٔ فعلی. |
| `src/platform/windows.rs` | معرفی ماژول اختصاصی DolphinDesk؛ کد نصب موجود بازنویسی نشده است. |
| `src/updater.rs` | جلوگیری از اجرای به‌روزرسان رسمی RustDesk برای DolphinDesk ویندوز. |

رفتار به‌روزرسان سایر پلتفرم‌ها و برندها حفظ شده است. فایل‌های تنظیمات و اخبار که پیش از این تغییر ویرایش شده بودند، بخشی از این پیاده‌سازی نیستند.

مراجع: [Code Signing مایکروسافت](https://learn.microsoft.com/en-us/windows/apps/develop/smart-app-control/code-signing-for-smart-app-control)، [SignTool](https://learn.microsoft.com/en-us/windows/win32/seccrypto/signtool)، [SmartScreen](https://learn.microsoft.com/en-us/windows/security/operating-system-security/virus-and-threat-protection/microsoft-defender-smartscreen).
