import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:math';
import '../services/auth_service.dart';
import 'dart:io';
import 'package:screenshot/screenshot.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../providers/purchase_provider.dart';
import '../providers/bill_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';
import 'bill_screen.dart';

class SettlementScreen extends StatefulWidget {
  const SettlementScreen({super.key});

  @override
  State<SettlementScreen> createState() => _SettlementScreenState();
}

class _SettlementScreenState extends State<SettlementScreen> {
  Map<String, dynamic>? userMap;
  Set<String> selectedUsers = {};
  final ScreenshotController _screenshotController = ScreenshotController();
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    final users = await AuthService.getAllUsers();
    if (mounted) {
      setState(() {
        userMap = {for (var u in users) u["id"] as String: u};
        selectedUsers = Set.from(userMap!.keys);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (userMap == null) {
      return Scaffold(
        backgroundColor: AppColors.background(context),
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primaryPurple),
        ),
      );
    }

    final purchaseProvider = context.watch<PurchaseProvider>();
    final billProvider = context.watch<BillProvider>();

    final selectedMonth = purchaseProvider.selectedMonth;
    final selectedYear = purchaseProvider.selectedYear;

    final currentBills = billProvider.bills
        .where((b) => b.month == selectedMonth && b.year == selectedYear)
        .toList();
    double totalBill = 0;
    for (var b in currentBills) {
      totalBill +=
          b.rentAmount +
          b.otherAmount +
          b.wifiAmount +
          b.parkingAmount +
          (b.waterPrice * b.waterQuantity) +
          (b.electricityPrice * b.electricityQuantity);
    }

    final currentPurchases = purchaseProvider.currentMonthPurchases;
    double totalPurchase = 0;
    Map<String, double> spendPerUser = {};
    for (var p in currentPurchases) {
      spendPerUser[p.buyerId] = (spendPerUser[p.buyerId] ?? 0) + p.amount;
      totalPurchase += p.amount;
    }

    double totalSpend = totalBill + totalPurchase;

    // Tính toán số tiền mỗi người phải đóng
    Map<String, double> requiredToPay = {};
    for (var uid in selectedUsers) {
      requiredToPay[uid] = 0;
    }

    double billPerPerson = selectedUsers.isEmpty
        ? 0
        : totalBill / selectedUsers.length;
    for (var uid in selectedUsers) {
      requiredToPay[uid] = (requiredToPay[uid] ?? 0) + billPerPerson;
    }

    for (var p in currentPurchases) {
      List<String> shared = (p.sharedWith != null && p.sharedWith!.isNotEmpty)
          ? p.sharedWith!
          : selectedUsers.toList();

      if (shared.isEmpty) continue;

      double pPerPerson = p.amount / shared.length;
      for (var uid in shared) {
        requiredToPay[uid] = (requiredToPay[uid] ?? 0) + pPerPerson;
      }
    }

    final numericData = <String, double>{};
    if (totalBill > 0) numericData["Hóa đơn"] = totalBill;
    if (totalPurchase > 0) numericData["Mua sắm"] = totalPurchase;

    final colors = [const Color(0xFFF9D876), const Color(0xFF8AE0AA)];
    final keyColors = <String, Color>{};
    int cIdx = 0;
    for (var key in numericData.keys) {
      keyColors[key] = colors[cIdx % colors.length];
      cIdx++;
    }

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.only(
                top: 60,
                left: 24,
                right: 24,
                bottom: 40,
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.headerPurple
                    : AppColors.card(context),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(40),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Tổng kết",
                        style: GoogleFonts.outfit(
                          color: Colors.black,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      _isSharing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.black87,
                                strokeWidth: 2,
                              ),
                            )
                          : IconButton(
                              icon: const Icon(
                                Icons.share,
                                color: Colors.black87,
                              ),
                              onPressed: _shareBill,
                            ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.chevron_left,
                          color: Colors.black87,
                        ),
                        onPressed: () => purchaseProvider.previousMonth(),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          "Tháng $selectedMonth/$selectedYear",
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.chevron_right,
                          color: Colors.black87,
                        ),
                        onPressed: () => purchaseProvider.nextMonth(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    "${totalSpend.toStringAsFixed(0)} đ",
                    style: GoogleFonts.outfit(
                      fontSize: 48,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                      letterSpacing: -1,
                    ),
                  ),
                ],
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Screenshot(
              controller: _screenshotController,
              child: Container(
                color: AppColors.background(context),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 24,
                ),
                child: Column(
                  children: [
                    if (numericData.isNotEmpty && totalSpend > 0)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppColors.card(context),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Column(
                          children: [
                            SizedBox(
                              height: 160,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CustomPaint(
                                    size: const Size(160, 160),
                                    painter: _SettlementChartPainter(
                                      data: numericData,
                                      colors: keyColors,
                                      total: totalSpend,
                                    ),
                                  ),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        "Tổng chi",
                                        style: GoogleFonts.outfit(
                                          color: AppColors.textSecondary(
                                            context,
                                          ),
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            Wrap(
                              spacing: 16,
                              runSpacing: 12,
                              alignment: WrapAlignment.center,
                              children: numericData.entries.map((e) {
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: keyColors[e.key],
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      "${e.key} (${((e.value / totalSpend) * 100).toStringAsFixed(1)}%)",
                                      style: GoogleFonts.outfit(
                                        color: AppColors.textPrimary(context),
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 16),
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const BillScreen(),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.primaryPurple.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.primaryPurple.withValues(
                              alpha: 0.2,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.receipt_long,
                              color: AppColors.primaryPurple,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                "Chi tiết hóa đơn điện, nước, nhà",
                                style: GoogleFonts.outfit(
                                  color: AppColors.textPrimary(context),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right,
                              color: AppColors.textSecondary(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Chọn người tham gia",
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: userMap!.entries.map((entry) {
                              final uid = entry.key;
                              final user = entry.value;
                              final userName =
                                  user["display_name"] ?? user["username"];
                              bool isSelected = selectedUsers.contains(uid);
                              return GestureDetector(
                                onTap: () {
                                  setState(() {
                                    if (isSelected) {
                                      selectedUsers.remove(uid);
                                    } else {
                                      selectedUsers.add(uid);
                                    }
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primaryPurple
                                        : (Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? Colors.white12
                                              : Colors.grey[200]),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(
                                        radius: 12,
                                        backgroundColor: isSelected
                                            ? Colors.black26
                                            : Colors.grey[400],
                                        backgroundImage: user["avatar"] != null
                                            ? NetworkImage('${user["avatar"]}')
                                            : null,
                                        child: user["avatar"] == null
                                            ? Text(
                                                userName.isNotEmpty
                                                    ? userName[0].toUpperCase()
                                                    : "?",
                                                style: GoogleFonts.outfit(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12,
                                                  color: Colors.black,
                                                ),
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        userName,
                                        style: GoogleFonts.outfit(
                                          color: isSelected
                                              ? Colors.black
                                              : AppColors.textPrimary(context),
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Kết quả bù trừ",
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "Tùy chọn chia tiền theo từng khoản chi",
                            style: GoogleFonts.outfit(
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                          Divider(height: 32, color: AppColors.border(context)),
                          ...userMap!.entries.map((entry) {
                            final uid = entry.key;
                            final user = entry.value;
                            final userName =
                                user["display_name"] ?? user["username"];
                            bool isSelected = selectedUsers.contains(uid);
                            double paid = spendPerUser[uid] ?? 0;
                            double balance = 0;
                            if (isSelected) {
                              balance = paid - (requiredToPay[uid] ?? 0);
                            } else {
                              balance = paid - (requiredToPay[uid] ?? 0);
                            }

                            Color statusColor = balance > 0
                                ? const Color(0xFF8AE0AA)
                                : (balance < 0
                                      ? const Color(0xFFFFA2A2)
                                      : Colors.white54);
                            String statusText = balance > 0
                                ? "Nhận lại"
                                : (balance < 0 ? "Cần trả" : "Hoà");

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: (isSelected || paid > 0)
                                    ? statusColor.withValues(alpha: 0.1)
                                    : (Theme.of(context).brightness ==
                                              Brightness.dark
                                          ? Colors.white12
                                          : Colors.grey[100]),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: (isSelected || paid > 0)
                                      ? statusColor.withValues(alpha: 0.3)
                                      : Colors.transparent,
                                ),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor: (isSelected || paid > 0)
                                        ? statusColor
                                        : Colors.grey[400],
                                    foregroundColor: Colors.black,
                                    backgroundImage: user["avatar"] != null
                                        ? NetworkImage('${user["avatar"]}')
                                        : null,
                                    child: user["avatar"] == null
                                        ? Text(
                                            userName.isNotEmpty
                                                ? userName[0].toUpperCase()
                                                : "?",
                                            style: GoogleFonts.outfit(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 18,
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          userName,
                                          style: GoogleFonts.outfit(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.textPrimary(
                                              context,
                                            ),
                                          ),
                                        ),
                                        if (paid > 0)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4.0,
                                            ),
                                            child: Text(
                                              "Đã chi: ${paid.toStringAsFixed(0)} đ",
                                              style: GoogleFonts.outfit(
                                                fontSize: 14,
                                                color: AppColors.primaryYellow,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        isSelected || paid > 0
                                            ? (balance == 0
                                                  ? "Hoà 0 đ"
                                                  : "${(balance.abs()).toStringAsFixed(0)} đ")
                                            : "Không tham gia",
                                        style: GoogleFonts.outfit(
                                          color: isSelected || paid > 0
                                              ? statusColor
                                              : AppColors.textSecondary(
                                                  context,
                                                ),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 18,
                                        ),
                                      ),
                                      if ((isSelected || paid > 0) &&
                                          balance != 0)
                                        Container(
                                          margin: const EdgeInsets.only(top: 4),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: statusColor,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            statusText,
                                            style: GoogleFonts.outfit(
                                              color: Colors.black,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 100), // padding for bottom nav
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _shareBill() async {
    setState(() => _isSharing = true);
    try {
      final image = await _screenshotController.capture(
        delay: const Duration(milliseconds: 10),
      );
      if (!mounted) return;
      if (image != null) {
        final directory = await getTemporaryDirectory();
        if (!mounted) return;
        final selectedMonth = context.read<PurchaseProvider>().selectedMonth;
        final imagePath = await File(
          '${directory.path}/hoa_don_thang_$selectedMonth.png',
        ).create();
        await imagePath.writeAsBytes(image);
        await Share.shareXFiles([
          XFile(imagePath.path),
        ], text: 'Hóa đơn tháng $selectedMonth');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Lỗi xuất hóa đơn: $e")));
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }
}

class _SettlementChartPainter extends CustomPainter {
  final Map<String, double> data;
  final Map<String, Color> colors;
  final double total;

  _SettlementChartPainter({
    required this.data,
    required this.colors,
    required this.total,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (total == 0) return;

    double startAngle = -pi / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width / 2, size.height / 2);
    final strokeWidth = 20.0;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    for (var entry in data.entries) {
      final sweepAngle = (entry.value / total) * 2 * pi;
      final actualSweep = sweepAngle > 0.1 ? sweepAngle - 0.1 : sweepAngle;

      paint.color = colors[entry.key]!;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - strokeWidth / 2),
        startAngle,
        actualSweep,
        false,
        paint,
      );
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
