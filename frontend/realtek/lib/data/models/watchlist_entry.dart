class WatchlistEntry {
  final String id;
  final String userId;
  final String entryId;
  final String entryModel; // 'Listing', 'Lead', 'Match'
  final String source; // 'feed', 'matches', 'listings', 'advertising'
  final WatchlistSnapshot snapshot;
  final DateTime createdAt;
  final DateTime updatedAt;

  WatchlistEntry({
    required this.id,
    required this.userId,
    required this.entryId,
    required this.entryModel,
    required this.source,
    required this.snapshot,
    required this.createdAt,
    required this.updatedAt,
  });

  factory WatchlistEntry.fromJson(Map<String, dynamic> json) {
    return WatchlistEntry(
      id: json['_id'] ?? '',
      userId: json['userId'] ?? '',
      entryId: json['entryId'] ?? '',
      entryModel: json['entryModel'] ?? '',
      source: json['source'] ?? '',
      snapshot: WatchlistSnapshot.fromJson(json['snapshot'] ?? {}),
      createdAt: DateTime.parse(json['createdAt'] ?? DateTime.now().toIso8601String()),
      updatedAt: DateTime.parse(json['updatedAt'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'userId': userId,
      'entryId': entryId,
      'entryModel': entryModel,
      'source': source,
      'snapshot': snapshot.toJson(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
}

class WatchlistSnapshot {
  final String displayTitle;
  final String displayPrice;
  final String location;
  final String propertyType;
  final String dealType;
  final String configuration;
  final String classification;
  final double budgetMin;
  final double budgetMax;
  final double size;
  final String sizeUnit;
  final int bedrooms;
  final String authorId;
  final String authorName;
  final String authorPhone;
  final String authorEmail;
  final String matchPercent;
  final List<String> imageKeys;
  final String description;

  WatchlistSnapshot({
    required this.displayTitle,
    required this.displayPrice,
    required this.location,
    required this.propertyType,
    required this.dealType,
    required this.configuration,
    required this.classification,
    required this.budgetMin,
    required this.budgetMax,
    required this.size,
    required this.sizeUnit,
    required this.bedrooms,
    required this.authorId,
    required this.authorName,
    required this.authorPhone,
    required this.authorEmail,
    required this.matchPercent,
    required this.imageKeys,
    this.description = '',
  });

  factory WatchlistSnapshot.fromJson(Map<String, dynamic> json) {
    return WatchlistSnapshot(
      displayTitle: json['displayTitle'] ?? '',
      displayPrice: json['displayPrice'] ?? '',
      location: json['location'] ?? '',
      propertyType: json['propertyType'] ?? '',
      dealType: json['dealType'] ?? '',
      configuration: json['configuration'] ?? '',
      classification: json['classification'] ?? '',
      budgetMin: (json['budgetMin'] ?? 0).toDouble(),
      budgetMax: (json['budgetMax'] ?? 0).toDouble(),
      size: (json['size'] ?? 0).toDouble(),
      sizeUnit: json['sizeUnit'] ?? 'sqft',
      bedrooms: json['bedrooms'] ?? 0,
      authorId: json['authorId'] ?? '',
      authorName: json['authorName'] ?? '',
      authorPhone: json['authorPhone'] ?? '',
      authorEmail: json['authorEmail'] ?? '',
      matchPercent: json['matchPercent'] ?? '',
      imageKeys: List<String>.from(json['imageKeys'] ?? []),
      description: json['description'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'displayTitle': displayTitle,
      'displayPrice': displayPrice,
      'location': location,
      'propertyType': propertyType,
      'dealType': dealType,
      'configuration': configuration,
      'classification': classification,
      'budgetMin': budgetMin,
      'budgetMax': budgetMax,
      'size': size,
      'sizeUnit': sizeUnit,
      'bedrooms': bedrooms,
      'authorId': authorId,
      'authorName': authorName,
      'authorPhone': authorPhone,
      'authorEmail': authorEmail,
      'matchPercent': matchPercent,
      'imageKeys': imageKeys,
      'description': description,
    };
  }
}
