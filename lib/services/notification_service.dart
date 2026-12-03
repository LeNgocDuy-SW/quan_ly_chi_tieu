import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/notification.dart';
import 'auth_service.dart';

class NotificationService {
  static final _db = FirebaseFirestore.instance;

  static Future<List<AppNotification>> getNotifications() async {
    final currentUser = await AuthService.getCurrentUser();
    final uid = currentUser["id"];

    final snapshot = await _db.collection('notifications')
        .where('user_id', isEqualTo: uid)
        .orderBy('created_at', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      data['id'] = doc.id;
      // Handle created_at timestamp
      if (data['created_at'] != null) {
        data['created_at'] = (data['created_at'] as Timestamp).toDate().toIso8601String();
      } else {
        data['created_at'] = DateTime.now().toIso8601String();
      }
      return AppNotification.fromJson(data);
    }).toList();
  }

  static Future<void> markAsRead(String id) async {
    await _db.collection('notifications').doc(id).update({
      'is_read': true,
    });
  }
}
