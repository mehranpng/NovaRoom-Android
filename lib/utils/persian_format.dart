String toPersianDigits(Object? value) {
  final str = value?.toString() ?? '';
  const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  final sb = StringBuffer();
  for (var i = 0; i < str.length; i++) {
    final code = str.codeUnitAt(i);
    if (code >= 48 && code <= 57) {
      sb.write(fa[code - 48]);
    } else {
      sb.writeCharCode(code);
    }
  }
  return sb.toString();
}

bool isLtrText(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return false;
  return !RegExp(r'[\u0600-\u06FF]').hasMatch(trimmed);
}

({int year, int month, int day}) gregorianToJalali(int gy, int gm, int gd) {
  const gdm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
  var gy2 = (gm > 2) ? (gy + 1) : gy;
  var days = 355666 +
      (365 * gy) +
      ((gy2 + 3) ~/ 4) -
      ((gy2 + 99) ~/ 100) +
      ((gy2 + 399) ~/ 400) +
      gd +
      gdm[gm - 1];
  var jy = -1595 + (33 * (days ~/ 12053));
  days %= 12053;
  jy += 4 * (days ~/ 1461);
  days %= 1461;
  if (days > 365) {
    jy += (days - 1) ~/ 365;
    days = (days - 1) % 365;
  }
  final int jm;
  final int jd;
  if (days < 186) {
    jm = 1 + (days ~/ 31);
    jd = 1 + (days % 31);
  } else {
    jm = 7 + ((days - 186) ~/ 30);
    jd = 1 + ((days - 186) % 30);
  }
  return (year: jy, month: jm, day: jd);
}

DateTime toTehranTime(int timestampMs) {
  final utc = DateTime.fromMillisecondsSinceEpoch(timestampMs, isUtc: true);
  return utc.add(const Duration(hours: 3, minutes: 30));
}

String formatTimeHm(int timestampMs) {
  final dt = toTehranTime(timestampMs);
  final h = dt.hour.toString().padLeft(2, '0');
  final m = dt.minute.toString().padLeft(2, '0');
  return toPersianDigits('$h:$m');
}

String formatJalaliDate(int timestampMs) {
  final dt = toTehranTime(timestampMs);
  final j = gregorianToJalali(dt.year, dt.month, dt.day);
  final y = j.year.toString();
  final m = j.month.toString().padLeft(2, '0');
  final d = j.day.toString().padLeft(2, '0');
  return toPersianDigits('$y/$m/$d');
}

String formatJalaliDateTime(int timestampMs) {
  return '${formatJalaliDate(timestampMs)} • ${formatTimeHm(timestampMs)}';
}

String formatChatDateLabel(int timestampMs) {
  final now = toTehranTime(DateTime.now().millisecondsSinceEpoch);
  final dt = toTehranTime(timestampMs);
  if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
    return 'امروز';
  }
  final yesterday = now.subtract(const Duration(days: 1));
  if (dt.year == yesterday.year && dt.month == yesterday.month && dt.day == yesterday.day) {
    return 'دیروز';
  }
  const months = [
    '',
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];
  final j = gregorianToJalali(dt.year, dt.month, dt.day);
  final mName = (j.month >= 1 && j.month <= 12) ? months[j.month] : '${j.month}';
  if (j.year == gregorianToJalali(now.year, now.month, now.day).year) {
    return '${toPersianDigits(j.day)} $mName';
  }
  return '${toPersianDigits(j.day)} $mName ${toPersianDigits(j.year)}';
}

String formatLastSeenText({
  int? lastSeen,
  String? lastSeenCategory,
  bool online = false,
  bool hideOnline = false,
}) {
  if (hideOnline) return 'آخرین بازدید به تازگی';
  if (online) return 'آنلاین';
  if (lastSeenCategory == 'recently') return 'آخرین بازدید به تازگی';
  if (lastSeenCategory == 'within_week') return 'آخرین بازدید در این هفته';
  if (lastSeenCategory == 'within_month') return 'آخرین بازدید در این ماه';
  if (lastSeenCategory == 'long_time_ago') return 'آخرین بازدید خیلی وقت پیش';
  if (lastSeen == null || lastSeen <= 0) return 'آفلاین';

  final nowDt = toTehranTime(DateTime.now().millisecondsSinceEpoch);
  final seenDt = toTehranTime(lastSeen);
  final todayDay = DateTime.utc(nowDt.year, nowDt.month, nowDt.day);
  final seenDay = DateTime.utc(seenDt.year, seenDt.month, seenDt.day);
  final dayDiff = todayDay.difference(seenDay).inDays;
  final timeStr = formatTimeHm(lastSeen);

  if (dayDiff <= 0) {
    return 'آخرین بازدید امروز ساعت $timeStr';
  }
  if (dayDiff == 1) {
    return 'آخرین بازدید دیروز ساعت $timeStr';
  }

  final jNow = gregorianToJalali(nowDt.year, nowDt.month, nowDt.day);
  final jSeen = gregorianToJalali(seenDt.year, seenDt.month, seenDt.day);
  if (jSeen.year == jNow.year) {
    const months = [
      '',
      'فروردین',
      'اردیبهشت',
      'خرداد',
      'تیر',
      'مرداد',
      'شهریور',
      'مهر',
      'آبان',
      'آذر',
      'دی',
      'بهمن',
      'اسفند',
    ];
    final monthName =
        (jSeen.month >= 1 && jSeen.month <= 12) ? months[jSeen.month] : '${jSeen.month}';
    return 'آخرین بازدید ${toPersianDigits(jSeen.day)} $monthName ساعت $timeStr';
  }

  return 'آخرین بازدید ${formatJalaliDate(lastSeen)} ساعت $timeStr';
}

String formatFileSize(int bytes) {
  if (bytes < 1024) return '${toPersianDigits(bytes)} بایت';
  if (bytes < 1024 * 1024) {
    return '${toPersianDigits((bytes / 1024).toStringAsFixed(1))} کیلوبایت';
  }
  return '${toPersianDigits((bytes / (1024 * 1024)).toStringAsFixed(1))} مگابایت';
}

String formatDurationSec(double? seconds) {
  final total = (seconds ?? 0).round().clamp(0, 86400);
  final m = (total ~/ 60).toString().padLeft(2, '0');
  final s = (total % 60).toString().padLeft(2, '0');
  return toPersianDigits('$m:$s');
}

String formatDeletionRemaining(int scheduledForMs, int nowMs) {
  final remainingSec = ((scheduledForMs - nowMs) / 1000).ceil().clamp(0, 365 * 86400);
  final hours = remainingSec ~/ 3600;
  final mins = (remainingSec % 3600) ~/ 60;
  final secs = remainingSec % 60;
  if (hours > 0) {
    return toPersianDigits(
      '${hours.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}',
    );
  }
  return toPersianDigits('${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}');
}

bool isSameJalaliDay(int aMs, int bMs) {
  final a = toTehranTime(aMs);
  final b = toTehranTime(bMs);
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

String formatChatListTime(int timestampMs) {
  if (timestampMs <= 0) return '';
  final nowDt = toTehranTime(DateTime.now().millisecondsSinceEpoch);
  final msgDt = toTehranTime(timestampMs);
  final todayDay = DateTime.utc(nowDt.year, nowDt.month, nowDt.day);
  final msgDay = DateTime.utc(msgDt.year, msgDt.month, msgDt.day);
  final diffDays = todayDay.difference(msgDay).inDays;

  if (diffDays == 0) {
    return formatTimeHm(timestampMs);
  }
  if (diffDays == 1) {
    return 'دیروز';
  }
  if (diffDays >= 2 && diffDays <= 6) {
    const weekdays = [
      '',
      'دوشنبه',
      'سه‌شنبه',
      'چهارشنبه',
      'پنجشنبه',
      'جمعه',
      'شنبه',
      'یکشنبه',
    ];
    return weekdays[msgDt.weekday];
  }

  const months = [
    '',
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];
  final jNow = gregorianToJalali(nowDt.year, nowDt.month, nowDt.day);
  final jMsg = gregorianToJalali(msgDt.year, msgDt.month, msgDt.day);
  if (jMsg.year == jNow.year) {
    final mName = (jMsg.month >= 1 && jMsg.month <= 12) ? months[jMsg.month] : '${jMsg.month}';
    return '${toPersianDigits(jMsg.day)} $mName';
  }
  return formatJalaliDate(timestampMs);
}

bool isPureLatinText(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return false;
  return RegExp(r'[A-Za-z]').hasMatch(trimmed) &&
      !RegExp(r'[\u0590-\u08FF\uFB50-\uFEFF]').hasMatch(trimmed);
}
