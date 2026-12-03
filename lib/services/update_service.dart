import 'dart:io';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';

class UpdateService {
  static final _db = FirebaseFirestore.instance;

  /// Lấy thông tin phiên bản hiện tại của ứng dụng
  static Future<PackageInfo> getCurrentPackageInfo() async {
    return await PackageInfo.fromPlatform();
  }

  /// Lấy cấu hình phiên bản mới nhất từ Firestore
  static Future<Map<String, dynamic>?> getRemoteVersionInfo() async {
    try {
      final doc = await _db.collection('app_config').doc('version').get();
      if (!doc.exists) {
        final defaultInfo = {
          'version': '1.0.0',
          'build_number': 1,
          'apk_url': '',
          'release_notes': 'Bản cập nhật cải thiện hiệu năng và sửa lỗi.',
          'force_update': false,
          'updated_at': FieldValue.serverTimestamp(),
        };
        await _db.collection('app_config').doc('version').set(defaultInfo);
        return defaultInfo;
      }
      return doc.data();
    } catch (e) {
      debugPrint("Lỗi lấy thông tin phiên bản từ Firestore: $e");
      return null;
    }
  }

  /// Cập nhật thông tin bản mới trên Firebase (dành cho Admin / Nhà phát triển)
  static Future<void> publishNewVersion({
    required String version,
    required int buildNumber,
    required String apkUrl,
    required String releaseNotes,
    bool forceUpdate = false,
  }) async {
    await _db.collection('app_config').doc('version').set({
      'version': version.trim(),
      'build_number': buildNumber,
      'apk_url': apkUrl.trim(),
      'release_notes': releaseNotes.trim(),
      'force_update': forceUpdate,
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  /// Kiểm tra xem có bản cập nhật mới không và hiển thị thông báo
  static Future<void> checkForUpdate(BuildContext context, {bool isManual = false}) async {
    try {
      final packageInfo = await getCurrentPackageInfo();
      final currentBuildNumber = int.tryParse(packageInfo.buildNumber) ?? 1;
      final currentVersion = packageInfo.version;

      final remoteInfo = await getRemoteVersionInfo();
      if (remoteInfo == null) {
        if (isManual && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Không thể kiểm tra bản cập nhật lúc này.")),
          );
        }
        return;
      }

      final remoteBuildNumber = remoteInfo['build_number'] is int
          ? remoteInfo['build_number'] as int
          : (int.tryParse(remoteInfo['build_number']?.toString() ?? '1') ?? 1);
      final remoteVersion = (remoteInfo['version'] ?? '1.0.0').toString();
      final apkUrl = (remoteInfo['apk_url'] ?? '').toString().trim();
      final releaseNotes = (remoteInfo['release_notes'] ?? 'Bản cập nhật mới với nhiều cải tiến.').toString();
      final forceUpdate = remoteInfo['force_update'] == true;

      final hasNewUpdate = remoteBuildNumber > currentBuildNumber;

      if (!context.mounted) return;

      if (hasNewUpdate) {
        _showUpdateDialog(
          context,
          currentVersion: currentVersion,
          newVersion: remoteVersion,
          releaseNotes: releaseNotes,
          apkUrl: apkUrl,
          forceUpdate: forceUpdate,
        );
      } else if (isManual) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Bạn đang dùng phiên bản mới nhất (v$currentVersion+$currentBuildNumber)."),
            backgroundColor: AppColors.primaryGreen,
          ),
        );
      }
    } catch (e) {
      debugPrint("Lỗi kiểm tra cập nhật: $e");
      if (isManual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Lỗi kiểm tra cập nhật: $e")),
        );
      }
    }
  }

  /// Hiển thị hộp thoại thông báo có bản cập nhật
  static void _showUpdateDialog(
    BuildContext context, {
    required String currentVersion,
    required String newVersion,
    required String releaseNotes,
    required String apkUrl,
    required bool forceUpdate,
  }) {
    showDialog(
      context: context,
      barrierDismissible: !forceUpdate,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.card(dialogContext),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primaryPurple.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.system_update_rounded,
                  color: AppColors.primaryPurple,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  "Có bản cập nhật mới!",
                  style: GoogleFonts.outfit(
                    color: AppColors.textPrimary(dialogContext),
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: minAxis(),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Phiên bản: v$newVersion (Hiện tại: v$currentVersion)",
                style: GoogleFonts.outfit(
                  color: AppColors.primaryGreen,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                "Nội dung cập nhật:",
                style: GoogleFonts.outfit(
                  color: AppColors.textSecondary(dialogContext),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.cardElevated(dialogContext),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  releaseNotes,
                  style: GoogleFonts.outfit(
                    color: AppColors.textPrimary(dialogContext),
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
          actions: [
            if (!forceUpdate)
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(
                  "Để sau",
                  style: GoogleFonts.outfit(
                    color: AppColors.textSecondary(dialogContext),
                  ),
                ),
              ),
            ElevatedButton(
              onPressed: () {
                if (apkUrl.isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(content: Text("Chưa có link tải file APK.")),
                  );
                  return;
                }
                Navigator.pop(dialogContext);
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (ctx) => _UpdateDownloadDialog(
                    url: apkUrl,
                    version: newVersion,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF9D876),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              child: Text(
                "Cập nhật ngay",
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Hộp thoại Admin phát hành bản mới
  static void showPublishDialog(BuildContext context) async {
    final packageInfo = await getCurrentPackageInfo();
    final currentBuild = int.tryParse(packageInfo.buildNumber) ?? 1;

    final versionController = TextEditingController(text: packageInfo.version);
    final buildNumberController = TextEditingController(text: "${currentBuild + 1}");
    final urlController = TextEditingController();
    final notesController = TextEditingController(text: "Sửa lỗi và cải thiện hiệu năng.");

    // Load current remote info if any
    final remote = await getRemoteVersionInfo();
    if (remote != null) {
      if (remote['apk_url'] != null) urlController.text = remote['apk_url'];
      if (remote['release_notes'] != null) notesController.text = remote['release_notes'];
      if (remote['build_number'] != null) {
        buildNumberController.text = "${(int.tryParse(remote['build_number'].toString()) ?? currentBuild) + 1}";
      }
    }

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.card(ctx),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            "Phát hành bản cập nhật mới",
            style: GoogleFonts.outfit(color: AppColors.textPrimary(ctx), fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: versionController,
                  style: TextStyle(color: AppColors.textPrimary(ctx)),
                  decoration: InputDecoration(
                    labelText: "Tên phiên bản (VD: 1.0.2)",
                    labelStyle: TextStyle(color: AppColors.textSecondary(ctx)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: buildNumberController,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: AppColors.textPrimary(ctx)),
                  decoration: InputDecoration(
                    labelText: "Mã build (VD: 2, 3... lớn hơn bản cũ)",
                    labelStyle: TextStyle(color: AppColors.textSecondary(ctx)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: urlController,
                  style: TextStyle(color: AppColors.textPrimary(ctx)),
                  decoration: InputDecoration(
                    labelText: "Link tải file APK trực tiếp",
                    hintText: "https://.../app-release.apk",
                    labelStyle: TextStyle(color: AppColors.textSecondary(ctx)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesController,
                  maxLines: 3,
                  style: TextStyle(color: AppColors.textPrimary(ctx)),
                  decoration: InputDecoration(
                    labelText: "Nội dung cập nhật (Ghi chú)",
                    labelStyle: TextStyle(color: AppColors.textSecondary(ctx)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text("Hủy", style: GoogleFonts.outfit(color: AppColors.textSecondary(ctx))),
            ),
            ElevatedButton(
              onPressed: () async {
                final ver = versionController.text.trim();
                final bNum = int.tryParse(buildNumberController.text.trim()) ?? 1;
                final url = urlController.text.trim();
                final notes = notesController.text.trim();

                if (ver.isEmpty || url.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text("Vui lòng điền đầy đủ phiên bản và link APK")),
                  );
                  return;
                }

                await publishNewVersion(
                  version: ver,
                  buildNumber: bNum,
                  apkUrl: url,
                  releaseNotes: notes,
                );

                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Đã phát hành thông tin cập nhật lên Firebase!"),
                      backgroundColor: AppColors.primaryGreen,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryPurple,
                foregroundColor: Colors.black,
              ),
              child: Text("Lưu & Phát hành", style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  static MainAxisSize minAxis() => MainAxisSize.min;
}

class _UpdateDownloadDialog extends StatefulWidget {
  final String url;
  final String version;

  const _UpdateDownloadDialog({required this.url, required this.version});

  @override
  State<_UpdateDownloadDialog> createState() => _UpdateDownloadDialogState();
}

class _UpdateDownloadDialogState extends State<_UpdateDownloadDialog> {
  double _progress = 0.0;
  String _statusText = "Đang kết nối đến máy chủ...";
  final CancelToken _cancelToken = CancelToken();

  @override
  void initState() {
    super.initState();
    _startDownload();
  }

  Future<void> _startDownload() async {
    try {
      final tempDir = await getTemporaryDirectory();
      final filePath = "${tempDir.path}/app_update_${widget.version}.apk";

      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }

      final dio = Dio();
      await dio.download(
        widget.url,
        filePath,
        cancelToken: _cancelToken,
        onReceiveProgress: (received, total) {
          if (!mounted) return;
          if (total > 0) {
            final p = received / total;
            final receivedMB = (received / (1024 * 1024)).toStringAsFixed(1);
            final totalMB = (total / (1024 * 1024)).toStringAsFixed(1);
            setState(() {
              _progress = p;
              _statusText = "Đang tải: $receivedMB MB / $totalMB MB (${(p * 100).toInt()}%)";
            });
          } else {
            final receivedMB = (received / (1024 * 1024)).toStringAsFixed(1);
            setState(() {
              _statusText = "Đã tải: $receivedMB MB...";
            });
          }
        },
      );

      if (!mounted) return;
      Navigator.pop(context); // Đóng hộp thoại tải

      // Mở trình cài đặt Android Package Installer
      final result = await OpenFilex.open(
        filePath,
        type: "application/vnd.android.package-archive",
      );

      if (result.type != ResultType.done && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Không thể mở trình cài đặt: ${result.message}")),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        if (!_cancelToken.isCancelled) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Lỗi tải bản cập nhật: $e")),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _cancelToken.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.card(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          const Icon(Icons.downloading_rounded, color: AppColors.primaryPurple, size: 28),
          const SizedBox(width: 12),
          Text(
            "Đang tải bản cập nhật",
            style: GoogleFonts.outfit(
              color: AppColors.textPrimary(context),
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _progress > 0 ? _progress : null,
              backgroundColor: AppColors.cardElevated(context),
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primaryPurple),
              minHeight: 10,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _statusText,
            style: GoogleFonts.outfit(
              color: AppColors.textSecondary(context),
              fontSize: 13,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            _cancelToken.cancel();
            Navigator.pop(context);
          },
          child: Text(
            "Hủy",
            style: GoogleFonts.outfit(color: Colors.redAccent),
          ),
        ),
      ],
    );
  }
}
