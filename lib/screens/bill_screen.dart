import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/bill_provider.dart';
import '../models/monthlybill.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';

class BillScreen extends StatefulWidget {
  const BillScreen({super.key});

  @override
  State<BillScreen> createState() => _BillScreenState();
}

class _BillScreenState extends State<BillScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<BillProvider>().loadBills();
    });
  }

  @override
  Widget build(BuildContext context) {
    final billProvider = context.watch<BillProvider>();
    final bills = billProvider.bills;

    return Scaffold(
      backgroundColor: AppColors.background(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          "Hóa đơn hàng tháng",
          style: GoogleFonts.outfit(
            color: AppColors.textPrimary(context),
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: IconThemeData(color: AppColors.textPrimary(context)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: "Tải lại",
            onPressed: () => context.read<BillProvider>().loadBills(),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primaryPurple,
        onRefresh: () => context.read<BillProvider>().loadBills(),
        child: billProvider.isLoading && bills.isEmpty
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primaryPurple),
              )
            : billProvider.errorMessage != null && bills.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
                          const SizedBox(height: 16),
                          Text(
                            billProvider.errorMessage!,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.outfit(
                              color: AppColors.textPrimary(context),
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () => context.read<BillProvider>().loadBills(),
                            icon: const Icon(Icons.refresh),
                            label: const Text("Thử lại"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryPurple,
                              foregroundColor: Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : bills.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: Padding(
                            padding: const EdgeInsets.all(32.0),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryPurple.withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.receipt_long_outlined,
                                    size: 64,
                                    color: AppColors.primaryPurple,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                Text(
                                  "Chưa có hóa đơn nào",
                                  style: GoogleFonts.outfit(
                                    color: AppColors.textPrimary(context),
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  "Nhấn nút bên dưới để thêm hóa đơn tiền nhà, điện, nước cho tháng này.",
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.outfit(
                                    color: AppColors.textSecondary(context),
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                ElevatedButton.icon(
                                  onPressed: () => _showAddBillDialog(context),
                                  icon: const Icon(Icons.add),
                                  label: const Text("Thêm hóa đơn"),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryPurple,
                                    foregroundColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(
                          top: 16,
                          left: 20,
                          right: 20,
                          bottom: 100,
                        ),
                        itemCount: bills.length,
                        itemBuilder: (context, index) {
                          final bill = bills[index];
                          final totalAmount = bill.rentAmount +
                              (bill.electricityPrice * bill.electricityQuantity) +
                              (bill.waterPrice * bill.waterQuantity) +
                              bill.otherAmount +
                              bill.wifiAmount +
                              bill.parkingAmount;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 20),
                            decoration: BoxDecoration(
                              color: AppColors.card(context),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: AppColors.border(context).withValues(alpha: 0.5),
                              ),
                            ),
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: AppColors.primaryPurple.withValues(alpha: 0.15),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: const Icon(
                                              Icons.calendar_month,
                                              color: AppColors.primaryPurple,
                                              size: 22,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            "Tháng ${bill.month} / ${bill.year}",
                                            style: GoogleFonts.outfit(
                                              fontSize: 20,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.textPrimary(context),
                                            ),
                                          ),
                                        ],
                                      ),
                                      PopupMenuButton<String>(
                                        icon: Icon(
                                          Icons.more_horiz,
                                          color: AppColors.textSecondary(context),
                                        ),
                                        color: AppColors.cardElevated(context),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        onSelected: (value) async {
                                          if (value == 'edit') {
                                            _showEditBillDialog(context, bill);
                                          } else if (value == 'delete') {
                                            final confirm = await showDialog<bool>(
                                              context: context,
                                              builder: (ctx) => AlertDialog(
                                                backgroundColor: AppColors.card(ctx),
                                                title: Text(
                                                  "Xóa hóa đơn?",
                                                  style: GoogleFonts.outfit(
                                                    color: AppColors.textPrimary(ctx),
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                                content: Text(
                                                  "Bạn có chắc muốn xóa hóa đơn Tháng ${bill.month}/${bill.year}?",
                                                  style: GoogleFonts.outfit(
                                                    color: AppColors.textSecondary(ctx),
                                                  ),
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(ctx, false),
                                                    child: Text(
                                                      "Hủy",
                                                      style: GoogleFonts.outfit(
                                                        color: AppColors.textSecondary(ctx),
                                                      ),
                                                    ),
                                                  ),
                                                  ElevatedButton(
                                                    onPressed: () => Navigator.pop(ctx, true),
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: Colors.redAccent,
                                                      foregroundColor: Colors.white,
                                                    ),
                                                    child: const Text("Xóa"),
                                                  ),
                                                ],
                                              ),
                                            );

                                            if (confirm == true && context.mounted) {
                                              try {
                                                await context.read<BillProvider>().deleteBill(bill.id);
                                              } catch (e) {
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    SnackBar(content: Text("Lỗi xóa hóa đơn: $e")),
                                                  );
                                                }
                                              }
                                            }
                                          }
                                        },
                                        itemBuilder: (context) => [
                                          PopupMenuItem(
                                            value: 'edit',
                                            child: Row(
                                              children: [
                                                const Icon(Icons.edit_outlined, size: 18),
                                                const SizedBox(width: 8),
                                                Text(
                                                  "Sửa",
                                                  style: GoogleFonts.outfit(
                                                    color: AppColors.textPrimary(context),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          PopupMenuItem(
                                            value: 'delete',
                                            child: Row(
                                              children: [
                                                const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                                                const SizedBox(width: 8),
                                                Text(
                                                  "Xóa",
                                                  style: GoogleFonts.outfit(color: Colors.redAccent),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryPurple.withValues(alpha: 0.05),
                                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
                                  ),
                                  child: Column(
                                    children: [
                                      if (bill.rentAmount > 0)
                                        _BuildCategory(
                                          context: context,
                                          label: "Tiền phòng",
                                          value: "${bill.rentAmount} đ",
                                        ),
                                      _BuildCategory(
                                        context: context,
                                        label: "Số điện",
                                        value: "${bill.electricityQuantity} số (${bill.electricityPrice} đ/số)",
                                      ),
                                      _BuildCategory(
                                        context: context,
                                        label: "Tổng tiền điện",
                                        value: "${bill.electricityPrice * bill.electricityQuantity} đ",
                                      ),
                                      _BuildCategory(
                                        context: context,
                                        label: "Số nước",
                                        value: "${bill.waterQuantity} khối (${bill.waterPrice} đ/khối)",
                                      ),
                                      _BuildCategory(
                                        context: context,
                                        label: "Tổng tiền nước",
                                        value: "${bill.waterPrice * bill.waterQuantity} đ",
                                      ),
                                      if (bill.wifiAmount > 0)
                                        _BuildCategory(
                                          context: context,
                                          label: "Phí wifi",
                                          value: "${bill.wifiAmount} đ",
                                        ),
                                      if (bill.parkingAmount > 0)
                                        _BuildCategory(
                                          context: context,
                                          label: "Phí gửi xe",
                                          value: "${bill.parkingAmount} đ",
                                        ),
                                      if (bill.otherAmount > 0)
                                        _BuildCategory(
                                          context: context,
                                          label: "Dịch vụ/Khác",
                                          value: "${bill.otherAmount} đ",
                                        ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 12),
                                        child: Divider(
                                          color: AppColors.primaryPurple.withValues(alpha: 0.2),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 14,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryPurple,
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              "TỔNG CỘNG",
                                              style: GoogleFonts.outfit(
                                                color: Colors.black,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                            Text(
                                              "$totalAmount đ",
                                              style: GoogleFonts.outfit(
                                                color: Colors.black,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 20,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddBillDialog(context),
        backgroundColor: AppColors.primaryPurple,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.add),
        label: Text(
          "Thêm hóa đơn",
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  void _showAddBillDialog(BuildContext context) {
    final now = DateTime.now();
    int selectedMonth = now.month;
    int selectedYear = now.year;

    final rentController = TextEditingController(text: "");
    final electController = TextEditingController(text: "");
    final waterController = TextEditingController(text: "");
    final electPriceController = TextEditingController(text: "3500");
    final waterPriceController = TextEditingController(text: "25000");
    final wifiController = TextEditingController(text: "");
    final parkingController = TextEditingController(text: "");
    final otherController = TextEditingController(text: "");

    bool isSubmitting = false;

    Widget buildTextField(
      String label,
      TextEditingController controller, {
      String hint = "0",
      String? suffix,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: controller,
          style: TextStyle(color: AppColors.textPrimary(context)),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            suffixText: suffix,
            labelStyle: TextStyle(color: AppColors.textSecondary(context)),
            hintStyle: TextStyle(
              color: AppColors.textSecondary(context).withValues(alpha: 0.4),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppColors.border(context)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.primaryPurple),
            ),
          ),
          keyboardType: TextInputType.number,
        ),
      );
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.card(context),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              title: Text(
                "Thêm hóa đơn tháng",
                style: GoogleFonts.outfit(
                  color: AppColors.textPrimary(context),
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Chọn tháng và năm
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              initialValue: selectedMonth,
                              decoration: InputDecoration(
                                labelText: "Tháng",
                                labelStyle: TextStyle(color: AppColors.textSecondary(context)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: AppColors.border(context)),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(color: AppColors.primaryPurple),
                                ),
                              ),
                              dropdownColor: AppColors.card(context),
                              items: List.generate(12, (i) => i + 1).map((m) {
                                return DropdownMenuItem<int>(
                                  value: m,
                                  child: Text("Tháng $m", style: TextStyle(color: AppColors.textPrimary(context))),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setDialogState(() => selectedMonth = val);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              initialValue: selectedYear,
                              decoration: InputDecoration(
                                labelText: "Năm",
                                labelStyle: TextStyle(color: AppColors.textSecondary(context)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: AppColors.border(context)),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(color: AppColors.primaryPurple),
                                ),
                              ),
                              dropdownColor: AppColors.card(context),
                              items: [now.year - 1, now.year, now.year + 1].map((y) {
                                return DropdownMenuItem<int>(
                                  value: y,
                                  child: Text("$y", style: TextStyle(color: AppColors.textPrimary(context))),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setDialogState(() => selectedYear = val);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      buildTextField("Tiền phòng", rentController, hint: "Ví dụ: 3000000", suffix: "đ"),
                      Row(
                        children: [
                          Expanded(
                            child: buildTextField("Số điện", electController, hint: "Ví dụ: 120", suffix: "số"),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: buildTextField("Giá điện", electPriceController, hint: "3500", suffix: "đ/số"),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: buildTextField("Số nước", waterController, hint: "Ví dụ: 5", suffix: "khối"),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: buildTextField("Giá nước", waterPriceController, hint: "25000", suffix: "đ/khối"),
                          ),
                        ],
                      ),
                      buildTextField("Phí wifi", wifiController, hint: "0", suffix: "đ"),
                      buildTextField("Phí gửi xe", parkingController, hint: "0", suffix: "đ"),
                      buildTextField("Dịch vụ / Khác", otherController, hint: "0", suffix: "đ"),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                  child: Text("Hủy", style: GoogleFonts.outfit(color: AppColors.textSecondary(context))),
                ),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          setDialogState(() => isSubmitting = true);

                          final rent = int.tryParse(rentController.text) ?? 0;
                          final elect = int.tryParse(electController.text) ?? 0;
                          final electPrice = int.tryParse(electPriceController.text) ?? 3500;
                          final water = int.tryParse(waterController.text) ?? 0;
                          final waterPrice = int.tryParse(waterPriceController.text) ?? 25000;
                          final wifi = int.tryParse(wifiController.text) ?? 0;
                          final parking = int.tryParse(parkingController.text) ?? 0;
                          final other = int.tryParse(otherController.text) ?? 0;

                          try {
                            await context.read<BillProvider>().addBill(
                              month: selectedMonth,
                              year: selectedYear,
                              electricityQuantity: elect,
                              electricityPrice: electPrice,
                              waterQuantity: water,
                              waterPrice: waterPrice,
                              rentAmount: rent,
                              wifiAmount: wifi,
                              parkingAmount: parking,
                              otherAmount: other,
                            );

                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Thêm hóa đơn thành công!"),
                                  backgroundColor: AppColors.primaryGreen,
                                ),
                              );
                            }
                          } catch (e) {
                            setDialogState(() => isSubmitting = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text("Lỗi thêm hóa đơn: $e"),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryPurple,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                        )
                      : Text("Lưu", style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showEditBillDialog(BuildContext context, MonthlyBill bill) {
    final electController = TextEditingController(text: bill.electricityQuantity.toString());
    final waterController = TextEditingController(text: bill.waterQuantity.toString());
    final rentController = TextEditingController(text: bill.rentAmount.toString());
    final electPriceController = TextEditingController(text: bill.electricityPrice.toString());
    final waterPriceController = TextEditingController(text: bill.waterPrice.toString());
    final wifiController = TextEditingController(text: bill.wifiAmount.toString());
    final parkingController = TextEditingController(text: bill.parkingAmount.toString());
    final otherController = TextEditingController(text: bill.otherAmount.toString());

    bool isSubmitting = false;

    Widget buildTextField(
      String label,
      TextEditingController controller, {
      String? suffix,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          style: TextStyle(color: AppColors.textPrimary(context)),
          decoration: InputDecoration(
            labelText: label,
            suffixText: suffix,
            labelStyle: TextStyle(color: AppColors.textSecondary(context)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppColors.border(context)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.primaryPurple),
            ),
          ),
          keyboardType: TextInputType.number,
        ),
      );
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.card(context),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              title: Text(
                "Sửa hóa đơn Tháng ${bill.month}/${bill.year}",
                style: GoogleFonts.outfit(
                  color: AppColors.textPrimary(context),
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      buildTextField("Tiền phòng", rentController, suffix: "đ"),
                      Row(
                        children: [
                          Expanded(
                            child: buildTextField("Số điện", electController, suffix: "số"),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: buildTextField("Giá điện", electPriceController, suffix: "đ/số"),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: buildTextField("Số nước", waterController, suffix: "khối"),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: buildTextField("Giá nước", waterPriceController, suffix: "đ/khối"),
                          ),
                        ],
                      ),
                      buildTextField("Phí wifi", wifiController, suffix: "đ"),
                      buildTextField("Phí gửi xe", parkingController, suffix: "đ"),
                      buildTextField("Dịch vụ / Khác", otherController, suffix: "đ"),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                  child: Text("Hủy", style: GoogleFonts.outfit(color: AppColors.textSecondary(context))),
                ),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          setDialogState(() => isSubmitting = true);

                          final elect = int.tryParse(electController.text) ?? 0;
                          final water = int.tryParse(waterController.text) ?? 0;
                          final rent = int.tryParse(rentController.text) ?? 0;
                          final other = int.tryParse(otherController.text) ?? 0;
                          final wifi = int.tryParse(wifiController.text) ?? 0;
                          final parking = int.tryParse(parkingController.text) ?? 0;
                          final electPrice = int.tryParse(electPriceController.text) ?? 3500;
                          final waterPrice = int.tryParse(waterPriceController.text) ?? 25000;

                          try {
                            await context.read<BillProvider>().updateBill(
                              bill.id,
                              elect,
                              water,
                              rent,
                              other,
                              wifi,
                              parking,
                              electPrice,
                              waterPrice,
                            );
                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Cập nhật hóa đơn thành công!"),
                                  backgroundColor: AppColors.primaryGreen,
                                ),
                              );
                            }
                          } catch (e) {
                            setDialogState(() => isSubmitting = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text("Lỗi cập nhật: $e"),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryPurple,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                        )
                      : Text("Lưu", style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _BuildCategory extends StatelessWidget {
  final BuildContext context;
  final String label;
  final String value;
  const _BuildCategory({
    required this.context,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 15,
              color: AppColors.textSecondary(context),
            ),
          ),
          Text(
            value,
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}
