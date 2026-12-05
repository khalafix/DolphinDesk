# راهنمای خروجی گرفتن Lite و Full در ویندوز

این راهنما برای ساخت **Windows x64** با ساختار فعلی DolphinDesk است. فرمان‌ها را به‌ترتیب در **همان پنجرهٔ PowerShell** اجرا کنید.

## ساخت خودکار با BAT

برای اجرای خودکار مراحل، یکی از این فایل‌ها را با دوبار کلیک اجرا کنید:

- Lite: [exports/lite/export-lite.bat](exports/lite/export-lite.bat)
- Full: [exports/full/export-full.bat](exports/full/export-full.bat)

در پایان موفق، `dolphindesk.exe` و `latest.json` همان نسخه **کنار همان BAT** قرار می‌گیرند. گزارش آخرین اجرا در `build.log` همان پوشه ذخیره می‌شود. در هر اجرای موفق، فایل‌های کنار BAT جایگزین می‌شوند و یک کپی از خروجی در `build/exports/<زمان ساخت>/<نسخه>/` باقی می‌ماند.

فایل‌های BAT را در همین ساختار پوشه نگه دارید؛ آن‌ها از اسکریپت مشترک `res/update/export_dolphindesk.ps1` استفاده می‌کنند. مسیر ابزارهای همین دستگاه در ابتدای آن تنظیم شده است. اجرا به دسترسی Administrator نیاز ندارد. اسکریپت ابزارها، نسخه‌های هماهنگ و فایل‌های Bridge را بررسی می‌کند؛ وابستگی‌های Flutter، تست‌ها، کامپایل نمایشگر مجازی، موتور، رابط و بسته‌بندی را به‌ترتیب انجام می‌دهد و در اولین خطا متوقف می‌شود. Codegen اجرا نمی‌شود.

برای جلوگیری از خطای `The input line is too long`، اسکریپت مسیر ابزارها و متغیرهای include/library را داخل فرایند ساخت از نو آماده می‌کند. تنظیمات دائمی `PATH` ویندوز و محیط ترمینال والد تغییر نمی‌کند.

ساخت هم‌زمان Lite و Full مجاز نیست؛ اگر ساخت دیگری فعال باشد، اسکریپت دوم با پیام خطا متوقف می‌شود. پیش از ساخت دوباره، EXE کنار BAT را ببندید تا کپی خروجی جدید ممکن باشد. این اسکریپت‌ها نسخه را خودکار افزایش نمی‌دهند؛ پیش از انتشار جدید، شمارهٔ نسخه را طبق مرحلهٔ ۲ هماهنگ افزایش دهید. خروجی فعلی بدون امضای دیجیتال ساخته می‌شود.

## ساخت دستی

- برای هر دو نسخه: مراحل ۱ تا ۸ را به‌ترتیب انجام دهید.
- فقط Lite: مرحلهٔ ۷ را رد کنید.
- فقط Full: مرحلهٔ ۶ را رد کنید.
- اگر فقط Dart تغییر کرده، بخش کامپایل نمایشگر مجازی در مرحلهٔ ۴ را می‌توانید رد کنید؛ مسیرهای DLL را تعیین کنید و فرمان Cargo هر نسخه در مرحلهٔ ۶ یا ۷ را همچنان اجرا کنید.

نام EXE نهایی هر دو نسخه `dolphindesk.exe` است؛ پوشه‌های جدا مشخص می‌کنند فایل متعلق به Lite است یا Full. پوشهٔ خام Flutter بین هر دو مشترک است، پس **Lite را قبل از شروع ساخت Full بسته‌بندی کنید**. ساخت و بسته‌بندی دو نسخه را هم‌زمان اجرا نکنید.

## ۱. آماده‌سازی محیط در هر ترمینال جدید

مسیرهای زیر مربوط به ابزارهای نصب‌شده روی همین دستگاه هستند. اگر محل پروژه یا ابزارها عوض شد، ابتدای این بلوک را اصلاح کنید.

```powershell
$ErrorActionPreference = 'Stop'
$project = 'F:\khalafi\2026_projects\DolphinDesk'
$devtools = 'F:\khalafi\2026_projects\_devtools'
$vsRoot = 'C:\Program Files\Microsoft Visual Studio\2022\Enterprise'
$python = 'C:\Users\khalafi\AppData\Local\Programs\Python\Python314\python.exe'
$devcmd = Join-Path $vsRoot 'Common7\Tools\VsDevCmd.bat'

if (-not (Test-Path -LiteralPath $devcmd)) { throw "Visual Studio environment not found: $devcmd" }
if (-not (Test-Path -LiteralPath $python)) { throw "Python not found: $python" }

$env:Path = "C:\Program Files (x86)\Microsoft Visual Studio\Installer;$env:Path"
$vcEnvironment = & cmd.exe /d /s /c "`"$devcmd`" -arch=amd64 -host_arch=amd64 >nul && set"
if ($LASTEXITCODE -ne 0) { throw 'Visual Studio environment setup failed' }
foreach ($line in $vcEnvironment) {
    if ($line -match '^([^=]+)=(.*)$') {
        [Environment]::SetEnvironmentVariable($matches[1], $matches[2], 'Process')
    }
}

$env:CARGO_HOME = Join-Path $devtools 'cargo'
$env:RUSTUP_HOME = Join-Path $devtools 'rustup'
$env:CARGO_TARGET_DIR = Join-Path $devtools 'cargo-target'
$env:LIBCLANG_PATH = Join-Path $devtools 'llvm\bin'
$env:VCPKG_ROOT = Join-Path $devtools 'vcpkg'
$env:PUB_CACHE = Join-Path $devtools 'pub-cache'
$env:NUGET_PACKAGES = Join-Path $devtools 'nuget-cache'
$env:Path = "$devtools\cargo\bin;$devtools\flutter\bin;$devtools\llvm\bin;$devtools\cmake\bin;$env:Path"
Set-Location $project

if (-not $env:INCLUDE -or -not $env:LIB) { throw 'MSVC INCLUDE/LIB are missing' }
flutter --version
if ($LASTEXITCODE -ne 0) { throw 'Flutter is unavailable' }
cargo --version
if ($LASTEXITCODE -ne 0) { throw 'Cargo is unavailable' }
& $python -c "import brotli; print('Brotli ready')"
if ($LASTEXITCODE -ne 0) { throw 'Install libs/portable/requirements.txt with this Python interpreter first' }

$newsUrl = 'https://dolphindesk.ir/news/app'
$liteUpdateUrl = 'https://dolphindesk.ir/lite-version'
$fullUpdateUrl = 'https://dolphindesk.ir/full-version'
$liteDownloadBase = 'https://dolphindesk.ir/downloads/windows/lite'
$fullDownloadBase = 'https://dolphindesk.ir/downloads/windows/full'

$exportStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$liteOutput = "build/exports/$exportStamp/lite"
$fullOutput = "build/exports/$exportStamp/full"
$releaseDir = Join-Path $project 'flutter\build\windows\x64\runner\Release'
$signArgs = @{}
$publisherArgs = @()
```

Python انتخاب‌شده از قبل `brotli` دارد. اگر مفسر دیگری انتخاب کردید و این ماژول را نداشت، با **همان مفسر** وابستگی بسته‌بندی را نصب کنید و بررسی بالا را دوباره اجرا کنید:

```powershell
& $python -m pip install -r .\libs\portable\requirements.txt
if ($LASTEXITCODE -ne 0) { throw 'Packaging dependency installation failed' }
```

### مسیر خروجی Rust

CMake برنامه DLL را از `target/release/librustdesk.dll` می‌خواند، ولی در این دستگاه فایل‌ها در `_devtools/cargo-target` ذخیره می‌شوند. Junction موجود این دو مسیر را به هم وصل می‌کند:

```powershell
if (-not (Test-Path -LiteralPath (Join-Path $project 'target'))) {
    New-Item -ItemType Junction -Path (Join-Path $project 'target') -Target $env:CARGO_TARGET_DIR | Out-Null
}
Get-Item -LiteralPath (Join-Path $project 'target') -Force |
    Format-List FullName, LinkType, Target
```

مقدار `Target` در ساختار فعلی باید `F:\khalafi\2026_projects\_devtools\cargo-target` باشد. اگر متفاوت بود، قبل از ادامه مسیرها را هماهنگ کنید؛ پوشه یا Junction موجود را حذف نکنید.

### آدرس‌های اخبار و آپدیت

آدرس اخبار برای هر دو نسخه مشترک است و باید صفحهٔ HTML برگرداند. مسیرهای آپدیت باید JSON تولیدشده توسط بسته‌بندی را برگردانند.

**مسیر `/full-version` و مسیرهای دانلود دارای پسوند `/lite` و `/full` در این راهنما، مسیرهای پیشنهادی برای انتشار جداگانه هستند؛ این فرمان‌ها آن‌ها را روی سایت ایجاد نمی‌کنند.** باید روی سرور برای آن‌ها مسیر تعریف شود یا متغیرهای بالا مطابق مسیرهای واقعی سایت تغییر کنند.

در ساخت اجباری، آدرس بررسی نسخه در Rust با `$env:DOLPHINDESK_UPDATE_URL` ثبت می‌شود. بدون این مقدار، پیش‌فرض `/last-version` است. JSON شناسهٔ جداگانه‌ای برای Lite/Full ندارد؛ دو خروجی را به یک مسیر دانلود یا JSON مشترک متصل نکنید. فرمان‌های زیر قبل از هر ساخت آدرس همان نسخه را در موتور ثبت می‌کنند. Fullهای قدیمی که آدرس مشترک دارند، برای مهاجرت به این مسیر جداگانه یک بار به جایگزینی دستی نیاز دارند. تنها `--dart-define=DOLPHINDESK_UPDATE_URL=...` دیگر آدرس سیاست اجباری را تغییر نمی‌دهد.

قبل از تحویل این خروجی‌ها، JSON هر دو نسخه را روی سایت آماده کنید؛ در نسخهٔ اجباری، خرابی سایت یا عدم تأیید نسخه نیز ورود را مسدود می‌کند. دستورهای انتشار در [راهنمای انتشار آپدیت](docs/DolphinDesk_Publish_Update.md) آمده است.

## ۲. شمارهٔ نسخه و فایل‌های Bridge

برای انتشار عمومی جدید، نسخه را در این سه فایل هماهنگ افزایش دهید؛ مثلاً:

| فایل | نمونهٔ مقدار جدید |
| --- | --- |
| `Cargo.toml`، بخش `[package]` | `version = "1.5.2"` |
| `libs/portable/Cargo.toml`، بخش `[package]` | `version = "1.5.2"` |
| `flutter/pubspec.yaml` | `version: 1.5.2+70` |

پس از تغییر نسخهٔ بسته‌های Rust، از ریشهٔ پروژه lockfile فضای کاری را هماهنگ کنید و diff آن را بررسی کنید:

```powershell
cargo update --workspace --offline
if ($LASTEXITCODE -ne 0) { throw 'Cargo.lock synchronization failed' }
git diff -- Cargo.lock
```

اگر شمارهٔ نسخه را عوض نکرده‌اید، بلوک بالا لازم نیست. خروجی آزمایشی تکراری با همان نسخه، در پوشهٔ زمان‌دار جدا ساخته می‌شود؛ برای انتشار عمومی، فایل متفاوت را جای نسخهٔ قبلاً منتشرشده نگذارید.

فایل‌های Bridge در محیط فعلی موجودند. وجود آن‌ها را بررسی کنید:

```powershell
$bridgeFiles = @(
    'src/bridge_generated.rs',
    'src/bridge_generated.io.rs',
    'flutter/lib/generated_bridge.dart',
    'flutter/lib/generated_bridge.freezed.dart'
)
foreach ($bridgeFile in $bridgeFiles) {
    if (-not (Test-Path -LiteralPath $bridgeFile)) { throw "Missing bridge file: $bridgeFile" }
}
```

**`flutter_rust_bridge_codegen` را اجرا نکنید.** فایل‌های Native Bridge در gitignore هستند؛ اگر بعد از clone موجود نبودند، ابتدا فایل‌های سازگار محیط قبلی/فرایند CI پروژه را فراهم کنید. این راهنما برای ساخت از محیط آمادهٔ فعلی است و Codegen انجام نمی‌دهد.

## ۳. آماده‌سازی وابستگی‌های Flutter

```powershell
Set-Location (Join-Path $project 'flutter')
flutter pub get --offline
if ($LASTEXITCODE -ne 0) { throw 'Offline pub get failed; resolve missing packages before continuing' }
Set-Location $project
```

اگر بسته‌ای در کش نبود، در پوشهٔ `flutter` به‌جای فرمان offline، `flutter pub get` را با دسترسی شبکه اجرا کنید. پاک‌کردن کش یا اجرای `pub upgrade` برای خروجی گرفتن لازم نیست.

## ۴. ساخت DLL نمایشگر مجازی و تعیین مسیرهای Native

نمایشگر مجازی بین دو نسخه مشترک است. در اولین ساخت یا بعد از تغییر کد آن، این بلوک را اجرا کنید. موتور اصلی در مرحلهٔ ۶ و ۷ جداگانه با URL سیاست همان نسخه ساخته می‌شود.

```powershell
Set-Location $project
cargo build --locked --release -p dylib_virtual_display
if ($LASTEXITCODE -ne 0) { throw 'Virtual display DLL build failed' }

```

این بلوک تعیین مسیر را همیشه اجرا کنید. DLL اصلی هنگام ساخت هر نسخه تولید خواهد شد:

```powershell
$nativeDll = Join-Path $env:CARGO_TARGET_DIR 'release\librustdesk.dll'
$virtualDll = Join-Path $env:CARGO_TARGET_DIR 'release\dylib_virtual_display.dll'
if (-not (Test-Path -LiteralPath $virtualDll)) { throw "Missing virtual display DLL: $virtualDll" }
```

ساخت‌ها بدون `hwcodec` هستند. برای تغییر Lite/Full نیازی به `cargo clean` یا Codegen نیست؛ ولی فرمان Cargo با URL صحیح را رد نکنید. تغییر URL باعث کامپایل دوبارهٔ موتور می‌شود؛ بدون تغییر، Cargo از کش استفاده می‌کند.

## ۵. تست و تنظیم اختیاری امضای دیجیتال

```powershell
Set-Location (Join-Path $project 'flutter')
flutter test --no-pub test/lite_news_test.dart test/full_news_pane_test.dart test/dolphindesk_update_test.dart
if ($LASTEXITCODE -ne 0) { throw 'Export checks failed' }
Set-Location $project
```

بدون گواهی، متغیرهای `$signArgs` و `$publisherArgs` خالی می‌مانند و خروجی بدون امضا ساخته می‌شود.

اگر گواهی Code Signing معتبر دارید، **پیش از ساخت Lite یا Full** بلوک زیر را با thumbprint واقعی اجرا کنید. `signtool.exe` باید در PATH باشد یا مسیر کاملش در `$signArgs.SignTool` قرار گیرد:

```powershell
$certificateThumbprint = 'REPLACE_WITH_REAL_SHA1_THUMBPRINT'
$cert = Get-Item -LiteralPath "Cert:\CurrentUser\My\$certificateThumbprint"
$sha = [Security.Cryptography.SHA256]::Create()
try {
    $certPin = [BitConverter]::ToString($sha.ComputeHash($cert.RawData)).Replace('-', '')
} finally {
    $sha.Dispose()
}
$signArgs = @{
    CertificateThumbprint = $certificateThumbprint
    SignTool = 'signtool.exe'
}
$publisherArgs = @("--dart-define=DOLPHINDESK_UPDATE_CERT_SHA256=$certPin")
```

بسته‌بند DLLها و EXE داخلی را امضا می‌کند، سپس بستهٔ نهایی را می‌سازد و آن را نیز امضا می‌کند. اندازه و SHA-256 پس از امضا محاسبه می‌شوند. بدون گواهی معتبر همچنان احتمال هشدار مرورگر/ویندوز وجود دارد؛ جزئیات امضا در [راهنمای به‌روزرسانی ویندوز](docs/DolphinDesk_Windows_Updates.md) آمده است.

## ۶. ساخت و بسته‌بندی Lite / مشتری

### ۶.۱. ساخت رابط مشتری

```powershell
Set-Location $project
$env:DOLPHINDESK_UPDATE_URL = $liteUpdateUrl
cargo build --locked --features flutter --lib --release
if ($LASTEXITCODE -ne 0) { throw 'Lite Rust build failed' }
Set-Location (Join-Path $project 'flutter')
flutter build windows --release --no-pub `
    --dart-define=DOLPHINDESK_LITE=true `
    --dart-define=DOLPHINDESK_NEWS_URL=$newsUrl `
    @publisherArgs
if ($LASTEXITCODE -ne 0) { throw 'Lite Flutter build failed' }
Set-Location $project

Copy-Item -LiteralPath $nativeDll -Destination (Join-Path $releaseDir 'librustdesk.dll')
Copy-Item -LiteralPath $virtualDll -Destination (Join-Path $releaseDir 'dylib_virtual_display.dll')
```

### ۶.۲. ساخت EXE تک‌فایلی Lite و JSON نسخه

```powershell
& .\res\update\package_dolphindesk.ps1 `
    -Python $python `
    -SourceDirectory 'flutter/build/windows/x64/runner/Release' `
    -OutputDirectory $liteOutput `
    -DownloadBaseUrl $liteDownloadBase `
    @signArgs
```

تا پایان بسته‌بندی Lite صبر کنید و سپس سراغ Full بروید. اگر اسکریپت خطا داد، ساخت Full را شروع نکنید؛ ابتدا خطا را برطرف کنید.

## ۷. ساخت و بسته‌بندی Full

### ۷.۱. ساخت رابط کامل

```powershell
Set-Location $project
$env:DOLPHINDESK_UPDATE_URL = $fullUpdateUrl
cargo build --locked --features flutter --lib --release
if ($LASTEXITCODE -ne 0) { throw 'Full Rust build failed' }
Set-Location (Join-Path $project 'flutter')
flutter build windows --release --no-pub `
    --dart-define=DOLPHINDESK_LITE=false `
    --dart-define=DOLPHINDESK_NEWS_URL=$newsUrl `
    @publisherArgs
if ($LASTEXITCODE -ne 0) { throw 'Full Flutter build failed' }
Set-Location $project

Copy-Item -LiteralPath $nativeDll -Destination (Join-Path $releaseDir 'librustdesk.dll')
Copy-Item -LiteralPath $virtualDll -Destination (Join-Path $releaseDir 'dylib_virtual_display.dll')
```

### ۷.۲. ساخت EXE تک‌فایلی Full و JSON نسخه

```powershell
& .\res\update\package_dolphindesk.ps1 `
    -Python $python `
    -SourceDirectory 'flutter/build/windows/x64/runner/Release' `
    -OutputDirectory $fullOutput `
    -DownloadBaseUrl $fullDownloadBase `
    @signArgs
```

بستهٔ Lite مرحلهٔ قبل در پوشهٔ جدا ذخیره شده است؛ تغییر پوشهٔ خام Flutter به Full، محتوای آن EXE بسته‌بندی‌شده را تغییر نمی‌دهد.

## ۸. بررسی خروجی‌ها و پیدا کردن فایل قابل تحویل

این بلوک، نسخه‌هایی را که در همین نوبت ساخته‌اید بررسی می‌کند. برای هرکدام، حجم و هش EXE باید با JSON همان نسخه مطابقت داشته باشند:

```powershell
Set-Location $project
foreach ($output in @($liteOutput, $fullOutput)) {
    $metadataPath = Join-Path (Join-Path $project $output) 'latest.json'
    if (-not (Test-Path -LiteralPath $metadataPath)) { continue }
    $metadata = Get-Content -LiteralPath $metadataPath -Raw | ConvertFrom-Json
    $exePath = Join-Path (Join-Path (Join-Path $project $output) $metadata.version) 'dolphindesk.exe'
    $exe = Get-Item -LiteralPath $exePath
    $actualHash = (Get-FileHash -LiteralPath $exePath -Algorithm SHA256).Hash
    if ($exe.Length -ne $metadata.size -or $actualHash -ne $metadata.sha256) {
        throw "EXE and latest.json do not match: $output"
    }
    [pscustomobject]@{
        Output = $output
        Executable = $exePath
        Bytes = $exe.Length
        Signature = (Get-AuthenticodeSignature -LiteralPath $exePath).Status
    } | Format-List
}
```

برای نسخهٔ فعلی `1.5.2`، ساختار خروجی چنین است:

```text
build/exports/<زمان ساخت>/
├── lite/
│   ├── latest.json
│   └── 1.5.2/dolphindesk.exe
└── full/
    ├── latest.json
    └── 1.5.2/dolphindesk.exe
```

**فقط EXE بسته‌بندی‌شدهٔ پوشهٔ `lite` یا `full` را به کاربر بدهید.** فایل کوچک `flutter/build/windows/x64/runner/Release/dolphindesk.exe` بدون DLLها و `data` قابل تحویل مستقل نیست. فایل `latest.json` نیز برای سرور آپدیت است، نه برای اجرای برنامه.

اسکریپت بسته‌بندی یک EXE موجود با همان نسخه در همان پوشه را بازنویسی نمی‌کند. برای تکرار آزمایش، در مرحلهٔ ۱ مقدار زمان ساخت جدید بگیرید؛ برای انتشار عمومی نسخه را افزایش دهید. فایل‌های جدید را دوباره به یک `dolphindesk.exe` مشترک در ریشه کپی نکنید تا Lite و Full با هم اشتباه نشوند.

قبل از اجرای آزمایشی یکی از نسخه‌ها، از DolphinDesk فعلی کاملاً خارج شوید؛ Lite و Full را برای این بررسی هم‌زمان اجرا نکنید. در Full، پنجرهٔ عریض پنل کنار اتصال دارد و در پنجرهٔ کوچک دکمهٔ اخبار نمایش داده می‌شود. در Lite پنل اخبار در فضای با عرض حداقل ۷۶۰ پیکسل نمایش داده می‌شود.

## ۹. انتشار فایل‌ها روی سایت

برای هر نسخه، ابتدا EXE را در آدرس `url` نوشته‌شده در **JSON همان خروجی** بارگذاری کنید، سپس JSON را در endpoint مربوط به همان نسخه منتشر کنید:

| نسخه | پاسخ JSON | نمونهٔ آدرس EXE با نسخهٔ `1.5.2` |
| --- | --- | --- |
| Lite | `https://dolphindesk.ir/lite-version` | `https://dolphindesk.ir/downloads/windows/lite/1.5.2/dolphindesk.exe` |
| Full | `https://dolphindesk.ir/full-version` | `https://dolphindesk.ir/downloads/windows/full/1.5.2/dolphindesk.exe` |

این جدول مطابق متغیرهای مرحلهٔ ۱ است. پاسخ endpoint باید مستقیماً JSON باشد، نه صفحهٔ HTML یا redirect. JSON را پس از اتمام بارگذاری EXE به‌صورت اتمیک جایگزین کنید. هر بار که EXE دوباره ساخته یا امضا شد، از JSON جدید همان بسته‌بندی استفاده کنید.

## مسیر کوتاه برای ساخت‌های بعدی

- فقط تغییر Dart/اخبار: مراحل ۱، بررسی Bridge در ۲، مرحلهٔ ۳، تعیین مسیر DLLها در ۴، سپس ۵ و نسخهٔ موردنظر و ۸؛ فرمان Cargo همان نسخه همچنان باید اجرا شود.
- تغییر کد نمایشگر مجازی یا اولین ساخت: مرحلهٔ ۴ را هم کامل اجرا کنید.
- هر دو خروجی: اول ساخت و بسته‌بندی Lite را تمام کنید، سپس ساخت و بسته‌بندی Full.
- فرمان‌های این راهنما مستقیم Flutter/Cargo و بسته‌بند موجود را اجرا می‌کنند؛ به `FLUTTER_BUILD_ARGS` در `build.py` وابسته نیستند.
