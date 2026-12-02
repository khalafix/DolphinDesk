# انتشار نسخه و به‌روزرسانی اجباری

## چرا الان پیام آپدیت نمی‌آید؟

در بررسی این تغییر، `https://dolphindesk.ir/lite-version` پاسخ JSON با نسخهٔ `1.5.1` می‌داد. خروجی قبلی نیز `1.5.1` بود؛ برابر بودن نسخه‌ها پیام آپدیت ایجاد نمی‌کند. مسیر `https://dolphindesk.ir/full-version` در همان بررسی `404` می‌داد.

این تغییر شمارهٔ نسخه را به `1.5.2` افزایش می‌دهد. برای انتشار آن، **EXE و JSON تولیدشده از همان خروجی** را طبق مراحل زیر روی سایت قرار دهید. تغییر دستی فقط فیلد `version`، بدون ساخت یک EXE با همان نسخه، درست نیست و می‌تواند باعث تکرار درخواست آپدیت شود.

## ۱. ساخت دو خروجی

از [export-guid.md](../export-guid.md) استفاده کنید. در نسخهٔ اجباری، URL بررسی نسخه در **DLL موتور Rust** ثبت می‌شود و رابط Dart نیز از همان URL استفاده می‌کند:

```powershell
# قبل از cargo build برای Lite:
$env:DOLPHINDESK_UPDATE_URL = 'https://dolphindesk.ir/lite-version'

# قبل از cargo build برای Full:
$env:DOLPHINDESK_UPDATE_URL = 'https://dolphindesk.ir/full-version'
```

برای تغییر URL یا جابه‌جایی بین Lite و Full، فرمان Cargo مربوط به همان خروجی را هم اجرا کنید. تنها `--dart-define=DOLPHINDESK_UPDATE_URL=...` دیگر آدرس سیاست اجباری را تنظیم نمی‌کند. نسخهٔ Native و Flutter باید از یک ساخت هماهنگ باشند.

هر پوشهٔ خروجی دو فایل اصلی دارد:

```text
lite/latest.json
lite/1.5.2/dolphindesk.exe
full/latest.json
full/1.5.2/dolphindesk.exe
```

بسته‌بند اندازه و SHA-256 واقعی EXE را در JSON قرار می‌دهد. JSON مربوط به Full و Lite را با هم جابه‌جا نکنید.

## ۲. انتقال فایل‌ها به سرور

برای خروجی آمادهٔ این تغییر، فایل `build/dolphindesk-website-release-1.5.2.zip` شامل هر دو نسخه است. پس از استخراج، محتویات پوشه‌های `lite` و `full` را با حفظ همین ساختار به مسیر `releases` زیر منتقل کنید. این بسته فقط فایل‌های انتشار را دارد؛ تنظیم Nginx در مرحلهٔ ۳ جداگانه انجام می‌شود.

از SFTP یا ابزار انتقال فایل خودتان استفاده کنید. ساختار مقصد روی سرور در نمونهٔ Nginx این راهنما چنین است:

```text
/var/www/dolphindesk/releases/
├── lite/
│   ├── latest.json
│   └── 1.5.2/dolphindesk.exe
└── full/
    ├── latest.json
    └── 1.5.2/dolphindesk.exe
```

ابتدا پوشه‌های نسخه و EXEها را بارگذاری کنید. پس از اتمام آن‌ها، JSONها را منتشر کنید. روی سرور، برای آماده‌سازی مسیرها:

```bash
sudo install -d -m 755 /var/www/dolphindesk/releases/lite/1.5.2
sudo install -d -m 755 /var/www/dolphindesk/releases/full/1.5.2
```

اگر فایل‌ها را ابتدا به `/tmp` فرستاده‌اید، نام آن‌ها را برای جلوگیری از اشتباه بین دو نسخه متمایز انتخاب کنید؛ سپس:

```bash
sudo install -m 644 /tmp/lite-dolphindesk.exe /var/www/dolphindesk/releases/lite/1.5.2/dolphindesk.exe
sudo install -m 644 /tmp/full-dolphindesk.exe /var/www/dolphindesk/releases/full/1.5.2/dolphindesk.exe

sudo install -m 644 /tmp/lite-latest.json /var/www/dolphindesk/releases/lite/latest.json.new
sudo mv -f /var/www/dolphindesk/releases/lite/latest.json.new /var/www/dolphindesk/releases/lite/latest.json

sudo install -m 644 /tmp/full-latest.json /var/www/dolphindesk/releases/full/latest.json.new
sudo mv -f /var/www/dolphindesk/releases/full/latest.json.new /var/www/dolphindesk/releases/full/latest.json
```

نام‌های `/tmp` در بالا نمونهٔ نام فایل‌های آپلودشده هستند. نسخه‌های قبلی دانلود را نگه دارید؛ برای انتشار بعدی پوشهٔ نسخهٔ بالاتر بسازید.

## ۳. تنظیم Nginx

پاسخ سایت در بررسی فعلی هدر `nginx/1.24.0 (Ubuntu)` داشت. فایل آمادهٔ [dolphindesk-updates.nginx.conf](../res/update/dolphindesk-updates.nginx.conf) شامل چهار `location` لازم است.

این بلوک‌ها باید **داخل `server` مربوط به HTTPS دامنهٔ `dolphindesk.ir`** قرار بگیرند. اگر برای این مسیرها قبلاً `location` دارید، همان‌ها را جایگزین کنید؛ بلوک تکراری اضافه نکنید. برای پیدا کردن پیکربندی دامنه روی سرور:

```bash
sudo nginx -T
```

سپس بلوک‌ها را به پیکربندی فعال دامنه اضافه کنید یا فایل آماده را در یک مسیر اختصاصی کپی و از داخل همان `server` آن را `include` کنید. مسیرهای `alias` باید با محل واقعی فایل‌های مرحلهٔ ۲ یکسان باشند.

پیش از اعمال تغییر:

```bash
sudo nginx -t
```

فقط اگر آزمون موفق بود:

```bash
sudo systemctl reload nginx
```

این تغییر مسیرهای زیر را به فایل‌های همان نسخه وصل می‌کند:

| URL عمومی | فایل سرور |
| --- | --- |
| `/lite-version` | `releases/lite/latest.json` |
| `/full-version` | `releases/full/latest.json` |
| `/downloads/windows/lite/1.5.2/dolphindesk.exe` | `releases/lite/1.5.2/dolphindesk.exe` |
| `/downloads/windows/full/1.5.2/dolphindesk.exe` | `releases/full/1.5.2/dolphindesk.exe` |

اگر Apache مستقیماً سایت را سرو می‌کند، همین URLها را با `Alias` یا مسیرهای واقعی DocumentRoot به همین فایل‌ها وصل کنید؛ دستورهای `nginx` را روی Apache اجرا نکنید. معیار نهایی، آزمون HTTP مرحلهٔ بعد است.

## ۴. بررسی از ویندوز، قبل از تحویل برنامه

در PowerShell، هر دو endpoint باید بدون redirect پاسخ `200` و JSON نسخهٔ `1.5.2` بدهند:

```powershell
$endpoints = @(
    'https://dolphindesk.ir/lite-version',
    'https://dolphindesk.ir/full-version'
)
foreach ($endpoint in $endpoints) {
    $response = Invoke-WebRequest -UseBasicParsing -Uri $endpoint -MaximumRedirection 0
    $release = $response.Content | ConvertFrom-Json
    if ($response.StatusCode -ne 200 -or $release.version -ne '1.5.2') {
        throw "Unexpected release response: $endpoint"
    }
    [pscustomobject]@{
        Endpoint = $endpoint
        Version = $release.version
        Download = $release.url
        Bytes = $release.size
        SHA256 = $release.sha256
    } | Format-List
}
```

آدرس `url` هر JSON را نیز باز کنید و مطمئن شوید EXE مربوط به همان نسخه دانلود می‌شود. در صورت استفاده از CDN، مسیرهای JSON را کش نکنید. برنامه پاسخ HTML، `404`، redirect، TLS نامعتبر یا JSON ناقص را تأیید نسخه حساب نمی‌کند.

## ۵. رفتار اجباری نسخهٔ جدید

- هنگام شروع برنامه، تا تأیید نسخه توسط سرور، صفحهٔ اصلی Lite یا Full ساخته نمی‌شود.
- اگر نسخهٔ بالاتر منتشر شده باشد، فقط آپدیت، بررسی دوباره و خروج در دسترس است؛ گزینهٔ «بعداً» یا ورود به نسخهٔ قدیمی وجود ندارد.
- لغو دانلود یا ردکردن UAC، برنامه را در صفحهٔ اجباری نگه می‌دارد.
- قطع اینترنت، خرابی سایت، JSON نامعتبر یا مسیر خالی نیز ورود را مسدود می‌کند؛ فقط تلاش مجدد یا خروج ممکن است.
- گزینهٔ قدیمی خاموش‌کردن بررسی آپدیت این سیاست را غیرفعال نمی‌کند.
- موتور Windows قبل از شروع هر اتصال ورودی و خروجی هم نسخه را مستقلاً بررسی می‌کند؛ پنجرهٔ اتصال، URI و سرویس پس‌زمینه مسیر عبور از کنترل نسخه نیستند.
- نشست‌هایی که پیش از انتشار نسخهٔ تازه برقرار شده‌اند، با این تغییر در میانه قطع نمی‌شوند. بررسی مجدد برای ورود بعدی و اتصال جدید انجام می‌شود.

**قبل از تحویل نسخهٔ اجباری، هر دو endpoint را آماده کنید.** تا زمانی که پاسخ معتبر از مسیر همان نسخه دریافت نشود، کاربر نمی‌تواند وارد برنامه شود.

این سیاست داخل فایل اجرایی جدید اعمال می‌شود. فایل‌های قبلی `1.5.1` کد اجباری را ندارند؛ انتشار JSON جدید رفتار آن فایل‌ها را از راه دور عوض نمی‌کند. آن‌ها باید یک بار با نسخهٔ جدید جایگزین شوند و اگر نصب‌شده‌اند، سرویس نصب‌شده نیز باید ارتقا یابد. جلوگیری سراسری از اجرای فایل‌های قدیمیِ مستقل یا دستکاری‌شده، به سیاست پذیرش نسخه در سرور ارتباطی هم نیاز دارد و با آپلود فایل در وب‌سایت به‌تنهایی ایجاد نمی‌شود.

## آزمون پیام آپدیت بعد از راه‌اندازی

پس از نصب `1.5.2` و آماده‌شدن JSON همان نسخه، برنامه اجازهٔ ورود دارد. برای آزمون انتشار بعدی، یک خروجی واقعی `1.5.3` بسازید و EXE و JSON متناظر آن را منتشر کنید؛ اجرای مجدد `1.5.2` باید صفحهٔ اجباری آپدیت را نشان دهد. برای این آزمون، فقط عدد JSON را بدون ساخت EXE متناظر تغییر ندهید.
