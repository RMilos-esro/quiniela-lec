import 'package:flutter_test/flutter_test.dart';
import 'package:app/core/utils/date_format.dart';

void main() {
  group('formatRemaining', () {
    test('cerrado cuando la duracion es negativa', () {
      expect(formatRemaining(const Duration(seconds: -1)), 'cerrado');
    });
    test('minutos', () {
      expect(formatRemaining(const Duration(minutes: 7)), 'en 7 min');
    });
    test('horas y minutos', () {
      expect(
        formatRemaining(const Duration(hours: 2, minutes: 10)),
        'en 2 h 10 min',
      );
    });
    test('dias y horas', () {
      expect(formatRemaining(const Duration(days: 3, hours: 5)), 'en 3 d 5 h');
    });
  });

  group('formatDateTimeEs', () {
    test('formato dia mes anio, hora', () {
      final d = DateTime(2027, 1, 15, 1, 5);
      expect(formatDateTimeEs(d), '15 ene 2027, 01:05');
    });
  });
}
