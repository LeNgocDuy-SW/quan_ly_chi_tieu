import 'package:flutter/material.dart';
import 'dart:math';
import '../services/auth_service.dart';
import '../models/purchase.dart';
import 'package:provider/provider.dart';
import '../providers/purchase_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/navigation_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/app_colors.dart';
import 'receipt_scan_screen.dart';

class PurchaseListScreen extends StatefulWidget {
  const PurchaseListScreen({super.key});

  @override
  State<PurchaseListScreen> createState() => _PurchaseListScreenState();
}

class _PurchaseListScreenState extends State<PurchaseListScreen> {
  late Future<List<dynamic>> _dataFuture;

  @override
  void initState() {
    super.initState();
    _dataFuture = Future.wait([
      AuthService.getAllUsers(),
      AuthService.getCurrentUser(),
    ]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<NotificationProvider>().fetchNotifications();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final purchaseProvider = context.watch<PurchaseProvider>();
    final pur = purchaseProvider.currentMonthPurchases;

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: FutureBuilder<List<dynamic>>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.redAccent,
                      size: 48,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      "Không thể tải dữ liệu: ${snapshot.error}",
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _dataFuture = Future.wait([
                            AuthService.getAllUsers(),
                            AuthService.getCurrentUser(),
                          ]);
                        });
                        context.read<PurchaseProvider>().loadPurchases();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.black,
                      ),
                      child: const Text("Thử lại"),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primaryPurple),
            );
          }
          final users = snapshot.data![0] as List<Map<String, dynamic>>;
          final currentUser = snapshot.data![1] as Map<String, dynamic>;

          final userMap = {for (var u in users) u["id"] as String: u};

          double totalSpend = 0;
          Map<String, double> spendPerUserId = {};
          Map<String, double> requiredToPay = {
            for (var u in users) u["id"] as String: 0,
          };

          for (var p in pur) {
            spendPerUserId[p.buyerId] =
                (spendPerUserId[p.buyerId] ?? 0) + p.amount;
            totalSpend += p.amount;

            List<String> shared =
                (p.sharedWith != null && p.sharedWith!.isNotEmpty)
                ? p.sharedWith!
                : userMap.keys.cast<String>().toList();
            if (shared.isNotEmpty) {
              double pPerPerson = p.amount / shared.length;
              for (var uid in shared) {
                requiredToPay[uid] = (requiredToPay[uid] ?? 0) + pPerPerson;
              }
            }
          }

          final List<Color> palette = [
            const Color(0xFFC7B9FF),
            const Color(0xFFFFA2A2),
            const Color(0xFF8AE0AA),
            const Color(0xFFF9D876),
          ];
          int colorIndex = 0;
          Map<String, Color> userColors = {};
          for (var uid in spendPerUserId.keys) {
            userColors[uid] = palette[colorIndex % palette.length];
            colorIndex++;
          }

          return Stack(
            children: [
              // Scrollable content
              RefreshIndicator(
                color: AppColors.primaryPurple,
                onRefresh: () async {
                  await context.read<PurchaseProvider>().loadPurchases();
                  if (mounted) {
                    setState(() {
                      _dataFuture = Future.wait([
                        AuthService.getAllUsers(),
                        AuthService.getCurrentUser(),
                      ]);
                    });
                  }
                },
                child: CustomScrollView(
                  slivers: [
                    // The top section with light purple background
                    SliverToBoxAdapter(
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.bottomCenter,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(bottom: 28),
                            padding: const EdgeInsets.only(
                              top: 60,
                              left: 24,
                              right: 24,
                              bottom: 40,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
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
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          "Welcome back!",
                                          style: GoogleFonts.outfit(
                                            color: Colors.black87,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          currentUser["display_name"] ??
                                              currentUser["username"],
                                          style: GoogleFonts.outfit(
                                            color: Colors.black,
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        Consumer<NotificationProvider>(
                                          builder:
                                              (context, notifProvider, child) {
                                                return IconButton(
                                                  icon: Badge(
                                                    isLabelVisible:
                                                        notifProvider
                                                            .unreadCount >
                                                        0,
                                                    label: Text(
                                                      notifProvider.unreadCount
                                                          .toString(),
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                    backgroundColor: Colors.red,
                                                    child: const Icon(
                                                      Icons
                                                          .notifications_outlined,
                                                      size: 28,
                                                      color: Colors.black87,
                                                    ),
                                                  ),
                                                  onPressed: () {
                                                    context
                                                        .read<
                                                          NotificationProvider
                                                        >()
                                                        .fetchNotifications();
                                                    _showNotificationsSheet(
                                                      context,
                                                    );
                                                  },
                                                );
                                              },
                                        ),
                                        const SizedBox(width: 8),
                                        GestureDetector(
                                          onTap: () async {
                                            final picker = ImagePicker();
                                            final image = await picker
                                                .pickImage(
                                                  source: ImageSource.gallery,
                                                );
                                            if (image != null) {
                                              await AuthService.uploadAvatar(
                                                image.path,
                                              );
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(
                                                  context,
                                                ).showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      "Cập nhật Avatar thành công!",
                                                    ),
                                                  ),
                                                );
                                                // Reload data to show new avatar instantly
                                                setState(() {
                                                  _dataFuture = Future.wait([
                                                    AuthService.getAllUsers(),
                                                    AuthService.getCurrentUser(),
                                                  ]);
                                                });
                                              }
                                            }
                                          },
                                          child: CircleAvatar(
                                            radius: 24,
                                            backgroundColor: Colors.white,
                                            backgroundImage:
                                                currentUser["avatar"] != null
                                                ? NetworkImage(
                                                    '${currentUser["avatar"]}',
                                                  )
                                                : null,
                                            child: currentUser["avatar"] == null
                                                ? Text(
                                                    (currentUser["display_name"] ??
                                                            currentUser["username"])[0]
                                                        .toUpperCase(),
                                                    style: GoogleFonts.outfit(
                                                      fontSize: 20,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: AppColors
                                                          .primaryPurple,
                                                    ),
                                                  )
                                                : null,
                                          ),
                                        ),
                                      ],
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
                                      onPressed: () => context
                                          .read<PurchaseProvider>()
                                          .previousMonth(),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.05,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        "Tháng ${purchaseProvider.selectedMonth}/${purchaseProvider.selectedYear}",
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
                                      onPressed: () => context
                                          .read<PurchaseProvider>()
                                          .nextMonth(),
                                    ),
                                  ],
                                ),
                                if (purchaseProvider.selectedMonth !=
                                        DateTime.now().month ||
                                    purchaseProvider.selectedYear !=
                                        DateTime.now().year) ...[
                                  const SizedBox(height: 8),
                                  GestureDetector(
                                    onTap: () => context
                                        .read<PurchaseProvider>()
                                        .resetToCurrentMonth(),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.orange
                                            .withValues(alpha: 0.15),
                                        borderRadius:
                                            BorderRadius.circular(16),
                                        border: Border.all(
                                          color: Colors.orange
                                              .withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.history,
                                            size: 14,
                                            color: Colors.deepOrange,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            "Đang xem lịch sử • Bấm để về Tháng ${DateTime.now().month}/${DateTime.now().year}",
                                            style: GoogleFonts.outfit(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.deepOrange,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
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
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.people,
                                        size: 20,
                                        color: Colors.black54,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        "${userMap.length} thành viên",
                                        style: GoogleFonts.outfit(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (totalSpend > 0) ...[
                                  const SizedBox(height: 24),
                                  Column(
                                    children: userMap.values.map((userObj) {
                                      String userName =
                                          userObj["display_name"] ??
                                          userObj["username"];
                                      double paid =
                                          spendPerUserId[userObj["id"]] ?? 0;
                                      double requiredAmt =
                                          requiredToPay[userObj["id"]] ?? 0;
                                      double balance = paid - requiredAmt;
                                      bool isReceive = balance > 0;
                                      bool isBalanced = balance == 0;

                                      return Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 12,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: 0.05,
                                              ),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                          border: Border.all(
                                            color: isBalanced
                                                ? Colors.transparent
                                                : (isReceive
                                                          ? const Color(
                                                              0xFF8AE0AA,
                                                            )
                                                          : const Color(
                                                              0xFFFFA2A2,
                                                            ))
                                                      .withValues(alpha: 0.3),
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Row(
                                              children: [
                                                CircleAvatar(
                                                  radius: 20,
                                                  backgroundColor: Colors.white,
                                                  backgroundImage:
                                                      userObj["avatar"] != null
                                                      ? NetworkImage(
                                                          '${userObj["avatar"]}',
                                                        )
                                                      : null,
                                                  child:
                                                      userObj["avatar"] == null
                                                      ? Text(
                                                          userName.isNotEmpty
                                                              ? userName[0]
                                                                    .toUpperCase()
                                                              : "?",
                                                          style: GoogleFonts.outfit(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            fontSize: 16,
                                                            color: AppColors
                                                                .primaryPurple,
                                                          ),
                                                        )
                                                      : null,
                                                ),
                                                const SizedBox(width: 12),
                                                Text(
                                                  userName,
                                                  style: GoogleFonts.outfit(
                                                    color: Colors.black87,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 16,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Text(
                                                  isBalanced
                                                      ? "Vừa đủ"
                                                      : "${balance.abs().toStringAsFixed(0)} đ",
                                                  style: GoogleFonts.outfit(
                                                    color: isBalanced
                                                        ? Colors.black54
                                                        : (isReceive
                                                              ? const Color(
                                                                  0xFF4CAF50,
                                                                )
                                                              : Colors
                                                                    .redAccent),
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 16,
                                                  ),
                                                ),
                                                if (!isBalanced)
                                                  Row(
                                                    children: [
                                                      Text(
                                                        isReceive
                                                            ? "Nhận lại"
                                                            : "Cần đóng",
                                                        style: GoogleFonts.outfit(
                                                          color: isReceive
                                                              ? const Color(
                                                                  0xFF4CAF50,
                                                                )
                                                              : Colors
                                                                    .redAccent,
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Icon(
                                                        isReceive
                                                            ? Icons
                                                                  .arrow_downward
                                                            : Icons
                                                                  .arrow_upward,
                                                        size: 14,
                                                        color: isReceive
                                                            ? const Color(
                                                                0xFF4CAF50,
                                                              )
                                                            : Colors.redAccent,
                                                      ),
                                                    ],
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Nút quét hóa đơn OCR
                                ElevatedButton.icon(
                                  onPressed: () async {
                                    final result = await Navigator.push<bool>(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ReceiptScanScreen(userMap: userMap),
                                      ),
                                    );
                                    if (result == true && context.mounted) {
                                      final provider = context.read<PurchaseProvider>();
                                      await provider.loadPurchases();
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Row(
                                              children: [
                                                const Icon(
                                                  Icons.check_circle,
                                                  color: Colors.white,
                                                  size: 20,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    'Đã lưu thành công vào Tháng ${provider.selectedMonth}/${provider.selectedYear}!',
                                                    style: GoogleFonts.outfit(
                                                      color: Colors.white,
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            backgroundColor: const Color(0xFF4CAF50),
                                            behavior: SnackBarBehavior.floating,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.document_scanner_rounded,
                                    color: Colors.white,
                                  ),
                                  label: Text(
                                    "Quét HĐ",
                                    style: GoogleFonts.outfit(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      fontSize: 15,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF7B61FF),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    elevation: 8,
                                    shadowColor: const Color(
                                      0xFF7B61FF,
                                    ).withValues(alpha: 0.5),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                // Nút thêm thủ công
                                ElevatedButton.icon(
                                  onPressed: () =>
                                      _showPurchaseDialog(context, userMap),
                                  icon: const Icon(
                                    Icons.add,
                                    color: Colors.black,
                                  ),
                                  label: Text(
                                    "Thêm",
                                    style: GoogleFonts.outfit(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black,
                                      fontSize: 15,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFF9D876),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    elevation: 8,
                                    shadowColor: const Color(
                                      0xFFF9D876,
                                    ).withValues(alpha: 0.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Graph and list sections
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24.0,
                          vertical: 24.0,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (pur.isNotEmpty) ...[
                              _buildChartSection(
                                context,
                                spendPerUserId,
                                userColors,
                                totalSpend,
                                userMap,
                              ),
                              const SizedBox(height: 32),
                            ],
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "Danh sách chi tiết",
                                  style: GoogleFonts.outfit(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary(context),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),

                    // List of purchases
                    SliverPadding(
                      padding: const EdgeInsets.only(
                        left: 24,
                        right: 24,
                        bottom: 100,
                      ), // padding for bottom nav
                      sliver: pur.isEmpty
                          ? SliverToBoxAdapter(
                              child: Center(
                                child: Text(
                                  "Chưa có khoản chi tiêu nào",
                                  style: GoogleFonts.outfit(
                                    color: AppColors.textSecondary(context),
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            )
                          : SliverList(
                              delegate: SliverChildBuilderDelegate((
                                context,
                                index,
                              ) {
                                final p = pur[index];
                                final buyerObj = userMap[p.buyerId];
                                final buyerName = buyerObj != null
                                    ? (buyerObj["display_name"] ??
                                          buyerObj["username"])
                                    : "Không rõ";
                                final buyerColor =
                                    userColors[p.buyerId] ?? Colors.grey;

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 16),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: AppColors.card(context),
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 48,
                                        height: 48,
                                        decoration: BoxDecoration(
                                          color: buyerColor.withValues(
                                            alpha: 0.2,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Center(
                                          child:
                                              buyerObj != null &&
                                                  buyerObj["avatar"] != null
                                              ? CircleAvatar(
                                                  radius: 24,
                                                  backgroundColor:
                                                      Colors.transparent,
                                                  backgroundImage: NetworkImage(
                                                    '${buyerObj["avatar"]}',
                                                  ),
                                                )
                                              : Text(
                                                  buyerName.isNotEmpty
                                                      ? buyerName[0]
                                                            .toUpperCase()
                                                      : '?',
                                                  style: GoogleFonts.outfit(
                                                    color: buyerColor,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 20,
                                                  ),
                                                ),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              p.description,
                                              style: GoogleFonts.outfit(
                                                color: AppColors.textPrimary(
                                                  context,
                                                ),
                                                fontWeight: FontWeight.w600,
                                                fontSize: 16,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              "${p.createdAt.day}/${p.createdAt.month}/${p.createdAt.year}",
                                              style: GoogleFonts.outfit(
                                                color: AppColors.textSecondary(
                                                  context,
                                                ),
                                                fontSize: 13,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            "-${p.amount.toStringAsFixed(0)}đ",
                                            style: GoogleFonts.outfit(
                                              color: AppColors.textPrimary(
                                                context,
                                              ),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                          PopupMenuButton<String>(
                                            icon: Icon(
                                              Icons.more_horiz,
                                              color: AppColors.textSecondary(
                                                context,
                                              ),
                                            ),
                                            color: AppColors.cardElevated(
                                              context,
                                            ),
                                            onSelected: (value) async {
                                              if (value == 'edit') {
                                                _showPurchaseDialog(
                                                  context,
                                                  userMap,
                                                  p: p,
                                                );
                                              } else if (value == 'delete') {
                                                try {
                                                  await context
                                                      .read<PurchaseProvider>()
                                                      .deletePurchase(p.id);
                                                } catch (e) {
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      const SnackBar(
                                                        content: Text(
                                                          "Lỗi xóa khoản chi tiêu",
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                }
                                              }
                                            },
                                            itemBuilder: (context) => [
                                              PopupMenuItem(
                                                value: 'edit',
                                                child: Text(
                                                  "Sửa",
                                                  style: GoogleFonts.outfit(
                                                    color:
                                                        AppColors.textPrimary(
                                                          context,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                              PopupMenuItem(
                                                value: 'delete',
                                                child: Text(
                                                  "Xóa",
                                                  style: GoogleFonts.outfit(
                                                    color: Colors.redAccent,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }, childCount: pur.length),
                            ),
                    ),
                  ],
                ),
              ),
              if (purchaseProvider.isLoading)
                const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryPurple,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildChartSection(
    BuildContext context,
    Map<String, double> spendPerUserId,
    Map<String, Color> userColors,
    double totalSpend,
    Map<String, Map<String, dynamic>> userMap,
  ) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Tỷ lệ đóng góp",
                style: GoogleFonts.outfit(
                  color: AppColors.textPrimary(context),
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              Icon(Icons.pie_chart, color: AppColors.textSecondary(context)),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 160,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(160, 160),
                  painter: _DonutChartPainter(
                    spendPerUserId: spendPerUserId,
                    userColors: userColors,
                    totalSpend: totalSpend,
                  ),
                ),
                Text(
                  "100%",
                  style: GoogleFonts.outfit(
                    color: AppColors.textPrimary(context),
                    fontWeight: FontWeight.bold,
                    fontSize: 24,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Column(
            children: spendPerUserId.entries.map((e) {
              final userObj = userMap[e.key];
              final userName = userObj != null
                  ? (userObj["display_name"] ?? userObj["username"])
                  : "Không rõ";

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6.0),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: userColors[e.key],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        userName,
                        style: GoogleFonts.outfit(
                          color: AppColors.textSecondary(context),
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      "${e.value.toStringAsFixed(0)} đ",
                      style: GoogleFonts.outfit(
                        color: AppColors.textPrimary(context),
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "(${((e.value / totalSpend) * 100).toStringAsFixed(1)}%)",
                      style: GoogleFonts.outfit(
                        color: AppColors.primaryPurple,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  void _showPurchaseDialog(
    BuildContext context,
    Map<String, Map<String, dynamic>> userMap, {
    Purchase? p,
  }) {
    final descController = TextEditingController(text: p?.description ?? '');
    final amountController = TextEditingController(
      text: p != null ? p.amount.toStringAsFixed(0) : '',
    );

    // Default: split with everyone if new or if sharedWith is null/empty
    List<String> sharedWith =
        (p?.sharedWith != null && p!.sharedWith!.isNotEmpty)
        ? List<String>.from(p.sharedWith!)
        : userMap.keys.toList();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.card(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: Text(
                p == null ? "Thêm khoản chi tiêu" : "Sửa khoản chi tiêu",
                style: GoogleFonts.outfit(
                  color: AppColors.textPrimary(context),
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: descController,
                      style: TextStyle(color: AppColors.textPrimary(context)),
                      decoration: InputDecoration(
                        labelText: "Sản Phẩm",
                        labelStyle: TextStyle(
                          color: AppColors.textSecondary(context),
                        ),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: AppColors.border(context),
                          ),
                        ),
                        focusedBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: AppColors.primaryPurple,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: amountController,
                      style: TextStyle(color: AppColors.textPrimary(context)),
                      decoration: InputDecoration(
                        labelText: "Giá tiền",
                        labelStyle: TextStyle(
                          color: AppColors.textSecondary(context),
                        ),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: AppColors.border(context),
                          ),
                        ),
                        focusedBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: AppColors.primaryPurple,
                          ),
                        ),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      "Chia đều cho:",
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: userMap.entries.map((entry) {
                        final uid = entry.key;
                        final userObj = entry.value;
                        final userName =
                            userObj["display_name"] ?? userObj["username"];
                        bool isSelected = sharedWith.contains(uid);
                        return GestureDetector(
                          onTap: () {
                            setDialogState(() {
                              if (isSelected) {
                                sharedWith.remove(uid);
                              } else {
                                sharedWith.add(uid);
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primaryPurple
                                  : (Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.white12
                                        : Colors.grey[200]),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.check_circle
                                      : Icons.circle_outlined,
                                  color: isSelected
                                      ? Colors.black
                                      : AppColors.textSecondary(context),
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  userName,
                                  style: GoogleFonts.outfit(
                                    color: isSelected
                                        ? Colors.black
                                        : AppColors.textPrimary(context),
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    fontSize: 14,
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
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    "Hủy",
                    style: GoogleFonts.outfit(
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final amount = double.tryParse(amountController.text);
                    if (descController.text.isEmpty ||
                        amount == null ||
                        amount <= 0) {
                      return;
                    }
                    if (sharedWith.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("Phải chọn ít nhất 1 người chia tiền!"),
                        ),
                      );
                      return;
                    }
                    try {
                      if (p == null) {
                        await context.read<PurchaseProvider>().addPurchase(
                          descController.text,
                          amount,
                          sharedWith: sharedWith,
                        );
                      } else {
                        await context.read<PurchaseProvider>().updatePurchase(
                          p.id,
                          descController.text,
                          amount,
                          sharedWith: sharedWith,
                        );
                      }
                      if (context.mounted) Navigator.pop(context);
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text("Lỗi: $e")));
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryPurple,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    "Lưu",
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showNotificationsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.background(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Consumer<NotificationProvider>(
          builder: (context, provider, child) {
            if (provider.isLoading) {
              return const Center(
                child: CircularProgressIndicator(
                  color: AppColors.primaryPurple,
                ),
              );
            }
            if (provider.notifications.isEmpty) {
              return Center(
                child: Text(
                  "Không có thông báo nào",
                  style: GoogleFonts.outfit(
                    color: AppColors.textSecondary(context),
                    fontSize: 16,
                  ),
                ),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: provider.notifications.length,
              itemBuilder: (context, index) {
                final notif = provider.notifications[index];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: notif.isRead
                        ? Colors.grey[300]
                        : AppColors.primaryPurple.withValues(alpha: 0.2),
                    child: Icon(
                      Icons.notifications,
                      color: notif.isRead
                          ? Colors.grey
                          : AppColors.primaryPurple,
                    ),
                  ),
                  title: Text(
                    notif.title,
                    style: GoogleFonts.outfit(
                      fontWeight: notif.isRead
                          ? FontWeight.normal
                          : FontWeight.bold,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  subtitle: Text(
                    notif.message,
                    style: GoogleFonts.outfit(
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  onTap: () {
                    if (!notif.isRead) {
                      provider.markAsRead(notif.id);
                    }
                    Navigator.pop(context);
                    if (notif.title.contains("Nhiệm vụ") ||
                        notif.title.contains("Đến lượt")) {
                      context.read<NavigationProvider>().setIndex(2);
                    }
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  final Map<String, double> spendPerUserId;
  final Map<String, Color> userColors;
  final double totalSpend;

  _DonutChartPainter({
    required this.spendPerUserId,
    required this.userColors,
    required this.totalSpend,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (totalSpend == 0) return;

    double startAngle = -pi / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width / 2, size.height / 2);
    final strokeWidth = 20.0;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    for (var entry in spendPerUserId.entries) {
      final sweepAngle = (entry.value / totalSpend) * 2 * pi;
      final actualSweep = sweepAngle > 0.1 ? sweepAngle - 0.1 : sweepAngle;

      paint.color = userColors[entry.key] ?? Colors.grey;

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
