import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../utils/app_colors.dart';
import '../../../../data/listings_api_service.dart';
import '../../../../data/secure_storage_service.dart';

class GuidedFormStep1 extends StatefulWidget {
  const GuidedFormStep1({super.key});

  @override
  State<GuidedFormStep1> createState() => _GuidedFormStep1State();
}

class _GuidedFormStep1State extends State<GuidedFormStep1> {
  String classification = "availability";
  String propertyType = "";
  String subType = "";
  String config = "";
  String dealType = "";
  String unit = "sqft";
  String type = "Carpet Area";
  String furnishing = "";

  final TextEditingController minBudget = TextEditingController();
  final TextEditingController maxBudget = TextEditingController();
  final TextEditingController sizeController = TextEditingController();
  final TextEditingController locationController = TextEditingController();

  // Property type options
  final List<String> propertyTypes = ["Residential", "Commercial", "Mix Use"];
  
  // Sub-type options based on property type
  Map<String, List<String>> subTypeOptions = {
    "Residential": [
      "Apartment",
      "Flat",
      "Villa",
      "Independent House",
      "Bungalow",
      "Condo",
      "Penthouse",
      "Studio Apartment",
    ],
    "Commercial": [
      "Office Space",
      "Retail Shop",
      "Showroom",
      "Warehouse",
      "Industrial Shed",
      "Co-working Space",
      "Restaurant Space",
      "Mall Space",
    ],
    "Mix Use": [
      "Residential + Commercial",
      "Office + Retail",
      "Apartment + Shop",
    ],
  };

  // Configuration options (only for Residential)
  final List<String> residentialConfigs = [
    "1RK",
    "1BHK",
    "2BHK",
    "3BHK",
    "4BHK",
    "5BHK",
    "6+ BHK",
  ];

  // Deal type options
  final List<String> dealTypes = ["Sale", "Rent", "Prelease"];

  // Furnishing options
  final List<String> furnishingOptions = [
    "Fully Furnished",
    "Semi Furnished",
    "Unfurnished",
  ];

  // Size type options
  final List<String> sizeTypes = [
    "Carpet Area",
    "Built-Up Area",
    "Super Built-Up Area",
    "RERA Area",
  ];

  @override
  void initState() {
    super.initState();
    // Initialize with first values
    propertyType = propertyTypes[0];
    subType = subTypeOptions[propertyType]![0];
    config = residentialConfigs[0];
    dealType = dealTypes[0];
    furnishing = furnishingOptions[0];
  }

  void _onPropertyTypeChanged(String newType) {
    setState(() {
      propertyType = newType;
      // Reset subtype to first option of new property type
      subType = subTypeOptions[propertyType]![0];
      // Reset config if not residential
      if (propertyType != "Residential") {
        config = "";
      } else {
        config = residentialConfigs[0];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        centerTitle: true,
        title: Text(
          "Guided Form Entry",
          style: GoogleFonts.poppins(
            fontSize: 18,
            color: AppColors.dark,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label("Classification *"),

            Row(
              children: [
                Radio(
                  value: "availability",
                  groupValue: classification,
                  onChanged: (v) => setState(() => classification = v!),
                ),
                Text("Availability", style: GoogleFonts.poppins()),

                const SizedBox(width: 20),

                Radio(
                  value: "requirement",
                  groupValue: classification,
                  onChanged: (v) => setState(() => classification = v!),
                ),
                Text("Requirement", style: GoogleFonts.poppins()),
              ],
            ),

            _label("Property Type *"),
            _dropdown(propertyType, propertyTypes, _onPropertyTypeChanged),

            _label("Sub Type *"),
            _dropdown(subType, subTypeOptions[propertyType]!, (v) => subType = v),

            // Only show configuration for Residential
            if (propertyType == "Residential") ...[
              _label("Configuration *"),
              _dropdown(config, residentialConfigs, (v) => config = v),
            ],

            _label("Deal Type *"),
            _dropdown(dealType, dealTypes, (v) => dealType = v),

            _label("Location *"),
            _searchField(locationController),

            _label("Budget *"),
            Row(
              children: [
                Expanded(child: _input(minBudget, "₹ Minimum")),
                const SizedBox(width: 12),
                Expanded(child: _input(maxBudget, "₹ Maximum")),
              ],
            ),

            _label("Size"),
            Row(
              children: [
                Expanded(child: _input(sizeController, "Enter size")),
                const SizedBox(width: 12),
                Expanded(
                  child: _dropdown(unit, [
                    "sqft",
                    "sqm",
                    "acre",
                  ], (v) => unit = v),
                ),
              ],
            ),

            _label("Type"),
            _dropdown(type, sizeTypes, (v) => type = v),

            _label("Furnishing"),
            _dropdown(furnishing, furnishingOptions, (v) => furnishing = v),

            const SizedBox(height: 22),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () {
                  // Validate required fields
                  if (locationController.text.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please enter location')),
                    );
                    return;
                  }
                  if (minBudget.text.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please enter minimum budget')),
                    );
                    return;
                  }

                  // Pass data to step 2
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => GuidedFormStep2(
                        step1Data: {
                          'classification': classification,
                          'propertyType': propertyType,
                          'subType': subType,
                          'configuration': config,
                          'dealType': dealType,
                          'location': locationController.text,
                          'budgetMin': double.tryParse(minBudget.text) ?? 0,
                          'budgetMax': double.tryParse(maxBudget.text) ?? 0,
                          'size': double.tryParse(sizeController.text) ?? 0,
                          'sizeUnit': unit,
                          'sizeType': type,
                          'furnishing': furnishing,
                        },
                      ),
                    ),
                  );
                },
                child: Text(
                  "Next: Additional Details",
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 30),
          ],
        ),
        ),
      ),
    );
  }

  // LABEL
  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  // DROPDOWN
  Widget _dropdown(
      String value,
      List<String> items,
      Function(String) onChange,
      ) {
    return Container(
      width: double.infinity,
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F3F5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton(
          isExpanded: true,
          value: value,
          style: GoogleFonts.poppins(fontSize: 14, color: AppColors.dark),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
          onChanged: (v) => setState(() => onChange(v!)),
          items: items
              .map((e) => DropdownMenuItem(
            value: e,
            child: Text(e, style: GoogleFonts.poppins()),
          ))
              .toList(),
        ),
      ),
    );
  }

  // INPUT
  Widget _input(TextEditingController c, String hint) {
    return Container(
      width: double.infinity,
      height: 50,
      decoration: BoxDecoration(
        color: const Color(0xFFF2F3F5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: TextField(
        controller: c,
        style: GoogleFonts.poppins(),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        keyboardType: TextInputType.number,
      ),
    );
  }

  // SEARCH FIELD
  Widget _searchField(TextEditingController c) {
    return Container(
      width: double.infinity,
      height: 50,
      decoration: BoxDecoration(
        color: const Color(0xFFF2F3F5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: TextField(
        controller: c,
        style: GoogleFonts.poppins(),
        decoration: InputDecoration(
          border: InputBorder.none,
          prefixIcon: const Icon(Icons.search),
          hintText: "Search location...",
          hintStyle: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
        ),
      ),
    );
  }
}

class GuidedFormStep2 extends StatefulWidget {
  final Map<String, dynamic> step1Data;

  const GuidedFormStep2({super.key, required this.step1Data});

  @override
  State<GuidedFormStep2> createState() => _GuidedFormStep2State();
}

class _GuidedFormStep2State extends State<GuidedFormStep2> {
  String propertyAge = "";
  String parking = "";

  final TextEditingController bedrooms = TextEditingController();
  final TextEditingController bathrooms = TextEditingController();
  final TextEditingController balconies = TextEditingController();
  final TextEditingController floor = TextEditingController();
  final TextEditingController totalFloors = TextEditingController();
  final TextEditingController description = TextEditingController();

  bool isSubmitting = false;

  // Property age options
  final List<String> propertyAgeOptions = [
    "Under Construction",
    "0-1 Years",
    "1-3 Years",
    "3-5 Years",
    "5-10 Years",
    "10+ Years",
  ];

  // Parking options
  final List<String> parkingOptions = [
    "No Parking",
    "1 Space",
    "2 Spaces",
    "3 Spaces",
    "4+ Spaces",
  ];

  List<String> amenities = [
    "Gym",
    "Garden",
    "Elevator",
    "Clubhouse",
    "Swimming Pool",
    "24/7 Security",
    "Power Backup",
    "Visitor Parking",
    "Children's Play Area",
    "Jogging Track",
    "CCTV Surveillance",
    "Intercom Facility",
    "Fire Safety",
    "Rainwater Harvesting",
    "Waste Disposal",
    "Maintenance Staff",
  ];

  List<String> selected = [];

  @override
  void initState() {
    super.initState();
    propertyAge = propertyAgeOptions[2]; // Default to "1-3 Years"
    parking = parkingOptions[1]; // Default to "1 Space"
  }

  Future<void> _submitListing() async {
    setState(() => isSubmitting = true);

    try {
      final storage = SecureStorageService();
      final token = await storage.readToken();

      if (token == null || token.isEmpty) {
        throw Exception('Not authenticated');
      }

      // Combine step1 and step2 data
      final listingData = {
        ...widget.step1Data,
        'propertyAge': propertyAge,
        'bedrooms': int.tryParse(bedrooms.text) ?? 0,
        'bathrooms': int.tryParse(bathrooms.text) ?? 0,
        'balconies': int.tryParse(balconies.text) ?? 0,
        'floor': int.tryParse(floor.text) ?? 0,
        'totalFloors': int.tryParse(totalFloors.text) ?? 0,
        'parkingSpaces': parking,
        'amenities': selected,
        'description': description.text,
      };

      await ListingsApiService.createListing(token, listingData);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listing created successfully!')),
      );

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/navigation',
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
    } finally {
      if (mounted) {
        setState(() => isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        centerTitle: true,
        title: Text(
          "Guided Form Entry",
          style: GoogleFonts.poppins(
            fontSize: 18,
            color: AppColors.dark,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label("Property Age"),
            _dropdown(propertyAge, propertyAgeOptions, (v) => propertyAge = v),

            _label("Configuration Details"),

            Row(
              children: [
                Expanded(child: _input(bedrooms, "Bedrooms")),
                const SizedBox(width: 12),
                Expanded(child: _input(bathrooms, "Bathrooms")),
                const SizedBox(width: 12),
                Expanded(child: _input(balconies, "Balconies")),
              ],
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(child: _input(floor, "Floor")),
                const SizedBox(width: 12),
                Expanded(child: _input(totalFloors, "Total Floors")),
              ],
            ),

            _label("Parking Spaces"),
            _dropdown(parking, parkingOptions, (v) => parking = v),

            _label("Amenities"),

            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: amenities.map((item) {
                bool active = selected.contains(item);
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: active,
                      onChanged: (v) {
                        setState(() {
                          if (v!) {
                            selected.add(item);
                          } else {
                            selected.remove(item);
                          }
                        });
                      },
                    ),
                    Text(item, style: GoogleFonts.poppins(fontSize: 14)),
                  ],
                );
              }).toList(),
            ),

            _label("Description"),

            Container(
              width: double.infinity,
              height: 120,
              decoration: BoxDecoration(
                color: const Color(0xFFF2F3F5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextField(
                controller: description,
                maxLines: null,
                expands: true,
                style: GoogleFonts.poppins(),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(14),
                  hintText: "Additional details about the property...",
                  hintStyle: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
                ),
              ),
            ),

            const SizedBox(height: 22),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: isSubmitting ? null : _submitListing,
                child: isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        "Create Listing",
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),

            const SizedBox(height: 30),
          ],
        ),
        ),
      ),
    );
  }

  // LABEL
  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  // DROPDOWN
  Widget _dropdown(
      String value,
      List<String> items,
      Function(String) onChange,
      ) {
    return Container(
      width: double.infinity,
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F3F5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton(
          isExpanded: true,
          value: value,
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          style: GoogleFonts.poppins(fontSize: 14, color: AppColors.dark),
          onChanged: (v) => setState(() => onChange(v!)),
          items: items
              .map((e) => DropdownMenuItem(
            value: e,
            child: Text(e, style: GoogleFonts.poppins()),
          ))
              .toList(),
        ),
      ),
    );
  }

  // INPUT
  Widget _input(TextEditingController c, String hint) {
    return Container(
      width: double.infinity,
      height: 50,
      decoration: BoxDecoration(
        color: const Color(0xFFF2F3F5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: TextField(
        controller: c,
        style: GoogleFonts.poppins(),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        keyboardType: TextInputType.number,
      ),
    );
  }
}
