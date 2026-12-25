/// جستجوی هوشمند فارسی — **کلمه‌محور** و مقاوم به تفاوت‌های نوشتاری.
///
/// مثال: با تایپ «نیلوفر» یا «تجاری نیلوفر» یا «نیلو» پروژهٔ
/// «مجتمع تجاری و صنعتی نیلوفر» پیدا می‌شود.
///
/// چه چیزهایی یکسان‌سازی می‌شود؟
///  - ی/ي/ى → ی و ک/ك → ک (کیبورد عربی و فارسی)
///  - آ/أ/إ/ٱ → ا و ة → ه و ؤ → و و ئ → ی
///  - اعراب (َ ُ ِ ّ ْ …) و کشیده (ـ) حذف می‌شود
///  - نیم‌فاصله (ZWNJ) و فاصلهٔ مجازی حذف می‌شود: «می‌شود» = «میشود»
///  - رقم‌های فارسی/عربی → رقم انگلیسی: «۱۲۳» = «123»
///  - حروف بزرگ/کوچک انگلیسی یکسان می‌شود
///
/// قاعدهٔ جستجو: عبارت کاربر به کلمه‌ها شکسته می‌شود و **هر کلمه** باید جایی در
/// متن پیدا شود (ترتیب مهم نیست)؛ کلمه می‌تواند بخشی از یک کلمهٔ بزرگ‌تر باشد.
class SmartSearch {
  SmartSearch._();

  static const Map<String, String> _charMap = {
    'ي': 'ی', // ي عربی
    'ى': 'ی',
    'ئ': 'ی',
    'ك': 'ک', // ك عربی
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ٱ': 'ا',
    'ة': 'ه',
    'ۀ': 'ه',
    'ؤ': 'و',
  };

  static const Map<String, String> _digitMap = {
    '۰': '0', '۱': '1', '۲': '2', '۳': '3', '۴': '4',
    '۵': '5', '۶': '6', '۷': '7', '۸': '8', '۹': '9',
    '٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4',
    '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9',
  };

  /// اعراب، تنوین، تشدید، سکون، علامت‌های ترکیبی و کشیده
  static final RegExp _diacritics = RegExp(r'[\u064B-\u0655\u0670\u0640\u200c\u200d]');

  static String normalize(String input) {
    if (input.isEmpty) return '';
    var out = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      if (_diacritics.hasMatch(ch)) continue; // حذف، نه جایگزینی با فاصله
      out.write(_charMap[ch] ?? _digitMap[ch] ?? ch);
    }
    return out
        .toString()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// کلمه‌های عبارت جستجو (پس از یکسان‌سازی)
  static List<String> tokens(String query) {
    final n = normalize(query);
    if (n.isEmpty) return const [];
    return n.split(' ').where((t) => t.isNotEmpty).toList();
  }

  /// آیا همهٔ کلمه‌های [query] در [haystack] پیدا می‌شوند؟
  static bool matches(String? haystack, String query) {
    final words = tokens(query);
    if (words.isEmpty) return true;
    final text = normalize(haystack ?? '');
    if (text.isEmpty) return false;
    for (final w in words) {
      if (!text.contains(w)) return false;
    }
    return true;
  }

  /// جستجو در چند فیلد با هم (نام، کارفرما، کد، …)
  static bool anyField(Iterable<Object?> fields, String query) {
    final words = tokens(query);
    if (words.isEmpty) return true;
    final text = normalize(fields.where((f) => f != null).map((f) => f.toString()).join(' '));
    if (text.isEmpty) return false;
    for (final w in words) {
      if (!text.contains(w)) return false;
    }
    return true;
  }
}
