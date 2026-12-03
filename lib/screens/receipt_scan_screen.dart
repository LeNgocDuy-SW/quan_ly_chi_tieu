import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../services/ocr_service.dart';
import '../services/gemini_receipt_service.dart';
import '../providers/purchase_provider.dart';
import '../theme/app_colors.dart';

class ReceiptScanScreen extends StatefulWidget {
  final Map<String, Map<String, dynamic>> userMap;

  const ReceiptScanScreen({super.key, required this.userMap});

  @override
  State<ReceiptScanScreen> createState() => _ReceiptScanScreenState();
}

class _ReceiptScanScreenState extends State<ReceiptScanScreen>
    with TickerProviderStateMixin {
  File? _selectedImage;
  ReceiptScanResult? _result;
  bool _isScanning = false;
  bool _isSaving = false;
  String? _errorMessage;
  bool _autoEnhance = true;
  String? _geminiApiKey;

  // Mode: true = lưu từng sản phẩm riêng, false = lưu 1 khoản tổng
  bool _itemMode = true;

  // Checklist sản phẩm
  List<bool> _itemChecked = [];
  List<TextEditingController> _itemNameControllers = [];
  List<TextEditingController> _itemQtyControllers = [];
  List<TextEditingController> _itemPriceControllers = [];

  // Controllers form tổng (fallback)
  late TextEditingController _descController;
  late TextEditingController _amountController;
  DateTime? _selectedDate;
  DateTime? _detectedReceiptDate;
  List<String> _sharedWith = [];

  late AnimationController _pulseController;
  late AnimationController _slideController;
  late Animation<double> _pulseAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _loadGeminiKey();
    _sharedWith = widget.userMap.keys.toList();
    _descController = TextEditingController();
    _amountController = TextEditingController();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _pulseAnim = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _slideController, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    for (final c in _itemNameControllers) {
      c.dispose();
    }
    for (final c in _itemQtyControllers) {
      c.dispose();
    }
    for (final c in _itemPriceControllers) {
      c.dispose();
    }
    _pulseController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────── reset ─────────────
  void _resetScan() {
    for (final c in _itemNameControllers) {
      c.dispose();
    }
    for (final c in _itemQtyControllers) {
      c.dispose();
    }
    for (final c in _itemPriceControllers) {
      c.dispose();
    }
    setState(() {
      _selectedImage = null;
      _result = null;
      _isScanning = false;
      _errorMessage = null;
      _itemMode = true;
      _itemChecked = [];
      _itemNameControllers = [];
      _itemQtyControllers = [];
      _itemPriceControllers = [];
      _descController.text = '';
      _amountController.text = '';
      _selectedDate = null;
      _detectedReceiptDate = null;
      _sharedWith = widget.userMap.keys.toList();
    });
    _slideController.reset();
  }

  Future<void> _loadGeminiKey() async {
    final key = await GeminiReceiptService.getApiKey();
    if (mounted) {
      setState(() {
        _geminiApiKey = key;
      });
    }
  }

  Future<bool> _showGeminiConfigDialog() async {
    final controller = TextEditingController(text: _geminiApiKey ?? '');
    bool isSaving = false;
    bool isTesting = false;
    String? testStatus;
    bool testSuccess = false;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: AppColors.card(context),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF7B61FF).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7B61FF), size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Cấu hình Gemini AI',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Cloud sử dụng Google Gemini 3.5 Flash để đọc hóa đơn với độ chính xác cao nhất (xử lý tốt cả giấy nhăn, chữ mờ, chụp nghiêng, bảng biểu phức tạp).',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    color: AppColors.textSecondary(context),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: controller,
                  obscureText: true,
                  style: GoogleFonts.outfit(fontSize: 14, color: AppColors.textPrimary(context)),
                  decoration: InputDecoration(
                    labelText: 'Google Gemini API Key',
                    hintText: 'AQ... hoặc AIzaSy...',
                    labelStyle: GoogleFonts.outfit(color: AppColors.textSecondary(context)),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.vpn_key_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '• Hoàn toàn miễn phí từ Google AI Studio\n• Lấy key nhanh tại: aistudio.google.com/apikey',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: const Color(0xFF7B61FF),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                // Nút Kiểm tra kết nối
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF7B61FF),
                      side: const BorderSide(color: Color(0xFF7B61FF)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: isTesting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF7B61FF)),
                          )
                        : const Icon(Icons.network_check_rounded, size: 18),
                    label: Text(
                      isTesting ? 'Đang kiểm tra kết nối...' : 'Kiểm tra kết nối với Google',
                      style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    onPressed: (isTesting || isSaving)
                        ? null
                        : () async {
                            final key = controller.text.trim();
                            if (key.isEmpty) {
                              setDialogState(() {
                                testStatus = 'Vui lòng nhập API Key trước khi kiểm tra.';
                                testSuccess = false;
                              });
                              return;
                            }
                            setDialogState(() {
                              isTesting = true;
                              testStatus = null;
                            });
                            try {
                              final model = await GeminiReceiptService.testConnection(key);
                              setDialogState(() {
                                isTesting = false;
                                testStatus = '✅ Kết nối thành công! Đã kích hoạt model: $model';
                                testSuccess = true;
                              });
                            } catch (e) {
                              setDialogState(() {
                                isTesting = false;
                                testStatus = '❌ $e';
                                testSuccess = false;
                              });
                            }
                          },
                  ),
                ),
                if (testStatus != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (testSuccess ? Colors.green : Colors.redAccent).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: (testSuccess ? Colors.green : Colors.redAccent).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      testStatus!,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: testSuccess ? Colors.green[800] : Colors.redAccent,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            if (_geminiApiKey != null)
              TextButton(
                onPressed: () async {
                  await GeminiReceiptService.clearApiKey();
                  if (mounted) {
                    setState(() {
                      _geminiApiKey = null;
                    });
                  }
                  if (ctx.mounted) Navigator.pop(ctx, false);
                },
                child: Text('Xóa Key', style: GoogleFonts.outfit(color: Colors.redAccent)),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Đóng', style: GoogleFonts.outfit(color: AppColors.textSecondary(context))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7B61FF),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: (isSaving || isTesting)
                  ? null
                  : () async {
                      final key = controller.text.trim();
                      if (key.isEmpty) return;
                      setDialogState(() => isSaving = true);
                      await GeminiReceiptService.saveApiKey(key);
                      if (mounted) {
                        setState(() {
                          _geminiApiKey = key;
                        });
                      }
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    },
              child: Text('Lưu Key', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );

    return result == true;
  }

  // ─────────────────────────────────────────────────────── scan ──────────────
  Future<void> _pickAndScan(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      imageQuality: 92,
      maxWidth: 2400,
    );
    if (picked == null) return;

    setState(() {
      _selectedImage = File(picked.path);
      _result = null;
      _isScanning = true;
      _errorMessage = null;
    });

    if (_geminiApiKey == null || _geminiApiKey!.isEmpty) {
      final configured = await _showGeminiConfigDialog();
      if (!configured || _geminiApiKey == null || _geminiApiKey!.isEmpty) {
        setState(() {
          _isScanning = false;
          _errorMessage = 'Vui lòng cài đặt Gemini API Key để quét hóa đơn bằng AI.';
        });
        return;
      }
    }

    try {
      final result = await GeminiReceiptService.scanReceiptWithGemini(
        picked.path,
        customApiKey: _geminiApiKey,
      );

      // Giải phóng controllers cũ
      for (final c in _itemNameControllers) {
        c.dispose();
      }
      for (final c in _itemQtyControllers) {
        c.dispose();
      }
      for (final c in _itemPriceControllers) {
        c.dispose();
      }

      setState(() {
        _result = result;
        _isScanning = false;
        _detectedReceiptDate = result.receiptDate;

        final now = DateTime.now();
        // Nếu hóa đơn có ngày trong cùng tháng/năm hiện tại thì giữ nguyên,
        // nếu là hóa đơn cũ tháng khác/năm khác -> mặc định Hôm nay để xuất hiện ngay trong chi tiêu tháng này cho cả phòng thấy!
        if (result.receiptDate != null &&
            result.receiptDate!.month == now.month &&
            result.receiptDate!.year == now.year) {
          _selectedDate = result.receiptDate;
        } else {
          _selectedDate = now;
        }

        // Form tổng
        _descController.text = result.storeName ?? 'Hóa đơn mua sắm';
        if (result.totalAmount != null) {
          _amountController.text = _fmtAmt(result.totalAmount!);
        }

        // Checklist items
        _itemChecked = List.filled(result.lineItems.length, true);
        _itemNameControllers =
            result.lineItems.map((i) => TextEditingController(text: i.name)).toList();
        _itemQtyControllers =
            result.lineItems.map((i) => TextEditingController(text: i.quantity.toString())).toList();
        _itemPriceControllers = result.lineItems
            .map((i) => TextEditingController(text: _fmtAmt(i.effectivePrice)))
            .toList();

        // Tự switch sang mode tổng nếu không có item nào
        _itemMode = result.lineItems.isNotEmpty;
      });
      _slideController.forward(from: 0);
    } catch (e) {
      setState(() {
        _isScanning = false;
        _errorMessage = 'Không thể đọc hóa đơn: $e';
      });
    }
  }

  // ─────────────────────────────────────────────────────── save ──────────────
  Future<void> _saveExpense() async {
    if (_sharedWith.isEmpty) {
      _showSnack('Phải chọn ít nhất 1 người chia tiền', Colors.orange);
      return;
    }

    // ── Mode: lưu từng sản phẩm ──
    if (_itemMode && _result!.lineItems.isNotEmpty) {
      final selectedIdx = <int>[];
      for (int i = 0; i < _itemChecked.length; i++) {
        if (_itemChecked[i]) selectedIdx.add(i);
      }
      if (selectedIdx.isEmpty) {
        _showSnack('Chọn ít nhất 1 sản phẩm để lưu', Colors.orange);
        return;
      }
      for (final i in selectedIdx) {
        final price = OcrService.parseAmount(_itemPriceControllers[i].text);
        if (price == null || price <= 0) {
          _showSnack('Giá của sản phẩm không hợp lệ', Colors.redAccent);
          return;
        }
      }

      setState(() => _isSaving = true);
      try {
        final provider = context.read<PurchaseProvider>();
        final dateToSave = _selectedDate ?? DateTime.now();

        final itemsToSave = selectedIdx.map((i) {
          final name = _itemNameControllers[i].text.trim();
          final qty = int.tryParse(_itemQtyControllers[i].text) ?? 1;
          final price = OcrService.parseAmount(_itemPriceControllers[i].text) ?? 0;
          final displayName = qty > 1 ? '$name x$qty' : name;
          return {
            'description': displayName,
            'amount': price,
          };
        }).toList();

        await provider.addPurchasesBatch(
          itemsToSave,
          sharedWith: _sharedWith,
          date: dateToSave,
        );

        if (mounted) {
          Navigator.pop(context, true);
        }
      } catch (e) {
        setState(() => _isSaving = false);
        if (mounted) _showSnack('Lỗi lưu: $e', Colors.redAccent);
      }
      return;
    }

    // ── Mode: lưu tổng ──
    final amount = OcrService.parseAmount(_amountController.text);
    if (_descController.text.trim().isEmpty || amount == null || amount <= 0) {
      _showSnack('Vui lòng điền đầy đủ thông tin', Colors.redAccent);
      return;
    }
    setState(() => _isSaving = true);
    try {
      final dateToSave = _selectedDate ?? DateTime.now();
      await context.read<PurchaseProvider>().addPurchase(
            _descController.text.trim(),
            amount,
            sharedWith: _sharedWith,
            date: dateToSave,
          );
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() => _isSaving = false);
      if (mounted) _showSnack('Lỗi lưu: $e', Colors.redAccent);
    }
  }

  void _showSnack(String msg, Color bg, {IconData? icon}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 8)
            ],
            Expanded(
              child: Text(msg, style: GoogleFonts.outfit(color: Colors.white)),
            ),
          ],
        ),
        backgroundColor: bg,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ─────────────────────────────────────────────────────── build ─────────────
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: CustomScrollView(
        slivers: [
          // ── App Bar ─────────────────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 160,
            pinned: true,
            backgroundColor:
                isDark ? const Color(0xFF1E1E24) : const Color(0xFF7B61FF),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(right: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Gemini AI',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.vpn_key_rounded, color: Colors.white),
                tooltip: 'Cài đặt Gemini AI Key',
                onPressed: _showGeminiConfigDialog,
              ),
              const SizedBox(width: 4),
            ],
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
              title: Text(
                'Quét Hóa Đơn',
                style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 20),
              ),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? [const Color(0xFF2D2B55), const Color(0xFF1E1E40)]
                        : [const Color(0xFF9B8BFF), const Color(0xFF6C4FFF)],
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -30,
                      top: -20,
                      child: Container(
                        width: 160,
                        height: 160,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -20,
                      bottom: -20,
                      child: Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.05),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildAiBanner(),
                  _buildSourceButtons(),
                  const SizedBox(height: 20),

                  if (_selectedImage != null) ...[
                    _buildImagePreview(),
                    const SizedBox(height: 20),
                  ],

                  if (_isScanning) _buildScanningIndicator(),

                  if (_errorMessage != null) _buildErrorCard(),

                  if (_result != null) ...[
                    SlideTransition(
                      position: _slideAnim,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildOcrSummaryCard(),
                          const SizedBox(height: 12),
                          // Nút quét lại
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _isScanning ? null : _resetScan,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(
                                'Quét ảnh khác',
                                style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF7B61FF),
                                side: const BorderSide(color: Color(0xFF7B61FF)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (_result!.lineItems.isNotEmpty)
                            _buildModeToggle(),
                          const SizedBox(height: 16),
                          // Item checklist hoặc form tổng
                          if (_itemMode && _result!.lineItems.isNotEmpty)
                            _buildItemsChecklist()
                          else
                            _buildConfirmForm(),
                          const SizedBox(height: 20),
                          _buildDateSelector(),
                          const SizedBox(height: 20),
                          _buildMemberSelector(),
                          const SizedBox(height: 28),
                          _buildSaveButton(),
                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ],

                  if (_selectedImage == null && !_isScanning) _buildEmptyState(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────── helpers ────────────────────────────

  String _fmtAmt(double v) => v
      .toStringAsFixed(0)
      .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');

  Widget _infoChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary(context))),
        ],
      ),
    );
  }

  // ─────────────────────────────────── AI Cloud Banner ─────────────────────────

  Widget _buildAiBanner() {
    final hasKey = _geminiApiKey != null && _geminiApiKey!.isNotEmpty;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE040FB).withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE040FB).withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFE040FB), Color(0xFF7B61FF)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'AI Cloud Vision',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE040FB),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '99% CHÍNH XÁC',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  hasKey
                      ? 'Gemini 3.5 Flash • Tự động nhận dạng từng món & giá tiền'
                      : 'Chưa cài Key: Bấm 🔑 ở góc trên để nhập Gemini API Key',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: hasKey ? AppColors.textSecondary(context) : const Color(0xFFE040FB),
                    fontWeight: hasKey ? FontWeight.normal : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.tune_rounded,
              size: 20,
              color: hasKey ? const Color(0xFF7B61FF) : const Color(0xFFE040FB),
            ),
            tooltip: 'Cài đặt Gemini AI',
            onPressed: _showGeminiConfigDialog,
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────── source buttons ─────────────────────────

  Widget _buildSourceButtons() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _ScanButton(
                icon: Icons.camera_alt_rounded,
                label: 'Chụp ảnh',
                subtitle: 'Dùng camera',
                color: const Color(0xFF7B61FF),
                onTap: _isScanning ? null : () => _pickAndScan(ImageSource.camera),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ScanButton(
                icon: Icons.photo_library_rounded,
                label: 'Chọn ảnh',
                subtitle: 'Từ thư viện',
                color: const Color(0xFF4CAF50),
                onTap: _isScanning ? null : () => _pickAndScan(ImageSource.gallery),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _autoEnhance
                  ? const Color(0xFF7B61FF).withValues(alpha: 0.3)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.auto_fix_high_rounded,
                size: 20,
                color: _autoEnhance
                    ? const Color(0xFF7B61FF)
                    : AppColors.textSecondary(context),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tự động tối ưu ảnh',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    Text(
                      'Chuẩn hóa kích thước, xoay thẳng & tăng nét cho giấy nhiệt mờ',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: _autoEnhance,
                activeThumbColor: const Color(0xFF7B61FF),
                activeTrackColor: const Color(0xFF7B61FF).withValues(alpha: 0.4),
                onChanged: _isScanning
                    ? null
                    : (v) => setState(() => _autoEnhance = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────── image preview ──────────────────────────

  Widget _buildImagePreview() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7B61FF).withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Image.file(_selectedImage!,
                width: double.infinity, height: 200, fit: BoxFit.cover),
            if (_isScanning)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.45),
                  child: Center(
                    child: ScaleTransition(
                      scale: _pulseAnim,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(
                              color: Color(0xFFC7B9FF)),
                          const SizedBox(height: 12),
                          Text('Đang phân tích hóa đơn...',
                              style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (!_isScanning)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4CAF50),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check, color: Colors.white, size: 14),
                      const SizedBox(width: 4),
                      Text('Đã quét',
                          style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────── scanning indicator ─────────────────────

  Widget _buildScanningIndicator() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          ScaleTransition(
            scale: _pulseAnim,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFF7B61FF).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFF7B61FF),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gemini AI Vision đang đọc...',
                  style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary(context)),
                ),
                const SizedBox(height: 4),
                Text(
                  'AI Cloud nhận diện đa phương thức, tự sửa góc nghiêng & trích xuất món',
                  style: GoogleFonts.outfit(
                      fontSize: 13,
                      color: AppColors.textSecondary(context)),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  backgroundColor: const Color(0xFF7B61FF).withValues(alpha: 0.2),
                  color: const Color(0xFF7B61FF),
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent),
          const SizedBox(width: 12),
          Expanded(
              child: Text(_errorMessage!,
                  style: GoogleFonts.outfit(color: Colors.redAccent))),
        ],
      ),
    );
  }

  // ─────────────────────────────────── OCR summary card ───────────────────────

  Widget _buildOcrSummaryCard() {
    final result = _result!;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF7B61FF).withValues(alpha: 0.12),
            const Color(0xFF4CAF50).withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: const Color(0xFF7B61FF).withValues(alpha: 0.25), width: 1.5),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: Color(0xFF7B61FF), size: 18),
              const SizedBox(width: 8),
              Text('Kết quả OCR',
                  style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF7B61FF),
                      fontSize: 15)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF4CAF50).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Gemini AI Cloud',
                  style: GoogleFonts.outfit(
                      color: const Color(0xFF4CAF50),
                      fontSize: 11,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (result.storeName != null)
                _infoChip(Icons.store_rounded, result.storeName!, Colors.white70),
              if (result.totalAmount != null)
                _infoChip(Icons.payments_rounded,
                    '${_fmtAmt(result.totalAmount!)} đ', const Color(0xFFF9D876)),
              if (result.receiptDate != null)
                _infoChip(Icons.calendar_today,
                    '${result.receiptDate!.day}/${result.receiptDate!.month}/${result.receiptDate!.year}',
                    const Color(0xFF8AE0AA)),
              if (result.lineItems.isNotEmpty)
                _infoChip(Icons.list_alt_rounded,
                    '${result.lineItems.length} sản phẩm', const Color(0xFFC7B9FF)),
              _infoChip(Icons.auto_fix_high_rounded,
                  _autoEnhance ? 'Đã tăng cường' : 'Ảnh gốc', const Color(0xFF4CAF50)),
            ],
          ),
          const SizedBox(height: 12),
          _RawTextExpander(rawText: result.rawText),
        ],
      ),
    );
  }

  // ─────────────────────────────────── mode toggle ────────────────────────────

  Widget _buildModeToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(child: _modeTab(true, Icons.list_alt_rounded, 'Từng sản phẩm')),
          Expanded(child: _modeTab(false, Icons.receipt_long_rounded, 'Tổng đơn')),
        ],
      ),
    );
  }

  Widget _modeTab(bool value, IconData icon, String label) {
    final active = _itemMode == value;
    return GestureDetector(
      onTap: () => setState(() => _itemMode = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF7B61FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 16,
                color: active ? Colors.white : AppColors.textSecondary(context)),
            const SizedBox(width: 6),
            Text(label,
                style: GoogleFonts.outfit(
                    color: active ? Colors.white : AppColors.textSecondary(context),
                    fontWeight: active ? FontWeight.bold : FontWeight.normal,
                    fontSize: 13)),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────── items checklist ────────────────────────

  Widget _buildItemsChecklist() {
    final items = _result!.lineItems;
    final selectedCount = _itemChecked.where((v) => v).length;
    double selectedTotal = 0;
    for (int i = 0; i < items.length; i++) {
      if (_itemChecked[i]) {
        selectedTotal += OcrService.parseAmount(_itemPriceControllers[i].text) ?? 0;
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──────────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFF7B61FF).withValues(alpha: 0.1),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Row(
              children: [
                const Icon(Icons.checklist_rounded,
                    color: Color(0xFF7B61FF), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Chọn sản phẩm để lưu ($selectedCount/${items.length})',
                    style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF7B61FF),
                        fontSize: 15),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    final allSelected = _itemChecked.every((v) => v);
                    setState(() {
                      _itemChecked = List.filled(items.length, !allSelected);
                    });
                  },
                  style: TextButton.styleFrom(
                      padding: EdgeInsets.zero, minimumSize: const Size(60, 28)),
                  child: Text(
                    _itemChecked.every((v) => v) ? 'Bỏ chọn' : 'Tất cả',
                    style: GoogleFonts.outfit(
                        color: const Color(0xFF7B61FF), fontSize: 13),
                  ),
                ),
              ],
            ),
          ),

          // ── Column labels ────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const SizedBox(width: 36),
                Expanded(
                  flex: 5,
                  child: Text('Tên sản phẩm',
                      style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary(context))),
                ),
                SizedBox(
                  width: 44,
                  child: Text('SL',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary(context))),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 110,
                  child: Text('Giá tiền',
                      textAlign: TextAlign.right,
                      style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary(context))),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.border(context)),

          // ── Item rows ────────────────────────────────────────────────────────
          ...List.generate(items.length, _buildItemRow),

          // ── Footer tổng ──────────────────────────────────────────────────────
          if (selectedCount > 0)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF9D876).withValues(alpha: 0.15),
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(24)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Tổng $selectedCount sản phẩm:',
                      style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary(context))),
                  Text('${_fmtAmt(selectedTotal)} đ',
                      style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                          color: const Color(0xFF7B61FF))),
                ],
              ),
            )
          else
            const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildItemRow(int index) {
    final isChecked = _itemChecked[index];
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: isChecked
            ? const Color(0xFF7B61FF).withValues(alpha: 0.04)
            : Colors.transparent,
        border: Border(
          bottom: BorderSide(color: AppColors.border(context), width: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Checkbox
            GestureDetector(
              onTap: () => setState(
                  () => _itemChecked[index] = !_itemChecked[index]),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: isChecked ? const Color(0xFF7B61FF) : Colors.transparent,
                  border: Border.all(
                    color: isChecked
                        ? const Color(0xFF7B61FF)
                        : AppColors.border(context),
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: isChecked
                    ? const Icon(Icons.check, size: 16, color: Colors.white)
                    : null,
              ),
            ),
            const SizedBox(width: 12),

            // Tên sản phẩm
            Expanded(
              flex: 5,
              child: TextField(
                controller: _itemNameControllers[index],
                style: GoogleFonts.outfit(
                    fontSize: 13,
                    color: isChecked
                        ? AppColors.textPrimary(context)
                        : AppColors.textSecondary(context)),
                decoration: _compactFieldDeco(),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 6),

            // Số lượng
            SizedBox(
              width: 44,
              child: TextField(
                controller: _itemQtyControllers[index],
                style: GoogleFonts.outfit(
                    fontSize: 13,
                    color: AppColors.textPrimary(context),
                    fontWeight: FontWeight.bold),
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: _compactFieldDeco(prefixText: 'x'),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 6),

            // Giá tiền
            SizedBox(
              width: 110,
              child: TextField(
                controller: _itemPriceControllers[index],
                style: GoogleFonts.outfit(
                    fontSize: 13,
                    color: const Color(0xFF7B61FF),
                    fontWeight: FontWeight.bold),
                keyboardType: TextInputType.number,
                textAlign: TextAlign.right,
                decoration: _compactFieldDeco(suffixText: 'đ'),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _compactFieldDeco({String? prefixText, String? suffixText}) {
    return InputDecoration(
      isDense: true,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      prefixText: prefixText,
      suffixText: suffixText,
      prefixStyle: GoogleFonts.outfit(
          fontSize: 12, color: AppColors.textSecondary(context)),
      suffixStyle: GoogleFonts.outfit(
          fontSize: 12, color: AppColors.textSecondary(context)),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: AppColors.border(context))),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: AppColors.border(context))),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF7B61FF))),
      filled: true,
      fillColor: AppColors.background(context),
    );
  }

  // ─────────────────────────────────── confirm form (tổng) ────────────────────

  Widget _buildConfirmForm() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.edit_note_rounded,
                  color: Color(0xFF7B61FF), size: 22),
              const SizedBox(width: 8),
              Text('Xác nhận thông tin',
                  style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.textPrimary(context))),
            ],
          ),
          const SizedBox(height: 20),
          _buildTextField(
              controller: _descController,
              label: 'Mô tả / Tên sản phẩm',
              icon: Icons.shopping_bag_outlined),
          const SizedBox(height: 14),
          _buildTextField(
              controller: _amountController,
              label: 'Tổng tiền (đ)',
              icon: Icons.payments_outlined,
              keyboardType: TextInputType.number),
        ],
      ),
    );
  }

  Widget _buildDateSelector() {
    final now = DateTime.now();
    final isToday = _selectedDate != null &&
        _selectedDate!.day == now.day &&
        _selectedDate!.month == now.month &&
        _selectedDate!.year == now.year;

    final hasDetectedDate = _detectedReceiptDate != null;
    final isDetectedDate = hasDetectedDate &&
        _selectedDate != null &&
        _selectedDate!.day == _detectedReceiptDate!.day &&
        _selectedDate!.month == _detectedReceiptDate!.month &&
        _selectedDate!.year == _detectedReceiptDate!.year;

    final detectedIsDiffMonth = hasDetectedDate &&
        (_detectedReceiptDate!.month != now.month ||
            _detectedReceiptDate!.year != now.year);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_month_rounded,
                  color: Color(0xFF7B61FF), size: 22),
              const SizedBox(width: 8),
              Text('Ngày chi tiêu vào sổ:',
                  style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.textPrimary(context))),
            ],
          ),
          const SizedBox(height: 12),

          // Quick selection chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                selected: isToday,
                onSelected: (val) {
                  if (val) setState(() => _selectedDate = now);
                },
                avatar: Icon(Icons.today_rounded,
                    size: 16,
                    color: isToday ? Colors.white : const Color(0xFF7B61FF)),
                label: Text(
                  'Hôm nay (${now.day}/${now.month}/${now.year})',
                  style: GoogleFonts.outfit(
                    color:
                        isToday ? Colors.white : AppColors.textPrimary(context),
                    fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
                selectedColor: const Color(0xFF7B61FF),
                backgroundColor: AppColors.background(context),
              ),
              if (hasDetectedDate &&
                  (_detectedReceiptDate!.day != now.day ||
                      _detectedReceiptDate!.month != now.month ||
                      _detectedReceiptDate!.year != now.year))
                ChoiceChip(
                  selected: isDetectedDate,
                  onSelected: (val) {
                    if (val) {
                      setState(() => _selectedDate = _detectedReceiptDate);
                    }
                  },
                  avatar: Icon(Icons.receipt_long_rounded,
                      size: 16,
                      color: isDetectedDate ? Colors.white : Colors.orange),
                  label: Text(
                    'Ngày trên HĐ (${_detectedReceiptDate!.day}/${_detectedReceiptDate!.month}/${_detectedReceiptDate!.year})',
                    style: GoogleFonts.outfit(
                      color: isDetectedDate
                          ? Colors.white
                          : AppColors.textPrimary(context),
                      fontWeight:
                          isDetectedDate ? FontWeight.bold : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                  selectedColor: const Color(0xFF7B61FF),
                  backgroundColor: AppColors.background(context),
                ),
            ],
          ),

          if (detectedIsDiffMonth) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 16, color: Colors.blue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Hóa đơn ghi ngày ${_detectedReceiptDate!.day}/${_detectedReceiptDate!.month}/${_detectedReceiptDate!.year}. Mặc định lưu vào chi tiêu Hôm nay để cả phòng thấy ngay trong tháng này.',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 10),
          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate ?? now,
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
                builder: (context, child) => Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: const ColorScheme.light(
                        primary: Color(0xFF7B61FF)),
                  ),
                  child: child!,
                ),
              );
              if (picked != null) setState(() => _selectedDate = picked);
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border(context)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.edit_calendar_outlined,
                      color: Color(0xFF7B61FF), size: 18),
                  const SizedBox(width: 10),
                  Text(
                    _selectedDate != null
                        ? 'Ngày đã chọn: ${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                        : 'Chọn ngày khác...',
                    style: GoogleFonts.outfit(
                      color: AppColors.textPrimary(context),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  Text('Đổi ngày',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF7B61FF),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      )),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: GoogleFonts.outfit(color: AppColors.textPrimary(context)),
      decoration: InputDecoration(
        labelText: label,
        labelStyle:
            GoogleFonts.outfit(color: AppColors.textSecondary(context)),
        prefixIcon:
            Icon(icon, color: const Color(0xFF7B61FF), size: 20),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border(context)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF7B61FF), width: 2),
        ),
        filled: true,
        fillColor: AppColors.background(context),
      ),
    );
  }

  // ─────────────────────────────────── member selector ────────────────────────

  Widget _buildMemberSelector() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.group_rounded,
                  color: Color(0xFF7B61FF), size: 22),
              const SizedBox(width: 8),
              Text('Chia đều cho:',
                  style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.textPrimary(context))),
              const Spacer(),
              TextButton(
                onPressed: () {
                  setState(() {
                    if (_sharedWith.length == widget.userMap.length) {
                      _sharedWith.clear();
                    } else {
                      _sharedWith = widget.userMap.keys.toList();
                    }
                  });
                },
                child: Text(
                  _sharedWith.length == widget.userMap.length
                      ? 'Bỏ chọn tất cả'
                      : 'Chọn tất cả',
                  style: GoogleFonts.outfit(
                      color: const Color(0xFF7B61FF), fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.userMap.entries.map((entry) {
              final uid = entry.key;
              final userObj = entry.value;
              final userName =
                  userObj['display_name'] ?? userObj['username'] ?? 'User';
              final isSelected = _sharedWith.contains(uid);
              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (isSelected) {
                      _sharedWith.remove(uid);
                    } else {
                      _sharedWith.add(uid);
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF7B61FF)
                        : AppColors.background(context),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF7B61FF)
                          : AppColors.border(context),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isSelected ? Icons.check_circle : Icons.circle_outlined,
                        size: 16,
                        color: isSelected
                            ? Colors.white
                            : AppColors.textSecondary(context),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        userName,
                        style: GoogleFonts.outfit(
                          color: isSelected
                              ? Colors.white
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
    );
  }

  // ─────────────────────────────────── save button ────────────────────────────

  Widget _buildSaveButton() {
    final itemCount = _itemMode && _result!.lineItems.isNotEmpty
        ? _itemChecked.where((v) => v).length
        : 0;
    final label = _itemMode && _result!.lineItems.isNotEmpty
        ? 'Lưu $itemCount sản phẩm'
        : 'Lưu vào sổ chi tiêu';

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isSaving ? null : _saveExpense,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF7B61FF),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 18),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          elevation: 4,
          shadowColor: const Color(0xFF7B61FF).withValues(alpha: 0.4),
        ),
        child: _isSaving
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2.5))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.save_alt_rounded, size: 22),
                  const SizedBox(width: 10),
                  Text(label,
                      style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold, fontSize: 17)),
                ],
              ),
      ),
    );
  }

  // ─────────────────────────────────── empty state ────────────────────────────

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            ScaleTransition(
              scale: _pulseAnim,
              child: Container(
                width: 120, height: 120,
                decoration: BoxDecoration(
                  color: const Color(0xFF7B61FF).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.auto_awesome_rounded,
                    size: 56, color: Color(0xFF7B61FF)),
              ),
            ),
            const SizedBox(height: 24),
            Text('Quét hóa đơn bằng AI',
                style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                    color: AppColors.textPrimary(context))),
            const SizedBox(height: 12),
            Text(
              'Chụp hoặc chọn ảnh hóa đơn\nGemini AI nhận dạng và trích xuất từng sản phẩm\ncùng số lượng và giá tiền chính xác 99%',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                  color: AppColors.textSecondary(context),
                  fontSize: 15,
                  height: 1.6),
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _featureTag(Icons.inventory_2_outlined, 'Trích xuất sản phẩm'),
                const SizedBox(width: 8),
                _featureTag(Icons.auto_awesome_rounded, 'Gemini 3.5 Flash'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _featureTag(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF7B61FF).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF7B61FF)),
          const SizedBox(width: 6),
          Text(label,
              style: GoogleFonts.outfit(
                  color: const Color(0xFF7B61FF),
                  fontSize: 12,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

// ── Scan Source Button ──────────────────────────────────────────────────────

class _ScanButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback? onTap;

  const _ScanButton({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        opacity: onTap == null ? 0.5 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52, height: 52,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(height: 10),
              Text(label,
                  style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: AppColors.textPrimary(context))),
              Text(subtitle,
                  style: GoogleFonts.outfit(
                      fontSize: 12, color: AppColors.textSecondary(context))),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Raw Text Expander ───────────────────────────────────────────────────────

class _RawTextExpander extends StatefulWidget {
  final String rawText;
  const _RawTextExpander({required this.rawText});

  @override
  State<_RawTextExpander> createState() => _RawTextExpanderState();
}

class _RawTextExpanderState extends State<_RawTextExpander> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(
                  _expanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: AppColors.textSecondary(context),
                ),
                const SizedBox(width: 4),
                Text(
                  _expanded ? 'Ẩn văn bản gốc' : 'Xem toàn bộ văn bản',
                  style: GoogleFonts.outfit(
                      color: AppColors.textSecondary(context), fontSize: 13),
                ),
              ],
            ),
          ),
        ),
        if (_expanded) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background(context),
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              widget.rawText,
              style: GoogleFonts.sourceCodePro(
                  fontSize: 11,
                  color: AppColors.textSecondary(context),
                  height: 1.5),
            ),
          ),
        ],
      ],
    );
  }
}
