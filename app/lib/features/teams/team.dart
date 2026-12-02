class Team {
  const Team({
    required this.id,
    required this.name,
    required this.shortName,
    required this.logoAsset,
  });

  factory Team.fromJson(Map<String, dynamic> json) => Team(
    id: json['id'] as String,
    name: json['name'] as String,
    shortName: json['short_name'] as String,
    logoAsset: json['logo_asset'] as String,
  );

  final String id;
  final String name;
  final String shortName;
  final String logoAsset;
}
