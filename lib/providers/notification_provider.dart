import 'package:flutter/material.dart';
import 'dart:async';
import '../models/notification.dart';
import '../services/notification_service.dart';

class NotificationProvider extends ChangeNotifier {
  List<AppNotification> _notifications = [];
  bool _isLoading = false;
  Timer? _timer;

  List<AppNotification> get notifications => _notifications;
  int get unreadCount => _notifications.where((n) => !n.isRead).length;
  bool get isLoading => _isLoading;

  NotificationProvider() {
    startPolling();
  }

  void startPolling() {
    _timer = Timer.periodic(const Duration(seconds: 10), (timer) {
      fetchNotifications(isPolling: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> fetchNotifications({bool isPolling = false}) async {
    if (!isPolling) {
      _isLoading = true;
      notifyListeners();
    }
    try {
      final newNotifs = await NotificationService.getNotifications();
      // Only notify if there's a change to avoid too many rebuilds
      if (_notifications.length != newNotifs.length || 
          _notifications.where((n)=>!n.isRead).length != newNotifs.where((n)=>!n.isRead).length) {
        _notifications = newNotifs;
        notifyListeners();
      }
    } catch (e) {
      // Ignore polling errors
    }
    if (!isPolling) {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markAsRead(String id) async {
    try {
      await NotificationService.markAsRead(id);
      final index = _notifications.indexWhere((n) => n.id == id);
      if (index != -1) {
        _notifications[index].isRead = true;
        notifyListeners();
      }
    } catch (e) {
      print("Error marking notification as read: \$e");
    }
  }
}
