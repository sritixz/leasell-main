import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../data/listings_api_service.dart';
import '../../../../data/secure_storage_service.dart';
import '../../../../models/listing_model.dart';
import '../../../../utils/app_colors.dart';

class EditListingScreen extends StatefulWidget {
  final ListingModel? listing;

  const EditListingScreen({super.key, this.listing});

  @override
  State<EditListingScreen> createState() => _EditListingScreenState();
}

class _EditListingScreenState extends State<EditListingScreen> {
  late String classification;
  late String propertyType;
  late String subType;
  late String config;
  late String dealType;
  late String unit;
  late String type;
  late String furnishing;
  late String propertyAge;
  late String parking;
  bool isSubmitting = false;

  late final TextEditingController minBudget;
  late final TextEditingController maxBudget;
  late final TextEditingController sizeController;
  late final TextEditingController locationController;
  late final TextEditingController bedrooms;
  late final TextEditingController bathrooms;
  late final TextEditingController balconies;
  late final TextEditingController floor;
  late final TextEditingController totalFloors;
  late final TextEditingController description;
  late final TextEditingController contactName;
  late final TextEditingController contactPhone;
  late final TextEditingController contactEmail;

  final List<String> allAmenities = [
    "Gym", "Garden", "Elevator", "Clubhouse",
    "Swimming Pool", "24/7 Security", "Power Backup", "Visitor Parking",
  ];
  late List<String> selectedAmenities;

  @override
  void initState() {
    super.initState();
    final l = widget.listing;
    classification = l?.classification ?? 'availability';
    propertyType = l?.propertyType ?? 'Residential';
    subType = _validSubType(l?.subType);
    config = _validConfig(l?.configuration);
    dealType = _validDealType(l?.dealType);
    unit = _validUnit(l?.sizeUnit);
    type = _validSizeType(l?.sizeType);
    furnishing = _validFurnishing(l?.furnishing);
    propertyAge = _validPropertyAge(l?.propertyAge);
    parking = _validParking(l?.parkingSpaces);
    selectedAmenities = List<String>.from(l?.amenities ?? []);

    minBudget = TextEditingController(text: l != null && l.budgetMin > 0 ? l.budgetMin.toInt().toString() : '');
    maxBudget = TextEditingController(text: l != null && l.budgetMax > 0 ? l.budgetMax.toInt().toString() : '');
    sizeController = TextEditingController(text: l != null && l.size > 0 ? l.size.toInt().toString() : '');
    locationController = TextEditingController(text: l?.location ?? '');
    bedrooms = TextEditingController(text: l != null && l.bedrooms > 0 ? l.bedrooms.toString() : '');
    bathrooms = TextEditingController(text: l != null && l.bathrooms > 0 ? l.bathrooms.toString() : '');
    balconies = TextEditingController(text: l != null && l.balconies > 0 ? l.balconies.toString() : '');
    floor = TextEditingController(text: l != null && l.floor > 0 ? l.floor.toString() : '');
    totalFloors = TextEditingController(text: l != null && l.totalFloors > 0 ? l.totalFloors.toString() : '');
    description = TextEditingController(text: l?.description ?? '');
    contactName = TextEditingController(text: l?.contactName ?? '');
    contactPhone = TextEditingController(text: l?.contactPhone ?? '');
    contactEmail = TextEditingController(text: l?.contactEmail ?? '');
  }

  @override
  void dispose() {
    minBudget.dispose(); maxBudget.dispose(); sizeController.dispose();
    locationController.dispose(); bedrooms.dispose(); bathrooms.dispose();
    balconies.dispose(); floor.dispose(); totalFloors.dispose();
    description.dispose(); contactName.dispose(); contactPhone.dispose();
    contactEmail.dispose();
    super.dispose();
  }

  // ── Validators to ensure dropdown values are always valid
  String _validSubType(String? v) {
    const opts = ["Apartment", "Villa", "Independent House", "Office Space", "Plot", "Shop", "Warehouse", "PG", "Studio"];
    return opts.contains(v) ? v! : "Apartment";
  }
  String _validConfig(String? v) {
    const opts = ["", "1RK", "1BHK", "2BHK", "3BHK", "4BHK", "4BHK+", "Studio"];
    return opts.contains(v) ? v! : "2BHK";
  }
  String _validDealType(String? v) {
    const opts = ["Sale", "Rent", "Lease", "PG"];
    return opts.contains(v) ? v! : "Sale";
  }
  String _validUnit(String? v) {
    const opts = ["sqft", "sqm", "acre"];
    return opts.contains(v) ? v! : "sqft";
  }
  String _validSizeType(String? v) {
    const opts = ["Carpet Area", "Super Area"];
    return opts.contains(v) ? v! : "Carpet Area";
  }
  String _validFurnishing(String? v) {
    const opts = ["Fully Furnished", "Semi Furnished", "Unfurnished", ""];
    return opts.contains(v) ? v! : "";
  }
  String _validPropertyAge(String? v) {
    const opts = ["0-1 Years", "1-3 Years", "3-5 Years", "5-10 Years", "10+ Years", ""];
    return opts.contains(v) ? v! : "";
  }
  String _validParking(String? v) {
    const opts = ["1 Space", "2 Spaces", "3 Spaces", ""];
    return opts.contains(v) ? v! : "";
  }

  Future<void> _save() async {
    if (locationController.text.isEmpty || minBudget.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location and minimum budget are required')),
      );
      return;
    }

    setState(() => isSubmitting = true);
    try {
      final storage = SecureStorageService();
      final token = await storage.readToken() ?? '';

      final data = {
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
        'propertyAge': propertyAge,
        'bedrooms': int.tryParse(bedrooms.text) ?? 0,
        'bathrooms': int.tryParse(bathrooms.text) ?? 0,
        'balconies': int.tryParse(balconies.text) ?? 0,
        'floor': int.tryParse(floor.text) ?? 0,
        'totalFloors': int.tryParse(totalFloors.text) ?? 0,
        'parkingSpaces': parking,
        'amenities': selectedAmenities,
        'description': description.text,
        'contactName': contactName.text,
        'contactPhone': contactPhone.text,
        'contactEmail': contactEmail.text,
      };

      if (widget.listing?.id != null && widget.listing!.id.isNotEmpty) {
        await ListingsApiService.updateListing(token, widget.listing!.id, data);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listing updated successfully!'), backgroundColor: Colors.green),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(
          "Edit Listing",
          style: GoogleFonts.poppins(fontSize: 18, color: AppColors.dark, fontWeight: FontWeight.w600),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              onPressed: isSubmitting ? null : _save,
              child: isSubmitting
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text('Save', style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
            ),
          ),
        ],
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
                Radio(value: "availability", groupValue: classification, onChanged: (v) => setState(() => classification = v!)),
                Text("Availability", style: GoogleFonts.poppins()),
                const SizedBox(width: 20),
                Radio(value: "requirement", groupValue: classification, onChanged: (v) => setState(() => classification = v!)),
                Text("Requirement", style: GoogleFonts.poppins()),
              ],
            ),

            _label("Property Type *"),
            _dropdown(propertyType, ["Residential", "Commercial"], (v) => propertyType = v),

            _label("Sub Type *"),
            _dropdown(subType, ["Apartment", "Villa", "Independent House", "Office Space", "Plot", "Shop", "Warehouse", "PG", "Studio"], (v) => subType = v),

            _label("Configuration"),
            _dropdown(config, ["", "1RK", "1BHK", "2BHK", "3BHK", "4BHK", "4BHK+", "Studio"], (v) => config = v),

            _label("Deal Type *"),
            _dropdown(dealType, ["Sale", "Rent", "Lease", "PG"], (v) => dealType = v),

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
                Expanded(child: _dropdown(unit, ["sqft", "sqm", "acre"], (v) => unit = v)),
              ],
            ),

            _label("Size Type"),
            _dropdown(type, ["Carpet Area", "Super Area"], (v) => type = v),

            _label("Furnishing"),
            _dropdown(furnishing, ["", "Fully Furnished", "Semi Furnished", "Unfurnished"], (v) => furnishing = v),

            _label("Property Age"),
            _dropdown(propertyAge, ["", "0-1 Years", "1-3 Years", "3-5 Years", "5-10 Years", "10+ Years"], (v) => propertyAge = v),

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
            _dropdown(parking, ["", "1 Space", "2 Spaces", "3 Spaces"], (v) => parking = v),

            _label("Amenities"),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: allAmenities.map((item) {
                final active = selectedAmenities.contains(item);
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: active,
                      onChanged: (v) => setState(() => v! ? selectedAmenities.add(item) : selectedAmenities.remove(item)),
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
              decoration: BoxDecoration(color: const Color(0xFFF2F3F5), borderRadius: BorderRadius.circular(10)),
              child: TextField(
                controller: description,
                maxLines: null,
                expands: true,
                style: GoogleFonts.poppins(),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(14),
                  hintText: "Additional details...",
                  hintStyle: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
                ),
              ),
            ),

            const SizedBox(height: 15),
            Divider(color: Colors.grey.shade300),
            _label("Contact Information"),
            _inputText(contactName, "Contact Name"),
            const SizedBox(height: 12),
            _inputText(contactPhone, "Contact Phone"),
            const SizedBox(height: 12),
            _inputText(contactEmail, "Contact Email"),

            const SizedBox(height: 30),
          ],
        ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(text, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600)),
      );

  Widget _dropdown(String value, List<String> items, Function(String) onChange) {
    return Container(
      width: double.infinity,
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: const Color(0xFFF2F3F5), borderRadius: BorderRadius.circular(10)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: value,
          style: GoogleFonts.poppins(fontSize: 14, color: AppColors.dark),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
          onChanged: (v) => setState(() => onChange(v!)),
          items: items.map((e) => DropdownMenuItem(value: e, child: Text(e.isEmpty ? '— None —' : e, style: GoogleFonts.poppins()))).toList(),
        ),
      ),
    );
  }

  Widget _input(TextEditingController c, String hint) {
    return Container(
      height: 50,
      decoration: BoxDecoration(color: const Color(0xFFF2F3F5), borderRadius: BorderRadius.circular(10)),
      child: TextField(
        controller: c,
        style: GoogleFonts.poppins(),
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        ),
      ),
    );
  }

  Widget _inputText(TextEditingController c, String hint) {
    return Container(
      height: 50,
      decoration: BoxDecoration(color: const Color(0xFFF2F3F5), borderRadius: BorderRadius.circular(10)),
      child: TextField(
        controller: c,
        style: GoogleFonts.poppins(),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        ),
      ),
    );
  }

  Widget _searchField(TextEditingController c) {
    return Container(
      height: 50,
      decoration: BoxDecoration(color: const Color(0xFFF2F3F5), borderRadius: BorderRadius.circular(10)),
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
