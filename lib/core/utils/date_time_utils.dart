class DateTimeUtils {
  const DateTimeUtils._();

  static String formatTimeFromIsoOrDisplay(DateTime? dt, {String fallback = '—'}) {
    if (dt == null) {
      return fallback;
    }
    final local = dt.toLocal();
    final hour24 = local.hour;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = (hour24 % 12 == 0 ? 12 : hour24 % 12)
        .toString()
        .padLeft(2, '0');
    return '$hour12:$minute $period';
  }

  static String formatTimeWithSeconds(DateTime? dt, {String fallback = '—'}) {
    if (dt == null) {
      return fallback;
    }
    final local = dt.toLocal();
    final hour24 = local.hour;
    final minute = local.minute.toString().padLeft(2, '0');
    final second = local.second.toString().padLeft(2, '0');
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = (hour24 % 12 == 0 ? 12 : hour24 % 12)
        .toString()
        .padLeft(2, '0');
    return '$hour12:$minute:$second $period';
  }

  static String formatShortDate(DateTime dt) {
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    const weekdays = <String>[
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];
    final local = dt.toLocal();
    final dayName = weekdays[local.weekday - 1];
    final monthName = months[local.month - 1];
    return '$dayName, ${local.day} $monthName ${local.year}';
  }

  static String formatRelativeTimestamp(DateTime? dt) {
    if (dt == null) {
      return 'Never';
    }
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 10) {
      return 'Just now';
    }
    if (diff.inMinutes < 1) {
      return '${diff.inSeconds}s ago';
    }
    if (diff.inHours < 1) {
      return '${diff.inMinutes}m ago';
    }
    if (diff.inDays < 1) {
      return '${diff.inHours}h ago';
    }
    return formatShortDate(dt);
  }
}
