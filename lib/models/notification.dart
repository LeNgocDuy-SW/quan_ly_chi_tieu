class AppNotification {
  final String id;
  final String userId;
  final String title;
  final String message;
  bool isRead;
  final DateTime createdAt;

  AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json["id"],
      userId: json["user_id"],
      title: json["title"],
      message: json["message"],
      isRead: json["is_read"],
      createdAt: DateTime.parse(json["created_at"]),
    );
  }
}
