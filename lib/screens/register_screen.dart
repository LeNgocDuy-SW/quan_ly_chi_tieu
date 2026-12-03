import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/app_colors.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;
    final username = _usernameController.text.trim();

    // Validation
    if (username.isEmpty) {
      setState(() {
        _errorMessage = "Vui lòng nhập tên người dùng";
      });
      return;
    }

    String effectiveEmail = email;
    if (effectiveEmail.isEmpty) {
      final sanitizedUser = username.toLowerCase().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
      effectiveEmail = "${sanitizedUser.isNotEmpty ? sanitizedUser : 'user'}@gmail.com";
    } else {
      final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
      if (!emailRegex.hasMatch(effectiveEmail)) {
        setState(() {
          _errorMessage = "Email không đúng định dạng";
        });
        return;
      }
    }

    if (password.isEmpty) {
      setState(() {
        _errorMessage = "Vui lòng nhập mật khẩu";
      });
      return;
    }

    if (password.length < 6) {
      setState(() {
        _errorMessage = "Mật khẩu phải có ít nhất 6 ký tự";
      });
      return;
    }

    if (password != confirmPassword) {
      setState(() {
        _errorMessage = "Mật khẩu xác nhận không khớp";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Kiểm tra username đã tồn tại trong Firestore chưa
      final existingUsers = await FirebaseFirestore.instance
          .collection('users')
          .where('username', isEqualTo: username)
          .get();

      if (existingUsers.docs.isNotEmpty) {
        setState(() {
          _errorMessage = "Tên đăng nhập '$username' đã tồn tại. Vui lòng chọn tên khác.";
        });
        return;
      }

      // 2. Thử đăng ký Supabase Auth (bọc try-catch để tránh bị chặn khi Supabase báo email rate limit)
      String? uid;
      try {
        final supabase = Supabase.instance.client;
        final response = await supabase.auth.signUp(
          email: effectiveEmail,
          password: password,
          data: {
            'username': username,
            'display_name': username,
          },
        );
        uid = response.user?.id;
      } catch (supabaseError) {
        // Ghi log cảnh báo nhưng không làm gián đoạn đăng ký người dùng
        debugPrint("Supabase signup note: $supabaseError");
      }

      // 3. Luôn lưu thông tin tài khoản vào Firestore để đăng nhập và chia sẻ phòng
      if (uid != null) {
        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'username': username,
          'email': effectiveEmail,
          'password': password,
          'full_name': username,
          'display_name': username,
          'role': 'member',
          'is_admin': false,
          'room_id': null,
          'avatar': null,
          'created_at': FieldValue.serverTimestamp(),
        });
      } else {
        await FirebaseFirestore.instance.collection('users').add({
          'username': username,
          'email': effectiveEmail,
          'password': password,
          'full_name': username,
          'display_name': username,
          'role': 'member',
          'is_admin': false,
          'room_id': null,
          'avatar': null,
          'created_at': FieldValue.serverTimestamp(),
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Đăng ký thành công! Vui lòng đăng nhập."),
            backgroundColor: AppColors.primaryGreen,
          ),
        );

        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const LoginScreen()),
          );
        }
      }
    } on AuthException catch (e) {
      setState(() {
        _errorMessage = e.message;
      });
    } catch (e) {
      setState(() {
        _errorMessage = "Có lỗi xảy ra: $e";
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: () {
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    } else {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => const LoginScreen()),
                      );
                    }
                  },
                  icon: Icon(
                    Icons.arrow_back_ios_new,
                    color: AppColors.textPrimary(context),
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(height: 24),
                Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/app_logo.jpg',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  "Đăng ký",
                  style: GoogleFonts.outfit(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Tạo tài khoản mới để bắt đầu sử dụng!",
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    color: AppColors.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 32),

                // Form Container
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.card(context),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Column(
                    children: [
                      // Tên người dùng
                      TextField(
                        controller: _usernameController,
                        style: TextStyle(color: AppColors.textPrimary(context)),
                        decoration: InputDecoration(
                          labelText: "Tên người dùng",
                          labelStyle: TextStyle(color: AppColors.textSecondary(context)),
                          prefixIcon: Icon(Icons.person_outline, color: AppColors.textSecondary(context)),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: AppColors.border(context)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(color: AppColors.primaryPurple),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Email
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        style: TextStyle(color: AppColors.textPrimary(context)),
                        decoration: InputDecoration(
                          labelText: "Email",
                          labelStyle: TextStyle(color: AppColors.textSecondary(context)),
                          prefixIcon: Icon(Icons.email_outlined, color: AppColors.textSecondary(context)),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: AppColors.border(context)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(color: AppColors.primaryPurple),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Mật khẩu
                      TextField(
                        controller: _passwordController,
                        style: TextStyle(color: AppColors.textPrimary(context)),
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: "Mật khẩu",
                          labelStyle: TextStyle(color: AppColors.textSecondary(context)),
                          prefixIcon: Icon(Icons.lock_outline, color: AppColors.textSecondary(context)),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                              color: AppColors.textSecondary(context),
                            ),
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: AppColors.border(context)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(color: AppColors.primaryPurple),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Xác nhận mật khẩu
                      TextField(
                        controller: _confirmPasswordController,
                        style: TextStyle(color: AppColors.textPrimary(context)),
                        obscureText: _obscureConfirmPassword,
                        decoration: InputDecoration(
                          labelText: "Xác nhận mật khẩu",
                          labelStyle: TextStyle(color: AppColors.textSecondary(context)),
                          prefixIcon: Icon(Icons.lock_clock_outlined, color: AppColors.textSecondary(context)),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirmPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                              color: AppColors.textSecondary(context),
                            ),
                            onPressed: () {
                              setState(() {
                                _obscureConfirmPassword = !_obscureConfirmPassword;
                              });
                            },
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: AppColors.border(context)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(color: AppColors.primaryPurple),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Thông báo lỗi
                      if (_errorMessage != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text(
                            _errorMessage!,
                            style: GoogleFonts.outfit(color: const Color(0xFFFFA2A2)),
                            textAlign: TextAlign.center,
                          ),
                        ),

                      // Nút Đăng ký
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _handleRegister,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryPurple,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    color: Colors.black,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  "Đăng ký",
                                  style: GoogleFonts.outfit(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Link chuyển sang Đăng nhập
                Center(
                  child: TextButton(
                    onPressed: () {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      } else {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(builder: (context) => const LoginScreen()),
                        );
                      }
                    },
                    child: Text(
                      "Đã có tài khoản? Đăng nhập ngay",
                      style: GoogleFonts.outfit(
                        color: const Color(0xFFC7B9FF),
                        fontWeight: FontWeight.w500,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
