# سند دیتابیس — Mykar

SQLite محلی (`mykar.db`) در `getApplicationDocumentsDirectory`. نسخه فعلی: **1**.
`PRAGMA foreign_keys = ON`, `PRAGMA journal_mode = WAL`.

## جداول

### accounts — حساب‌های بانکی و صندوق
| فیلد | نوع | توضیح |
|---|---|---|
| id | TEXT PK | شناسه |
| bank_name | TEXT | نام بانک / «صندوق» |
| title | TEXT | عنوان حساب |
| account_number | TEXT | شماره حساب |
| card_number | TEXT | شماره کارت (بدون فاصله) |
| sheba | TEXT | شبا |
| owner_name | TEXT | صاحب حساب |
| last4 | TEXT | چهار رقم پایانی (برای تطبیق رسید) |
| initial_balance | INTEGER | موجودی اولیه (تومان) |
| created_at / updated_at | TEXT | ISO-8601 |

### projects — پروژه‌ها
id, name, code, client_name, client_phone, province, city, address, activity_type, start_date, expected_end_date, actual_end_date, contract_amount, advance_amount, description, status, progress (0..100), created_at, updated_at

وضعیت‌ها: در حال برنامه‌ریزی | آماده شروع | فعال | متوقف | تکمیل‌شده | لغوشده

### employees — کارکنان
id, first_name, last_name, mobile, national_code, specialty, position, hire_date, wage_type (ساعتی/روزانه/ماهانه/پروژه‌ای), wage_rate, bank_info, description, photo_path, status, created_at, updated_at

### employee_rates — تاریخچه نرخ دستمزد
id, employee_id → employees, amount, wage_type, valid_from, valid_to (NULL = جاری), project_id, created_at
> قاعده: تغییر نرخ، رکورد قبلی را `valid_to` می‌زند و رکورد جدید می‌سازد ⇒ سوابق گذشته تغییر نمی‌کند.

### project_assignments — تخصیص نیرو
id, employee_id, project_id, role, start_date, end_date, custom_rate, description, created_at

### attendance — حضور و غیاب (چند بازه در روز)
id, employee_id, project_id, date, check_in, check_out, break_minutes, work_minutes, overtime_minutes, type (حضور/مرخصی/غیبت/مأموریت), note, created_at, updated_at
ایندکس: `(employee_id, date)`

### transactions — تراکنش‌های مالی
id, type (**دریافت | پرداخت | انتقال**), title, amount, date, time, account_id (مبدأ/حساب)، to_account_id (مقصد انتقال)، project_id, person_name, category, method, tracking_number, reference_number, description, receipt_text (متن خام رسید)، receipt_path, is_duplicate_check, created_at, updated_at

قواعد:
- `انتقال` فقط بین `account_id` و `to_account_id` جابه‌جا می‌کند و در درآمد/هزینه شمرده نمی‌شود.
- `receipt_text` متن اصلی رسید را برای حسابرسی نگه می‌دارد.

### tools — ابزار
id, name, code, category, brand, model, serial_number, quantity, purchase_price, purchase_date, health_status (سالم/نیازمند تعمیر/خراب/مفقود/اسقاط‌شده), location, location_type (انبار/پروژه), image_path, description, created_at, updated_at

### tool_events — رویدادهای ابزار (غیرقابل حذف بی‌ردپا)
id, tool_id, event_type (ثبت اولیه/انتقال/خرابی/تعمیر/مفقودی/خرید جایگزین/اسقاط), quantity, from_location, to_location, from_type, to_type, date, cost, description, photo_path, created_at

### inventory_items — اقلام انبار
id, name, code, category, unit, stock (انبار مرکزی), project_stock (مستقر در پروژه), purchase_price, min_stock, location, description, created_at, updated_at

### inventory_movements — گردش انبار
id, item_id, movement_type (خرید/تحویل به پروژه/مصرف/ضایعات), quantity, project_id, date, cost, description, created_at
> خرید ⇒ سند هزینه یک‌بار؛ تحویل به پروژه ⇒ بدون هزینه جدید.

### tasks — وظایف
id, title, description, project_id, due_date, priority (کم/متوسط/زیاد), status (انجام‌نشده/در حال انجام/متوقف/تکمیل‌شده), checklist, created_at, updated_at

### documents — اسناد
id, title, type, file_path, project_id, employee_id, transaction_id, tool_id, description, created_at

### salary_periods / salary_payments
salary_periods: id, title, start_date, end_date, created_at
salary_payments: id, employee_id, period_id, amount, date, time, account_id, method, tracking_number, description, created_at
> پرداخت حقوق، هزینه جدید نمی‌سازد؛ فقط نقدینگی و مانده را تغییر می‌دهد.
> هر پرداخت حقوق یک تراکنش با `source='salary'` و `employee_id` می‌سازد تا در دفتر حسابداری به بدهی کارمند منتقل شود.

### ستون‌های افزوده نسخه ۲ تراکنش‌ها
| فیلد | توضیح |
|---|---|
| employee_id | اتصال تراکنش به کارمند (پرداخت حقوق) |
| source | منبع سند: `salary` / `tool_purchase` / `inventory_purchase` |

## دفتر حسابداری مشتق‌شده (بدون جدول جدید)
`lib/core/accounting/accounting_engine.dart` از داده‌های بالا یک دفتر دوطرفه می‌سازد:
| کد | حساب |
|---|---|
| 1001 | نقد و بانک (به تفکیک هر حساب) |
| 1101 | مطالبات از کارفرما (به تفکیک پروژه) |
| 1201 | موجودی انبار |
| 1301 | ابزار و تجهیزات |
| 2001 | بدهی به کارکنان (به تفکیک هر کارمند) |
| 2101 | بدهی به کارفرما (پیش‌دریافت) |
| 3000 | سرمایه اولیه |
| 4001 / 4002 | درآمد پروژه / سایر درآمدها |
| 5001 / 5002 / 5003 / 5099 | هزینه پروژه / دستمزد / مصالح / هزینه عمومی |

قواعد تولید سند:
- دریافت ⇒ بدهکار بانک، بستانکار درآمد
- پرداخت عمومی ⇒ بدهکار هزینه، بستانکار بانک
- خرید ابزار/قطعه ⇒ بدهکار دارایی (نه هزینه)
- پرداخت حقوق ⇒ بدهکار بدهی کارمند (نه هزینه)
- کارکرد نیرو ⇒ بدهکار دستمزد پروژه، بستانکار بدهی کارمند (نرخ معتبر در تاریخ کارکرد)
- مصرف/تحویل مصالح ⇒ بدهکار هزینه مصالح پروژه، بستانکار موجودی انبار
- تعدیل تعهدی ⇒ تفاوت درآمد شناسایی‌شده با نقد دریافت‌شده به مطالبات/پیش‌دریافت منتقل می‌شود

### settings — تنظیمات key/value
### audit_log — تاریخچه تغییرات مهم
id, entity, entity_id, action, details, created_at

## قواعد محاسباتی
- موجودی حساب = `initial_balance` + دریافتی‌های همان حساب − پرداختی‌های همان حساب ± انتقال‌ها
- موجودی کل = مجموع حساب‌ها؛ انتقال روی آن اثر ندارد
- سود = درآمد تحقق‌یافته − هزینه تحقق‌یافته
- مانده کارمند = دستمزد تحقق‌یافته (کارکرد × نرخ معتبر) − مجموع پرداخت‌ها
  - مثبت: بدهی مجموعه · صفر: تسویه · منفی: اضافه‌پرداخت (درآمد نیست)
- خرید ابزار/قطعه ⇒ یک سند هزینه + یک رکورد دارایی/موجودی (نه دو هزینه)

## نسخه‌بندی و مایگریشن
`AppDatabase.dbVersion` و `_onUpgrade` برای افزودن جداول/ستون‌های آینده؛ همه تغییرات ساختاری در `onCreate` + مایگریشن متناظر نگه داشته می‌شوند.
