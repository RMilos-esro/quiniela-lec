import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/features/teams/teams_data.dart';

void main() {
  group('Team.fromJson', () {
    test('parses the team color as opaque RGB', () {
      final team = Team.fromJson({
        'id': 'g2',
        'name': 'G2',
        'short_name': 'G2',
        'logo_asset': 'g2.png',
        'color': '#FF0000',
      });

      expect(team.color, const Color(0xFFFF0000));
    });

    test('uses the fallback color for missing or invalid values', () {
      final base = {
        'id': 'g2',
        'name': 'G2',
        'short_name': 'G2',
        'logo_asset': 'g2.png',
      };

      expect(
        Team.fromJson({...base, 'color': null}).color,
        const Color(0xFF3A4660),
      );
      expect(
        Team.fromJson({...base, 'color': 'invalid'}).color,
        const Color(0xFF3A4660),
      );
    });
  });
}
