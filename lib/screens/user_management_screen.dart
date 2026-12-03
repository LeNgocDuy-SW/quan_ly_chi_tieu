import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'package:dio/dio.dart';

class UserManagementScreen extends StatefulWidget {
  final Map<String, dynamic> currentUser;
  const UserManagementScreen({super.key, required this.currentUser});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  List<Map<String, dynamic>> _users = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    try {
      final users = await AuthService.getAllUsers();
      if (mounted) {
        setState(() {
          _users = users;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Lỗi tải danh sách thành viên")),
        );
      }
    }
  }

  Future<void> _deleteUser(String id) async {
    try {
      await AuthService.deleteUser(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Đã xóa thành viên")),
        );
        _loadUsers();
      }
    } on DioException catch (e) {
      if (mounted) {
        final msg = e.response?.data?["detail"] ?? "Không thể xóa";
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg.toString())),
        );
      }
    }
  }

  void _confirmDelete(BuildContext context, String id, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Xóa thành viên?"),
        content: Text("Bạn có chắc chắn muốn xóa thành viên '$name' không?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteUser(id);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text("Xóa"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Quản lý thành viên")),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _users.length,
              itemBuilder: (context, index) {
                final user = _users[index];
                final id = user["id"] as String;
                final isSelf = id == widget.currentUser["id"];
                final displayName = user["display_name"] ?? user["username"];

                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: user["is_admin"] == true ? Colors.amber : Colors.teal,
                      child: const Icon(Icons.person, color: Colors.white),
                    ),
                    title: Text(
                      displayName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text("@${user["username"]}"),
                    trailing: isSelf
                        ? const Text("Bạn", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))
                        : IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _confirmDelete(context, id, displayName),
                          ),
                  ),
                );
              },
            ),
    );
  }
}
