import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/theme/app_theme.dart';
import 'package:mykar/core/widgets/common_widgets.dart';

void main() {
  testWidgets('کارت شیشه‌ای و بج وضعیت رندر می‌شوند (RTL)', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Column(children: [
            GlassCard(child: const Text('موجودی کل')),
            const StatusBadge(status: 'فعال'),
            const ProgressBar(value: 75),
            const StatCard(title: 'درآمد', value: '۱۰,۰۰۰,۰۰۰', icon: Icons.arrow_upward, color: Colors.green),
            QuickAction(label: 'ثبت هزینه', icon: Icons.wallet, color: Colors.orange, onTap: () {}),
          ]),
        ),
      ),
    ));
    expect(find.text('موجودی کل'), findsOneWidget);
    expect(find.text('فعال'), findsOneWidget);
    expect(find.text('درآمد'), findsOneWidget);
    expect(find.text('ثبت هزینه'), findsOneWidget);
  });

  testWidgets('وضعیت خالی نمایش داده می‌شود', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: EmptyState(icon: Icons.inbox, message: 'داده‌ای موجود نیست')),
    ));
    expect(find.text('داده‌ای موجود نیست'), findsOneWidget);
  });
}
