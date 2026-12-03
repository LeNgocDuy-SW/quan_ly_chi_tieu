import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/auth_service.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';
import 'package:provider/provider.dart';
import '../providers/notification_provider.dart';
import '../providers/navigation_provider.dart';

class ChoreScreen extends StatefulWidget {
  const ChoreScreen({super.key});

  @override
  State<ChoreScreen> createState() => _ChoreScreenState();
}

class _ChoreScreenState extends State<ChoreScreen> {
  List<Map<String, dynamic>> _chores = [];
  List<Map<String, dynamic>> _users = [];
  bool _isLoading = true;
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final userResponse = await AuthService.getCurrentUser();
      _currentUserId = userResponse["id"]?.toString();
      final roomId = userResponse["room_id"];

      if (roomId != null && roomId.toString().isNotEmpty) {
        _users = await AuthService.getAllUsers();
        
        final roomIdStr = roomId.toString();
        final snapshot = await FirebaseFirestore.instance
            .collection('chores')
            .where('room_id', isEqualTo: roomIdStr)
            .get();
            
        final List<Map<String, dynamic>> list = snapshot.docs.map((doc) {
          final data = Map<String, dynamic>.from(doc.data());
          data['id'] = doc.id;
          return data;
        }).toList();

        // Sắp xếp: Mới nhất lên trước
        list.sort((a, b) {
          DateTime dateA = DateTime.fromMillisecondsSinceEpoch(0);
          DateTime dateB = DateTime.fromMillisecondsSinceEpoch(0);
          
          if (a['created_at'] is Timestamp) {
            dateA = (a['created_at'] as Timestamp).toDate();
          } else if (a['created_at'] is String) {
            dateA = DateTime.tryParse(a['created_at']) ?? dateA;
          }
          
          if (b['created_at'] is Timestamp) {
            dateB = (b['created_at'] as Timestamp).toDate();
          } else if (b['created_at'] is String) {
            dateB = DateTime.tryParse(b['created_at']) ?? dateB;
          }
          
          return dateB.compareTo(dateA);
        });

        _chores = list;
      } else {
        _chores = [];
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Lỗi tải dữ liệu nhiệm vụ: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getUserName(dynamic id) {
    if (id == null) return "Chưa phân công";
    final idStr = id.toString();

    for (final u in _users) {
      if (u["id"]?.toString() == idStr) {
        final displayName = u["display_name"]?.toString().trim();
        if (displayName != null && displayName.isNotEmpty) return displayName;
        final uname = u["username"]?.toString().trim();
        if (uname != null && uname.isNotEmpty) return uname;
        final fullName = u["full_name"]?.toString().trim();
        if (fullName != null && fullName.isNotEmpty) return fullName;
        return "Thành viên";
      }
    }

    if (idStr == _currentUserId) {
      return "Bạn";
    }
    return "Thành viên";
  }

  String? _getUserAvatar(dynamic id) {
    if (id == null) return null;
    final idStr = id.toString();

    for (final u in _users) {
      if (u["id"]?.toString() == idStr) {
        final av = u["avatar"]?.toString().trim();
        if (av != null && av.isNotEmpty && (av.startsWith("http://") || av.startsWith("https://"))) {
          return av;
        }
      }
    }
    return null;
  }

  Future<void> _submitChore(String id) async {
    try {
      await FirebaseFirestore.instance.collection('chores').doc(id).update({
        'status': 'review',
        'submitted_at': FieldValue.serverTimestamp(),
      });
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Đã báo cáo xong! Chờ thành viên khác duyệt."),
            backgroundColor: AppColors.primaryGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Lỗi nộp nhiệm vụ: $e")),
        );
      }
    }
  }

  Future<void> _approveChore(String id) async {
    try {
      final doc = await FirebaseFirestore.instance.collection('chores').doc(id).get();
      final chore = doc.data();
      if (chore != null) {
        List<String> order = [];
        if (chore["user_order"] != null) {
          if (chore["user_order"] is List) {
            order = (chore["user_order"] as List).map((e) => e.toString()).toList();
          } else if (chore["user_order"].toString().isNotEmpty) {
            try {
              final decoded = jsonDecode(chore["user_order"].toString());
              if (decoded is List) {
                order = decoded.map((e) => e.toString()).toList();
              }
            } catch (_) {}
          }
        }
        
        if (order.isEmpty && _users.isNotEmpty) {
          order = _users.map<String>((u) => u["id"].toString()).toList();
        }

        String nextAssigneeId = (chore["assignee_id"] ?? '').toString();
        if (order.isNotEmpty) {
          int currentIndex = order.indexOf(nextAssigneeId);
          if (currentIndex != -1 && order.length > 1) {
            nextAssigneeId = order[(currentIndex + 1) % order.length];
          } else if (order.isNotEmpty) {
            nextAssigneeId = order[0];
          }
        }

        await FirebaseFirestore.instance.collection('chores').doc(id).update({
          'status': 'pending',
          'assignee_id': nextAssigneeId,
          'last_approved_at': FieldValue.serverTimestamp(),
        });
      }
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Đã duyệt và chuyển lượt cho người tiếp theo!"),
            backgroundColor: AppColors.primaryGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Lỗi duyệt nhiệm vụ: $e")),
        );
      }
    }
  }

  Future<void> _deleteChore(String id) async {
    try {
      await FirebaseFirestore.instance.collection('chores').doc(id).delete();
      await _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Lỗi xóa nhiệm vụ")),
        );
      }
    }
  }

  void _showOrderDialog(dynamic chore) {
    List<String> currentOrder = [];
    if (chore["user_order"] != null) {
      if (chore["user_order"] is List) {
        currentOrder = (chore["user_order"] as List).map((e) => e.toString()).toList();
      } else if (chore["user_order"].toString().isNotEmpty) {
        try {
          final decoded = jsonDecode(chore["user_order"].toString());
          if (decoded is List) {
            currentOrder = decoded.map((e) => e.toString()).toList();
          }
        } catch (_) {}
      }
    }

    if (currentOrder.isEmpty) {
      currentOrder = _users.map<String>((u) => u["id"].toString()).toList();
      currentOrder.sort();
    } else {
      final validIds = _users.map<String>((u) => u["id"].toString()).toList();
      currentOrder.retainWhere((id) => validIds.contains(id));
    }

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
                "Thứ tự xoay vòng",
                style: GoogleFonts.outfit(
                  color: AppColors.textPrimary(context),
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SizedBox(
                width: double.maxFinite,
                height: 400,
                child: Column(
                  children: [
                    Expanded(
                      child: ReorderableListView(
                        onReorder: (oldIndex, newIndex) {
                          setDialogState(() {
                            if (oldIndex < newIndex) {
                              newIndex -= 1;
                            }
                            final String item = currentOrder.removeAt(oldIndex);
                            currentOrder.insert(newIndex, item);
                          });
                        },
                        children: [
                          for (int i = 0; i < currentOrder.length; i++)
                            ListTile(
                              key: ValueKey(currentOrder[i]),
                              leading: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 24,
                                    child: Text(
                                      "${i + 1}.",
                                      style: GoogleFonts.outfit(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: AppColors.textPrimary(context),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Builder(
                                    builder: (context) {
                                      final avatarUrl = _getUserAvatar(currentOrder[i]);
                                      return CircleAvatar(
                                        backgroundColor: AppColors.cardElevated(context),
                                        backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty)
                                            ? NetworkImage(avatarUrl)
                                            : null,
                                        child: (avatarUrl == null || avatarUrl.isEmpty)
                                            ? Icon(
                                                Icons.person,
                                                color: AppColors.textSecondary(context),
                                              )
                                            : null,
                                      );
                                    },
                                  ),
                                ],
                              ),
                              title: Text(
                                _getUserName(currentOrder[i]),
                                style: GoogleFonts.outfit(
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                      color: Colors.redAccent,
                                    ),
                                    onPressed: () {
                                      if (currentOrder.length <= 1) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text("Phải có ít nhất 1 người làm nhiệm vụ này!"),
                                          ),
                                        );
                                        return;
                                      }
                                      setDialogState(() {
                                        currentOrder.removeAt(i);
                                      });
                                    },
                                  ),
                                  Icon(
                                    Icons.drag_handle,
                                    color: AppColors.textSecondary(context),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    Builder(
                      builder: (context) {
                        final validIds = _users.map<String>((u) => u["id"].toString()).toList();
                        final missing = validIds.where((id) => !currentOrder.contains(id)).toList();
                        if (missing.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8.0),
                              child: Divider(),
                            ),
                            Text(
                              "Thêm người vào tua:",
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: missing.map((id) {
                                return ActionChip(
                                  backgroundColor: AppColors.cardElevated(context),
                                  label: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _getUserName(id),
                                        style: GoogleFonts.outfit(
                                          color: AppColors.textPrimary(context),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.add_circle,
                                        size: 16,
                                        color: AppColors.primaryPurple,
                                      ),
                                    ],
                                  ),
                                  avatar: Builder(
                                    builder: (context) {
                                      final avatarUrl = _getUserAvatar(id);
                                      return CircleAvatar(
                                        backgroundColor: AppColors.background(context),
                                        backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty)
                                            ? NetworkImage(avatarUrl)
                                            : null,
                                        child: (avatarUrl == null || avatarUrl.isEmpty)
                                            ? Icon(
                                                Icons.person,
                                                size: 16,
                                                color: AppColors.textSecondary(context),
                                              )
                                            : null,
                                      );
                                    },
                                  ),
                                  onPressed: () {
                                    setDialogState(() {
                                      currentOrder.add(id);
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        );
                      },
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
                    try {
                      await FirebaseFirestore.instance.collection('chores').doc(chore['id']).update(
                        {"user_order": jsonEncode(currentOrder)},
                      );
                      if (context.mounted) {
                        Navigator.pop(context);
                        _loadData();
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Lỗi lưu thứ tự")),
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
      },
    );
  }

  void _showAddChoreDialog() {
    final nameController = TextEditingController();
    
    // Deduplicate user list
    final Map<String, Map<String, dynamic>> uniqueUsersMap = {};
    for (final u in _users) {
      if (u["id"] != null) {
        final idStr = u["id"].toString();
        uniqueUsersMap[idStr] = Map<String, dynamic>.from(u);
      }
    }
    
    if (_currentUserId != null && !uniqueUsersMap.containsKey(_currentUserId)) {
      uniqueUsersMap[_currentUserId!] = {
        "id": _currentUserId,
        "username": "Bạn",
        "display_name": "Bạn",
      };
    }

    final candidateUsers = uniqueUsersMap.values.toList();
    String? selectedUserId = candidateUsers.isNotEmpty
        ? candidateUsers[0]["id"].toString()
        : _currentUserId;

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
                "Thêm nhiệm vụ",
                style: GoogleFonts.outfit(
                  color: AppColors.textPrimary(context),
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      style: TextStyle(color: AppColors.textPrimary(context)),
                      decoration: InputDecoration(
                        labelText: "Tên nhiệm vụ (VD: Dọn nhà, Rửa bát)",
                        labelStyle: TextStyle(
                          color: AppColors.textSecondary(context),
                        ),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: AppColors.border(context),
                          ),
                        ),
                        focusedBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(color: AppColors.primaryPurple),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (candidateUsers.isNotEmpty)
                      DropdownButtonFormField<String>(
                        initialValue: selectedUserId,
                        dropdownColor: AppColors.cardElevated(context),
                        style: TextStyle(color: AppColors.textPrimary(context)),
                        decoration: InputDecoration(
                          labelText: "Người làm đầu tiên",
                          labelStyle: TextStyle(
                            color: AppColors.textSecondary(context),
                          ),
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(
                              color: AppColors.border(context),
                            ),
                          ),
                          focusedBorder: const UnderlineInputBorder(
                            borderSide: BorderSide(color: AppColors.primaryPurple),
                          ),
                        ),
                        items: candidateUsers.map((u) {
                          final idStr = u["id"].toString();
                          final dName = (u["display_name"] ?? u["username"] ?? u["full_name"] ?? "Thành viên").toString();
                          final isMe = idStr == _currentUserId;
                          return DropdownMenuItem<String>(
                            value: idStr,
                            child: Text(
                              isMe ? "$dName (Bạn)" : dName,
                              style: TextStyle(color: AppColors.textPrimary(context)),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          setDialogState(() => selectedUserId = val);
                        },
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    "Hủy",
                    style: GoogleFonts.outfit(color: AppColors.textSecondary(context)),
                  ),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final name = nameController.text.trim();
                    if (name.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Vui lòng nhập tên nhiệm vụ")),
                      );
                      return;
                    }
                    if (selectedUserId == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Vui lòng chọn người thực hiện")),
                      );
                      return;
                    }
                    try {
                      final currentUser = await AuthService.getCurrentUser();
                      final roomId = currentUser["room_id"];
                      if (roomId == null) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("Bạn chưa tham gia phòng nào")),
                          );
                        }
                        return;
                      }

                      final userOrderList = candidateUsers.map<String>((u) => u["id"].toString()).toList();
                      if (!userOrderList.contains(selectedUserId)) {
                        userOrderList.insert(0, selectedUserId!);
                      }

                      await FirebaseFirestore.instance.collection('chores').add({
                        "name": name,
                        "assignee_id": selectedUserId,
                        "status": "pending",
                        "room_id": roomId.toString(),
                        "user_order": jsonEncode(userOrderList),
                        "created_at": FieldValue.serverTimestamp(),
                      });

                      if (!context.mounted) return;
                      Navigator.pop(context);
                      await _loadData();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("Đã thêm nhiệm vụ thành công!"),
                            backgroundColor: AppColors.primaryGreen,
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        String errMsg = "Lỗi tạo nhiệm vụ: $e";
                        if (e is DioException) {
                          final data = e.response?.data;
                          if (data is Map && data.containsKey("detail")) {
                            errMsg = data["detail"].toString();
                          }
                        }
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(errMsg)),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF9D876),
                    foregroundColor: Colors.black,
                  ),
                  child: Text(
                    "Tạo",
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: RefreshIndicator(
        color: AppColors.primaryPurple,
        backgroundColor: AppColors.card(context),
        onRefresh: _loadData,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.only(
                  top: 60,
                  left: 24,
                  right: 24,
                  bottom: 30,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.headerPurple
                      : AppColors.card(context),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(36),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Nhiệm vụ",
                          style: GoogleFonts.outfit(
                            color: Colors.black,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Row(
                          children: [
                            Consumer<NotificationProvider>(
                              builder: (context, notifProvider, child) {
                                return IconButton(
                                  icon: Badge(
                                    isLabelVisible: notifProvider.unreadCount > 0,
                                    label: Text(
                                      notifProvider.unreadCount.toString(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    backgroundColor: Colors.red,
                                    child: const Icon(
                                      Icons.notifications_outlined,
                                      size: 30,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  onPressed: () {
                                    context.read<NotificationProvider>().fetchNotifications();
                                    showModalBottomSheet(
                                      context: context,
                                      backgroundColor: AppColors.background(context),
                                      shape: const RoundedRectangleBorder(
                                        borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(24),
                                        ),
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
                                  },
                                );
                              },
                            ),
                            IconButton(
                              onPressed: _showAddChoreDialog,
                              icon: const Icon(
                                Icons.add_circle,
                                color: Colors.black87,
                                size: 32,
                              ),
                              tooltip: "Thêm nhiệm vụ",
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Luân phiên dọn dẹp nhà cửa",
                      style: GoogleFonts.outfit(
                        color: Colors.black54,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        _buildStatCard(
                          context,
                          "Tổng cộng",
                          _chores.length.toString(),
                          AppColors.primaryPurple,
                        ),
                        const SizedBox(width: 16),
                        _buildStatCard(
                          context,
                          "Của bạn",
                          _chores
                              .where((c) => c["assignee_id"]?.toString() == _currentUserId?.toString())
                              .length
                              .toString(),
                          AppColors.primaryGreen,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _showAddChoreDialog,
                        icon: const Icon(Icons.add, color: Colors.black),
                        label: Text(
                          "Thêm nhiệm vụ mới",
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                            fontSize: 16,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF9D876),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          elevation: 3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              sliver: _isLoading
                  ? const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.primaryPurple,
                          ),
                        ),
                      ),
                    )
                  : _chores.isEmpty
                  ? SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32.0),
                          child: Column(
                            children: [
                              const SizedBox(height: 24),
                              Icon(
                                Icons.assignment_outlined,
                                size: 64,
                                color: AppColors.textSecondary(context),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                "Chưa có nhiệm vụ nào",
                                style: GoogleFonts.outfit(
                                  color: AppColors.textPrimary(context),
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                "Tạo nhiệm vụ dọn dẹp để tự động xoay tua các thành viên trong phòng.",
                                textAlign: TextAlign.center,
                                style: GoogleFonts.outfit(
                                  color: AppColors.textSecondary(context),
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 20),
                              ElevatedButton.icon(
                                onPressed: _showAddChoreDialog,
                                icon: const Icon(Icons.add, color: Colors.black),
                                label: Text(
                                  "Tạo nhiệm vụ đầu tiên",
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFF9D876),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final chore = _chores[index];
                          final isMyChore = chore["assignee_id"]?.toString() == _currentUserId?.toString();
                          final status = (chore["status"] ?? "pending").toString();
                          final assigneeName = _getUserName(chore["assignee_id"]);
                          final avatar = _getUserAvatar(chore["assignee_id"]);

                          Color statusColor = const Color(0xFFF9D876);
                          String statusText = "Chưa làm";
                          if (status == "review" || status == "pending_approval") {
                            statusColor = const Color(0xFF8AE0AA);
                            statusText = "Chờ duyệt";
                          } else if (status == "completed") {
                            statusColor = AppColors.primaryGreen;
                            statusText = "Hoàn thành";
                          }

                          return Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: AppColors.card(context),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: isMyChore
                                    ? AppColors.primaryPurple.withValues(alpha: 0.4)
                                    : AppColors.border(context).withValues(alpha: 0.5),
                                width: isMyChore ? 1.5 : 1.0,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        (chore["name"] ?? "Nhiệm vụ").toString(),
                                        style: GoogleFonts.outfit(
                                          color: AppColors.textPrimary(context),
                                          fontSize: 19,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      icon: Icon(
                                        Icons.more_horiz,
                                        color: AppColors.textSecondary(context),
                                      ),
                                      color: AppColors.cardElevated(context),
                                      onSelected: (value) {
                                        if (value == 'delete') {
                                          _deleteChore(chore["id"]);
                                        } else if (value == 'reorder') {
                                          _showOrderDialog(chore);
                                        }
                                      },
                                      itemBuilder: (context) => [
                                        PopupMenuItem(
                                          value: 'reorder',
                                          child: Text(
                                            "Đổi thứ tự tua",
                                            style: GoogleFonts.outfit(
                                              color: AppColors.textPrimary(context),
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
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 13,
                                      backgroundColor: isMyChore
                                          ? AppColors.primaryPurple
                                          : AppColors.cardElevated(context),
                                      backgroundImage: (avatar != null && avatar.trim().isNotEmpty)
                                          ? NetworkImage(avatar.trim())
                                          : null,
                                      child: (avatar == null || avatar.trim().isEmpty)
                                          ? Icon(
                                              Icons.person,
                                              size: 14,
                                              color: isMyChore
                                                  ? Colors.black
                                                  : AppColors.textPrimary(context),
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        "Người làm: $assigneeName${isMyChore ? ' (Bạn)' : ''}",
                                        style: GoogleFonts.outfit(
                                          color: isMyChore
                                              ? AppColors.primaryPurple
                                              : AppColors.textSecondary(context),
                                          fontWeight: isMyChore
                                              ? FontWeight.bold
                                              : FontWeight.w500,
                                          fontSize: 14,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusColor.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: statusColor.withValues(alpha: 0.5),
                                        ),
                                      ),
                                      child: Text(
                                        statusText,
                                        style: GoogleFonts.outfit(
                                          color: statusColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    if (status == "pending")
                                      ElevatedButton(
                                        onPressed: () => _submitChore(chore["id"]),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: isMyChore
                                              ? const Color(0xFFC7B9FF)
                                              : AppColors.cardElevated(context),
                                          foregroundColor: isMyChore
                                              ? Colors.black
                                              : AppColors.textPrimary(context),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 8,
                                          ),
                                          elevation: 1,
                                        ),
                                        child: Text(
                                          isMyChore ? "Tôi đã xong" : "Báo đã làm",
                                          style: GoogleFonts.outfit(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    if (status == "review" || status == "pending_approval")
                                      ElevatedButton(
                                        onPressed: () => _approveChore(chore["id"]),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF8AE0AA),
                                          foregroundColor: Colors.black,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 8,
                                          ),
                                          elevation: 1,
                                        ),
                                        child: Text(
                                          "Duyệt & Chuyển",
                                          style: GoogleFonts.outfit(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    if (status == "completed")
                                      ElevatedButton(
                                        onPressed: () => _approveChore(chore["id"]),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.cardElevated(context),
                                          foregroundColor: AppColors.textPrimary(context),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 8,
                                          ),
                                        ),
                                        child: Text(
                                          "Lượt mới",
                                          style: GoogleFonts.outfit(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                        childCount: _chores.length,
                      ),
                    ),
            ),
            const SliverToBoxAdapter(
              child: SizedBox(height: 100),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context,
    String title,
    String value,
    Color color,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.outfit(
                color: AppColors.textSecondary(context),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: GoogleFonts.outfit(
                color: color,
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
