import 'package:flutter_test/flutter_test.dart';

import 'package:acaf/utils/instant_display.dart';

void main() {
  test('formatLocalTimeHm converte ISO UTC para horário local', () {
    // 15:35 em São Paulo (UTC-3) = 18:35Z
    final utc = DateTime.parse('2026-11-16T18:35:00.000Z');
    expect(utc.isUtc, isTrue);

    final label = formatLocalTimeHm(utc);
    final expectedHour = utc.toLocal().hour;
    final expectedMinute = utc.toLocal().minute;
    expect(
      label,
      '${expectedHour.toString().padLeft(2, '0')}:${expectedMinute.toString().padLeft(2, '0')}',
    );
    expect(label, isNot('18:35'));
  });

  test('formatLocalDateSlash usa data no fuso local', () {
    final utc = DateTime.parse('2026-11-17T02:00:00.000Z');
    final local = utc.toLocal();
    final label = formatLocalDateSlash(utc);
    expect(
      label,
      '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}',
    );
  });
}