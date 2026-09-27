import 'package:da1/src/features/user/advisor/domain/expert.dart';

class AlertItem {
  final String type;
  final String message;
  final int daysAffected;
  final double avgValue;

  AlertItem({
    required this.type,
    required this.message,
    required this.daysAffected,
    required this.avgValue,
  });

  factory AlertItem.fromJson(Map<String, dynamic> json) => AlertItem(
    type: json['type'] ?? '',
    message: json['message'] ?? '',
    daysAffected: (json['days_affected'] ?? 0) as int,
    avgValue: (json['avg_value'] ?? 0).toDouble(),
  );
}

class SuggestedExpert {
  final String id;
  final String bio;
  final double ratingAvg;
  final int tokenPerMinute;
  final String roleName;
  final String? fullname;
  final String? avatarUrl;

  SuggestedExpert({
    required this.id,
    required this.bio,
    required this.ratingAvg,
    required this.tokenPerMinute,
    required this.roleName,
    this.fullname,
    this.avatarUrl,
  });

  factory SuggestedExpert.fromJson(Map<String, dynamic> json) =>
      SuggestedExpert(
        id: json['id'] ?? '',
        bio: json['bio'] ?? '',
        ratingAvg: (json['rating_avg'] ?? 0).toDouble(),
        tokenPerMinute: json['token_per_minute'] ?? 0,
        roleName: json['expert_role']?['name'] ?? '',
        fullname: json['user']?['fullname'],
        avatarUrl: json['user']?['avatar_url'],
      );

  Expert toExpert() => Expert(
    id: id,
    bio: bio,
    tokenPerMinute: tokenPerMinute,
    licenseId: '',
    isVerified: true,
    ratingAvg: ratingAvg,
    ratingCount: 0,
    userId: '',
    username: fullname ?? '',
    fullname: fullname,
    avatarUrl: avatarUrl,
    roleName: roleName,
    canDoVideo: false,
  );
}

class HealthAlertData {
  final bool hasAlerts;
  final List<AlertItem> alerts;
  final String? aiMessage;
  final List<SuggestedExpert> suggestedExperts;

  HealthAlertData({
    required this.hasAlerts,
    required this.alerts,
    this.aiMessage,
    required this.suggestedExperts,
  });

  factory HealthAlertData.fromJson(Map<String, dynamic> json) =>
      HealthAlertData(
        hasAlerts: json['has_alerts'] ?? false,
        alerts:
            (json['alerts'] as List? ?? [])
                .map((e) => AlertItem.fromJson(e as Map<String, dynamic>))
                .toList(),
        aiMessage: json['ai_message'] as String?,
        suggestedExperts:
            (json['suggested_experts'] as List? ?? [])
                .map((e) => SuggestedExpert.fromJson(e as Map<String, dynamic>))
                .toList(),
      );
}
