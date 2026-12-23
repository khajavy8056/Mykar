/// تحلیل آفلاین رسید بانکی — موتور مبتنی بر «برچسب» نه ترتیب ثابت.
///
/// روش کار:
/// ۱) نرمال‌سازی اعداد فارسی/عربی و حروف
/// ۲) خط‌به‌خط: جدا کردن «برچسب» و «مقدار» (با یا بدون دونقطه)
/// ۳) تشخیص برچسب از فرهنگ مترادف‌ها (بانک‌های مختلف = عنوان‌های مختلف)
/// ۴) اعتبارسنجی مقدار هر فیلد (مثلاً شماره کارت هرگز نباید مبلغ شود)
/// ۵) محاسبه اطمینان و هشدارهای شفاف
class ParsedReceipt {
  int? amount; // همیشه به تومان
  int? amountOriginal;
  String? amountUnit; // ریال یا تومان
  String? date; // 1405/10/01
  String? time;
  String? trackingNumber;
  String? referenceNumber;
  String? transactionId;
  String? transactionType; // دریافت / پرداخت / انتقال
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
  final List<String> warnings = [];
  final Map<String, String> labels = {}; // برچسب‌های شناسایی‌شده برای دیباگ/نمایش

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

  String get amountText {
    if (amount == null) return '—';
    final s = amount!.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return '$b تومان';
  }
}

/// کلیدهای معنایی فیلدها
enum _Field { amount, date, time, tracking, reference, txId, bankName, sourceName, destName, sourceCard, destCard, account, description, issuer, receiver }

class ReceiptParser {
  // ---------- فرهنگ مترادف‌ها (بلندترین‌ها اول) ----------
  static const Map<_Field, List<String>> _labels = {
    _Field.amount: [
      'مبلغ کل', 'مبلغ تراکنش', 'مبلغ انتقال', 'مبلغ واریز', 'مبلغ برداشت', 'جمع کل', 'جمع مبلغ', 'مبلغ',
      'total amount', 'amount', 'total', 'مقدار',
    ],
    _Field.date: ['تاریخ تراکنش', 'تاریخ واریز', 'تاریخ انتقال', 'تاریخ عملیات', 'تاریخ', 'date'],
    _Field.time: ['ساعت تراکنش', 'ساعت واریز', 'ساعت', 'زمان تراکنش', 'زمان', 'time'],
    _Field.tracking: ['شماره پیگیری', 'کد پیگیری', 'شناسه پیگیری', 'پیگیری', 'tracking number', 'tracking', 'trace no'],
    _Field.reference: ['شماره مرجع', 'کد مرجع', 'شناسه مرجع', 'مرجع', 'شماره سند', 'کد رهگیری', 'شماره رسید', 'شماره سند حسابداری', 'reference number', 'reference', 'ref no', 'rrn'],
    _Field.txId: ['شناسه تراکنش', 'شماره تراکنش', 'کد تراکنش', 'شناسه انتقال', 'شناسه پرداخت', 'شناسه واریز', 'شناسه عملیات', 'transaction id', 'transaction no', 'trace', 'stan'],
    _Field.bankName: ['بانک', 'نام بانک', 'bank'],
    _Field.sourceName: [
      'نام واریزکننده', 'نام واریز کننده', 'واریزکننده', 'واریز کننده', 'انتقال دهنده', 'انتقال‌دهنده',
      'پرداخت کننده', 'پرداخت‌کننده', 'فرستنده', 'نام فرستنده', 'صاحب حساب مبدأ', 'نام مبدأ', 'مبدأ',
      'از طرف', 'از نام', 'debited from', 'sender',
    ],
    _Field.destName: [
      'نام دریافت کننده', 'نام دریافت‌کننده', 'دریافت کننده', 'دریافت‌کننده', 'نام گیرنده', 'گیرنده',
      'ذینفع', 'به نام', 'نام مقصد', 'مقصد', 'صاحب حساب مقصد', 'credited to', 'beneficiary',
    ],
    _Field.sourceCard: ['کارت مبدأ', 'شماره کارت مبدأ', 'از کارت', 'کارت برداشت', 'حساب مبدأ', 'شماره حساب مبدأ', 'از حساب', 'سپرده', 'مبدأ'],
    _Field.destCard: ['کارت مقصد', 'شماره کارت مقصد', 'به کارت', 'کارت واریز', 'حساب مقصد', 'شماره حساب مقصد', 'به حساب', 'واریز به کارت', 'واریز به حساب', 'واریز به', 'مقصد'],
    _Field.account: ['شماره حساب', 'حساب', 'account number', 'account'],
    _Field.description: ['بابت', 'شرح تراکنش', 'شرح', 'توضیحات', 'دلیل', 'description'],
    _Field.issuer: ['صادرکننده', 'نام صادرکننده', 'issuer'],
    _Field.receiver: ['دریافت‌کننده چک', 'receiver'],
  };

  static const List<String> _monthNames = [
    'فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور',
    'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند',
  ];

  static const List<String> _banks = [
    'ملی', 'ملت', 'صادرات', 'تجارت', 'مسکن', 'سپه', 'کشاورزی', 'پارسیان', 'پاسارگاد', 'اقتصاد نوین',
    'سامان', 'سینا', 'شهر', 'آینده', 'دی', 'رفاه', 'کارآفرین', 'خاورمیانه', 'سرمایه', 'پست بانک',
    'مهر ایران', 'گردشگری', 'حکمت', 'توسعه صادرات', 'صنعت و معدن', 'توسعه تعاون', 'قوامین', 'انصار',
    'ایران زمین', 'بلو', 'رسالت', 'موسسه نور', 'شاپرک', 'آسان', 'همراه',
  ];

  // ---------- API اصلی ----------
  static ParsedReceipt parse(String raw) {
    final r = ParsedReceipt()..rawText = raw;
    if (raw.trim().isEmpty) return r;

    final text = normalize(raw);
    final lines = text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

    // ۱) ساخت نقشه برچسب → مقدار
    final found = <_Field, String>{};
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final match = _matchLabel(line);
      if (match == null) continue;
      var value = match.value.trim();
      if (value.isEmpty && i + 1 < lines.length) {
        final next = lines[i + 1];
        if (_matchLabel(next) == null) value = next.trim();
      }
      if (value.isEmpty) continue;
      final prev = found[match.field];
      // مقدار طولانی‌تر/کامل‌تر اولویت دارد مگر اینکه قبلی خالی نباشد
      if (prev == null || value.length > prev.length) found[match.field] = value;
      r.labels[match.field.name] = match.label;
    }

    // ۲) فیلدها
    _parseAmount(r, text, found);
    _parseDate(r, text, found);
    _parseTime(r, text, found);
    _parseIdentifiers(r, text, found);
    _parseCards(r, text, found);
    _parseNames(r, text, found);
    _parseBank(r, text, found);
    _parseDescription(r, found);
    _parseType(r, text);

    // ۳) اعتبارسنجی نهایی
    _sanitize(r);

    // ۴) اطمینان
    final matched = r.matchedFields;
    r.confidence = (matched / 12).clamp(0, 1).toDouble();
    if (r.amount == null) r.warnings.add('مبلغ شناسایی نشد — لطفاً دستی وارد کنید');
    if (r.date == null) r.warnings.add('تاریخ شناسایی نشد');
    if (r.trackingNumber == null && r.referenceNumber == null) r.warnings.add('شماره پیگیری/مرجع شناسایی نشد');
    if (r.destCard == null && r.sourceCard == null) r.warnings.add('شماره کارت شناسایی نشد — حساب را دستی انتخاب کنید');
    return r;
  }

  /// نرمال‌سازی: اعداد فارسی/عربی، حروف عربی، فاصله‌ها، دونقطه‌ها
  static String normalize(String input) {
    var s = input;
    const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    for (var i = 0; i < 10; i++) {
      s = s.replaceAll(fa[i], '$i').replaceAll(ar[i], '$i');
    }
    s = s
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('\u200f', ' ')
        .replaceAll('\u200e', ' ')
        .replaceAll('\u200c', ' ')
        .replaceAll('：', ':')
        .replaceAll('︰', ':')
        .replaceAll('﷼', ' ریال ')
        .replaceAll('٫', '.')
        // جداکنندهٔ هزارگان فارسی/عربی → کاما (وگرنه مبلغ «۱۰۰٬۰۰۰٬۰۰۰» به قطعات شکسته می‌شود)
        .replaceAll('٬', ',')
        .replaceAll('،', ',');
    // یکسان‌سازی فاصله‌های تکراری داخل هر خط
    return s.split('\n').map((l) => l.replaceAll(RegExp(r'[ \t]+'), ' ').trim()).join('\n');
  }

  // ---------- تشخیص برچسب ----------
  static ({_Field field, String label, String value})? _matchLabel(String line) {
    final normalized = line.replaceAll(':', ' : ').replaceAll(RegExp(r'\s+'), ' ').trim();
    // ترتیب بررسی: بلندترین کلیدها اول (برای اینکه «شماره پیگیری» بر «پیگیری» مقدم باشد)
    final all = <({_Field field, String label})>[];
    _labels.forEach((field, list) {
      for (final l in list) {
        all.add((field: field, label: l));
      }
    });
    all.sort((a, b) => b.label.length.compareTo(a.label.length));

    for (final item in all) {
      final key = item.label.toLowerCase();
      final idx = normalized.toLowerCase().indexOf(key);
      if (idx < 0) continue;
      // برچسب باید در ابتدای خط یا بعد از جداکننده باشد (نه وسط یک کلمه)
      final before = idx == 0 ? '' : normalized.substring(0, idx).trim();
      if (before.isNotEmpty && !RegExp(r'[|،,/•\-–—(\[]$').hasMatch(before)) {
        // اگر قبل از برچسب چیز دیگری هست، فقط وقتی می‌پذیریم که برچسب بعد از «:» یا ابتدای خط باشد
        if (!before.trim().endsWith(':')) continue;
      }
      var rest = normalized.substring(idx + item.label.length);
      // حذف دونقطه و فاصله‌های ابتدای مقدار
      rest = rest.replaceFirst(RegExp(r'^\s*[:،,\-–—=]+\s*'), '');
      final value = rest.trim();
      return (field: item.field, label: item.label, value: value);
    }
    return null;
  }

  // ---------- مبلغ ----------
  static void _parseAmount(ParsedReceipt r, String text, Map<_Field, String> found) {
    final labelValue = found[_Field.amount];
    final unitInText = _unitOf(text);

    int? candidate;
    String? unit = unitInText;
    if (labelValue != null) {
      final m = _moneyCandidate(labelValue, unitInText);
      if (m != null) {
        candidate = m.$1;
        unit = m.$2 ?? unit;
      }
    }
    // اگر برچسب مبلغ نبود یا مقدارش معتبر نبود: جست‌وجوی «عدد + واحد پول»
    if (candidate == null) {
      final m = _moneyWithUnit(text);
      if (m != null) {
        candidate = m.$1;
        unit = m.$2;
      }
    }

    if (candidate == null) return;
    r.amountOriginal = candidate;
    r.amountUnit = unit ?? 'تومان';
    // ریال → تومان
    r.amount = (unit == 'ریال') ? (candidate / 10).round() : candidate;
  }

  static String? _unitOf(String t) {
    if (RegExp(r'ریال').hasMatch(t)) return 'ریال';
    if (RegExp(r'تومان').hasMatch(t)) return 'تومان';
    return null;
  }

  /// استخراج اولین عدد قابل‌قبول پولی از یک مقدار
  static (int, String?)? _moneyCandidate(String value, String? defaultUnit) {
    final unit = _unitOf(value) ?? defaultUnit;
    final matches = RegExp(r'\d[\d,.\s٬٬،]*\d|\d').allMatches(value);
    for (final m in matches) {
      final raw = m.group(0)!;
      if (_looksLikeCard(raw) || _looksLikeShaba(raw)) continue;
      final digits = raw.replaceAll(RegExp(r'\D'), '');
      if (digits.isEmpty) continue;
      final hasGrouping = raw.contains(',') || raw.contains('.');
      if (digits.length > 13) continue; // طولانی‌تر از ۱۳ رقم پول نیست
      if (digits.length < 3) continue;
      final v = int.tryParse(digits);
      if (v == null || v <= 0) continue;
      // بدون واحد و بدون جداکننده: فقط اگر برچسب «مبلغ» صریح باشد (اینجا هستیم) ولی رقم خیلی کوچک را رد می‌کنیم
      if (unit == null && !hasGrouping && digits.length < 4) continue;
      return (v, unit);
    }
    return null;
  }

  /// جست‌وجوی «عدد + تومان/ریال» در کل متن (مطمئن‌ترین حالت)
  static (int, String)? _moneyWithUnit(String text) {
    final re = RegExp(r'(\d[\d,.\s٬٬،]{2,18})\s*(تومان|ریال)');
    for (final m in re.allMatches(text)) {
      final raw = m.group(1)!.trim();
      if (_looksLikeCard(raw)) continue;
      final digits = raw.replaceAll(RegExp(r'\D'), '');
      if (digits.length < 3 || digits.length > 13) continue;
      final v = int.tryParse(digits);
      if (v == null || v <= 0) continue;
      return (v, m.group(2)!);
    }
    return null;
  }

  static bool _looksLikeCard(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 16) return true;
    // ۴ گروه چهاررقمی
    if (RegExp(r'^\d{4}[\s-]+\d{4}[\s-]+\d{4}[\s-]+\d{4}$').hasMatch(raw.trim())) return true;
    return false;
  }

  static bool _looksLikeShaba(String raw) => RegExp(r'IR\s*\d{2}', caseSensitive: false).hasMatch(raw);

  // ---------- تاریخ ----------
  static void _parseDate(ParsedReceipt r, String text, Map<_Field, String> found) {
    final candidates = <String>[if (found[_Field.date] != null) found[_Field.date]!, text];
    for (final src in candidates) {
      final d = _extractDate(src);
      if (d != null) {
        r.date = d;
        return;
      }
    }
  }

  static String? _extractDate(String t) {
    // 1405/10/01 یا 1405-10-01 (شمسی یا میلادی)
    var m = RegExp(r'(1[0-9]\d{2}|20\d{2})\s*[/\-.]\s*(1[0-2]|0?[1-9])(?!\d)\s*[/\-.]\s*(3[01]|[12]\d|0?[1-9])(?!\d)').firstMatch(t);
    if (m != null) {
      return '${m.group(1)}/${m.group(2)!.padLeft(2, '0')}/${m.group(3)!.padLeft(2, '0')}';
    }
    // ۱ دی ۱۴۰۵ / 15 آذر 1405 / دی 1405
    for (var i = 0; i < _monthNames.length; i++) {
      final month = _monthNames[i];
      final re = RegExp('(\\d{1,2})\\s*$month\\s*(\\d{2,4})');
      final mm = re.firstMatch(t);
      if (mm != null) {
        var year = int.parse(mm.group(2)!);
        if (year < 100) year += 1400;
        final day = int.parse(mm.group(1)!);
        if (day >= 1 && day <= 31) {
          return '$year/${(i + 1).toString().padLeft(2, '0')}/${day.toString().padLeft(2, '0')}';
        }
      }
      final re2 = RegExp('$month\\s*(\\d{1,2})\\s*،?\\s*(\\d{4})');
      final mm2 = re2.firstMatch(t);
      if (mm2 != null) {
        final day = int.parse(mm2.group(1)!);
        final year = int.parse(mm2.group(2)!);
        if (day >= 1 && day <= 31) {
          return '$year/${(i + 1).toString().padLeft(2, '0')}/${day.toString().padLeft(2, '0')}';
        }
      }
    }
    return null;
  }

  // ---------- ساعت ----------
  static void _parseTime(ParsedReceipt r, String text, Map<_Field, String> found) {
    final src = found[_Field.time] ?? text;
    final m = RegExp(r'(\d{1,2})\s*:\s*(\d{2})(?:\s*:\s*(\d{2}))?').firstMatch(src) ??
        RegExp(r'(?:ساعت|زمان)\s*(\d{1,2}):(\d{2})').firstMatch(text);
    if (m != null) {
      final h = int.parse(m.group(1)!);
      final mi = int.parse(m.group(2)!);
      if (h <= 23 && mi <= 59) {
        r.time = '${h.toString().padLeft(2, '0')}:${mi.toString().padLeft(2, '0')}';
      }
    }
  }

  // ---------- شناسه‌ها ----------
  static void _parseIdentifiers(ParsedReceipt r, String text, Map<_Field, String> found) {
    r.trackingNumber = _digitsFrom(found[_Field.tracking]);
    r.referenceNumber = _digitsFrom(found[_Field.reference]);
    r.transactionId = _digitsFrom(found[_Field.txId]);

    // اگر برچسب پیدا نشد، الگوی متنی معمول را امتحان کن
    if (r.trackingNumber == null) {
      final m = RegExp(r'(?:شماره پیگیری|کد پیگیری|پیگیری)[^0-9]{0,12}(\d{4,25})').firstMatch(text);
      r.trackingNumber = m?.group(1);
    }
    if (r.referenceNumber == null) {
      final m = RegExp(r'(?:شماره مرجع|کد مرجع|کد رهگیری|شماره سند)[^0-9]{0,12}(\d{4,25})').firstMatch(text);
      r.referenceNumber = m?.group(1);
    }
    if (r.transactionId == null) {
      final m = RegExp(r'(?:شناسه تراکنش|شماره تراکنش|کد تراکنش|شناسه انتقال)[^0-9]{0,12}(\d{4,25})').firstMatch(text);
      r.transactionId = m?.group(1);
    }
    // جلوگیری از تکرار یک شماره در چند فیلد
    if (r.trackingNumber != null && r.trackingNumber == r.referenceNumber) r.referenceNumber = null;
  }

  static String? _digitsFrom(String? value) {
    if (value == null) return null;
    final m = RegExp(r'\d{4,25}').firstMatch(value);
    return m?.group(0);
  }

  // ---------- کارت و حساب ----------
  static void _parseCards(ParsedReceipt r, String text, Map<_Field, String> found) {
    // شماره کارت‌های ۱۶ رقمی (پیوسته یا گروه‌بندی‌شده)
    final cards = <String>[];
    for (final m in RegExp(r'(?<!\d)(\d{4}[\s-]?\d{4}[\s-]?\d{4}[\s-]?\d{4})(?!\d)').allMatches(text)) {
      final c = m.group(1)!.replaceAll(RegExp(r'[\s-]'), '');
      if (c.length == 16 && !cards.contains(c)) cards.add(c);
    }

    // مبدأ/مقصد از روی برچسب
    String? srcCard = _firstCardIn(found[_Field.sourceCard]);
    String? dstCard = _firstCardIn(found[_Field.destCard]);

    // از روی خود متن: «از کارت ...» و «به کارت ...»
    srcCard ??= _cardAfterLabel(text, ['از کارت', 'کارت مبدأ', 'حساب مبدأ', 'برداشت از', 'مبدأ']);
    dstCard ??= _cardAfterLabel(text, ['به کارت', 'کارت مقصد', 'حساب مقصد', 'واریز به کارت', 'واریز به حساب', 'مقصد']);

    // باقی‌مانده‌ها بر اساس جهت تراکنش
    final remaining = cards.where((c) => c != srcCard && c != dstCard).toList();
    if (srcCard == null && dstCard == null) {
      if (remaining.length >= 2) {
        srcCard = remaining[0];
        dstCard = remaining[1];
      } else if (remaining.length == 1) {
        final type = _typeKeyword(text);
        if (type == 'پرداخت') {
          srcCard = remaining.first;
        } else {
          dstCard = remaining.first;
        }
      }
    } else if (srcCard != null && dstCard == null && remaining.isNotEmpty) {
      final pick = remaining.firstWhere((c) => c != srcCard, orElse: () => '');
      dstCard = pick.isEmpty ? null : pick;
    } else if (dstCard != null && srcCard == null && remaining.isNotEmpty) {
      final pick = remaining.firstWhere((c) => c != dstCard, orElse: () => '');
      srcCard = pick.isEmpty ? null : pick;
    }

    r.sourceCard = srcCard;
    r.destCard = dstCard;

    // حساب (غیر کارت): ۸ تا ۲۴ رقم بعد از برچسب «حساب»
    final accValue = found[_Field.account] ?? '';
    final accMatch = RegExp(r'\d{8,24}').firstMatch(accValue);
    if (accMatch != null && !_looksLikeCard(accMatch.group(0)!)) {
      final digits = accMatch.group(0)!;
      if (digits != r.sourceCard && digits != r.destCard) {
        if (r.sourceCard == null && r.destCard != null) {
          r.sourceAccount = digits;
        } else {
          r.sourceAccount ??= digits;
        }
      }
    }
  }

  static String? _firstCardIn(String? value) {
    if (value == null) return null;
    final m = RegExp(r'(?<!\d)(\d{4}[\s-]?\d{4}[\s-]?\d{4}[\s-]?\d{4})(?!\d)').firstMatch(value);
    if (m != null) return m.group(1)!.replaceAll(RegExp(r'[\s-]'), '');
    // کارت نیمه‌مخفی مثل «۶۲۱۹ ۸۶** **** ۹۵۴۳» — چهار رقم اول و چهار رقم آخر
    final masked = RegExp(r'(\d{4})[\s-]+(\d{2})[\s*-]*\**[\s*-]*\**(?:[\s-]*\*{4})?[\s-]*(\d{4})').firstMatch(value);
    if (masked != null) {
      final parts = '${masked.group(1)}${masked.group(2)}${masked.group(3)}';
      if (parts.length >= 10) return parts;
    }
    return null;
  }

  static String? _cardAfterLabel(String text, List<String> labels) {
    for (final l in labels) {
      final re = RegExp('${RegExp.escape(l)}[^0-9]{0,10}((?:\\d{4}[\\s-]?){3}\\d{4}|\\d{16})');
      final m = re.firstMatch(text);
      if (m != null) {
        final c = m.group(1)!.replaceAll(RegExp(r'[\s-]'), '');
        if (c.length == 16) return c;
      }
    }
    return null;
  }

  // ---------- نام‌ها ----------
  static void _parseNames(ParsedReceipt r, String text, Map<_Field, String> found) {
    r.sourceName = _cleanName(found[_Field.sourceName]) ?? _nameAfterLabels(text, const [
      'انتقال دهنده', 'واریزکننده', 'واریز کننده', 'پرداخت کننده', 'فرستنده', 'از طرف', 'مبدأ',
    ]);
    r.destName = _cleanName(found[_Field.destName]) ?? _nameAfterLabels(text, const [
      'دریافت کننده', 'دریافت‌کننده', 'گیرنده', 'ذینفع', 'به نام', 'مقصد',
    ]);
    // نمونه: «انتقال محمدصدیق خواجوی کارت به کارت» — نام بعد از کلمه انتقال
    r.sourceName ??= _nameFromTransferHeading(text);
    if (r.sourceName != null && r.sourceName == r.destName) r.destName = null;
  }

  /// استخراج نام از سرصفحهٔ «انتقال <نام> کارت به کارت»
  static String? _nameFromTransferHeading(String text) {
    for (final line in text.split('\n')) {
      final l = line.trim();
      if (!l.startsWith('انتقال')) continue;
      final rest = l.substring('انتقال'.length).trim();
      if (rest.isEmpty || rest.contains(':')) continue;
      var name = rest;
      for (final stop in [' کارت به کارت', ' کارت‌به‌کارت', ' از کارت', ' به کارت', ' به حساب', ' از حساب']) {
        final i = name.indexOf(stop);
        if (i > 0) name = name.substring(0, i);
      }
      name = name.replaceAll(RegExp(r'^\s*به\s+'), '').trim();
      if (name.isEmpty) continue;
      if (name.split(' ').length > 5) continue;
      if (RegExp(r'[0-9]').hasMatch(name)) continue;
      return name;
    }
    return null;
  }

  static String? _cleanName(String? value) {
    if (value == null) return null;
    var v = value.trim();
    // حذف کارت/عدد و علائم اضافی
    v = v.replaceAll(RegExp(r'\d{4,}'), '').replaceAll(RegExp(r'[:،,\-/|]+'), ' ').trim();
    if (v.length < 2 || v.length > 60) return null;
    if (RegExp(r'^\d+$').hasMatch(v)) return null;
    return v;
  }

  static String? _nameAfterLabels(String text, List<String> labels) {
    for (final l in labels) {
      final m = RegExp(RegExp.escape(l) + r'\s*[:،]?\s*([^\n:]{2,60})').firstMatch(text);
      if (m != null) {
        final v = _cleanName(m.group(1));
        if (v != null) return v;
      }
    }
    return null;
  }

  // ---------- بانک ----------
  static void _parseBank(ParsedReceipt r, String text, Map<_Field, String> found) {
    final fromLabel = found[_Field.bankName];
    if (fromLabel != null) {
      final cleaned = fromLabel.replaceAll(RegExp(r'\d{3,}'), '').replaceAll(RegExp(r'[:|،,]+'), ' ').trim();
      if (cleaned.isNotEmpty && cleaned.length <= 40) {
        r.bankName = cleaned.startsWith('بانک') ? cleaned : 'بانک $cleaned';
        return;
      }
    }
    // نام بانک بدون پیشوند «بانک» (مثل خطوط کوتاه رسید)
    for (final line in text.split('\n')) {
      final l = line.trim();
      if (l.length > 25) continue;
      for (final b in _banks) {
        if (b == 'دی') continue; // با ماه دی اشتباه نشود
        final bankRe = RegExp(r'(^|\s)' + RegExp.escape(b) + r'(\s|$|\.)');
        if (b.length >= 3 && bankRe.hasMatch(l)) {
          r.bankName = 'بانک $b';
          return;
        }
      }
    }
    for (final b in _banks) {
      final m = RegExp(r'بانک\s*' + RegExp.escape(b)).firstMatch(text);
      if (m != null) {
        r.bankName = m.group(0)!;
        return;
      }
    }
  }

  // ---------- توضیحات ----------
  static void _parseDescription(ParsedReceipt r, Map<_Field, String> found) {
    final v = found[_Field.description];
    if (v == null) return;
    final cleaned = v.trim();
    if (cleaned.isNotEmpty && cleaned.length <= 120) r.description = cleaned;
  }

  // ---------- نوع تراکنش ----------
  static void _parseType(ParsedReceipt r, String text) {
    r.transactionType = _typeKeyword(text);
  }

  static String? _typeKeyword(String text) {
    final t = text.toLowerCase();
    // «انتقال» صریح، برچسب قوی‌تری از «واریز به» است (رسید کارت‌به‌کارت)
    if (t.contains('انتقال') || t.contains('کارت به کارت') || t.contains('transfer')) return 'انتقال';
    final hasCredit = t.contains('واریز') || t.contains('دریافت') || t.contains('deposit') || t.contains('credit');
    final hasDebit = t.contains('برداشت') || t.contains('پرداخت') || t.contains('withdraw') || t.contains('debit');
    if (hasCredit && !hasDebit) return 'دریافت';
    if (hasDebit && !hasCredit) return 'پرداخت';
    return null;
  }

  // ---------- اعتبارسنجی نهایی ----------
  static void _sanitize(ParsedReceipt r) {
    // مبلغ غیرمنطقی (مثلاً شماره کارت/حساب که به‌اشتباه مبلغ شده) رد می‌شود
    if (r.amount != null) {
      final digits = r.amount.toString();
      if (digits.length > 13 || r.amount! >= 100000000000) {
        r.warnings.add('مقدار مبلغ غیرمنطقی بود و کنار گذاشته شد (احتمالاً شماره کارت/حساب)');
        r.amount = null;
        r.amountUnit = null;
      }
    }
    // مبلغ برابر با شماره کارت شناسایی‌شده؟ رد کن
    if (r.amount != null) {
      final a = r.amount.toString();
      for (final c in [r.sourceCard, r.destCard]) {
        if (c == null) continue;
        if (a == c || c.endsWith(a) && a.length >= 8) {
          r.warnings.add('مبلغ با شماره کارت اشتباه گرفته شده بود و حذف شد');
          r.amount = null;
          break;
        }
      }
    }
    // شناسه‌ها نباید با شماره کارت یکی باشند
    if (r.trackingNumber != null && (r.trackingNumber == r.sourceCard || r.trackingNumber == r.destCard)) {
      r.trackingNumber = null;
    }
    if (r.referenceNumber != null && (r.referenceNumber == r.sourceCard || r.referenceNumber == r.destCard)) {
      r.referenceNumber = null;
    }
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
