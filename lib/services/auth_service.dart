import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  static final _storage = const FlutterSecureStorage();
  static final _db = FirebaseFirestore.instance;

  static Future<void> register(String username, String password) async {
    final snapshot = await _db.collection('users').where('username', isEqualTo: username).get();
    if (snapshot.docs.isNotEmpty) {
      throw Exception('Tên đăng nhập đã tồn tại');
    }
    
    await _db.collection('users').add({
      'username': username,
      'password': password,
      'full_name': username,
      'role': 'member',
      'room_id': null,
      'avatar': null,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> login(String usernameOrEmail, String password) async {
    final input = usernameOrEmail.trim();
    if (input.isEmpty || password.isEmpty) {
      throw Exception('Vui lòng nhập tên đăng nhập/email và mật khẩu');
    }
    
    // 1. Tìm theo username
    var snapshot = await _db.collection('users')
        .where('username', isEqualTo: input)
        .where('password', isEqualTo: password)
        .get();
        
    // 2. Nếu không thấy, tìm theo email
    if (snapshot.docs.isEmpty) {
      snapshot = await _db.collection('users')
          .where('email', isEqualTo: input)
          .where('password', isEqualTo: password)
          .get();
    }

    // 3. Nếu không thấy, tìm theo email viết thường
    if (snapshot.docs.isEmpty) {
      snapshot = await _db.collection('users')
          .where('email', isEqualTo: input.toLowerCase())
          .where('password', isEqualTo: password)
          .get();
    }

    String? matchedUid;
    String? matchedEmail;

    if (snapshot.docs.isNotEmpty) {
      matchedUid = snapshot.docs.first.id;
      matchedEmail = snapshot.docs.first.data()['email'] as String?;
    } else {
      // 4. Quét case-insensitive trong Firestore nếu tìm chính xác không ra
      try {
        final allUsers = await _db.collection('users').get();
        for (final doc in allUsers.docs) {
          final data = doc.data();
          final u = (data['username'] ?? '').toString().trim();
          final e = (data['email'] ?? '').toString().trim();
          final p = (data['password'] ?? '').toString();
          
          if ((u.toLowerCase() == input.toLowerCase() || e.toLowerCase() == input.toLowerCase()) && p == password) {
            matchedUid = doc.id;
            matchedEmail = e;
            break;
          }
        }
      } catch (_) {}
    }

    // 5. Nếu vẫn không khớp Firestore, thử kiểm tra Supabase Auth
    if (matchedUid == null) {
      try {
        final supabase = Supabase.instance.client;
        
        // Thử tìm email từ username trong Firestore trước nếu có
        String emailToTry = input.contains('@') ? input : '';
        if (emailToTry.isEmpty) {
          final userCheck = await _db.collection('users')
              .where('username', isEqualTo: input)
              .get();
          if (userCheck.docs.isNotEmpty) {
            emailToTry = (userCheck.docs.first.data()['email'] ?? '').toString();
          }
          if (emailToTry.isEmpty) {
            emailToTry = '$input@gmail.com';
          }
        }

        final res = await supabase.auth.signInWithPassword(
          email: emailToTry,
          password: password,
        );

        if (res.user != null) {
          final uid = res.user!.id;
          matchedUid = uid;
          matchedEmail = res.user!.email;

          final doc = await _db.collection('users').doc(uid).get();
          if (!doc.exists) {
            final uname = res.user!.userMetadata?['username'] ?? input.split('@').first;
            await _db.collection('users').doc(uid).set({
              'username': uname,
              'email': res.user!.email ?? emailToTry,
              'password': password,
              'full_name': uname,
              'display_name': uname,
              'role': 'member',
              'is_admin': false,
              'room_id': null,
              'avatar': null,
              'created_at': FieldValue.serverTimestamp(),
            });
          } else {
            // Cập nhật lại mật khẩu trong Firestore nếu chưa có
            await _db.collection('users').doc(uid).update({'password': password});
          }
        }
      } catch (e) {
        // Supabase error
      }
    }
        
    if (matchedUid == null) {
      throw Exception('Tên đăng nhập / Email hoặc mật khẩu không đúng');
    }
    
    await _storage.write(key: "uid", value: matchedUid);

    // Đồng bộ Supabase Auth session trong nền (nếu có tài khoản)
    if (matchedEmail != null && matchedEmail.isNotEmpty) {
      try {
        await Supabase.instance.client.auth.signInWithPassword(
          email: matchedEmail,
          password: password,
        );
      } catch (_) {}
    }
  }

  static Future<List<Map<String, dynamic>>> getAllUsers() async {
    final currentUser = await getCurrentUser();
    final roomId = currentUser["room_id"];
    if (roomId == null) return [currentUser];
    
    final snapshot = await _db.collection('users').where('room_id', isEqualTo: roomId).get();
    final list = snapshot.docs.map((doc) {
      final data = doc.data();
      data['id'] = doc.id;
      return data;
    }).toList();

    // Đảm bảo currentUser luôn có mặt trong danh sách phòng
    if (!list.any((u) => u['id'].toString() == currentUser['id'].toString())) {
      list.add(currentUser);
    }
    return list;
  }

  static Future<String?> getToken() async {
    return await _storage.read(key: "uid");
  }

  static Future<void> logout() async {
    await _storage.delete(key: "uid");
  }

  static Future<void> updateDisplayName(String newName) async {
    final uid = await getToken();
    if (uid != null) {
      await _db.collection('users').doc(uid).update({'full_name': newName});
    }
  }

  static Future<Map<String, dynamic>> getCurrentUser() async {
    final uid = await getToken();
    if (uid == null) throw Exception("Chưa đăng nhập");
    
    final doc = await _db.collection('users').doc(uid).get();
    if (!doc.exists) throw Exception("Không tìm thấy người dùng");
    
    final data = doc.data()!;
    data['id'] = doc.id;
    return data;
  }

  static Future<Map<String, dynamic>> getMyRoom() async {
    final currentUser = await getCurrentUser();
    final roomId = currentUser["room_id"];
    if (roomId == null) throw Exception("Chưa tham gia phòng");
    
    final doc = await _db.collection('rooms').doc(roomId).get();
    if (!doc.exists) throw Exception("Không tìm thấy phòng");
    
    final data = doc.data()!;
    data['id'] = doc.id;
    return data;
  }

  static Future<void> deleteUser(String id) async {
    await _db.collection('users').doc(id).delete();
  }

  static Future<void> uploadAvatar(String filePath) async {
    // Để sau, Firebase Storage cần import package
  }
}
