/// تشخیص تراکنش از متن پیامک بانکی ایرانی — کاملاً آفلاین و قانون‌محور
///
/// کار با پیامک‌های واقعی بانک‌های ایران (ملت، صادرات، تجارت، پاسارگاد، سامان،
/// پارسیان، ملی، کشاورزی، رفاه، آینده، بلوبانک، رسالت، …) و درگاه‌های پرداخت.
/// ورودی همیشه با ارقام فارسی/عربی/لاتین و جداکننده‌های مختلف کار می‌کند.
class BankSmsParser {
  BankSmsParser._();

  static const List<String> depositWords = [
    'واریز',
    'به حساب شما',
    'به حساب',
    'افزایش موجودی',
    'شارژ حساب',
    'دریافت واریز',
    'وجه واریز',
    'واریزموفق',
    'واریزی',
    'دریافت',
  ];

  static const List<String> withdrawWords = [
    'برداشت',
    'کسر',
    'پرداخت',
    'خرید',
    'انتقال از حساب',
    'انتقال وجه',
    'کارت به کارت',
    'افتتاح',
    'پرداخت قبض',
    'خرید شارژ',
    'اقساط',
    'قسط',
  ];

  /// کلمه‌هایی که نشان می‌دهد پیامک تراکنشی نیست (رمز پویا، تبلیغات، …)
  static const List<String> noiseWords = [
    'رمز پویا',
    'رمز یک‌بار مصرف',
    'رمز یکبار مصرف',
    'رمز دوم',
    'رمز اینترنتی',
    'کد تایید',
    'کد تأیید',
    'کد فعال‌سازی',
    'کد فعالسازی',
    'تبلیغ',
    'تخفیف ویژه',
    'کد تخفیف',
    'اعتبار شما در',
    'طرح',
    'نظرسنجی',
    'اینجانب',
    'رمز عبور',
  ];

  static final RegExp _digits = RegExp(r'[0-9۰-۹٠-٩]');

  /// تبدیل ارقام فارسی/عربی به لاتین
  static String normalizeDigits(String input) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final buffer = StringBuffer();
    for (final ch in input.split('')) {
      final fi = fa.indexOf(ch);
      final ai = ar.indexOf(ch);
      if (fi >= 0) {
        buffer.write(fi);
      } else if (ai >= 0) {
        buffer.write(ai);
      } else {
        buffer.write(ch);
      }
    }
    return buffer.toString();
  }

  static String _clean(String s) => normalizeDigits(s)
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll('\u200c', ' ')
      .replaceAll('٫', '.')
      .replaceAll('٬', ',')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// عدد فارسی/لاتین با جداکننده هزارگان → مقدار صحیح
  static int? parseAmount(String raw) {
    final cleaned = normalizeDigits(raw).replaceAll(RegExp(r'[^0-9,.]'), '');
    if (cleaned.isEmpty) return null;
    final digits = cleaned.replaceAll(',', '').replaceAll('.', '');
    final value = int.tryParse(digits);
    if (value == null || value <= 0) return null;
    return value;
  }

  /// آیا متن احتمالاً تراکنش بانکی است؟
  static bool isTransactionSms(String body) {
    final b = _clean(body);
    if (!_digits.hasMatch(b)) return false;
    for (final n in noiseWords) {
      if (b.contains(_clean(n))) return false;
    }
    final hasWord = [...depositWords, ...withdrawWords].any((w) => b.contains(_clean(w)));
    if (!hasWord) return false;
    return _findAmounts(b).isNotEmpty;
  }

  /// متن پیامک → اطلاعات قابل ثبت (اگر تراکنش باشد)
  static ParsedBankSms? parse(String body, {String? sender}) {
    final b = _clean(body);
    if (!isTransactionSms(b)) return null;

    final direction = _direction(b);
    if (direction == null) return null;

    final amounts = _findAmounts(b);
    if (amounts.isEmpty) return null;

    // مبلغ تراکنش معمولاً بزرگ‌ترین عدد بعد از کلمات «مبلغ/واریز/برداشت» است.
    final amount = amounts.first;
    final balance = _findBalance(b);
    final card = _findCardTail(b);

    return ParsedBankSms(
      amount: amount,
      direction: direction,
      balanceAfter: balance,
      cardTail: card,
      sender: sender,
      body: body,
      category: _guessCategory(b, direction),
    );
  }

  // ---------------------------------------------------------------------------
  // اجزای تحلیل
  // ---------------------------------------------------------------------------

  static String? _direction(String body) {
    int score(List<String> words) {
      var s = 0;
      for (final w in words) {
        if (body.contains(_clean(w))) s++;
      }
      return s;
    }

    final deposit = score(depositWords);
    final withdraw = score(withdrawWords);
    if (deposit == 0 && withdraw == 0) return null;
    if (deposit == withdraw) {
      // در پیامک کارت‌به‌کارت، «انتقال» غالباً برداشت است اگر «به حساب شما» نباشد
      return body.contains('به حساب شما') ? 'دریافت' : 'پرداخت';
    }
    return deposit > withdraw ? 'دریافت' : 'پرداخت';
  }

  /// همهٔ مبالغی که با واحد پول یا کلیدواژهٔ مبلغ آمده‌اند
  static List<int> _findAmounts(String body) {
    final results = <int>[];
    // الگوی ۱: «مبلغ ۱٬۲۵۰٬۰۰۰ ریال/تومان»
    final re1 = RegExp(r'(?:مبلغ|به مبلغ|مبلغ:|بمبلغ)[^0-9]{0,15}([0-9][0-9,.\s]{2,20})', caseSensitive: false);
    for (final m in re1.allMatches(body)) {
      final v = parseAmount(m.group(1) ?? '');
      if (v != null && v >= 100) results.add(v);
    }
    // الگوی ۲: «واریز ۲۵۰,۰۰۰» / «برداشت: 1,200,000»
    final re2 = RegExp(r'(?:واریز|برداشت|پرداخت|خرید|کسر|انتقال)[^0-9]{0,12}([0-9][0-9,.\s]{2,20})', caseSensitive: false);
    for (final m in re2.allMatches(body)) {
      final v = parseAmount(m.group(1) ?? '');
      if (v != null && v >= 100) results.add(v);
    }
    // الگوی ۳: عددی که بلافاصله قبل از «ریال/تومان» آمده است
    final re3 = RegExp(r'([0-9][0-9,.\s]{2,20})\s*(?:ریال|تومان|ت)', caseSensitive: false);
    for (final m in re3.allMatches(body)) {
      final v = parseAmount(m.group(1) ?? '');
      if (v != null && v >= 100) results.add(v);
    }
    if (results.isEmpty) return results;
    // یکتا کردن و حذف مانده (که جداگانه استخراج می‌شود)
    final balance = _findBalance(body);
    final unique = <int>{};
    for (final v in results) {
      if (balance != null && v == balance && results.length > 1) continue;
      unique.add(v);
    }
    final list = unique.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  /// مانده پس از تراکنش
  static int? _findBalance(String body) {
    final re = RegExp(r'(?:مانده|موجودی|باقیمانده|باقی مانده)[^0-9]{0,15}([0-9][0-9,.\s]{2,20})', caseSensitive: false);
    final m = re.firstMatch(body);
    if (m == null) return null;
    return parseAmount(m.group(1) ?? '');
  }

  /// چهار رقم آخر کارت/حساب برای تطبیق با حساب‌های برنامه
  static String? _findCardTail(String body) {
    // «کارت ...1234» یا «کارت: 6104****1234» یا «حساب 1234567890»
    final re = RegExp(r'(?:کارت|حساب|شماره کارت|شماره حساب)[^0-9*]{0,12}([0-9*]{0,20}[0-9]{4})', caseSensitive: false);
    final m = re.firstMatch(body);
    if (m != null) {
      final digits = (m.group(1) ?? '').replaceAll(RegExp(r'\D'), '');
      if (digits.length >= 4) return digits.substring(digits.length - 4);
    }
    // الگوی «****1234» بدون کلمهٔ کارت
    final re2 = RegExp(r'\*{2,}\s*([0-9]{4})');
    final m2 = re2.firstMatch(body);
    if (m2 != null) return m2.group(1);
    return null;
  }

  static String _guessCategory(String body, String direction) {
    final b = body.toLowerCase();
    if (b.contains('قبض') || b.contains('برق') || b.contains('آب') || b.contains('گاز') || b.contains('تلفن')) {
      return 'قبوض';
    }
    if (b.contains('حقوق') || b.contains('دستمزد')) return 'حقوق و دستمزد';
    if (b.contains('شارژ') || b.contains('اعتبار')) return 'شارژ و اعتبار';
    if (b.contains('قسط') || b.contains('اقساط') || b.contains('وام')) return 'اقساط و وام';
    if (b.contains('خرید')) return 'خرید';
    if (b.contains('کارت به کارت') || b.contains('انتقال')) return 'انتقال';
    if (direction == 'دریافت') return 'دریافت وجه';
    return 'پرداخت';
  }
}

/// نتیجهٔ تحلیل یک پیامک بانکی
class ParsedBankSms {
  final int amount;
  final String direction; // دریافت | پرداخت
  final int? balanceAfter;
  final String? cardTail;
  final String? sender;
  final String body;
  final String category;

  const ParsedBankSms({
    required this.amount,
    required this.direction,
    this.balanceAfter,
    this.cardTail,
    this.sender,
    required this.body,
    required this.category,
  });

  @override
  String toString() =>
      'ParsedBankSms(amount: $amount, direction: $direction, balance: $balanceAfter, card: $cardTail, category: $category)';
}
