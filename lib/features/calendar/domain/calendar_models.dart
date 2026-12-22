class CalendarEventItem {
  const CalendarEventItem({
    required this.id,
    required this.title,
    required this.date,
    required this.type,
    required this.category,
    this.startTime,
    this.endTime,
    this.description,
    this.locationName,
    this.meetUrl,
    this.status,
  });

  final String id;
  final String title;
  final String date;
  final String type;
  final String category;
  final String? startTime;
  final String? endTime;
  final String? description;
  final String? locationName;
  final String? meetUrl;
  final String? status;

  factory CalendarEventItem.fromJson(Map<String, dynamic> json) {
    final loc = json['location'];
    final meet = json['meetingLink'];
    return CalendarEventItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: (json['title'] ?? json['name'] ?? 'Event').toString(),
      date: (json['date'] ?? json['startDate'] ?? '').toString(),
      type: (json['type'] ?? 'event').toString(),
      category: (json['category'] ?? 'General').toString(),
      startTime: json['startTime']?.toString(),
      endTime: json['endTime']?.toString(),
      description: json['description']?.toString(),
      locationName: loc is Map<String, dynamic>
          ? loc['name']?.toString()
          : (json['locationName'] ?? loc)?.toString(),
      meetUrl: meet is Map<String, dynamic>
          ? meet['url']?.toString()
          : json['meetUrl']?.toString(),
      status: json['status']?.toString(),
    );
  }
}

class HolidayItem {
  const HolidayItem({
    required this.id,
    required this.name,
    required this.date,
    required this.category,
    this.isPaid = true,
    this.description,
  });

  final String id;
  final String name;
  final String date;
  final String category;
  final bool isPaid;
  final String? description;

  factory HolidayItem.fromJson(Map<String, dynamic> json) {
    return HolidayItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: (json['name'] ?? json['title'] ?? 'Holiday').toString(),
      date: (json['date'] ?? '').toString(),
      category: (json['category'] ?? json['type'] ?? 'Public Holiday').toString(),
      isPaid: json['isPaid'] != false,
      description: json['description']?.toString(),
    );
  }
}

class CompOffBalance {
  const CompOffBalance({
    this.totalEarned = 0,
    this.totalUsed = 0,
    this.availableBalance = 0,
  });

  final num totalEarned;
  final num totalUsed;
  final num availableBalance;

  factory CompOffBalance.fromJson(Map<String, dynamic> json) {
    return CompOffBalance(
      totalEarned: json['totalEarned'] is num
          ? json['totalEarned'] as num
          : (json['totalAccrued'] is num ? json['totalAccrued'] as num : 0),
      totalUsed: json['totalUsed'] is num ? json['totalUsed'] as num : 0,
      availableBalance:
          json['availableBalance'] is num ? json['availableBalance'] as num : 0,
    );
  }
}

class CompOffApplicationItem {
  const CompOffApplicationItem({
    required this.id,
    required this.compOffDate,
    required this.duration,
    required this.units,
    required this.reason,
    required this.status,
    this.employeeName,
    this.employeeId,
  });

  final String id;
  final String compOffDate;
  final String duration;
  final num units;
  final String reason;
  final String status;
  final String? employeeName;
  final String? employeeId;

  factory CompOffApplicationItem.fromJson(Map<String, dynamic> json) {
    return CompOffApplicationItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      compOffDate: (json['compOffDate'] ?? '').toString(),
      duration: (json['duration'] ?? 'full_day').toString(),
      units: json['units'] is num ? json['units'] as num : 1,
      reason: (json['reason'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      employeeName: json['employeeName']?.toString(),
      employeeId: json['employeeId']?.toString(),
    );
  }
}

class CelebrationPerson {
  const CelebrationPerson({
    required this.name,
    required this.date,
    required this.label,
  });

  final String name;
  final String date;
  final String label;

  factory CelebrationPerson.fromJson(
    Map<String, dynamic> json,
    String defaultLabel,
  ) {
    return CelebrationPerson(
      name: (json['employeeName'] ?? json['name'] ?? 'Colleague').toString(),
      date: (json['date'] ?? json['dob'] ?? json['joiningDate'] ?? '').toString(),
      label: (json['department'] ?? defaultLabel).toString(),
    );
  }
}

class CalendarPageSnapshot {
  const CalendarPageSnapshot({
    required this.year,
    required this.month,
    this.events = const <CalendarEventItem>[],
    this.holidays = const <HolidayItem>[],
    this.birthdays = const <CelebrationPerson>[],
    this.anniversaries = const <CelebrationPerson>[],
    this.compOffBalance = const CompOffBalance(),
    this.compOffApps = const <CompOffApplicationItem>[],
  });

  final int year;
  final int month;
  final List<CalendarEventItem> events;
  final List<HolidayItem> holidays;
  final List<CelebrationPerson> birthdays;
  final List<CelebrationPerson> anniversaries;
  final CompOffBalance compOffBalance;
  final List<CompOffApplicationItem> compOffApps;
}
