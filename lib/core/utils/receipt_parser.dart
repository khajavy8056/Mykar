/// تحلیل آفلاین متن رسید بانکی — استخراج مبلغ، تاریخ، پیگیری، کارت‌ها
/// ماژولار و قابل توسعه برای هر بانک
class ParsedReceipt {
  int? amount;
  String? amountUnit; // ریال یا تومان
  String? date;
  String? time;
  String? trackingNumber;
  String? referenceNumber;
  String? transactionId;
  String? transactionType; // واریز / برداشت / انتقال
  String? bankName;
  String? sourceName;
  String? sourceCard;
  String? sourceAccount;
  String? destName;
  String? destCard;
  String? destAccount;
  String? description;
  String? rawText;
  double confidence = 0;
  List<String> warnings = [];
  bool get isEmpty => amount == null && trackingNumber == null && date == null;

  /// فهرست فیلدهای شناسایی‌شده برای نمایش با علامت تأیید
  Map<String, bool> get fieldStatus => {
        'مبلغ': amount != null,
        'تاریخ': date != null,
        'ساعت': time != null,
        'شماره پیگیری': trackingNumber != null,
        'شماره مرجع': referenceNumber != null,
        'شناسه تراکنش': transactionId != null,
        'نوع تراکنش': transactionType != null,
        'بانک': bankName != null,
        'واریزکننده': sourceName != null,
        'دریافت‌کننده': destName != null,
        'کارت/حساب مبدأ': sourceCard != null || sourceAccount != null,
        'کارت/حساب مقصد': destCard != null || destAccount != null,
      };

  int get matchedFields => fieldStatus.values.where((v) => v).length;
}

class ReceiptParser {
  static ParsedReceipt parse(String raw) {
    final r = ParsedReceipt()..rawText = raw;
    if (raw.trim().isEmpty) return r;
    final text = raw;
    final normalized = _normalizeDigits(text);

    // مبلغ — چند الگو
    r.amount = _extractAmount(normalized);
    if (r.amount != null) {
      r.amountUnit = normalized.contains('تومان') ? 'تومان' : (normalized.contains('ریال') ? 'ریال' : 'تومان');
      // اگر ریال بود، به تومان تبدیل کن برای نمایش یکپارچه
      if (r.amountUnit == 'ریال' && r.amount! > 10000) {
        r.amount = (r.amount! / 10).round();
      }
      r.confidence += 0.25;
    }

    // تاریخ شمسی یا میلادی
    r.date = _extractDate(normalized);
    if (r.date != null) r.confidence += 0.15;

    // ساعت
    r.time = _extractTime(normalized);
    if (r.time != null) r.confidence += 0.05;

    // شماره پیگیری / مرجع
    r.trackingNumber = _extractTracking(normalized);
    if (r.trackingNumber != null) r.confidence += 0.2;

    // بانک‌ها عناوین متفاوتی برای همین مفاهیم استفاده می‌کنند
    r.referenceNumber = _extractDigitsByLabels(normalized, const [
      'شماره مرجع', 'کد مرجع', 'مرجع', 'شماره سند', 'کد رهگیری', 'شماره رسید', 'شماره سند حسابداری',
      'reference', 'ref no', 'ref id', 'rrn',
    ]);
    r.transactionId = _extractDigitsByLabels(normalized, const [
      'شناسه تراکنش', 'شناسه انتقال', 'کد تراکنش', 'شماره تراکنش', 'شناسه پرداخت', 'شناسه واریز',
      'transaction id', 'trace', 'track id', 'stan',
    ]);

    // نوع تراکنش
    r.transactionType = _extractType(normalized);
    if (r.transactionType != null) r.confidence += 0.1;

    // کارت‌ها (۱۶ رقمی) — تفکیک مبدأ/مقصد بر اساس برچسب یا جهت تراکنش
    final cards = _extractCards(normalized);
    if (cards.isNotEmpty) {
      final labelled = _labelCards(normalized, cards);
      r.sourceCard = labelled.source;
      r.destCard = labelled.dest;
      r.confidence += 0.1;
    }

    // حساب‌ها (شماره حساب)
    final accounts = _extractAccounts(normalized);
    if (accounts.isNotEmpty) {
      r.sourceAccount = accounts.first;
      if (accounts.length > 1) r.destAccount = accounts[1];
    }

    // نام بانک
    r.bankName = _extractBank(normalized);

    // نام‌ها (بعد از «به نام» / «از» / «به»)
    r.destName = _extractName(normalized, const [
      'به نام', 'نام گیرنده', 'دریافت‌کننده', 'دریافت کننده', 'گیرنده', 'ذینفع', 'مقصد', 'به حساب',
      'به کارت', 'واریز به', 'credited to', 'beneficiary',
    ]);
    r.sourceName = _extractName(normalized, const [
      'از طرف', 'نام واریزکننده', 'واریزکننده', 'واریز کننده', 'پرداخت کننده', 'پرداخت‌کننده', 'فرستنده',
      'صادرکننده', 'مبدأ', 'از حساب', 'از کارت', 'debited from', 'sender',
    ]);

    // توضیحات
    r.description = _extractByLabel(normalized, ['توضیحات', 'شرح', 'بابت', 'description']);

    if (r.confidence > 0.5) r.confidence = 0.5 + (r.confidence * 0.5);
    if (r.amount == null) r.warnings.add('مبلغ شناسایی نشد — لطفاً دستی وارد کنید');
    if (r.trackingNumber == null) r.warnings.add('شماره پیگیری شناسایی نشد');
    if (cards.isEmpty) r.warnings.add('شماره کارت شناسایی نشد — حساب را دستی انتخاب کنید');

    return r;
  }

  static String _normalizeDigits(String s) {
    const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var out = s;
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(fa[i], '$i');
    }
    // اعداد عربی شرقی
    const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(ar[i], '$i');
    }
    return out;
  }

  static int? _extractAmount(String t) {
    // الگوهای مبلغ: «مبلغ: 150,000,000» / «150000000 تومان» / «150.000.000 ریال»
    final patterns = [
      RegExp(r'(?:مبلغ|مبلغ انتقال|مبلغ واریز|مبلغ تراکنش|جمع|Total)[^0-9]*([0-9][0-9,.\s]{3,})'),
      RegExp(r'([0-9][0-9,.\s]{4,})\s*(تومان|ریال)'),
      RegExp(r'واریز[^0-9]*([0-9][0-9,.\s]{4,})'),
      RegExp(r'برداشت[^0-9]*([0-9][0-9,.\s]{4,})'),
    ];
    for (final p in patterns) {
      final m = p.firstMatch(t);
      if (m != null) {
        final numStr = m.group(1)!.replaceAll(RegExp(r'[^0-9]'), '');
        if (numStr.length >= 4) {
          final v = int.tryParse(numStr);
          if (v != null && v > 0) return v;
        }
      }
    }
    return null;
  }

  static String? _extractDate(String t) {
    // شمسی: 1405/09/28 یا 1405-09-28
    var m = RegExp(r'(1[34]\d{2})[/\-](1[0-2]|0?[1-9])[/\-](3[01]|[12]\d|0?[1-9])').firstMatch(t);
    if (m != null) return '${m.group(1)}/${m.group(2)!.padLeft(2, '0')}/${m.group(3)!.padLeft(2, '0')}';
    // میلادی: 2025/09/28
    m = RegExp(r'(20\d{2})[/\-](1[0-2]|0?[1-9])[/\-](3[01]|[12]\d|0?[1-9])').firstMatch(t);
    if (m != null) return '${m.group(1)}/${m.group(2)}/${m.group(3)}';
    return null;
  }

  static String? _extractTime(String t) {
    final m = RegExp(r'([01]?\d|2[0-3]):([0-5]\d)').firstMatch(t);
    if (m != null) return '${m.group(1)!.padLeft(2, '0')}:${m.group(2)}';
    return null;
  }

  static String? _extractTracking(String t) {
    final m = RegExp(
      r'(?:شماره پیگیری|کد پیگیری|پیگیری|شماره سند|کد رهگیری|tracking|trace)',
      caseSensitive: false,
    ).firstMatch(t);
    if (m != null) {
      final after = t.substring(m.end);
      final num = RegExp(r'[0-9]{4,25}').firstMatch(after);
      if (num != null) return num.group(0);
    }
    final m1 = RegExp(r'(?:شماره پیگیری|پیگیری|tracking|Trace)[^0-9]*([0-9]{6,20})', caseSensitive: false).firstMatch(t);
    if (m1 != null) return m1.group(1);
    // شماره ۱۰+ رقمی مستقل
    final m2 = RegExp(r'\b([0-9]{10,20})\b').firstMatch(t);
    return m2?.group(1);
  }

  /// استخراج مقدار عددی بعد از یکی از برچسب‌ها (برای پیگیری/مرجع/شناسه)
  static String? _extractDigitsByLabels(String t, List<String> labels) {
    for (final l in labels) {
      final m = RegExp('${RegExp.escape(l)}[^0-9]{0,12}([0-9]{4,25})', caseSensitive: false).firstMatch(t);
      if (m != null) return m.group(1);
    }
    return null;
  }

  static String? _extractByLabel(String t, List<String> labels) {
    for (final l in labels) {
      final m = RegExp('${RegExp.escape(l)}[^0-9a-zA-Z\u0600-\u06FF]*([0-9a-zA-Z\u0600-\u06FF][^\n]{0,60})', caseSensitive: false).firstMatch(t);
      if (m != null) return m.group(1)!.trim();
    }
    return null;
  }

  static String? _extractType(String t) {
    final low = t.toLowerCase();
    if (low.contains('واریز') || low.contains('دریافت') || low.contains('deposit') || low.contains('credit')) return 'دریافت';
    if (low.contains('برداشت') || low.contains('پرداخت') || low.contains('withdraw') || low.contains('debit')) return 'پرداخت';
    if (low.contains('انتقال') || low.contains('transfer')) return 'انتقال';
    return null;
  }

  static List<String> _extractCards(String t) {
    final cards = <String>[];
    // ۱۶ رقم با فاصله یا بدون
    for (final m in RegExp(r'\b(\d{4}[\s\-]?\d{4}[\s\-]?\d{4}[\s\-]?\d{4})\b').allMatches(t)) {
      final c = m.group(1)!.replaceAll(RegExp(r'[\s\-]'), '');
      if (c.length == 16 && !cards.contains(c)) cards.add(c);
    }
    // ۶ رقم پایانی کارت در برخی رسیدها
    return cards;
  }

  /// تفکیک کارت مبدأ/مقصد با بررسی برچسب نزدیک هر شماره کارت
  static ({String? source, String? dest}) _labelCards(String text, List<String> cards) {
    String? source, dest;
    for (final c in cards) {
      final pos = _cardPosition(text, c);
      final before = pos <= 0 ? '' : text.substring(pos > 30 ? pos - 30 : 0, pos);
      // نزدیک‌ترین برچسب به شماره کارت تعیین‌کننده است
      const sourceLabels = ['مبدأ', 'از کارت', 'فرستنده', 'برداشت', 'پرداخت کننده'];
      const destLabels = ['مقصد', 'به کارت', 'به نام', 'گیرنده', 'واریز'];
      var lastSource = -1;
      var lastDest = -1;
      for (final l in sourceLabels) {
        final i = before.lastIndexOf(l);
        if (i > lastSource) lastSource = i;
      }
      for (final l in destLabels) {
        final i = before.lastIndexOf(l);
        if (i > lastDest) lastDest = i;
      }
      if (lastSource < 0 && lastDest < 0) continue;
      if (lastDest >= lastSource) {
        dest ??= c;
      } else {
        source ??= c;
      }
    }
    // بدون برچسب: اولین کارت مبدأ، دومین مقصد
    if (cards.length >= 2) {
      source ??= cards[0];
      dest ??= cards[1];
      if (source == dest) dest = cards.firstWhere((c) => c != source, orElse: () => cards.last);
    } else if (cards.length == 1) {
      final type = _extractType(text);
      if (dest == null && source == null) {
        if (type == 'دریافت') {
          dest = cards[0];
        } else {
          source = cards[0];
        }
      }
      if (source != null && dest == null && type == 'دریافت') dest = cards[0];
      if (dest != null && source == null && type == 'پرداخت') source = cards[0];
    }
    return (source: source, dest: dest);
  }

  /// موقعیت شماره کارت در متن، با تحمل جداکننده‌ها (فاصله/خط تیره)
  static int _cardPosition(String text, String card) {
    if (card.length < 4) return -1;
    final pattern = RegExp(card.split('').join(r'[\s\-]?'));
    final m = pattern.firstMatch(text);
    return m?.start ?? -1;
  }

  static List<String> _extractAccounts(String t) {
    final accs = <String>[];
    for (final m in RegExp(r'(?:حساب|account)[^0-9]*([0-9]{8,24})', caseSensitive: false).allMatches(t)) {
      final a = m.group(1)!;
      if (!accs.contains(a)) accs.add(a);
    }
    return accs;
  }

  static String? _extractBank(String t) {
    const banks = ['ملی', 'ملت', 'صادرات', 'تجارت', 'مسکن', 'سپه', 'کشاورزی', 'پارسیان', 'پاسارگاد', 'اقتصاد نوین', 'سامان', 'سینا', 'شهر', 'آینده', 'دی', 'رفاه', 'کارآفرین', 'خاورمیانه', 'سرمایه', 'پست بانک', 'مهر ایران', 'گردشگری', 'حکمت', 'توسعه صادرات', 'صنعت و معدن', 'توسعه تعاون', 'قوامین', 'انصار', 'ایران زمین', 'بلو', '۷۸۷'];
    for (final b in banks) {
      if (t.contains(b)) return 'بانک $b';
    }
    return null;
  }

  static String? _extractName(String t, List<String> labels) {
    for (final l in labels) {
      final m = RegExp('${RegExp.escape(l)}[^:：\n]*?[:：]?\s*([^\n]{2,40})').firstMatch(t);
      if (m != null) {
        final v = m.group(1)!.trim();
        if (v.isNotEmpty && v.length < 40) return v;
      }
    }
    return null;
  }
}

/// تطبیق حساب‌های ثبت‌شده با کارت/حساب رسید
class AccountMatcher {
  static String? matchByCard(String? card, List<Map<String, dynamic>> accounts) {
    if (card == null || card.isEmpty) return null;
    final last4 = card.length >= 4 ? card.substring(card.length - 4) : card;
    for (final a in accounts) {
      final accCard = (a['card_number'] ?? '').toString().replaceAll(RegExp(r'\s'), '');
      final accNum = (a['account_number'] ?? '').toString();
      if (accCard.endsWith(last4) && accCard.isNotEmpty) return a['id'].toString();
      if (accNum.endsWith(last4) && accNum.isNotEmpty) return a['id'].toString();
    }
    return null;
  }

  static String? matchByAccount(String? account, List<Map<String, dynamic>> accounts) {
    if (account == null || account.isEmpty) return null;
    for (final a in accounts) {
      if ((a['account_number'] ?? '').toString() == account) return a['id'].toString();
      if ((a['card_number'] ?? '').toString().replaceAll(RegExp(r'\s'), '') == account) return a['id'].toString();
    }
    return null;
  }
}
