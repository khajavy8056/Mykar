import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/help/help_content.dart';
import 'package:mykar/core/help/help_widgets.dart';
import 'package:mykar/core/theme/app_colors.dart';

/// یک فرم نمونه: فیلد + نشانگر راهنما کنار آن
class _Form extends StatefulWidget {
  const _Form();

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('فرم آزمایشی'),
        actions: const [SectionHelpButton(sectionId: 'attendance')],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _controller,
            decoration: const InputDecoration(
              labelText: 'دستمزد این شیفت',
              suffixIcon: FieldHelpIcon(content: HelpBook.shiftWage),
            ),
          ),
          const SizedBox(height: 20),
          const Center(child: FieldHelpIcon(content: HelpBook.toolPrice)),
        ],
      ),
    );
  }
}

Widget _app({ThemeMode mode = ThemeMode.light, Size size = const Size(390, 800)}) {
  return MaterialApp(
    themeMode: mode,
    theme: ThemeData(useMaterial3: true, brightness: Brightness.light),
    darkTheme: ThemeData(useMaterial3: true, brightness: Brightness.dark),
    builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: const _Form(),
    ),
  );
}

Future<void> _openFirstHelp(WidgetTester t) async {
  await t.tap(find.byType(FieldHelpIcon).first);
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('پنجرهٔ راهنمای فیلد', () {
    testWidgets('با یک لمس باز می‌شود و عنوان و نکته‌ها را نشان می‌دهد', (t) async {
      await t.pumpWidget(_app());
      await t.pumpAndSettle();

      expect(find.byKey(const Key('help-popup')), findsNothing);
      await _openFirstHelp(t);

      expect(find.byKey(const Key('help-popup')), findsOneWidget);
      expect(find.text(HelpBook.shiftWage.title), findsOneWidget);
      // همهٔ نکته‌ها نمایش داده می‌شوند
      for (final p in HelpBook.shiftWage.points) {
        expect(find.text(p), findsOneWidget, reason: 'نکتهٔ «$p» باید دیده شود');
      }
      expect(find.text(HelpBook.shiftWage.footer!), findsOneWidget);
    });

    testWidgets('با لمس بیرون پنجره بسته می‌شود', (t) async {
      await t.pumpWidget(_app());
      await t.pumpAndSettle();
      await _openFirstHelp(t);
      expect(find.byKey(const Key('help-popup')), findsOneWidget);

      // نقطهٔ خالی پایین صفحه، بیرون از کارت راهنما
      await t.tapAt(const Offset(10, 780));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('help-popup')), findsNothing);
    });

    testWidgets('لمس مجدد آیکون راهنما آن را می‌بندد', (t) async {
      await t.pumpWidget(_app());
      await t.pumpAndSettle();
      final icon = find.byType(FieldHelpIcon).first;
      await t.tap(icon);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('help-popup')), findsOneWidget);

      // لمس همان نقطه دوباره = لمس بیرون کارت راهنما → بسته می‌شود
      await t.tapAt(t.getCenter(icon));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('help-popup')), findsNothing);

      // و باز می‌شود دوباره (رفتار toggle)
      await t.tap(icon);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('help-popup')), findsOneWidget);
    });

    testWidgets('دکمهٔ بازگشت اندروید پنجره را می‌بندد و صفحه را ترک نمی‌کند', (t) async {
      await t.pumpWidget(_app());
      await t.pumpAndSettle();
      await _openFirstHelp(t);
      expect(find.byKey(const Key('help-popup')), findsOneWidget);

      await t.binding.handlePopRoute();
      await t.pumpAndSettle();

      expect(find.byKey(const Key('help-popup')), findsNothing);
      expect(find.text('فرم آزمایشی'), findsOneWidget, reason: 'باید در همان صفحه بمانیم');
    });

    testWidgets('دکمهٔ بستن داخل کارت هم کار می‌کند', (t) async {
      await t.pumpWidget(_app());
      await t.pumpAndSettle();
      await _openFirstHelp(t);
      await t.tap(find.byKey(const Key('help-popup-close')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('help-popup')), findsNothing);
    });

    testWidgets('باز و بسته کردن راهنما مقدار واردشده در فرم را از بین نمی‌برد', (t) async {
      await t.pumpWidget(_app());
      await t.pumpAndSettle();

      await t.enterText(find.byType(TextField), '۲٬۵۰۰٬۰۰۰');
      await t.pumpAndSettle();
      await _openFirstHelp(t);
      await t.tapAt(const Offset(10, 780));
      await t.pumpAndSettle();

      final field = t.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, '۲٬۵۰۰٬۰۰۰');
    });

    testWidgets('در تم تاریک هم خوانا و قابل باز شدن است', (t) async {
      await t.pumpWidget(_app(mode: ThemeMode.dark));
      await t.pumpAndSettle();
      await _openFirstHelp(t);
      expect(find.byKey(const Key('help-popup')), findsOneWidget);
      expect(find.text(HelpBook.shiftWage.title), findsOneWidget);
      final text = t.widget<Text>(find.text(HelpBook.shiftWage.points.first));
      // رنگ متن باید روشن و خوانا باشد (نه مشکی روی پس‌زمینهٔ تیره)
      final color = text.style?.color;
      expect(color, isNotNull);
      expect(color!.computeLuminance(), greaterThan(0.4));
    });

    testWidgets('در صفحهٔ کوچک، پنجره داخل محدودهٔ دیدنی می‌ماند', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 520));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(_app(size: const Size(320, 520)));
      await t.pumpAndSettle();

      // آیکون دوم پایین صفحه است؛ پنجره باید بالای آن باز شود
      await t.tap(find.byType(FieldHelpIcon).last);
      await t.pumpAndSettle();

      final rect = t.getRect(find.byKey(const Key('help-popup')));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(320.5));
      expect(rect.bottom, lessThanOrEqualTo(520.5));
    });

    testWidgets('راهنمای هشداردار آیکون تعجب نشان می‌دهد', (t) async {
      await t.pumpWidget(_app());
      await t.pumpAndSettle();
      // دکمهٔ راهنمای بخش (کتاب) در نوار بالا
      await t.tap(find.byType(SectionHelpButton));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('help-popup')), findsOneWidget);

      await t.tapAt(const Offset(10, 780));
      await t.pumpAndSettle();
      await _openFirstHelp(t);
      // راهنمای «دستمزد این شیفت» از نوع هشدار است
      expect(find.byIcon(Icons.warning_amber_rounded), findsWidgets);
    });

    testWidgets('اندازهٔ هدف لمس آیکون برای انگشت مناسب است', (t) async {
      await t.pumpWidget(_app());
      await t.pumpAndSettle();
      final size = t.getSize(find.byType(FieldHelpIcon).first);
      expect(size.width, greaterThanOrEqualTo(32));
      expect(size.height, greaterThanOrEqualTo(32));
    });

    testWidgets('پنجره کارت شیشه‌ای با رنگ‌های سیستم طراحی است', (t) async {
      await t.pumpWidget(_app());
      await t.pumpAndSettle();
      await _openFirstHelp(t);
      final card = t.widget<HelpPopupCard>(find.byType(HelpPopupCard));
      expect(card.content.kind, HelpKind.warning);
      // رنگ لهجهٔ هشدار در سیستم طراحی تعریف شده است
      expect(helpKindColor(HelpKind.warning), AppColors.warning);
      expect(helpKindIcon(HelpKind.warning), Icons.warning_amber_rounded);
      expect(helpKindIcon(HelpKind.info), Icons.info_outline_rounded);
      expect(helpKindIcon(HelpKind.question), Icons.help_outline_rounded);
    });

    testWidgets('راهنمای بخش از نوار بالا با عنوان همان بخش باز می‌شود', (t) async {
      await t.pumpWidget(_app());
      await t.pumpAndSettle();
      await t.tap(find.byType(SectionHelpButton));
      await t.pumpAndSettle();
      expect(find.text(HelpBook.byId('attendance')!.title), findsOneWidget);

      // دکمهٔ بازگشت هم می‌بندد
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('help-popup')), findsNothing);
    });
  });
}
