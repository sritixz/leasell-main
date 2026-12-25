class ListingModel {
  final String id;
  final String userId; // owner of this listing
  final String classification; // "availability" or "requirement"
  final String propertyType; // "Residential", "Commercial"
  final String subType; // "Apartment", "Villa", "Independent House", "Office Space"
  final String configuration; // "1BHK", "2BHK", "3BHK"
  final String dealType; // "Sale", "Rent"
  final String location;
  final double budgetMin;
  final double budgetMax;
  final bool negotiable;
  final double size;
  final String sizeUnit; // "sqft", "sqm", "acre"
  final String sizeType; // "Carpet Area", "Super Area"
  final String furnishing; // "Fully Furnished", "Semi Furnished", "Unfurnished"
  final String propertyAge; // "0-1 Years", "1-3 Years", "3-5 Years", "5-10 Years"
  final int bedrooms;
  final int bathrooms;
  final int balconies;
  final int floor;
  final int totalFloors;
  final String parkingSpaces; // "1 Space", "2 Spaces", "3 Spaces"
  final List<String> amenities;
  final String description;
  final String contactName;
  final String contactPhone;
  final String contactEmail;
  final int confidence;
  final String date;
  final DateTime? createdAt; // parsed DateTime for sorting/filtering
  final int matchCount;

  // Pre-formatted display strings (from JSON) to guarantee exact UI match
  final String? displayTitle;
  final String? displayPrice;
  final String? displaySqft;

  // Display helpers derived from fields
  String get title {
    if (displayTitle != null && displayTitle!.isNotEmpty) return displayTitle!;
    if (subType == "Office Space") return "Office Space";
    return "$configuration $subType";
  }

  String get priceDisplay {
    if (displayPrice != null && displayPrice!.isNotEmpty) return displayPrice!;
    if (budgetMax <= 0 && budgetMin > 0) {
      return _formatBudget(budgetMin);
    }
    if (budgetMin == budgetMax) {
      return _formatBudget(budgetMin);
    }
    return "${_formatBudget(budgetMin)} - ${_formatBudget(budgetMax)}";
  }

  String get sqftDisplay {
    if (displaySqft != null && displaySqft!.isNotEmpty) return displaySqft!;
    if (budgetMax > budgetMin && classification == "requirement") {
      return "${size.toInt()}+ $sizeUnit";
    }
    return "${size.toInt()} $sizeUnit";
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

  ListingModel({
    required this.id,
    required this.userId,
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
    this.createdAt,
    this.matchCount = 0,
    this.displayTitle,
    this.displayPrice,
    this.displaySqft,
  });

  factory ListingModel.fromJson(Map<String, dynamic> json) {
    // Safely extract any value as a string
    String _str(dynamic v, [String d = '']) {
      if (v == null) return d;
      if (v is String) return v;
      if (v is Map || v is List) return d; // never toString a complex type
      return v.toString();
    }

    // Safely extract any value as an int
    int _int(dynamic v, [int d = 0]) {
      if (v == null) return d;
      if (v is int) return v;
      if (v is double) return v.toInt();
      if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt() ?? d;
      return d;
    }

    // Safely extract any value as a double
    double _dbl(dynamic v, [double d = 0]) {
      if (v == null) return d;
      if (v is double) return v;
      if (v is int) return v.toDouble();
      if (v is String) return double.tryParse(v) ?? d;
      return d;
    }

    // Safely extract any value as a bool
    bool _bool(dynamic v, [bool d = false]) {
      if (v == null) return d;
      if (v is bool) return v;
      if (v is int) return v != 0;
      if (v is String) {
        final l = v.toLowerCase();
        if (l == 'true' || l == '1' || l == 'yes') return true;
        if (l == 'false' || l == '0' || l == 'no') return false;
      }
      return d;
    }

    // Safely extract any value as List<String>
    // Handles: List, Map{"0":..} or Map{0:..}, comma-string, single string
    List<String> _strList(dynamic v) {
      if (v == null) return [];
      try {
        if (v is List) {
          return v
              .where((e) => e != null)
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList();
        }
        if (v is Map) {
          // Handle both numeric-string keys {"0": ..} and int keys {0: ..}
          final keys = v.keys.toList();
          final allNumeric = keys.every((k) => int.tryParse(k.toString()) != null);
          if (allNumeric && keys.isNotEmpty) {
            // Sort by numeric key order, then extract values
            keys.sort((a, b) => int.parse(a.toString()).compareTo(int.parse(b.toString())));
            return keys
                .map((k) => v[k])
                .where((e) => e != null)
                .map((e) => e.toString())
                .where((e) => e.isNotEmpty)
                .toList();
          }
          // Non-numeric keys — just extract values
          return v.values
              .where((e) => e != null)
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList();
        }
        if (v is String) {
          if (v.isEmpty) return [];
          return v.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
        }
      } catch (_) {}
      return [];
    }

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
          dateStr = _str(raw);
        }
      }
    } catch (_) {}

    return ListingModel(
      id: _str(json['id'] ?? json['_id'], 'temp_${DateTime.now().millisecondsSinceEpoch}'),
      userId: _str(json['userId']),
      classification: _str(json['classification'], 'availability'),
      propertyType: _str(json['propertyType']),
      subType: _str(json['subType']),
      configuration: _str(json['configuration']),
      dealType: _str(json['dealType']),
      location: _str(json['location']),
      budgetMin: _dbl(json['budgetMin']),
      budgetMax: _dbl(json['budgetMax']),
      negotiable: _bool(json['negotiable']),
      size: _dbl(json['size']),
      sizeUnit: _str(json['sizeUnit'], 'sqft'),
      sizeType: _str(json['sizeType'], 'Carpet Area'),
      furnishing: _str(json['furnishing']),
      propertyAge: _str(json['propertyAge']),
      bedrooms: _int(json['bedrooms']),
      bathrooms: _int(json['bathrooms']),
      balconies: _int(json['balconies']),
      floor: _int(json['floor']),
      totalFloors: _int(json['totalFloors']),
      parkingSpaces: _str(json['parkingSpaces']),
      amenities: _strList(json['amenities']),
      description: _str(json['description']),
      contactName: _str(json['contactName']),
      contactPhone: _str(json['contactPhone']),
      contactEmail: _str(json['contactEmail']),
      confidence: _int(json['confidence']),
      date: dateStr,
      createdAt: parsedDate,
      matchCount: _int(json['matchCount']),
      displayTitle: json['displayTitle'] != null ? _str(json['displayTitle']) : null,
      displayPrice: json['displayPrice'] != null ? _str(json['displayPrice']) : null,
      displaySqft: json['displaySqft'] != null ? _str(json['displaySqft']) : null,
    );
  }
}
