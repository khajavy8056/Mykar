import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../dashboard/dashboard_screen.dart';
import '../finance/finance_screen.dart';
import '../more/more_screen.dart';
import '../operations/operations_screen.dart';
import '../projects/projects_screen.dart';

/// ناوبری پایین ۵ بخشی: خانه، پروژه‌ها، مالی، عملیات، بیشتر
class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(onNavigate: _go),
      const ProjectsScreen(),
      const FinanceScreen(),
      const OperationsScreen(),
      const MoreScreen(),
    ];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : Colors.white,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 20, offset: const Offset(0, -4))],
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 66,
            child: Row(
              children: _items.asMap().entries.map((e) {
                final selected = e.key == _index;
                final color = selected ? AppColors.primary : (isDark ? Colors.white54 : Colors.grey.shade500);
                return Expanded(
                  child: InkWell(
                    onTap: () => _go(e.key),
                    splashColor: AppColors.primary.withOpacity(0.05),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          padding: EdgeInsets.symmetric(horizontal: selected ? 16 : 8, vertical: selected ? 6 : 5),
                          decoration: BoxDecoration(
                            gradient: selected ? AppColors.primaryGradient : null,
                            color: selected ? null : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: selected
                                ? [BoxShadow(color: AppColors.primary.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 4))]
                                : null,
                          ),
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 260),
                            scale: selected ? 1.06 : 1.0,
                            child: Icon(e.value.$1, color: selected ? Colors.white : color, size: 21),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(e.value.$2, style: TextStyle(fontSize: 10, color: selected ? AppColors.primary : color, fontWeight: selected ? FontWeight.bold : FontWeight.normal)),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  static const _items = [
    (Icons.home_rounded, 'خانه'),
    (Icons.apartment_rounded, 'پروژه‌ها'),
    (Icons.account_balance_wallet_rounded, 'مالی'),
    (Icons.construction_rounded, 'عملیات'),
    (Icons.more_horiz_rounded, 'بیشتر'),
  ];
}
