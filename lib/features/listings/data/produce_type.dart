import 'package:flutter/foundation.dart';

import '../../../core/api/json.dart';

enum ProduceCategory { leafy, root, fruiting, other }

@immutable
class ProduceType {
  const ProduceType({
    required this.id,
    required this.nameNe,
    required this.nameEn,
    required this.category,
    this.iconUrl,
  });

  factory ProduceType.fromJson(Json json) => ProduceType(
    id: json['id']! as int,
    nameNe: json['nameNe']! as String,
    nameEn: json['nameEn']! as String,
    category: ProduceCategory.values.byName(json['category']! as String),
    iconUrl: json['iconUrl'] as String?,
  );

  final int id;
  final String nameNe;
  final String nameEn;
  final ProduceCategory category;
  final String? iconUrl;

  String name({required bool nepali}) => nepali ? nameNe : nameEn;

  Json toJson() => {
    'id': id,
    'nameNe': nameNe,
    'nameEn': nameEn,
    'category': category.name,
    'iconUrl': iconUrl,
  };
}

/// Whether [query] is part of either name.
bool matchesName(String query, String nameNe, String nameEn) {
  final wanted = query.trim().toLowerCase();
  return nameNe.contains(wanted) || nameEn.toLowerCase().contains(wanted);
}
