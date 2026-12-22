class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    required this.priority,
    required this.read,
    this.eventType,
    this.reasonCode,
    this.targetUrl,
    this.createdAt,
  });

  final String id;
  final String title;
  final String message;
  final String category;
  final String priority;
  final bool read;
  final String? eventType;
  final String? reasonCode;
  final String? targetUrl;
  final DateTime? createdAt;

  AppNotificationItem copyWith({bool? read}) {
    return AppNotificationItem(
      id: id,
      title: title,
      message: message,
      category: category,
      priority: priority,
      read: read ?? this.read,
      eventType: eventType,
      reasonCode: reasonCode,
      targetUrl: targetUrl,
      createdAt: createdAt,
    );
  }

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    final rawCreated = json['createdAt'] ?? json['time'];
    final meta = json['metadata'];
    final reason = meta is Map<String, dynamic>
        ? meta['reasonCode']?.toString()
        : null;
    return AppNotificationItem(
      id: (json['id'] ?? json['_id'] ?? json['notificationId'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      category: (json['category'] ?? json['type'] ?? 'system').toString(),
      priority: (json['priority'] ?? 'normal').toString(),
      read: json['read'] == true,
      eventType: json['eventType']?.toString(),
      reasonCode: reason,
      targetUrl: json['targetUrl']?.toString(),
      createdAt: rawCreated != null ? DateTime.tryParse(rawCreated.toString()) : null,
    );
  }
}

class NotificationPreferences {
  const NotificationPreferences({
    this.gps = true,
    this.network = true,
    this.attendance = true,
    this.announcements = true,
    this.leave = true,
    this.tasks = true,
    this.payroll = true,
    this.hr = true,
  });

  final bool gps;
  final bool network;
  final bool attendance;
  final bool announcements;
  final bool leave;
  final bool tasks;
  final bool payroll;
  final bool hr;

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    return NotificationPreferences(
      gps: json['gps'] != false,
      network: json['network'] != false,
      attendance: json['attendance'] != false,
      announcements: json['announcements'] != false,
      leave: json['leave'] != false,
      tasks: json['tasks'] != false,
      payroll: json['payroll'] != false,
      hr: json['hr'] != false,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'gps': gps,
      'network': network,
      'attendance': attendance,
      'announcements': announcements,
      'leave': leave,
      'tasks': tasks,
      'payroll': payroll,
      'hr': hr,
    };
  }

  NotificationPreferences copyWith({
    bool? gps,
    bool? network,
    bool? attendance,
    bool? announcements,
    bool? leave,
    bool? tasks,
    bool? payroll,
    bool? hr,
  }) {
    return NotificationPreferences(
      gps: gps ?? this.gps,
      network: network ?? this.network,
      attendance: attendance ?? this.attendance,
      announcements: announcements ?? this.announcements,
      leave: leave ?? this.leave,
      tasks: tasks ?? this.tasks,
      payroll: payroll ?? this.payroll,
      hr: hr ?? this.hr,
    );
  }
}

class NotificationFeedResult {
  const NotificationFeedResult({
    required this.items,
    required this.unreadCount,
    required this.total,
  });

  final List<AppNotificationItem> items;
  final int unreadCount;
  final int total;
}
