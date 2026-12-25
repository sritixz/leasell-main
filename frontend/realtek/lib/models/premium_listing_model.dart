class PremiumListingModel {
  final String id;
  final String title;
  final String subtitle;
  final String imageUrl;
  final String category;
  final String sponsorType;
  final String ctaText;
  final String ctaAction;
  final String ctaValue;
  final List<String> targetPlans;
  final bool isActive;
  final int displayOrder;
  final int impressions;
  final int clicks;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  PremiumListingModel({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.category,
    required this.sponsorType,
    required this.ctaText,
    required this.ctaAction,
    required this.ctaValue,
    required this.targetPlans,
    required this.isActive,
    required this.displayOrder,
    required this.impressions,
    required this.clicks,
    this.startDate,
    this.endDate,
    required this.createdAt,
    required this.updatedAt,
  });

  factory PremiumListingModel.fromJson(Map<String, dynamic> json) {
    return PremiumListingModel(
      id: json['id'] as String? ?? json['_id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      imageUrl: json['imageUrl'] as String? ?? '',
      category: json['category'] as String? ?? 'residential',
      sponsorType: json['sponsorType'] as String? ?? 'premium',
      ctaText: json['ctaText'] as String? ?? 'View Details →',
      ctaAction: json['ctaAction'] as String? ?? 'enquiry',
      ctaValue: json['ctaValue'] as String? ?? '',
      targetPlans: (json['targetPlans'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      isActive: json['isActive'] as bool? ?? true,
      displayOrder: json['displayOrder'] as int? ?? 0,
      impressions: json['impressions'] as int? ?? 0,
      clicks: json['clicks'] as int? ?? 0,
      startDate: json['startDate'] != null
          ? DateTime.parse(json['startDate'] as String)
          : null,
      endDate: json['endDate'] != null
          ? DateTime.parse(json['endDate'] as String)
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'imageUrl': imageUrl,
      'category': category,
      'sponsorType': sponsorType,
      'ctaText': ctaText,
      'ctaAction': ctaAction,
      'ctaValue': ctaValue,
      'targetPlans': targetPlans,
      'isActive': isActive,
      'displayOrder': displayOrder,
      'impressions': impressions,
      'clicks': clicks,
      'startDate': startDate?.toIso8601String(),
      'endDate': endDate?.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  // Get category color
  String getCategoryColor() {
    switch (category.toLowerCase()) {
      case 'residential':
        return '#10B981'; // Green
      case 'commercial':
        return '#3B82F6'; // Blue
      case 'industrial':
        return '#F59E0B'; // Orange
      case 'agricultural':
        return '#84CC16'; // Lime
      default:
        return '#6B7280'; // Gray
    }
  }

  // Get sponsor type badge color
  String getSponsorBadgeColor() {
    switch (sponsorType.toLowerCase()) {
      case 'featured':
        return '#EF4444'; // Red
      case 'premium':
        return '#8B5CF6'; // Purple
      case 'sponsored':
        return '#F59E0B'; // Orange
      default:
        return '#6B7280'; // Gray
    }
  }
}
