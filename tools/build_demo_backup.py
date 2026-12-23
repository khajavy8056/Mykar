#!/usr/bin/env python3
"""ساخت «بکاپ نمایشی» (دمو) برای برنامه کار و کاسبی من.

خروجی: demo/demo-backup.mkb  — همان قالب واقعی برنامه:
    [IV 16 بایت][AES-256-CBC(PKCS7) روی فایل zip]
    zip شامل: data/mykar.db  +  meta.json

کلید پیش‌فرض دقیقاً مثل lib/features/backup/backup_service.dart است
(۳۲ بایت اول تکرار «mykar-default-key»).

اجرا:  python3 tools/build_demo_backup.py
"""

import io
import json
import os
import re
import sqlite3
import struct
import zipfile
import zlib
from collections import OrderedDict
from datetime import date, datetime, timedelta

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DB_DART = os.path.join(ROOT, "lib", "core", "database", "app_database.dart")
OUT_DIR = os.path.join(ROOT, "demo")
OUT_FILE = os.path.join(OUT_DIR, "demo-backup.mkb")
DB_VERSION = 4
DEFAULT_KEY = b"mykar-default-key" * 3
KEY = DEFAULT_KEY[:32]


# ---------------------------------------------------------------- schema
def extract_schema():
    src = open(DB_DART, encoding="utf-8").read()
    blocks = re.findall(r"CREATE TABLE (?:IF NOT EXISTS )?(\w+)\s*\((.*?)\n\s*\)", src, re.S | re.I)
    tables = OrderedDict()
    for name, body in blocks:
        cols = []
        for line in body.splitlines():
            line = line.strip().rstrip(",")
            if not line:
                continue
            head = " ".join(line.split()[:2]).upper()
            if head.split()[0] in ("PRIMARY", "FOREIGN", "UNIQUE", "CHECK", "CONSTRAINT"):
                continue
            cols.append(line)
        tables.setdefault(name, [])
        have = [c.split()[0] for c in tables[name]]
        for c in cols:
            key = c.split()[0]
            if key not in have:
                tables[name].append(c)
                have.append(key)
    return tables


def create_db(tables, path):
    if os.path.exists(path):
        os.remove(path)
    con = sqlite3.connect(path)
    for name, cols in tables.items():
        ddl = "CREATE TABLE IF NOT EXISTS %s (\n  %s\n)" % (name, ",\n  ".join(cols))
        con.execute(ddl)
    con.commit()
    return con


# ---------------------------------------------------------------- helpers
def iso(d):
    return d.strftime("%Y-%m-%dT%H:%M:%S.000")


def day(d):
    return d.strftime("%Y-%m-%dT00:00:00.000")


def hm(minutes):
    return "%02d:%02d" % ((minutes // 60) % 24, minutes % 60)


def pid(kind, n):
    return "demo-%s-%d" % (kind, n)


TODAY = date(2026, 12, 22)
NOW = datetime(2026, 12, 22, 9, 0, 0)


def dt(days_ago):
    return NOW - timedelta(days=days_ago)


# ---------------------------------------------------------------- seed
def seed(con):
    c = con.cursor()
    counts = {}

    def insert(table, row):
        keys = list(row.keys())
        c.execute(
            "INSERT OR REPLACE INTO %s (%s) VALUES (%s)"
            % (table, ",".join(keys), ",".join("?" * len(keys))),
            [row[k] for k in keys],
        )
        counts[table] = counts.get(table, 0) + 1

    # ---- حساب‌ها
    accounts = [
        (1, "بانک ملت", "جاری شرکت", "6104337511112222", "2222", 180000000),
        (2, "بانک صادرات", "حساب پروژه‌ها", "6037997712345678", "5678", 95000000),
        (3, "بانک پارسیان", "حساب هزینه‌ها", "6221061100003333", "3333", 42000000),
    ]
    for i, bank, title, card, last4, bal in accounts:
        insert("accounts", {
            "id": pid("acc", i), "bank_name": bank, "title": title,
            "account_number": "123456789%d" % i, "card_number": card,
            "sheba": "IR12012000000012345678901%d" % i, "owner_name": "شرکت تاسیسات آریا",
            "last4": last4, "initial_balance": bal,
            "created_at": iso(dt(190)), "updated_at": iso(dt(0)),
        })
    acc = [pid("acc", i) for i in (1, 2, 3)]

    # ---- پروژه‌ها
    projects = [
        (1, "برج مسکونی نیلوفر", "PRJ-1401", "شرکت عمران پارس", "تهران", "تهران", "تاسیسات مکانیکی",
         4800000000, 960000000, 3600000000, "فعال", 62, "pi:0", "assets/backdrops/bd1.jpg", "#2563EB", 165, -70),
        (2, "مجتمع تجاری آفتاب", "PRJ-1402", "تعاونی مسکن آفتاب", "خراسان رضوی", "مشهد", "تاسیسات برقی",
         2950000000, 590000000, 2300000000, "فعال", 38, "pi:10", "assets/backdrops/bd3.jpg", "#0E9B8B", 95, -120),
        (3, "ویلاهای ساحلی چالوس", "PRJ-1403", "آقای رضایی", "مازندران", "چالوس", "تاسیسات کامل",
         1450000000, 300000000, 1100000000, "تکمیل‌شده", 100, "pi:28", "assets/backdrops/bd2.jpg", "#F59E0B", 300, 40),
        (4, "بیمارستان تخصصی مهر", "PRJ-1404", "بنیاد سلامت مهر", "اصفهان", "اصفهان", "تاسیسات بیمارستانی",
         6200000000, 1240000000, 4800000000, "در حال برنامه‌ریزی", 8, "pi:13", "assets/backdrops/bd5.jpg", "#7C3AED", 20, -400),
    ]
    for p in projects:
        i, name, code, client, prov, city, act, contract, adv, budget, status, prog, icon, bd, color, st, en = p
        insert("projects", {
            "id": pid("prj", i), "name": name, "code": code, "client_name": client,
            "client_phone": "0912123456%d" % i, "province": prov, "city": city,
            "address": "%s، خیابان اصلی" % city, "activity_type": act,
            "start_date": iso(dt(st)), "expected_end_date": iso(dt(en)),
            "actual_end_date": iso(dt(en)) if status == "تکمیل‌شده" else None,
            "contract_amount": contract, "advance_amount": adv, "budget_amount": budget,
            "description": "%s — %s" % (name, act), "status": status, "progress": prog,
            "icon_key": icon, "backdrop_key": bd, "color_key": color,
            "created_at": iso(dt(st)), "updated_at": iso(dt(3)),
        })
    prj = [pid("prj", i) for i in (1, 2, 3, 4)]

    # ---- کارکنان
    employees = [
        (1, "محمدصدیق", "خواجوی", "لوله‌کش", "سرپرست تیم", "روزمزد", 1800000, 320000, "assets/avatars/av1.jpg", "#0B3D66"),
        (2, "حسین", "کجینی", "برقکار", "تکنسین برق", "روزمزد", 1500000, 280000, "assets/avatars/av4.jpg", "#2563EB"),
        (3, "مریم", "رضایی", "مهندس مکانیک", "ناظر فنی", "ساعتی", 320000, 0, "assets/avatars/av2.jpg", "#7C3AED"),
        (4, "علی", "محمدی", "جوشکار", "جوشکار درجه یک", "روزمزد", 1350000, 240000, "assets/avatars/av3.jpg", "#0E9B8B"),
        (5, "رضا", "اکبری", "تاسیسات", "کمک‌کار", "روزمزد", 950000, 180000, "assets/avatars/av1.jpg", "#F59E0B"),
        (6, "سمانه", "نوری", "حسابداری", "کارشناس مالی", "ساعتی", 210000, 0, "assets/avatars/av2.jpg", "#E11D48"),
    ]
    emp = []
    for i, fname, lname, spec, pos, wtype, rate, ot, avatar, color in employees:
        hire = dt(240 - (i - 1) * 12)
        insert("employees", {
            "id": pid("emp", i), "first_name": fname, "last_name": lname,
            "mobile": "0912%07d" % (1000000 + i * 137), "national_code": "00%08d" % (12345678 + i * 971),
            "specialty": spec, "position": pos, "hire_date": iso(hire),
            "wage_type": wtype, "wage_rate": rate, "overtime_rate": ot, "daily_hours": 8,
            "bank_info": "%s — 6100 **** %d" % ("بانک ملت" if i % 2 else "بانک صادرات", 2200 + i * 13),
            "description": "%s — %s" % (spec, pos), "photo_path": None, "status": "فعال",
            "avatar_key": avatar, "color_key": color,
            "created_at": iso(hire), "updated_at": iso(dt(0)),
        })
        insert("employee_rates", {
            "id": pid("rate", i), "employee_id": pid("emp", i), "amount": rate,
            "wage_type": wtype, "valid_from": iso(hire), "valid_to": None,
            "project_id": None, "created_at": iso(hire),
        })
        emp.append(pid("emp", i))

    # ---- حضور و غیاب ۱۵۰ روز
    n = 0
    rnd = 7
    for d in range(150, -1, -1):
        cur = TODAY - timedelta(days=d)
        if cur.weekday() == 4:  # جمعه
            continue
        team = 2 + (d % 3)
        used = set()
        for k in range(team):
            rnd = (rnd * 1103515245 + 12345) % (2 ** 31)
            ei = rnd % 4
            if ei in used:
                continue
            used.add(ei)
            rnd = (rnd * 1103515245 + 12345) % (2 ** 31)
            pi = rnd % 3
            if d > 40 and pi == 1:
                continue
            start = 7 * 60 + 15 + (rnd % 50)
            work = 470 + (rnd % 130)
            total = work + 30
            overtime = work - 480 if work > 480 else 0
            normal = work - overtime
            n += 1
            insert("attendance", {
                "id": pid("att", n), "employee_id": emp[ei], "project_id": prj[pi],
                "date": day(cur), "check_in": hm(start), "check_out": hm(start + total),
                "break_minutes": 30, "work_minutes": normal, "overtime_minutes": overtime,
                "type": "حضور", "status": "بسته",
                "note": "اضافه‌کاری برای تحویل مرحله" if overtime else "",
                "created_at": iso(datetime.combine(cur, datetime.min.time())),
                "updated_at": iso(datetime.combine(cur, datetime.min.time())),
            })
    for i in (0, 1):
        insert("attendance", {
            "id": pid("att-open", i + 1), "employee_id": emp[i], "project_id": prj[0],
            "date": day(TODAY), "check_in": hm(460 + i * 25), "check_out": None,
            "break_minutes": 0, "work_minutes": 0, "overtime_minutes": 0,
            "type": "حضور", "status": "باز", "note": "",
            "created_at": iso(NOW), "updated_at": iso(NOW),
        })

    # ---- تراکنش‌ها
    tx = 0

    def transaction(ttype, title, amount, days_ago, account, project=None, person=None,
                    category=None, method="واریز", description=None, employee=None, source=None):
        nonlocal tx
        tx += 1
        insert("transactions", {
            "id": pid("tx", tx), "type": ttype, "title": title, "amount": amount,
            "date": iso(dt(days_ago)), "time": hm(9 * 60 + (days_ago * 7) % 480),
            "account_id": account, "to_account_id": None, "project_id": project,
            "person_name": person, "category": category, "method": method,
            "tracking_number": "%06d" % (100000 + (days_ago * 37) % 899999),
            "reference_number": "%012d" % (600000000000 + days_ago * 7919),
            "description": description, "receipt_text": None, "receipt_path": None,
            "employee_id": employee, "source": source, "is_duplicate_check": 0,
            "created_at": iso(dt(days_ago)), "updated_at": iso(dt(days_ago)),
        })

    milestones = [
        ("دریافت مرحله اول", 720000000, 0, 130),
        ("دریافت مرحله دوم", 960000000, 0, 114),
        ("دریافت مرحله سوم", 480000000, 0, 98),
        ("دریافت پیش‌پرداخت", 590000000, 1, 82),
        ("دریافت صورت‌وضعیت ۱", 450000000, 1, 66),
        ("دریافت صورت‌وضعیت ۲", 320000000, 1, 50),
        ("تسویه نهایی", 1450000000, 2, 34),
    ]
    clients = {0: "شرکت عمران پارس", 1: "تعاونی مسکن آفتاب", 2: "آقای رضایی"}
    for i, (title, amount, pidx, days) in enumerate(milestones):
        transaction("دریافت", title, amount, days, acc[i % 2], prj[pidx], clients[pidx],
                    "پیش‌پرداخت" if i == 0 else "دریافت مرحله‌ای",
                    description="واریز کارفرما بابت %s" % projects[pidx][1])

    expenses = [
        ("خرید لوله و اتصالات", "خرید قطعات", 185000000, 0, "فروشگاه تاسیسات مهر"),
        ("خرید کابل و سیم", "خرید قطعات", 96000000, 1, "بازرگانی آریا"),
        ("حمل‌ونقل مصالح", "حمل‌ونقل", 14000000, 0, "شرکت حمل بار"),
        ("خرید شیرآلات", "خرید قطعات", 62000000, 0, "فروشگاه تاسیسات مهر"),
        ("تعمیر دستگاه جوش", "تعمیرات", 8500000, 1, "بازرگانی آریا"),
        ("هزینه اداری و دفتری", "هزینه اداری", 12000000, None, "مالک انبار"),
        ("خرید تابلو برق", "خرید قطعات", 78000000, 1, "بازرگانی آریا"),
        ("اجاره انبار", "هزینه اداری", 22000000, None, "مالک انبار"),
        ("خرید پمپ سیرکولاسیون", "خرید قطعات", 54000000, 0, "فروشگاه تاسیسات مهر"),
    ]
    k = 0
    for title, cat, amount, pidx, person in expenses:
        for rep in range(2):
            k += 1
            transaction("پرداخت", title, amount + rep * 2500000, 140 - k * 6,
                        acc[(k + rep) % 3],
                        prj[pidx] if pidx is not None else None, person, cat,
                        method="کارت به کارت" if k % 2 else "واریز",
                        description="%s — %s" % (title, projects[pidx][1] if pidx is not None else "اداری"))

    # ---- دوره‌های حقوق
    periods = [(1, "دوره ماه اول", 120), (2, "دوره ماه دوم", 90),
               (3, "دوره ماه سوم", 60), (4, "دوره ماه چهارم", 30)]
    for i, title, days in periods:
        insert("salary_periods", {
            "id": pid("per", i), "title": title,
            "start_date": iso(dt(days + 29)), "end_date": iso(dt(days)),
            "created_at": iso(dt(days + 29)),
        })

    pay = 0
    for m in range(4):
        for idx in range(6):
            if idx > 3 and m % 2:
                continue
            pay += 1
            amount = 24000000 + (m * 3 + idx) * 500000
            eid = emp[idx]
            name = "%s %s" % (employees[idx][1], employees[idx][2])
            insert("salary_payments", {
                "id": pid("pay", pay), "employee_id": eid, "period_id": pid("per", m + 1),
                "amount": amount, "date": iso(dt(118 - m * 30)), "time": hm(600),
                "account_id": acc[idx % 3], "method": "واریز",
                "tracking_number": "%06d" % (200000 + pay * 137),
                "description": "پرداخت حقوق %s" % name,
                "created_at": iso(dt(118 - m * 30)),
            })
            transaction("پرداخت", "پرداخت حقوق %s" % name, amount, 118 - m * 30,
                        acc[idx % 3], employee=eid, category="حقوق و دستمزد",
                        source="salary", person=name,
                        description="تسویه بدهی حقوق — هزینه جدید نیست")

    # ---- پاداش و جریمه
    for i, (eid, kind, amount, days, reason, pidx) in enumerate([
        (0, "پاداش", 3500000, 45, "تحویل مرحله یک پروژه پیش از موعد", 0),
        (3, "پاداش", 2000000, 20, "کیفیت بالای جوشکاری", 1),
        (4, "جریمه", 700000, 12, "تأخیر مکرر در شروع کار", 1),
    ]):
        insert("employee_adjustments", {
            "id": pid("adj", i + 1), "employee_id": emp[eid], "kind": kind,
            "amount": amount, "date": iso(dt(days)), "reason": reason,
            "project_id": prj[pidx], "transaction_id": None,
            "created_at": iso(dt(days)), "updated_at": iso(dt(days)),
        })

    # ---- ابزارها + موجودی چندمحلی
    tools = [
        (1, "دریل چکشی بوش", "DRL-01", "ابزار برقی", 8, 4800000, "ti:1", "#F59E0B"),
        (2, "دستگاه جوش اینورتر", "WLD-02", "جوشکاری", 5, 12500000, "ti:2", "#E11D48"),
        (3, "پمپ تست فشار", "PMP-03", "تاسیسات", 3, 9200000, "ti:11", "#0E9B8B"),
        (4, "نردبان آلومینیومی", "LDR-04", "تجهیزات ایمنی", 12, 2600000, "ti:21", "#2563EB"),
        (5, "مولتی‌متر دیجیتال", "MLT-05", "ابزار دقیق", 6, 3100000, "ti:4", "#7C3AED"),
        (6, "کمپرسور هوا", "CMP-06", "تاسیسات", 2, 28500000, "ti:13", "#0B3D66"),
    ]
    loc = 0
    for i, name, code, cat, qty, price, icon, color in tools:
        tid = pid("tool", i)
        insert("tools", {
            "id": tid, "name": name, "code": code, "category": cat,
            "brand": "بوش" if i % 2 else "استانلی", "model": "MX-%d" % (100 + i),
            "serial_number": "SN-%d" % (2024000 + i * 37), "quantity": qty,
            "purchase_price": price, "purchase_date": iso(dt(200 - i * 10)),
            "health_status": "نیازمند تعمیر" if i == 5 else "سالم",
            "location": "انبار مرکزی", "location_type": "انبار",
            "current_project_id": None, "return_due_date": None, "image_path": None,
            "icon_key": icon, "color_key": color, "description": "%s — %s" % (name, cat),
            "created_at": iso(dt(200 - i * 10)), "updated_at": iso(dt(0)),
        })
        remaining = qty
        in_projects = 2 if qty >= 6 else 1
        for k2 in range(in_projects):
            pool = remaining - 1
            if pool <= 0:
                break
            share = max(1, pool // (in_projects - k2))
            loc += 1
            insert("tool_stock", {
                "id": pid("ts", loc), "tool_id": tid, "location_type": "پروژه",
                "project_id": prj[k2], "quantity": share,
                "updated_at": iso(dt(30 - k2 * 5)),
            })
            insert("tool_events", {
                "id": pid("tev", loc), "tool_id": tid, "event_type": "انتقال",
                "quantity": share, "from_location": "انبار مرکزی", "from_type": "انبار",
                "to_location": projects[k2][1], "to_type": "پروژه",
                "date": iso(dt(30 - k2 * 5)), "cost": None,
                "description": "تحویل به پروژه", "photo_path": None,
                "created_at": iso(dt(30 - k2 * 5)),
            })
            remaining -= share
        loc += 1
        insert("tool_stock", {
            "id": pid("ts", loc), "tool_id": tid, "location_type": "انبار",
            "project_id": None, "quantity": max(1, remaining),
            "updated_at": iso(dt(10)),
        })
        insert("tool_events", {
            "id": pid("tev", 100 + i), "tool_id": tid, "event_type": "ثبت اولیه",
            "quantity": qty, "from_location": None, "from_type": None,
            "to_location": "انبار مرکزی", "to_type": "انبار",
            "date": iso(dt(200 - i * 10)), "cost": price * qty,
            "description": "ثبت اولیه در انبار مرکزی", "photo_path": None,
            "created_at": iso(dt(200 - i * 10)),
        })

    # ---- انبار قطعات
    items = [
        (1, "لوله مسی ⅝ اینچ", "ITM-01", "لوله", "متر", 240, 60, 185000),
        (2, "شیر توپی ۱ اینچ", "ITM-02", "شیرآلات", "عدد", 80, 20, 320000),
        (3, "کابل NYA ۲.۵", "ITM-03", "کابل", "متر", 500, 100, 48000),
        (4, "تابلو برق ۱۲ خط", "ITM-04", "تابلو", "عدد", 12, 4, 4200000),
        (5, "عایق حرارتی", "ITM-05", "عایق", "رول", 18, 6, 950000),
    ]
    for i, name, code, cat, unit, stock, min_stock, price in items:
        iid = pid("itm", i)
        insert("inventory_items", {
            "id": iid, "name": name, "code": code, "category": cat, "unit": unit,
            "stock": stock, "project_stock": 0, "purchase_price": price,
            "min_stock": min_stock, "location": "انبار مرکزی",
            "description": "%s — %s" % (name, cat),
            "created_at": iso(dt(180)), "updated_at": iso(dt(0)),
        })
        insert("inventory_movements", {
            "id": pid("mv", i), "item_id": iid, "movement_type": "خرید",
            "quantity": stock, "project_id": None, "date": iso(dt(150 - i * 8)),
            "cost": price * stock, "description": "خرید اولیه",
            "created_at": iso(dt(150 - i * 8)),
        })
        insert("inventory_movements", {
            "id": pid("mv", 100 + i), "item_id": iid, "movement_type": "تحویل به پروژه",
            "quantity": stock // 4, "project_id": prj[i % 2], "date": iso(dt(40 - i * 3)),
            "cost": None, "description": "تحویل به پروژه",
            "created_at": iso(dt(40 - i * 3)),
        })

    # ---- چک‌ها
    cheques = [
        (1, "دریافتی", "452189", 850000000, "بانک ملت", "شرکت عمران پارس", 5),
        (2, "دریافتی", "771203", 420000000, "بانک صادرات", "تعاونی مسکن آفتاب", 25),
        (3, "صادره", "993401", 310000000, "بانک ملت", "بازرگانی آریا", 3),
        (4, "صادره", "993402", 160000000, "بانک پارسیان", "فروشگاه تاسیسات مهر", -12),
    ]
    for i, direction, number, amount, bank, party, due in cheques:
        insert("cheques", {
            "id": pid("chq", i), "direction": direction, "cheque_number": number,
            "amount": amount, "issue_date": iso(dt(40)),
            "due_date": iso(dt(-due)), "bank_name": bank,
            "issuer_name": party if direction == "دریافتی" else "شرکت تاسیسات آریا",
            "receiver_name": "شرکت تاسیسات آریا" if direction == "دریافتی" else party,
            "account_id": acc[0], "project_id": prj[0], "status": "در جریان",
            "description": "چک %s — %s" % (direction, party), "settled_date": None,
            "transaction_id": None, "created_at": iso(dt(40)), "updated_at": iso(dt(0)),
        })

    # ---- وظایف
    tasks = [
        (1, "نصب رایزرهای طبقه ۵ تا ۸", 0, -6, "بالا", "انجام‌نشده"),
        (2, "تست فشار لوله‌کشی", 0, 3, "بالا", "در حال انجام"),
        (3, "تحویل مدارک فنی به کارفرما", 0, 12, "متوسط", "انجام‌نشده"),
        (4, "نصب تابلوهای برق طبقه همکف", 1, -2, "بالا", "در حال انجام"),
        (5, "خرید کابل باقی‌مانده", 1, 5, "متوسط", "انجام‌نشده"),
        (6, "بررسی نقشه‌های بیمارستان", 3, 9, "بالا", "انجام‌نشده"),
        (7, "تسویه صورت‌وضعیت", 1, 1, "بالا", "انجام‌نشده"),
        (8, "بازدید ایمنی کارگاه", 0, 7, "متوسط", "انجام‌نشده"),
        (9, "تحویل ابزار به انبار", 1, -1, "پایین", "انجام‌نشده"),
        (10, "گزارش پیشرفت هفتگی", 0, 2, "متوسط", "انجام‌نشده"),
    ]
    for i, title, pidx, due, priority, status in tasks:
        insert("tasks", {
            "id": pid("task", i), "title": title,
            "description": "وظیفه مرتبط با %s" % projects[pidx][1],
            "project_id": prj[pidx], "due_date": iso(dt(-due)), "priority": priority,
            "status": status, "checklist": None,
            "created_at": iso(dt(20)), "updated_at": iso(dt(2)),
        })

    # ---- تنظیمات پایه
    for key, value in [("app_name", "کار و کاسبی من"), ("theme", "light"), ("currency", "تومان")]:
        insert("settings", {"key": key, "value": value})

    con.commit()
    return counts


# ---------------------------------------------------------------- crypto
def aes_cbc_encrypt(key, iv, data):
    """AES-256-CBC + PKCS7 — معادل رمزنگاری Dart (encrypt/AESMode.cbc)"""
    try:
        from Crypto.Cipher import AES
        from Crypto.Util.Padding import pad
        return AES.new(key, AES.MODE_CBC, iv).encrypt(pad(data, 16))
    except ImportError:
        pass
    # مسیر جایگزین: openssl
    import subprocess
    import tempfile
    with tempfile.NamedTemporaryFile(delete=False) as fin, tempfile.NamedTemporaryFile(delete=False) as fout:
        fin.write(data)
        fin.flush()
        subprocess.run(
            ["openssl", "enc", "-aes-256-cbc", "-nosalt", "-K", key.hex(), "-iv", iv.hex(),
             "-in", fin.name, "-out", fout.name],
            check=True,
        )
        out = open(fout.name, "rb").read()
    os.unlink(fin.name)
    os.unlink(fout.name)
    return out


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    tmp_db = os.path.join(OUT_DIR, "_build.db")
    tables = extract_schema()
    con = create_db(tables, tmp_db)
    counts = seed(con)
    con.execute("PRAGMA user_version = %d" % DB_VERSION)
    con.commit()
    con.execute("VACUUM")
    con.close()

    meta = {
        "app": "Mykar",
        "version": 1,
        "dbVersion": DB_VERSION,
        "createdAt": NOW.isoformat() + "Z",
        "encrypted": True,
        "note": "داده نمایشی چندماهه برای ارائه به کارفرما",
    }
    zip_bytes = io.BytesIO()
    with zipfile.ZipFile(zip_bytes, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("meta.json", json.dumps(meta, ensure_ascii=False))
        z.write(tmp_db, "data/mykar.db")
    raw = zip_bytes.getvalue()

    iv = bytes.fromhex("00112233445566778899aabbccddeeff")
    payload = bytes(iv) + aes_cbc_encrypt(KEY, iv, raw)
    with open(OUT_FILE, "wb") as f:
        f.write(payload)
    os.remove(tmp_db)

    total = sum(counts.values())
    print("فایل ساخته شد:", OUT_FILE)
    print("حجم: %.1f کیلوبایت" % (len(payload) / 1024))
    print("جدول‌ها (%d):" % len(tables), ", ".join(tables.keys()))
    print("رکوردها (%d):" % total)
    for t in sorted(counts):
        print("  %-24s %d" % (t, counts[t]))


if __name__ == "__main__":
    main()
