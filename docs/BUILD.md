# راهنمای بیلد و استقرار — Mykar

## بیلد محلی
```bash
flutter --version           # Flutter 3.24.x / Dart 3.5
flutter pub get
flutter analyze
flutter test
flutter build apk --release # با امضای debug
# خروجی: build/app/outputs/flutter-apk/app-release.apk
```

## بیلد در GitHub Actions
Workflow: `.github/workflows/build-apk.yml`

1. `analyze-and-test`: `flutter analyze` (لاگ کامل، غیرمسدودکننده) + `flutter test`
2. `build-apk`:
   - نصب جاوا ۱۷ و Flutter 3.24.5 و Gradle 8.7
   - تولید `gradle-wrapper.jar` در صورت نبود
   - ساخت `~/.android/debug.keystore` با `keytool` (امضای آزمایشی)
   - `android/local.properties` با `flutter.sdk`, `sdk.dir`, شماره بیلد
   - `flutter build apk --release --verbose` (لاگ کامل در `build_apk.log`)
   - `--split-per-abi` برای APK سبک‌تر
   - آپلود artifactها: `mykar-apk-<run>` و `mykar-build-logs-<run>`

### دسترسی به خروجی
GitHub → Actions → اجرای مورد نظر → بخش **Artifacts** → `mykar-apk-<N>`.

### اگر بیلد شکست خورد
1. Artifact `mykar-build-logs-<N>` را دانلود کنید (فایل `build_apk.log` کامل).
2. خطای اصلی را با `grep -iE "error|failed|exception|FAILURE"` پیدا کنید.
3. اگر خطا مربوط به Gradle/AGP است: `gradle-reports-<N>` را هم ببینید.
4. اصلاح → push → اجرای خودکار جدید.

## امضای release واقعی (بعداً)
1. `keytool -genkeypair -v -keystore release.keystore -alias mykar -keyalg RSA -keysize 2048 -validity 10000`
2. رمزها را در GitHub Secrets قرار دهید: `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`
3. در `android/app/build.gradle` بخش `signingConfigs.release` را فعال کنید (نمونه در همان فایل).

## محدودیت‌های محیط توسعه
این ریپو در محیطی ساخته شده که Flutter/JDK نصب نبود؛ بنابراین کامپایل واقعی در GitHub Actions انجام می‌شود. برای بیلد محلی به Flutter SDK و Android SDK نیاز است.
