import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'package:dio/dio.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/app_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'login_screen.dart';
import 'room_screen.dart';
import 'user_management_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/update_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<List<dynamic>> _dataFuture;

  @override
  void initState() {
    super.initState();
    _dataFuture = Future.wait([
      AuthService.getCurrentUser(),
      AuthService.getMyRoom().catchError((_) => <String, dynamic>{}),
    ]);
  }

  void _logout(BuildContext context) async {
    await Supabase.instance.client.auth.signOut();
    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _leaveRoom(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.card(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          "Rời khỏi phòng",
          style: GoogleFonts.outfit(
            color: AppColors.textPrimary(context),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          "Bạn có chắc chắn muốn rời khỏi phòng này để tham gia hoặc tạo phòng khác không?",
          style: GoogleFonts.outfit(color: AppColors.textSecondary(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              "Hủy",
              style: GoogleFonts.outfit(
                color: AppColors.textSecondary(context),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFA2A2),
              foregroundColor: Colors.black,
            ),
            child: Text(
              "Rời phòng",
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final uid = await AuthService.getToken();
        if (uid != null) {
          await FirebaseFirestore.instance.collection('users').doc(uid).update({
            'room_id': null,
          });
        }
        if (context.mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => const RoomScreen()),
            (route) => false,
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text("Lỗi rời phòng: $e")));
        }
      }
    }
  }

  void _showEditNameDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.card(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            "Đổi tên hiển thị",
            style: GoogleFonts.outfit(color: AppColors.textPrimary(context)),
          ),
          content: TextField(
            controller: controller,
            style: TextStyle(color: AppColors.textPrimary(context)),
            decoration: InputDecoration(
              labelText: "Tên mới",
              labelStyle: TextStyle(color: AppColors.textSecondary(context)),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.border(context)),
              ),
              focusedBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.primaryPurple),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                "Hủy",
                style: GoogleFonts.outfit(color: Colors.white54),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                if (controller.text.trim().isEmpty) return;
                try {
                  await AuthService.updateDisplayName(controller.text.trim());
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          "Đổi tên thành công! Vui lòng thoát ra vào lại để thấy thay đổi.",
                        ),
                      ),
                    );
                  }
                } on DioException catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          "Lỗi: ${e.response?.data["detail"] ?? e.message}",
                        ),
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFC7B9FF),
                foregroundColor: Colors.black,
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
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: FutureBuilder<List<dynamic>>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFC7B9FF)),
            );
          }
          final user = snapshot.data![0] as Map<String, dynamic>;
          final room = snapshot.data![1] as Map<String, dynamic>;
          final bool isAdmin = user["is_admin"] == true;

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.only(
                    top: 80,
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
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Hồ sơ",
                            style: GoogleFonts.outfit(
                              color: Colors.black,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Icon(Icons.settings_outlined, color: Colors.black87),
                        ],
                      ),
                      const SizedBox(height: 32),
                      GestureDetector(
                        onTap: () async {
                          final picker = ImagePicker();
                          final image = await picker.pickImage(
                            source: ImageSource.gallery,
                          );
                          if (image != null) {
                            await AuthService.uploadAvatar(image.path);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Cập nhật Avatar thành công!"),
                                ),
                              );
                              setState(() {
                                _dataFuture = Future.wait([
                                  AuthService.getCurrentUser(),
                                  AuthService.getMyRoom().catchError(
                                    (_) => <String, dynamic>{},
                                  ),
                                ]);
                              });
                            }
                          }
                        },
                        child: CircleAvatar(
                          radius: 50,
                          backgroundColor: isAdmin
                              ? const Color(0xFFF9D876)
                              : Colors.white,
                          backgroundImage: user["avatar"] != null
                              ? NetworkImage('${user["avatar"]}')
                              : null,
                          child: user["avatar"] == null
                              ? Icon(
                                  Icons.person,
                                  size: 50,
                                  color: isAdmin
                                      ? Colors.black87
                                      : Colors.black45,
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        user["display_name"] ?? user["username"],
                        style: GoogleFonts.outfit(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      Text(
                        "@${user["username"]}",
                        style: GoogleFonts.outfit(
                          color: AppColors.textSecondary(context),
                          fontSize: 16,
                        ),
                      ),
                      if (isAdmin)
                        Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.textPrimary(
                              context,
                            ).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            "Admin",
                            style: GoogleFonts.outfit(
                              color: AppColors.textPrimary(context),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              SliverPadding(
                padding: const EdgeInsets.all(24),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    if (room.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF8AE0AA,
                          ).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: const Color(
                              0xFF8AE0AA,
                            ).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: const BoxDecoration(
                                color: Color(0xFF8AE0AA),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.home,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Phòng của bạn",
                                    style: GoogleFonts.outfit(
                                      color: AppColors.textSecondary(context),
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    "${room["name"]}",
                                    style: GoogleFonts.outfit(
                                      color: AppColors.textPrimary(context),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                  Text(
                                    "Mã: ${room["invite_code"]}",
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF8AE0AA),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    _buildMenuCard(
                      context: context,
                      icon: Icons.edit,
                      iconColor: const Color(0xFFC7B9FF),
                      title: "Đổi tên hiển thị",
                      onTap: () => _showEditNameDialog(context),
                    ),
                    const SizedBox(height: 12),

                    if (isAdmin) ...[
                      _buildMenuCard(
                        context: context,
                        icon: Icons.people,
                        iconColor: const Color(0xFFF9D876),
                        title: "Quản lý thành viên",
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  UserManagementScreen(currentUser: user),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                    ],

                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: SwitchListTile(
                        secondary: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.dark_mode,
                            color: Colors.blueAccent,
                          ),
                        ),
                        title: Text(
                          "Chế độ tối",
                          style: GoogleFonts.outfit(
                            color: AppColors.textPrimary(context),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        activeThumbColor: AppColors.primaryPurple,
                        value:
                            context.watch<ThemeProvider>().themeMode ==
                            ThemeMode.dark,
                        onChanged: (val) {
                          context.read<ThemeProvider>().toggleTheme(val);
                        },
                      ),
                    ),
                    const SizedBox(height: 12),

                    _buildMenuCard(
                      context: context,
                      icon: Icons.system_update_rounded,
                      iconColor: const Color(0xFF8AE0AA),
                      title: "Kiểm tra bản cập nhật",
                      onTap: () =>
                          UpdateService.checkForUpdate(context, isManual: true),
                    ),
                    const SizedBox(height: 12),

                    if (isAdmin) ...[
                      _buildMenuCard(
                        context: context,
                        icon: Icons.cloud_upload_outlined,
                        iconColor: const Color(0xFFC7B9FF),
                        title: "Phát hành bản cập nhật (Admin)",
                        onTap: () => UpdateService.showPublishDialog(context),
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (room.isNotEmpty) ...[
                      _buildMenuCard(
                        context: context,
                        icon: Icons.meeting_room_outlined,
                        iconColor: const Color(0xFFF9D876),
                        title: "Rời khỏi phòng",
                        onTap: () => _leaveRoom(context),
                      ),
                      const SizedBox(height: 12),
                    ],

                    _buildMenuCard(
                      context: context,
                      icon: Icons.logout,
                      iconColor: const Color(0xFFFFA2A2),
                      title: "Đăng xuất",
                      titleColor: const Color(0xFFFFA2A2),
                      onTap: () => _logout(context),
                    ),
                    const SizedBox(height: 100), // padding for bottom nav
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMenuCard({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String title,
    Color titleColor = Colors.white,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.outfit(
                  color: AppColors.textPrimary(context),
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(Icons.chevron_right, color: AppColors.textSecondary(context)),
          ],
        ),
      ),
    );
  }
}
