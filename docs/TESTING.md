# تست‌ها

تست‌ها با `flutter_test` نوشته شده‌اند و روی SQLite واقعی (`sqflite_common_ffi`) اجرا می‌شوند؛ بنابراین همان دستورهای SQL و همان مایگریشن‌هایی که روی گوشی اجرا می‌شوند، در تست هم آزموده می‌شوند.

```bash
flutter pub get
flutter test                 # همهٔ تست‌ها
flutter test test/wage_rules_test.dart
flutter test --coverage
```

در CI هر push و هر pull request این مجموعه اجرا می‌شود و خطا باعث توقف بیلد می‌گردد.

## چه چیزی پوشش داده شده

| موضوع | فایل‌ها |
|---|---|
| دیتابیس و مایگریشن | `database_roundtrip_test`، `stress_and_schema_test`، `entity_deletion_test`، `database_migration` (در `stress_and_schema`) |
| حسابداری و تراز | `accounting_engine_test`، `financial_rules_test`، `wage_and_notifications_test` |
| دستمزد و قرارداد | `wage_rules_test`، `wage_rounding_test`، `contract_rate_test`، `scenario_wage_flow_test`، `payroll_snapshot_test`، `shift_wage_test`، `salary_payment_no_project_test` |
| حضور و شیفت | `attendance_time_test`، `checkout_date_test`، `group_checkout_test`، `shift_break_test`، `home_and_group_checkin_test` |
| مالی | `money_parse_test`، `money_input_test`، `receipt_parser_test`، `bank_sms_parser_test` |
| رسید در همهٔ مسیرها | `receipt_paths_test` |
| اعلان‌ها | `notifications_plan_test`، `wage_and_notifications_test` |
| پشتیبان‌گیری | `auto_backup_test`، `drive_backup_test`، `demo_backup_test`، `demo_isolation_test` |
| خروجی و فایل | `exports_and_sound_test`، `employee_report_test`، `installer_test`، `update_service_test` |
| رابط کاربری | `widget_smoke_test`، `money_scope_test`، `money_visibility_test`، `expandable_row_test`، `help_widget_test`، `search_select_test`، `list_ordering_test` |
| متن و محتوا | `help_content_test`، `guide_and_messages_test`، `about_links_test`، `greeting_test`، `persian_utils_test`، `smart_search_test` |
| زیرساخت | `startup_permissions_test`، `auto_refresh_test`، `sound_always_on_test`، `backdrops_test`، `project_progress_test`، `integrity_rules_test`، `stock_image_service_test`، `time_parse_test`، `no_salary_section_test` |

## تست‌های مهم

**`shift_break_test`** — چند شیفت در یک روز، استراحت میان شیفت و محاسبهٔ دستمزد هر شیفت. این تست همچنین بررسی می‌کند که شمارهٔ نسخه در `pubspec.yaml`، `AppInfo.version` و متن ریلیز با هم هماهنگ باشند؛ با هر تغییر نسخه باید این فایل هم به‌روز شود.

**`wage_rounding_test`** — گرد کردن مبالغ کارکنان به ۵۰ هزار تومان، حالت نیمه، مبالغ منفی، اینکه مبلغ نهایی هر شیفت همیشه مضرب ۵۰ هزار است، مبلغ دقیق پیش از گرد کردن در گزارش باقی می‌ماند و گرد کردن روی تراکنش‌های مالی اثر ندارد. همین تست وجود کادر رسید در فرم واریز حقوق و ستون‌های رسید در دیتابیس را بررسی می‌کند.

**`wage_rules_test`** — تاریخ اعتبار نرخ، اصلاح تاریخ گذشته به امروز و اینکه تغییر نرخ آینده سوابق قبلی را تغییر نمی‌دهد.

**`scenario_wage_flow_test`** — سناریوی کامل: ثبت قرارداد، چند روز کارکرد، پرداخت جزئی، اضافه‌پرداخت و بررسی ماندهٔ نهایی.

**`accounting_engine_test`** — تراز بدهکار و بستانکار، کارت کارمند، سود و زیان پروژه و کدهای سلامت داده.

**`demo_isolation_test`** — دادهٔ نمایشی در دیتابیس جدا ساخته می‌شود و اطلاعات واقعی کاربر را لمس نمی‌کند.

**`help_content_test`** — هر قابلیت در راهنمای برنامه توضیح دارد و مسیر فایل ریلیز درست است.

**`exports_and_sound_test`** — مسیر خروجی گزارش (`Download/Mykar/<پروژه>`)، کدهای وضعیت باز کردن فایل و کانال‌های صدا/اعلان.

**`receipt_paths_test`** — قفل‌کردن وجود کادر رسید در همهٔ مسیرهای پول (دریافت/هزینه، واریز حقوق، انتقال، وصول چک، خرید و تعمیر ابزار، خرید انبار)، ذخیرهٔ ستون‌های رسید در هر سند، رسید تراکنش‌های ساخته‌شده از پیامک بانک و رفتار `ReceiptCapture`.

**`money_scope_test`** — هر صفحه‌ای که مبلغ نشان می‌دهد باید داخل `MoneyScope` باشد؛ همین تست جلوی لو رفتن عدد در حالت مخفی را می‌گیرد.

## قواعد نوشتن تست جدید

- هر تست دیتابیس، دیتابیس خودش را در حافظه می‌سازد (`inMemoryDatabasePath`) و بعد پاک می‌کند.
- برای بارگذاری داده‌های اولیه از helper موجود در `test/` استفاده کنید، نه از کپی دستی جدول‌ها.
- تاریخ‌ها را نسبی بنویسید (`DateTime.now()` منهای چند روز)، نه ثابت؛ وگرنه تست با گذشت زمان می‌شکند.
- assert روی متن فارسی مجاز است، ولی برای اعدادی که قالب‌بندی می‌شوند از `PersianUtils` استفاده کنید تا ارقام فارسی و لاتین قاطی نشوند.
- تست ویجت نباید به شبکه یا فایل‌سیستم بیرونی وابسته باشد.

## بررسی دستی پیش از انتشار

چند چیز را تست خودکار پوشش نمی‌دهد و بهتر است روی گوشی واقعی بررسی شود:

1. نصب نسخهٔ جدید روی نسخهٔ قبلی و باز شدن داده‌ها
2. پخش صدا در حالت بی‌صدا و با اعلان خاموش
3. باز کردن گزارش PDF از پوشهٔ دانلود با یک برنامهٔ PDF‌خوان
4. بازیابی یک پشتیبان رمزنگاری‌شده و بازگشت به دادهٔ قبلی
5. اتصال WebDAV یا Google Drive و آپلود نسخهٔ خودکار
6. رفتار صفحه در حالت تاریک و با فونت بزرگ سیستم
