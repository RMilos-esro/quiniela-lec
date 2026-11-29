const _months = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// '15 ene 2027, 01:00' en la hora local del dispositivo.
String formatDateTimeEs(DateTime date) {
  final d = date.toLocal();
  return '${d.day} ${_months[d.month - 1]} ${d.year}, '
      '${_two(d.hour)}:${_two(d.minute)}';
}

/// 'en 3 d 5 h', 'en 2 h 10 min' o 'cerrado'.
String formatRemaining(Duration diff) {
  if (diff.isNegative) return 'cerrado';
  if (diff.inDays >= 1) return 'en ${diff.inDays} d ${diff.inHours % 24} h';
  if (diff.inHours >= 1) {
    return 'en ${diff.inHours} h ${diff.inMinutes % 60} min';
  }
  return 'en ${diff.inMinutes} min';
}
