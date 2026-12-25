import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../data/search_api_service.dart';
import '../../../../utils/app_colors.dart';

/// Immutable value object carrying the current filter state.
class SearchFilters {
  final List<String> propertyTypes;
  final List<String> subTypes;
  final List<String> dealTypes;
  final List<String> configurations;
  final List<String> furnishings;
  final RangeValues budgetRange;
  final RangeValues sizeRange;

  const SearchFilters({
    this.propertyTypes = const [],
    this.subTypes = const [],
    this.dealTypes = const [],
    this.configurations = const [],
    this.furnishings = const [],
    this.budgetRange = const RangeValues(0, 10000000),
    this.sizeRange = const RangeValues(0, 10000),
  });

  int get activeCount =>
      (propertyTypes.isNotEmpty ? 1 : 0) +
      (subTypes.isNotEmpty ? 1 : 0) +
      (dealTypes.isNotEmpty ? 1 : 0) +
      (configurations.isNotEmpty ? 1 : 0) +
      (furnishings.isNotEmpty ? 1 : 0);
}

class FilterBottomSheet extends StatefulWidget {
  final SearchFilterOptions options;
  final SearchFilters initial;
  final void Function(SearchFilters) onApply;

  const FilterBottomSheet({
    super.key,
    required this.options,
    required this.initial,
    required this.onApply,
  });

  @override
  State<FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<FilterBottomSheet> {
  late List<String> _propertyTypes;
  late List<String> _subTypes;
  late List<String> _dealTypes;
  late List<String> _configurations;
  late List<String> _furnishings;
  late RangeValues _budgetRange;
  late RangeValues _sizeRange;

  @override
  void initState() {
    super.initState();
    _propertyTypes = List.from(widget.initial.propertyTypes);
    _subTypes = List.from(widget.initial.subTypes);
    _dealTypes = List.from(widget.initial.dealTypes);
    _configurations = List.from(widget.initial.configurations);
    _furnishings = List.from(widget.initial.furnishings);
    _budgetRange = widget.initial.budgetRange;
    _sizeRange = widget.initial.sizeRange;
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.options;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.92,
      maxChildSize: 0.95,
      builder: (context, controller) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Column(
            children: [
              _header(),
              const Divider(height: 1),
              Expanded(
                child: SingleChildScrollView(
                  controller: controller,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (o.propertyTypes.isNotEmpty) ...[
                        _title("Property Type"),
                        _multiChip(o.propertyTypes, _propertyTypes),
                        _gap(),
                      ],
                      if (o.subTypes.isNotEmpty) ...[
                        _title("Sub Type"),
                        _multiChip(o.subTypes, _subTypes),
                        _gap(),
                      ],
                      if (o.dealTypes.isNotEmpty) ...[
                        _title("Deal Type"),
                        _multiChip(o.dealTypes, _dealTypes),
                        _gap(),
                      ],
                      if (o.configurations.isNotEmpty) ...[
                        _title("Configuration"),
                        _multiChip(o.configurations, _configurations),
                        _gap(),
                      ],
                      _rangeSection(
                        title: "Budget Range",
                        range: _budgetRange,
                        sliderMin: o.budgetMin,
                        sliderMax: o.budgetMax == 0 ? 10000000 : o.budgetMax,
                        labelFn: (v) => "₹${(v / 100000).toStringAsFixed(0)}L",
                        onChange: (v) => setState(() => _budgetRange = v),
                      ),
                      _gap(),
                      _rangeSection(
                        title: "Size Range (sqft)",
                        range: _sizeRange,
                        sliderMin: o.sizeMin,
                        sliderMax: o.sizeMax == 0 ? 10000 : o.sizeMax,
                        labelFn: (v) => "${v.toInt()} sqft",
                        onChange: (v) => setState(() => _sizeRange = v),
                      ),
                      if (o.furnishings.isNotEmpty) ...[
                        _gap(),
                        _title("Furnishing"),
                        _multiChip(o.furnishings, _furnishings),
                      ],
                      const SizedBox(height: 28),
                      _applyBtn(),
                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: const Icon(Icons.arrow_back_ios, size: 18),
            ),
            const SizedBox(width: 10),
            Text("Filters",
                style: GoogleFonts.poppins(
                    fontSize: 17, fontWeight: FontWeight.w600)),
            const Spacer(),
            GestureDetector(
              onTap: _reset,
              child: Text("Reset",
                  style: GoogleFonts.poppins(fontSize: 15, color: Colors.red)),
            ),
          ],
        ),
      );

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: GoogleFonts.poppins(
                fontSize: 15, fontWeight: FontWeight.w600)),
      );

  SizedBox _gap() => const SizedBox(height: 18);

  Widget _multiChip(List<String> all, List<String> selected) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: all.map((item) {
          final active = selected.contains(item);
          return GestureDetector(
            onTap: () => setState(
                () => active ? selected.remove(item) : selected.add(item)),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: active ? AppColors.primaryBlue : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: active
                        ? AppColors.primaryBlue
                        : Colors.grey.shade300),
              ),
              child: Text(item,
                  style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: active ? Colors.white : Colors.black87)),
            ),
          );
        }).toList(),
      );

  Widget _rangeSection({
    required String title,
    required RangeValues range,
    required double sliderMin,
    required double sliderMax,
    required String Function(double) labelFn,
    required void Function(RangeValues) onChange,
  }) {
    final safeMin = sliderMin < sliderMax ? sliderMin : 0.0;
    final safeMax = sliderMax > safeMin ? sliderMax : safeMin + 1;
    final safeRange = RangeValues(
      range.start.clamp(safeMin, safeMax),
      range.end.clamp(safeMin, safeMax),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(title),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(labelFn(safeRange.start),
                style: GoogleFonts.poppins(fontSize: 13)),
            Text(labelFn(safeRange.end),
                style: GoogleFonts.poppins(fontSize: 13)),
          ],
        ),
        const SizedBox(height: 4),
        RangeSlider(
          values: safeRange,
          min: safeMin,
          max: safeMax,
          activeColor: AppColors.primaryBlue,
          inactiveColor: Colors.grey.shade300,
          onChanged: (v) => setState(() => onChange(v)),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(labelFn(safeMin),
                style: GoogleFonts.poppins(
                    fontSize: 12, color: Colors.grey)),
            Text(labelFn(safeMax),
                style: GoogleFonts.poppins(
                    fontSize: 12, color: Colors.grey)),
          ],
        ),
      ],
    );
  }

  Widget _applyBtn() => SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: () {
            widget.onApply(SearchFilters(
              propertyTypes: List.from(_propertyTypes),
              subTypes: List.from(_subTypes),
              dealTypes: List.from(_dealTypes),
              configurations: List.from(_configurations),
              furnishings: List.from(_furnishings),
              budgetRange: _budgetRange,
              sizeRange: _sizeRange,
            ));
            Navigator.pop(context);
          },
          child: Text("Apply Filters",
              style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: Colors.white,
                  fontWeight: FontWeight.w600)),
        ),
      );

  void _reset() => setState(() {
        _propertyTypes.clear();
        _subTypes.clear();
        _dealTypes.clear();
        _configurations.clear();
        _furnishings.clear();
        _budgetRange =
            RangeValues(widget.options.budgetMin, widget.options.budgetMax);
        _sizeRange =
            RangeValues(widget.options.sizeMin, widget.options.sizeMax);
      });
}
