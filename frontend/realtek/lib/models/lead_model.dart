class LeadModel {
  final String id;
  final String classification; // "availability" or "requirement"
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
  final int confidence;
  final String date;

  // Pre-formatted display strings from JSON
  final String? displayTitle;
  final String? displayPrice;
  final String? displayArea;

  // Display helpers
  String get title {
    if (displayTitle != null && displayTitle!.isNotEmpty) return displayTitle!;
    if (subType == "Office Space") return "Office Space";
    if (subType == "Plot") return "Plot Requirement";
    return "$configuration $subType";
  }

  String get titleDisplay {
    final base = subType == "Plot" ? "Plot Requirement" : "$configuration $subType";
    return base;
  }

  String get priceDisplay {
    if (displayPrice != null && displayPrice!.isNotEmpty) return displayPrice!;
    if (budgetMin == budgetMax || budgetMax <= 0) {
      return _formatBudget(budgetMin);
    }
    return "${_formatBudget(budgetMin)} - ${_formatBudget(budgetMax)}";
  }

  String get areaDisplay {
    if (displayArea != null && displayArea!.isNotEmpty) return displayArea!;
    if (budgetMin != budgetMax && budgetMax > 0 && classification == "availability") {
      return "${size.toInt()}+ $sizeUnit";
    }
    if (size > 0) {
      return "${size.toInt()} $sizeUnit";
    }
    return "";
  }

  String get confidenceDisplay => "$confidence%";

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

  LeadModel({
    required this.id,
    required this.classification,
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
    required this.confidence,
    required this.date,
    this.displayTitle,
    this.displayPrice,
    this.displayArea,
  });

  /// Safely converts a JSON value to List<String>.
  /// Handles: proper List, Map with numeric-string keys ({"0":"x","1":"y"}),
  /// plain String (comma-separated), or null — without throwing a
  /// "String is not a subtype of int" error.
  static List<String> _toStringList(dynamic v) {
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

  factory LeadModel.fromJson(Map<String, dynamic> json) {
    return LeadModel(
      id: json['id'] ?? '',
      classification: json['classification'] ?? 'availability',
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
      confidence: json['confidence'] ?? 0,
      date: json['date'] ?? '',
      displayTitle: json['displayTitle'],
      displayPrice: json['displayPrice'],
      displayArea: json['displayArea'],
    );
  }
}
