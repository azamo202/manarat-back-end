import '../core/utils/json.dart';

class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.city,
    required this.isAdmin,
    this.createdAt,
    this.completedLessonsCount = 0,
    this.passedQuizzesCount = 0,
  });

  final int id;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String city;
  final bool isAdmin;
  final DateTime? createdAt;

  /// Only present in the admin users list.
  final int completedLessonsCount;
  final int passedQuizzesCount;

  String get firstName => fullName.trim().split(RegExp(r'\s+')).first;

  String get initial => fullName.trim().isEmpty ? '؟' : fullName.trim().substring(0, 1);

  factory AppUser.fromJson(Json json) => AppUser(
        id: asInt(json['id']),
        fullName: asString(json['full_name']),
        email: asString(json['email']),
        phoneNumber: asString(json['phone_number']),
        city: asString(json['city']),
        isAdmin: asBool(json['is_admin']),
        createdAt: asDate(json['created_at']),
        completedLessonsCount: asInt(json['completed_lessons_count']),
        passedQuizzesCount: asInt(json['passed_quizzes_count']),
      );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.read,
    this.quizId,
    this.resultId,
    this.createdAt,
  });

  final String id;
  final String type;
  final String title;
  final String message;
  final bool read;
  final int? quizId;
  final int? resultId;
  final DateTime? createdAt;

  factory AppNotification.fromJson(Json json) => AppNotification(
        id: asString(json['id']),
        type: asString(json['type'], 'info'),
        title: asString(json['title']),
        message: asString(json['message']),
        read: asBool(json['read']),
        quizId: asIntOrNull(json['quiz_id']),
        resultId: asIntOrNull(json['result_id']),
        createdAt: asDate(json['created_at']),
      );
}

class NotificationFeed {
  const NotificationFeed({required this.unreadCount, required this.items});

  final int unreadCount;
  final List<AppNotification> items;

  factory NotificationFeed.fromJson(Json json) => NotificationFeed(
        unreadCount: asInt(json['unread_count']),
        items: mapList(json['data'], AppNotification.fromJson),
      );
}
