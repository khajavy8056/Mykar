# دیتابیس

داده‌ها در یک فایل SQLite به نام `mykar.db` داخل پوشهٔ اسناد برنامه (`getApplicationDocumentsDirectory`) ذخیره می‌شوند. فایل دیتابیس به همراه فایل‌های پیوست در پشتیبان قرار می‌گیرد.

- نسخهٔ ساختار: `AppDatabase.dbVersion` = **۱۰**
- تنظیمات اتصال: `PRAGMA foreign_keys = ON` و `PRAGMA journal_mode = WAL`
- همهٔ تاریخ‌ها `yyyy-MM-dd` و ساعت‌ها `HH:mm` هستند؛ مبلغ‌ها در ستون‌های `INTEGER` به تومان نگه داشته می‌شوند.
- شناسه‌ها `TEXT` (UUID) هستند؛ دو استثنا: جدول `settings` با کلید متنی و رکوردهای نمایشی که پیشوند `demo-` دارند.

## جدول‌ها

### پول و طرف حساب

| جدول | نقش | ستون‌های مهم |
|---|---|---|
| `accounts` | حساب بانکی و صندوق | `bank_name`, `title`, `account_number`, `card_number`, `sheba`, `last4`, `initial_balance` |
| `transactions` | دریافت، پرداخت و انتقال | `type`, `amount`, `date`, `time`, `account_id`, `to_account_id`, `project_id`, `employee_id`, `category`, `method`, `tracking_number`, `receipt_text`, `source` |
| `cheques` | چک دریافتی و صادره | `direction`, `cheque_number`, `amount`, `issue_date`, `due_date`, `status`, `settled_date`, `transaction_id` |
| `employee_adjustments` | پاداش و جریمه | `kind`, `amount`, `date`, `reason`, `project_id`, `transaction_id` |
| `bank_sms` | پیامک‌های بانکی پردازش‌شده | `sms_id` (یکتا), `sender`, `body`, `amount`, `direction`, `account_id`, `status`, `transaction_id` |

`transactions.type` یکی از سه مقدار «دریافت»، «پرداخت» یا «انتقال» است. انتقال فقط بین دو حساب جابه‌جایی می‌کند و در درآمد/هزینه شمرده نمی‌شود. ستون `source` منبع سند را نگه می‌دارد (`salary`، `tool_purchase`، `inventory_purchase`، `bank_sms`).

### پروژه و نیرو

| جدول | نقش | ستون‌های مهم |
|---|---|---|
| `projects` | پروندهٔ پروژه | `client_name`, `contract_amount`, `advance_amount`, `budget_amount`, `start_date`, `expected_end_date`, `status`, `progress`, `icon_key`, `backdrop_key` |
| `employees` | پروندهٔ نیرو | `first_name`, `last_name`, `mobile`, `national_code`, `specialty`, `wage_type`, `wage_rate`, `overtime_rate`, `daily_hours`, `photo_path`, `status`, `avatar_key` |
| `employee_rates` | تاریخچهٔ نرخ دستمزد | `amount`, `wage_type`, `valid_from`, `valid_to`, `project_id` |
| `project_assignments` | تخصیص نیرو به پروژه | `employee_id`, `project_id`, `role`, `start_date`, `end_date`, `custom_rate` |
| `project_contracts` | قرارداد نیرو در یک پروژه | `wage_type`, `rate`, `daily_hours`, `overtime_rate`, `effective_from`, `status` |
| `activity_log` | رویدادهای مهم پروژه و نیرو | `entity_type`, `entity_id`, `action`, `before_value`, `after_value`, `actor` |

قاعدهٔ نرخ: هر تغییر دستمزد یک رکورد جدید با تاریخ اعتبار می‌سازد؛ رکورد قبلی `valid_to` می‌گیرد و حذف نمی‌شود. بنابراین کارکرد گذشته هرگز بازمحاسبه نمی‌شود.

### حضور و دستمزد

| جدول | نقش | ستون‌های مهم |
|---|---|---|
| `attendance` | هر بازهٔ کار در یک روز | `employee_id`, `project_id`, `date`, `check_in`, `check_out`, `break_minutes`, `break_started_at`, `work_minutes`, `overtime_minutes`, `type`, `status`, `shift_wage`, `shift_wage_source`, `shift_base_rate` |
| `salary_periods` | دورهٔ حقوق (تاریخی) | `title`, `start_date`, `end_date` |
| `salary_payments` | پرداخت به نیرو | `employee_id`, `amount`, `date`, `time`, `account_id`, `method`, `tracking_number`, `receipt_text`, `receipt_path`, `project_id` |
| `payroll_snapshots` | عکس لحظه‌ای محاسبهٔ دوره | `employee_id`, `from_date`, `to_date`, `days`, `minutes`, `amount`, `rate` |

یک روز می‌تواند چند رکورد `attendance` داشته باشد (چند شیفت). رکوردی که `check_out` آن خالی است «باز» است و در ثبت دوباره همان روز یا هشدار «حضور باز» دیده می‌شود. `shift_wage` فقط زمانی پر می‌شود که کاربر دستمزد همان شیفت را دستی تعیین کرده باشد؛ در غیر این صورت محاسبه از نرخ قرارداد انجام می‌شود و `shift_wage_source` مقدار `contract` می‌گیرد.

ایندکس‌ها: `(employee_id, date)` و `(project_id, date)` روی `attendance`، `(date)` روی `transactions`، `(due_date, status)` روی `cheques`.

### ابزار و انبار

| جدول | نقش | ستون‌های مهم |
|---|---|---|
| `tools` | شناسنامهٔ ابزار | `quantity`, `purchase_price`, `health_status`, `location_type`, `current_project_id`, `return_due_date`, `image_path` |
| `tool_stock` | موجودی ابزار در هر محل | `tool_id`, `location_type`, `project_id`, `quantity` |
| `tool_events` | تاریخچهٔ رویداد ابزار | `event_type`, `quantity`, `from_location`, `to_location`, `cost`, `photo_path` |
| `inventory_items` | کالای انبار | `unit`, `stock`, `project_stock`, `purchase_price`, `min_stock` |
| `inventory_movements` | گردش کالا | `movement_type`, `quantity`, `project_id`, `cost` |

موجودی هر ابزار از جمع `tool_stock` به دست می‌آید، نه از یک عدد واحد؛ به همین دلیل انتقال بین انبار و پروژه همیشه قابل ردیابی است.

### سایر

| جدول | نقش |
|---|---|
| `tasks` | وظایف با `priority`، `due_date`، `status`، `checklist` |
| `documents` | پیوست فایل با اتصال اختیاری به پروژه، نیرو، تراکنش یا ابزار |
| `notifications` | اعلان‌ها با `rule_key`، `dedupe_key`، `severity`، `is_read`، `snoozed_until`، `resolved_at` |
| `settings` | تنظیمات کلید/مقدار (تم، قفل، پشتیبان، WebDAV، Drive) |
| `audit_log` | حسابرسی تغییرات حساس (`entity`, `action`, `details`) |
| `image_cache` | کش تصویر ابزار (`query`, `url`, `local_path`) |

## روابط اصلی

```
accounts ──< transactions >── projects
                 │                │
                 │                ├──< project_contracts >── employees
                 │                │                             │
                 │                └──< attendance >────────────┘
                 │                                              │
                 └──< salary_payments >─────────────────────────┘

tools ──< tool_stock
      └──< tool_events
inventory_items ──< inventory_movements
```

حذف پروژه یا نیرو با حذف آبشاری رکوردهای وابسته انجام نمی‌شود؛ برنامه پیش از حذف، وابستگی‌ها را بررسی و پیام راهنما نشان می‌دهد تا سابقهٔ مالی از دست نرود.

## نسخه‌بندی و مایگریشن

`AppDatabase` دو مسیر دارد که همیشه هم‌زمان به‌روز می‌شوند:

1. `_onCreate`: ساخت کامل ساختار برای نصب تازه.
2. `_onUpgrade`: مایگریشن گام‌به‌گام از هر نسخهٔ قبلی تا نسخهٔ جاری.

نسخه‌های مهم:

| نسخه | تغییر |
|---|---|
| ۲ | جدول ابزار و رویدادهای آن |
| ۳ | جدول `notifications` |
| ۴ | انبار، وظایف و اسناد |
| ۵ | قرارداد پروژه‌محور و تاریخچهٔ نرخ |
| ۶ | `activity_log` |
| ۷ | `payroll_snapshots` |
| ۸ | `tool_stock`، `employee_adjustments`، `bank_sms`، `image_cache` |
| ۹ | ستون‌های چند شیفت: `break_started_at`، `shift_wage`، `shift_wage_source`، `shift_base_rate`، `status` |
| ۱۰ | ستون‌های رسید واریز حقوق: `receipt_text`، `receipt_path` در `salary_payments` |

قاعده‌های توسعه:

- هر ستون جدید باید `NOT NULL DEFAULT ...` داشته باشد یا nullable باشد؛ مایگریشن نباید دادهٔ موجود را بازنویسی کند.
- ستون حذف نمی‌شود؛ اگر لازم شد، رها می‌شود تا مایگریشن‌های قدیمی نشکنند.
- پس از هر تغییر ساختار، `test/database_migration_test.dart` و `test/database_repair_test.dart` باید سبز بمانند.

## ترمیم خودکار

اگر فایل دیتابیس ناقص یا خراب باشد (بستن ناگهانی برنامه، قطع برق)، `AppDatabase.repair()` ساختار را با `CREATE TABLE IF NOT EXISTS` بازسازی می‌کند و ستون‌های گمشده را با `ALTER TABLE` اضافه می‌کند؛ در این حالت پیام «دیتابیس ترمیم شد» به کاربر نشان داده می‌شود و پیش از ترمیم یک نسخهٔ پشتیبان از فایل فعلی گرفته می‌شود.
