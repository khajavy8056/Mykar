import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common_widgets.dart';
import '../employees/employees_screen.dart';
import '../attendance/attendance_screen.dart';
import '../attendance/salary_screen.dart';
import '../tools/tools_screen.dart';
import '../warehouse/warehouse_screen.dart';
import '../tasks/tasks_screen.dart';

class OperationsScreen extends StatelessWidget {
  const OperationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String, Color, Widget)>[
      (Icons.groups, 'کارکنان', 'پرونده، تخصص و نرخ دستمزد', AppColors.moduleEmployees, const EmployeesScreen()),
      (Icons.schedule, 'حضور و غیاب', 'ثبت ورود، خروج و اضافه‌کاری', AppColors.secondary, const AttendanceScreen()),
      (Icons.payments, 'حقوق و دستمزد', 'محاسبه و پرداخت', AppColors.success, const SalaryScreen()),
      (Icons.handyman, 'ابزار و تجهیزات', 'خرید، انتقال، خرابی و تعمیر', AppColors.moduleTools, const ToolsScreen()),
      (Icons.inventory_2, 'انبار و قطعات', 'موجودی، مصرف و گردش کالا', AppColors.moduleWarehouse, const WarehouseScreen()),
      (Icons.task_alt, 'وظایف', 'کارهای اجرایی و مهلت‌ها', AppColors.primaryLight, const TasksScreen()),
    ];
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const SizedBox(height: 20),
          _header(),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.0,
              children: items.map((i) => GlassCard(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => i.$5)),
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [i.$4, Color.lerp(i.$4, Colors.white, 0.3)!]),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [BoxShadow(color: i.$4.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 6))],
                      ),
                      child: Icon(i.$1, color: Colors.white, size: 26),
                    ),
                    const SizedBox(height: 10),
                    Text(i.$2,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(i.$3,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 9.5, color: AppColors.textMuted(Theme.of(context).brightness))),
                  ],
                ),
              )).toList(),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _header() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: AppColors.headerGradient, borderRadius: BorderRadius.circular(22)),
      child: const Row(children: [
        Icon(Icons.dashboard_customize, color: Colors.white, size: 30),
        SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('عملیات روزانه', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          Text('کارکنان، حضور، حقوق، ابزار، انبار و وظایف', style: TextStyle(color: Colors.white70, fontSize: 11)),
        ])),
      ]),
    );
  }
}
