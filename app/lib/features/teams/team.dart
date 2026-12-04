import 'package:flutter/painting.dart';

const _fallbackColor = Color(0xFF3A4660);

Color _parseColor(String? hex) {
  final v = (hex != null && hex.length == 7)
      ? int.tryParse(hex.substring(1), radix: 16)
      : null;
  return v == null ? _fallbackColor : Color(0xFF000000 | v);
}

class Team {
  const Team({
    required this.id,
    required this.name,
    required this.shortName,
    required this.logoAsset,
    required this.color,
  });

  factory Team.fromJson(Map<String, dynamic> json) => Team(
    id: json['id'] as String,
    name: json['name'] as String,
    shortName: json['short_name'] as String,
    logoAsset: json['logo_asset'] as String,
    color: _parseColor(json['color'] as String?),
  );

  final String id;
  final String name;
  final String shortName;
  final String logoAsset;
  final Color color;
}
