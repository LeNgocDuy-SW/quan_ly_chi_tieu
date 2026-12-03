import 'dart:convert';

class Purchase {
  final String id;
  final String description;
  final double amount;
  final String buyerId;
  final DateTime createdAt;
  final List<String>? sharedWith;

  Purchase({
    required this.id,
    required this.description,
    required this.amount,
    required this.buyerId,
    required this.createdAt,
    this.sharedWith,
  });

  factory Purchase.fromJson(Map<String, dynamic> json) {
    List<String>? parsedSharedWith;
    if (json["shared_with"] != null) {
      if (json["shared_with"] is String) {
        try {
          parsedSharedWith = List<String>.from(jsonDecode(json["shared_with"]).map((e) => e.toString()));
        } catch (e) {
          // Ignore
        }
      } else if (json["shared_with"] is List) {
        parsedSharedWith = List<String>.from(json["shared_with"].map((e) => e.toString()));
      }
    }

    return Purchase(
      id: json["id"],
      description: json["description"],
      amount: (json["amount"] as num).toDouble(),
      buyerId: json["buyer_id"],
      createdAt: DateTime.parse(json["created_at"]),
      sharedWith: parsedSharedWith,
    );
  }
}
