/// Exibição de instantes ISO (UTC) retornados pela API no fuso local do dispositivo.
DateTime? displayLocalInstant(DateTime? instant) {
  if (instant == null) return null;
  return instant.toLocal();
}

String formatLocalDateSlash(DateTime? instant) {
  final local = displayLocalInstant(instant);
  if (local == null) return '—';
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  return '$day/$month/${local.year}';
}

String formatLocalTimeHm(DateTime? instant) {
  final local = displayLocalInstant(instant);
  if (local == null) return '';
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}