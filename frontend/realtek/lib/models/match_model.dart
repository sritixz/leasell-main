/// Safely converts a JSON value to List<String>.
/// Handles proper List, Map with numeric-string keys ({"0":"x","1":"y"}),
/// plain comma-separated String, or null — without throwing a
/// "String is not a subtype of int" error.
List<String> _toStringList(dynamic v) {
  if (v == null) return [];
  if (v is List) {
    return v
        .where((e) => e != null)
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
  }
  if (v is Map) {
    final keys = v.keys.toList();
    final allNumeric =
        keys.every((k) => int.tryParse(k.toString()) != null);
    if (allNumeric && keys.isNotEmpty) {
      keys.sort((a, b) =>
          int.parse(a.toString()).compareTo(int.parse(b.toString())));
      return keys
          .map((k) => v[k])
          .where((e) => e != null)
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return v.values
        .where((e) => e != null)
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
  }
  if (v is String && v.isNotEmpty) {
    return v.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }
  return [];
}

class MatchModel {
  final String id;
  final String sourceId;
  final String matchedId;
  final String matchPercent;
  final double barPercent;
  final String sourceModel;
  final String matchedModel;
  final String propertyType;
  final String subType;
  final String configuration;
  final String dealType;
  final String location;
  final double budgetMin;
  final double budgetMax;
  final bool negotiable;
  final double size;
  final String sizeUnit;
  final String sizeType;
  final String furnishing;
  final String propertyAge;
  final int bedrooms;
  final int bathrooms;
  final int balconies;
  final int floor;
  final int totalFloors;
  final String parkingSpaces;
  final List<String> amenities;
  final String description;
  final String contactName;
  final String contactPhone;
  final String contactEmail;
  final String matchText;
  final String tag;
  final String tagColorHex;
  final bool showInterestedButton;
  final bool interestedSelected;
  final bool viewed;
  final String classification;
  final String date;
  final DateTime? createdAt;

  // Display helpers
  String get title {
    if (subType == "Office Space") return "Office Space";
    return "$configuration $subType";
  }

  String get priceDisplay {
    if (budgetMin == budgetMax || budgetMax <= 0) {
      return _formatBudget(budgetMin);
    }
    return "${_formatBudget(budgetMin)} - ${_formatBudget(budgetMax)}";
  }

  String get areaDisplay => "${size.toInt()} $sizeUnit";

  static String _formatBudget(double amount) {
    if (amount >= 10000000) {
      double cr = amount / 10000000;
      return "₹${cr % 1 == 0 ? cr.toInt() : cr} Cr";
    } else if (amount >= 100000) {
      double lakhs = amount / 100000;
      return "₹${lakhs % 1 == 0 ? lakhs.toInt() : lakhs} Lakhs";
    }
    return "₹${amount.toInt()}";
  }

  MatchModel({
    required this.id,
    required this.sourceId,
    required this.matchedId,
    required this.matchPercent,
    required this.barPercent,
    required this.sourceModel,
    required this.matchedModel,
    required this.propertyType,
    required this.subType,
    required this.configuration,
    required this.dealType,
    required this.location,
    required this.budgetMin,
    required this.budgetMax,
    required this.negotiable,
    required this.size,
    required this.sizeUnit,
    required this.sizeType,
    required this.furnishing,
    required this.propertyAge,
    required this.bedrooms,
    required this.bathrooms,
    required this.balconies,
    required this.floor,
    required this.totalFloors,
    required this.parkingSpaces,
    required this.amenities,
    required this.description,
    required this.contactName,
    required this.contactPhone,
    required this.contactEmail,
    required this.matchText,
    required this.tag,
    required this.tagColorHex,
    required this.showInterestedButton,
    required this.interestedSelected,
    required this.viewed,
    required this.classification,
    required this.date,
    this.createdAt,
  });

  factory MatchModel.fromJson(Map<String, dynamic> json) {
    // Parse date
    String dateStr = '';
    DateTime? parsedDate;
    try {
      final raw = json['createdAt'] ?? json['date'];
      if (raw != null) {
        try {
          parsedDate = DateTime.parse(raw.toString());
          dateStr = '${parsedDate.day}/${parsedDate.month}/${parsedDate.year}';
        } catch (_) {
          dateStr = raw.toString();
        }
      }
    } catch (_) {}

    return MatchModel(
      id: json['id'] ?? json['_id'] ?? '',
      sourceId: json['sourceId']?.toString() ?? '',
      matchedId: json['matchedId']?.toString() ?? '',
      matchPercent: json['matchPercent'] ?? '',
      barPercent: (json['barPercent'] ?? 0).toDouble(),
      sourceModel: json['sourceModel'] ?? '',
      matchedModel: json['matchedModel'] ?? '',
      propertyType: json['propertyType'] ?? '',
      subType: json['subType'] ?? '',
      configuration: json['configuration'] ?? '',
      dealType: json['dealType'] ?? '',
      location: json['location'] ?? '',
      budgetMin: (json['budgetMin'] ?? 0).toDouble(),
      budgetMax: (json['budgetMax'] ?? 0).toDouble(),
      negotiable: json['negotiable'] ?? false,
      size: (json['size'] ?? 0).toDouble(),
      sizeUnit: json['sizeUnit'] ?? 'sqft',
      sizeType: json['sizeType'] ?? 'Carpet Area',
      furnishing: json['furnishing'] ?? '',
      propertyAge: json['propertyAge'] ?? '',
      bedrooms: json['bedrooms'] ?? 0,
      bathrooms: json['bathrooms'] ?? 0,
      balconies: json['balconies'] ?? 0,
      floor: json['floor'] ?? 0,
      totalFloors: json['totalFloors'] ?? 0,
      parkingSpaces: json['parkingSpaces'] ?? '',
      amenities: _toStringList(json['amenities']),
      description: json['description'] ?? '',
      contactName: json['contactName'] ?? '',
      contactPhone: json['contactPhone'] ?? '',
      contactEmail: json['contactEmail'] ?? '',
      matchText: json['matchText'] ?? '',
      tag: json['tag'] ?? '',
      tagColorHex: json['tagColorHex'] ?? '0xFF9E9E9E',
      showInterestedButton: json['showInterestedButton'] ?? false,
      interestedSelected: json['interestedSelected'] ?? false,
      viewed: json['viewed'] ?? false,
      classification: json['snapshot']?['classification'] ?? 'availability',
      date: dateStr,
      createdAt: parsedDate,
    );
  }
}

class MatchDetailModel {
  final String matchPercent;
  final double barPercent;
  final String propertyType;
  final String subType;
  final String configuration;
  final String location;
  final double budget;
  final double size;
  final String sizeUnit;
  final String furnishing;
  final String requirementText;
  final List<String> propertyDetails;
  final List<String> amenities;
  final String contactName;
  final String contactPhone;
  final String contactEmail;
  final String matchedTimeAgo;
  final List<ScoreBreakdown> scoreBreakdown;

  String get title {
    if (subType == "Office Space") return "Office Space";
    return "$configuration $subType";
  }

  String get priceDisplay {
    if (budget >= 10000000) {
      double cr = budget / 10000000;
      return "${cr % 1 == 0 ? cr.toInt() : cr} Cr";
    } else if (budget >= 100000) {
      double lakhs = budget / 100000;
      return "${lakhs % 1 == 0 ? lakhs.toInt() : lakhs} Lakhs";
    }
    return "${budget.toInt()}";
  }

  String get areaDisplay => "${size.toInt()} $sizeUnit";

  MatchDetailModel({
    required this.matchPercent,
    required this.barPercent,
    required this.propertyType,
    required this.subType,
    required this.configuration,
    required this.location,
    required this.budget,
    required this.size,
    required this.sizeUnit,
    required this.furnishing,
    required this.requirementText,
    required this.propertyDetails,
    required this.amenities,
    required this.contactName,
    required this.contactPhone,
    required this.contactEmail,
    required this.matchedTimeAgo,
    required this.scoreBreakdown,
  });

  factory MatchDetailModel.fromJson(Map<String, dynamic> json) {
    return MatchDetailModel(
      matchPercent: json['matchPercent'] ?? '',
      barPercent: (json['barPercent'] ?? 0).toDouble(),
      propertyType: json['propertyType'] ?? '',
      subType: json['subType'] ?? '',
      configuration: json['configuration'] ?? '',
      location: json['location'] ?? '',
      budget: (json['budget'] ?? 0).toDouble(),
      size: (json['size'] ?? 0).toDouble(),
      sizeUnit: json['sizeUnit'] ?? 'sqft',
      furnishing: json['furnishing'] ?? '',
      requirementText: json['requirementText'] ?? '',
      propertyDetails: _toStringList(json['propertyDetails']),
      amenities: _toStringList(json['amenities']),
      contactName: json['contactName'] ?? '',
      contactPhone: json['contactPhone'] ?? '',
      contactEmail: json['contactEmail'] ?? '',
      matchedTimeAgo: json['matchedTimeAgo'] ?? '',
      scoreBreakdown: (json['scoreBreakdown'] as List<dynamic>?)
              ?.map((e) => ScoreBreakdown.fromJson(e))
              .toList() ??
          [],
    );
  }
}

class ScoreBreakdown {
  final String category;
  final String score;
  final double barValue;
  final String colorHex;
  final List<ScoreDetail> details;

  ScoreBreakdown({
    required this.category,
    required this.score,
    required this.barValue,
    required this.colorHex,
    required this.details,
  });

  factory ScoreBreakdown.fromJson(Map<String, dynamic> json) {
    return ScoreBreakdown(
      category: json['category'] ?? '',
      score: json['score'] ?? '',
      barValue: (json['barValue'] ?? 0).toDouble(),
      colorHex: json['colorHex'] ?? '0xFF4CAF50',
      details: (json['details'] as List<dynamic>?)
              ?.map((e) => ScoreDetail.fromJson(e))
              .toList() ??
          [],
    );
  }
}

class ScoreDetail {
  final String text;
  final String type; // "tick" or "sub"

  ScoreDetail({required this.text, required this.type});

  factory ScoreDetail.fromJson(Map<String, dynamic> json) {
    return ScoreDetail(
      text: json['text'] ?? '',
      type: json['type'] ?? 'tick',
    );
  }
}
