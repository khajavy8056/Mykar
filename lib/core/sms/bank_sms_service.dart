import 'dart:io';

import 'package:flutter/services.dart';

import '../database/app_database.dart';
import '../providers.dart';
import '../settings/app_settings.dart';
import 'bank_sms_parser.dart';

/// اتصال پیامک‌های بانکی به حساب‌ها و ساخت خودکار تراکنش
///
/// منطق:
///  ۱) فقط پیامک‌های ورودی از زمان آخرین همگام‌سازی خوانده می‌شوند (سبک و سریع).
///  ۲) متن با [BankSmsParser] تحلیل می‌شود؛ پیامک‌های غیرتراکنشی (رمز پویا/تبلیغ)
///     کنار گذاشته می‌شوند.
///  ۳) حساب مقصد از چهار رقم آخر کارت/حساب یا کلیدواژه‌های اختصاصی حساب پیدا می‌شود.
///  ۴) هر پیامک فقط یک‌بار پردازش می‌شود (کلید یکتای sms_id) و یک تراکنش ساخته
///     می‌شود؛ پیامک‌های بدون حساب/مبهم در وضعیت «نیازمند بررسی» می‌مانند.
class BankSmsService {
  BankSmsService._();

  static const MethodChannel _channel = MethodChannel('com.mykar.app/native');

  static Future<bool> hasPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('hasSmsPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// درخواست اجازه؛ پس از بازگشت کاربر، وضعیت واقعی با [hasPermission] خوانده شود
  static Future<void> requestPermission() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('requestSmsPermission');
    } catch (_) {}
  }

  /// اعلان با صداي اختصاصی برنامه
  static Future<void> notify({required String title, required String body, String id = ''}) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('notifyBankSms', {'title': title, 'body': body, 'id': id});
    } catch (_) {}
  }

  /// فهرست پیامک‌های تازه از دستگاه
  static Future<List<Map<String, dynamic>>> _readInbox(DateTime since, {int limit = 300}) async {
    if (!Platform.isAndroid) return const [];
    try {
      final rows = await _channel.invokeMethod<List<dynamic>>('readInboxSms', {
        'since': since.millisecondsSinceEpoch,
        'limit': limit,
      });
      if (rows == null) return const [];
      return rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return const [];
    }
  }

  /// حساب‌هایی که کاربر برایشان اتصال پیامک را فعال کرده است
  static Future<List<Map<String, dynamic>>> activeAccounts() async {
    try {
      return await AppDatabase.query('accounts', where: 'sms_enabled = 1');
    } catch (_) {
      return const [];
    }
  }

  /// همگام‌سازی کامل: خواندن، تحلیل، تطبیق حساب و ساخت تراکنش
  static Future<SmsSyncResult> sync({DateTime? since, int limit = 300}) async {
    if (!Platform.isAndroid) {
      return const SmsSyncResult(ok: false, message: 'این قابلیت فقط روی اندروید کار می‌کند');
    }
    if (!await hasPermission()) {
      return const SmsSyncResult(ok: false, message: 'اجازه خواندن پیامک داده نشده است');
    }
    final accounts = await activeAccounts();
    if (accounts.isEmpty) {
      return const SmsSyncResult(ok: false, message: 'هیچ حسابی به پیامک متصل نشده است');
    }

    // شروع از آخرین همگام‌سازی یا ۱۴ روز پیش
    DateTime start = since ?? DateTime.now().subtract(const Duration(days: 14));
    if (since == null) {
      final latest = await _latestReceivedAt();
      if (latest != null) start = latest;
    }

    final inbox = await _readInbox(start, limit: limit);
    var imported = 0;
    var pending = 0;
    var ignored = 0;

    for (final sms in inbox) {
      final body = (sms['body'] ?? '') as String;
      final sender = (sms['sender'] ?? '') as String;
      final smsId = (sms['id'] ?? '').toString();
      final millis = (sms['date'] as num?)?.toInt() ?? 0;
      final receivedAt = millis > 0 ? DateTime.fromMillisecondsSinceEpoch(millis) : DateTime.now();

      if (smsId.isEmpty) continue;
      // تکراری؟ (هر پیامک فقط یک‌بار)
      final exists = await AppDatabase.query('bank_sms', where: 'sms_id = ?', whereArgs: [smsId], limit: 1);
      if (exists.isNotEmpty) continue;

      final parsed = BankSmsParser.parse(body, sender: sender);
      if (parsed == null) {
        ignored++;
        continue;
      }

      final account = _matchAccount(accounts, parsed, body, sender);
      final now = DateTime.now().toIso8601String();
      final rowId = uid('bsms');
      if (account == null) {
        await AppDatabase.insert('bank_sms', {
          'id': rowId,
          'sms_id': smsId,
          'sender': sender,
          'body': body,
          'received_at': receivedAt.toIso8601String(),
          'account_id': null,
          'amount': parsed.amount,
          'direction': parsed.direction,
          'balance_after': parsed.balanceAfter,
          'category': parsed.category,
          'status': 'نیازمند بررسی',
          'transaction_id': null,
          'created_at': now,
          'updated_at': now,
        });
        pending++;
        continue;
      }

      final txId = await _createTransaction(parsed, account, receivedAt, smsId);
      await AppDatabase.insert('bank_sms', {
        'id': rowId,
        'sms_id': smsId,
        'sender': sender,
        'body': body,
        'received_at': receivedAt.toIso8601String(),
        'account_id': account['id'],
        'amount': parsed.amount,
        'direction': parsed.direction,
        'balance_after': parsed.balanceAfter,
        'category': parsed.category,
        'status': 'ثبت‌شده',
        'transaction_id': txId,
        'created_at': now,
        'updated_at': now,
      });
      imported++;
    }

    // اعلان با صداي اختصاصی برای تراکنش‌های تازه
    if (imported > 0 && AppSettings.getBool(AppSettings.smsReminder, fallback: true)) {
      await notify(
        title: 'تراکنش بانکی ثبت شد',
        body: '$imported تراکنش از پیامک‌های بانکی به‌صورت خودکار ثبت شد',
        id: 'sms-${DateTime.now().millisecondsSinceEpoch}',
      );
    }

    if (accounts.isNotEmpty) {
      final now = DateTime.now().toIso8601String();
      for (final a in accounts) {
        await AppDatabase.update('accounts', {'sms_last_sync': now}, where: 'id = ?', whereArgs: [a['id']]);
      }
    }

    return SmsSyncResult(
      ok: true,
      imported: imported,
      pending: pending,
      ignored: ignored,
      message: imported == 0 && pending == 0
          ? 'پیامک تراکنشی تازه‌ای پیدا نشد'
          : '$imported تراکنش ثبت شد' + (pending > 0 ? ' • $pending مورد نیازمند بررسی' : ''),
    );
  }

  static Future<DateTime?> _latestReceivedAt() async {
    try {
      final rows = await AppDatabase.query('bank_sms', orderBy: 'received_at DESC', limit: 1);
      if (rows.isEmpty) return null;
      final raw = rows.first['received_at'] as String?;
      final dt = raw == null ? null : DateTime.tryParse(raw);
      return dt?.subtract(const Duration(minutes: 1));
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic>? _matchAccount(
    List<Map<String, dynamic>> accounts,
    ParsedBankSms parsed,
    String body,
    String sender,
  ) {
    // ۱) تطبیق با چهار رقم آخر کارت/حساب
    final tail = parsed.cardTail;
    if (tail != null) {
      for (final a in accounts) {
        final last4 = (a['last4'] ?? '').toString();
        final accNo = (a['account_number'] ?? '').toString();
        if (last4.isNotEmpty && last4 == tail) return a;
        if (accNo.isNotEmpty && accNo.endsWith(tail)) return a;
      }
    }
    // ۲) کلیدواژه‌های اختصاصی هر حساب (مثلاً نام برند یا شمارهٔ پایانه)
    for (final a in accounts) {
      final keywords = (a['sms_keywords'] ?? '').toString();
      if (keywords.isEmpty) continue;
      for (final k in keywords.split(RegExp(r'[,،\n]'))) {
        final key = k.trim();
        if (key.length < 3) continue;
        if (body.contains(key) || sender.contains(key)) return a;
      }
    }
    // ۳) اگر فقط یک حساب متصل باشد، همان حساب در نظر گرفته می‌شود
    if (accounts.length == 1) return accounts.first;
    return null;
  }

  static Future<String> _createTransaction(
    ParsedBankSms parsed,
    Map<String, dynamic> account,
    DateTime receivedAt,
    String smsId,
  ) async {
    final id = uid('tx');
    final now = DateTime.now().toIso8601String();
    final isIncome = parsed.direction == 'دریافت';
    await AppDatabase.insert('transactions', {
      'id': id,
      'type': isIncome ? 'دریافت' : 'پرداخت',
      'title': isIncome ? 'واریز بانکی (پیامک)' : 'برداشت بانکی (پیامک)',
      'amount': parsed.amount,
      'date': receivedAt.toIso8601String(),
      'time': '${receivedAt.hour.toString().padLeft(2, '0')}:${receivedAt.minute.toString().padLeft(2, '0')}',
      'account_id': account['id'],
      'category': parsed.category,
      'method': 'واریز',
      'source': 'bank_sms',
      'description': parsed.body.length > 300 ? parsed.body.substring(0, 300) : parsed.body,
      // متن همان پیامک بانکی، رسید این تراکنش است
      'receipt_text': parsed.body,
      'reference_number': smsId,
      'created_at': now,
      'updated_at': now,
    });
    return id;
  }

  /// ثبت یک پیامک «نیازمند بررسی» روی حساب انتخابی کاربر
  static Future<bool> attachToAccount(String bankSmsId, String accountId) async {
    try {
      final rows = await AppDatabase.query('bank_sms', where: 'id = ?', whereArgs: [bankSmsId], limit: 1);
      if (rows.isEmpty) return false;
      final row = rows.first;
      final amount = (row['amount'] as int?) ?? 0;
      final direction = (row['direction'] ?? 'پرداخت') as String;
      final body = (row['body'] ?? '') as String;
      final receivedAt = DateTime.tryParse((row['received_at'] ?? '') as String) ?? DateTime.now();
      if (amount <= 0) return false;
      final parsed = ParsedBankSms(
        amount: amount,
        direction: direction == 'دریافت' ? 'دریافت' : 'پرداخت',
        category: (row['category'] ?? 'پیامک بانکی') as String,
        body: body,
      );
      final accRows = await AppDatabase.query('accounts', where: 'id = ?', whereArgs: [accountId], limit: 1);
      if (accRows.isEmpty) return false;
      final txId = await _createTransaction(parsed, accRows.first, receivedAt, (row['sms_id'] ?? bankSmsId).toString());
      await AppDatabase.update(
        'bank_sms',
        {
          'account_id': accountId,
          'transaction_id': txId,
          'status': 'ثبت‌شده',
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [bankSmsId],
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// نادیده گرفتن یک پیامک
  static Future<void> dismiss(String bankSmsId) async {
    await AppDatabase.update(
      'bank_sms',
      {'status': 'نادیده‌گرفته‌شده', 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [bankSmsId],
    );
  }

  /// فهرست آخرین پیامک‌های تحلیل‌شده
  static Future<List<Map<String, dynamic>>> recent({int limit = 60, String? status}) async {
    try {
      return await AppDatabase.query(
        'bank_sms',
        where: status == null ? null : 'status = ?',
        whereArgs: status == null ? null : [status],
        orderBy: 'received_at DESC',
        limit: limit,
      );
    } catch (_) {
      return const [];
    }
  }
}

class SmsSyncResult {
  final bool ok;
  final String message;
  final int imported;
  final int pending;
  final int ignored;

  const SmsSyncResult({
    required this.ok,
    required this.message,
    this.imported = 0,
    this.pending = 0,
    this.ignored = 0,
  });
}
