# ساخت و انتشار

## پیش‌نیازها

| ابزار | نسخه |
|---|---|
| Flutter | ۳.۲۴ یا بالاتر |
| Dart | ۳.۵ یا بالاتر |
| JDK | ۱۷ |
| Android SDK | compileSdk ۳۴، build-tools ۳۴ |

مسیر SDK را یا از طریق `flutter doctor` تنظیم کنید یا `android/local.properties` را بسازید:

```properties
sdk.dir=/path/to/Android/Sdk
flutter.sdk=/path/to/flutter
```

## بیلد محلی

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

خروجی: `build/app/outputs/flutter-apk/app-release.apk`

برای نصب روی گوشی متصل:

```bash
flutter install --release
```

ساخت نسخه‌های تفکیک‌شده بر اساس معماری:

```bash
flutter build apk --release --split-per-abi
```

هر فایل فقط کد یک معماری را دارد و حدود یک‌سوم APK universal حجم می‌گیرد؛ در عوض هنگام به‌روزرسانی باید فایل درست با معماری گوشی نصب شود. برای انتشار عمومی، نسخهٔ universal انتخاب امن‌تری است.

## امضا

بیلد محلی بدون keystore، با امضای debug ساخته می‌شود و روی نسخهٔ نصب‌شده از ریلیز قابل به‌روزرسانی نیست. برای ساخت نسخهٔ قابل انتشار:

۱. یک keystore بسازید (فقط یک‌بار و برای همیشه؛ گم‌شدن آن یعنی کاربران نمی‌توانند به‌روزرسانی نصب کنند):

```bash
keytool -genkey -v -keystore keystore.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias mykar
```

۲. فایل `android/key.properties` را بسازید:

```properties
storeFile=../../keystore.jks
storePassword=...
keyAlias=mykar
keyPassword=...
```

`key.properties` و `keystore.jks` در `.gitignore` هستند و نباید در مخزن قرار بگیرند.

## انتشار خودکار (GitHub Actions)

ورک‌فلوی `.github/workflows/build-apk.yml` روی هر push به `main` یا شاخه‌های `arena/**` و روی pull request اجرا می‌شود و دو کار انجام می‌دهد:

**کار Analyze & Test**

- `flutter analyze` — خطاها بیلد را متوقف می‌کنند، هشدارها فقط گزارش می‌شوند
- اجرای کامل تست‌ها
- انتشار خطاها به‌صورت annotation روی commit و آپلود لاگ‌ها

**کار Build & Sign APK**

- بازسازی keystore از Secrets
- ساخت APK universal و سه APK تفکیک‌شده (`arm64-v8a`، `armeabi-v7a`، `x86_64`)
- ساخت `version.json` و `SHA256SUMS.txt`
- بررسی اینکه امضای APK با keystore مطابقت دارد
- بررسی اینکه APK universal همهٔ معماری‌ها را دارد
- انتشار در ریلیز `apk-latest` (فقط از `main` و شاخه‌های `arena/**`، نه PR)
- حذف keystore از runner در پایان، حتی در صورت خطا

Secrets لازم در تنظیمات مخزن:

| Secret | مقدار |
|---|---|
| `KEYSTORE_BASE64` | خروجی `base64 -w0 keystore.jks` |
| `KEYSTORE_PASSWORD` | رمز keystore |
| `KEY_ALIAS` | نام کلید |
| `KEY_PASSWORD` | رمز کلید |

## نسخه‌گذاری

نسخه در سه جا نگه داشته می‌شود و باید هم‌زمان عوض شود:

| فایل | مقدار |
|---|---|
| `pubspec.yaml` | `version: 1.15.8+18` |
| `lib/core/app_info.dart` | `version = '1.15.8'` |
| `docs/RELEASE_NOTES.md` | بخش نسخهٔ جدید |

شمارهٔ بعد از `+` نسخهٔ بیلد است و باید با هر انتشار یکی زیاد شود؛ اندروید بر اساس همین عدد متوجه به‌روزرسانی می‌شود.

پس از مرج روی `main`:

```bash
git tag -f v1.15.8 origin/main
git push -f origin refs/tags/v1.15.8
```

تگ‌ها نقطهٔ بازگشت تاریخی‌اند؛ ریلیز `apk-latest` همان چیزی است که کاربران از آن نصب می‌کنند.

## عیب‌یابی

| نشانه | علت رایج | راه‌حل |
|---|---|---|
| `SDK location not found` | نبود `local.properties` | مسیر SDK را در آن بنویسید |
| `Keystore was tampered with` | رمز یا alias اشتباه | Secrets را بررسی کنید |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | امضای متفاوت با نسخهٔ نصب‌شده | نسخهٔ قبلی را حذف یا با همان keystore امضا کنید |
| `Version code ... has already been used` | نسخهٔ بیلد زیاد نشده | `+N` را یکی بالا ببرید |
| خطای `flutter analyze` روی تست نسخه | متن نسخه در تست به‌روز نشده | `test/shift_break_test.dart` و `test/help_content_test.dart` را هماهنگ کنید |
| APK روی گوشی نصب می‌شود ولی باز نمی‌شود | کمبود حافظه یا کش خراب | کش برنامه را پاک و دوباره نصب کنید |

## ساخت بکاپ نمایشی

فایل `demo/demo-backup.mkb` با اسکریپت پایتون بازسازی می‌شود:

```bash
python3 tools/build_demo_backup.py
```

اسکریپت ساختار جدول‌ها را از `lib/core/database/app_database.dart` می‌خواند؛ اگر جدولی تغییر کرد، اسکریپت را هم به‌روز کنید. تست `test/demo_backup_test.dart` سلامت فایل تولیدشده را بررسی می‌کند.
