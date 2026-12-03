import 'package:flutter/material.dart';
import 'purchase_screen.dart';
import '../providers/bill_provider.dart';
import '../providers/purchase_provider.dart';
import 'package:provider/provider.dart';
import 'settlement_screen.dart';
import 'profile_screen.dart';
import 'chore_screen.dart';
import '../theme/app_colors.dart';
import '../providers/navigation_provider.dart';

import '../services/update_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<Widget> _screens = const [
    PurchaseListScreen(),
    SettlementScreen(),
    ChoreScreen(),
    ProfileScreen(),
  ];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PurchaseProvider>().loadPurchases();
      context.read<BillProvider>().loadBills();
      UpdateService.checkForUpdate(context, isManual: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentIndex = context.watch<NavigationProvider>().currentIndex;

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: Stack(
        children: [
          // Body
          Positioned.fill(child: _screens[currentIndex]),

          // Floating Bottom Nav Bar
          Positioned(
            left: 24,
            right: 24,
            bottom: 24,
            child: Container(
              height: 70,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF151518) : Colors.white,
                borderRadius: BorderRadius.circular(35),
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? Colors.black.withValues(alpha: 0.3)
                        : Colors.grey.withValues(alpha: 0.2),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildNavItem(
                    Icons.account_balance_wallet,
                    "Chi tiêu",
                    0,
                    isDark,
                  ),
                  _buildNavItem(Icons.pie_chart, "Tổng kết", 1, isDark),
                  _buildNavItem(
                    Icons.check_circle_outline,
                    "Nhiệm vụ",
                    2,
                    isDark,
                  ),
                  _buildNavItem(Icons.person_outline, "Hồ sơ", 3, isDark),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index, bool isDark) {
    final navProvider = context.read<NavigationProvider>();
    final isSelected =
        context.watch<NavigationProvider>().currentIndex == index;
    return GestureDetector(
      onTap: () => navProvider.setIndex(index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: isSelected
            ? BoxDecoration(
                color: isDark ? Colors.white : Colors.black,
                borderRadius: BorderRadius.circular(20),
              )
            : const BoxDecoration(),
        child: Icon(
          icon,
          color: isSelected
              ? (isDark ? Colors.black : Colors.white)
              : (isDark ? Colors.white54 : Colors.black54),
          size: 28,
        ),
      ),
    );
  }
}
