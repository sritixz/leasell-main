import 'package:flutter/material.dart';
import '../../../../utils/app_colors.dart';
import '../../../../data/listings_api_service.dart';
import '../../../../data/secure_storage_service.dart';

class ManualEntryScreen extends StatefulWidget {
  const ManualEntryScreen({super.key});

  @override
  State<ManualEntryScreen> createState() => _ManualEntryScreenState();
}

class _ManualEntryScreenState extends State<ManualEntryScreen> {
  final TextEditingController textController = TextEditingController();
  final int maxChars = 10000;
  bool isSubmitting = false;
  String classification = 'availability'; // Default to availability

  @override
  void dispose() {
    textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _buildAppBar(),
      body: SafeArea(
        child: _buildBody(),
        ),
    );
  }

  /// -------------------- APP BAR --------------------
  AppBar _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0.3,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.black),
        onPressed: () => Navigator.pop(context),
      ),
      centerTitle: true,
      title: const Text(
        "Manual Entry",
        style: TextStyle(
          color: Colors.black,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// -------------------- BODY --------------------
  Widget _buildBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTitle(),
          const SizedBox(height: 12),
          _buildTextFieldContainer(),
          const SizedBox(height: 8),
          _buildCharacterCount(),
          const SizedBox(height: 20),
          _buildTypeOfQueryDropdown(),
          const SizedBox(height: 20),
          _buildActionButtons(),
        ],
      ),
    );
  }

  /// -------------------- TITLE --------------------
  Widget _buildTitle() {
    return const Text(
      "Paste or type property details here:",
      style: TextStyle(
        color: Colors.black87,
        fontSize: 16,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  /// -------------------- TEXT FIELD --------------------
  Widget _buildTextFieldContainer() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xffF3F4F6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextField(
        controller: textController,
        maxLines: 12,
        maxLength: maxChars,
        decoration: const InputDecoration(
          border: InputBorder.none,
          counterText: "",
          hintText:
          "Type full property details here (location, size, price, furnishing, amenities, and contact info).\n"
              "Example:\n"
              "2BHK apartment in Indiranagar near Metro Station.\n"
              "1200 sqft · Fully furnished · ₹45 Lakhs (negotiable).\n"
              "East-facing · 5th floor · Parking · Gym · Swimming pool.\n"
              "Contact: 9999999999",
          hintStyle: TextStyle(
            color: Colors.grey,
            fontSize: 15,
          ),
        ),
      ),
    );
  }

  /// -------------------- CHARACTER COUNTER --------------------
  Widget _buildCharacterCount() {
    return ValueListenableBuilder(
      valueListenable: textController,
      builder: (context, value, _) {
        return Text(
          "Characters: ${value.text.length} / $maxChars",
          style: TextStyle(
            fontSize: 13,
            color: Colors.grey.shade700,
          ),
        );
      },
    );
  }

  /// -------------------- TYPE OF QUERY DROPDOWN --------------------
  Widget _buildTypeOfQueryDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Type of Query",
          style: TextStyle(
            color: Colors.black87,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xffF3F4F6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: classification,
              isExpanded: true,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 24),
              style: const TextStyle(
                fontSize: 15,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
              ),
              onChanged: (String? newValue) {
                if (newValue != null) {
                  setState(() {
                    classification = newValue;
                  });
                }
              },
              items: const [
                DropdownMenuItem(
                  value: 'availability',
                  child: Row(
                    children: [
                      Icon(Icons.home, size: 18, color: Colors.green),
                      SizedBox(width: 8),
                      Text('Availability'),
                    ],
                  ),
                ),
                DropdownMenuItem(
                  value: 'requirement',
                  child: Row(
                    children: [
                      Icon(Icons.search, size: 18, color: Colors.orange),
                      SizedBox(width: 8),
                      Text('Requirement'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          classification == 'availability'
              ? 'Properties you have available for sale or rent'
              : 'Properties you are looking for',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  /// -------------------- BUTTONS --------------------
  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(child: _buildSaveDraftButton()),
        const SizedBox(width: 16),
        Expanded(child: _buildSubmitButton()),
      ],
    );
  }

  Widget _buildSaveDraftButton() {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Colors.black26),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      onPressed: () {},
      child: const Text(
        "Save Draft",
        style: TextStyle(
          color: Colors.black87,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primaryBlue,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      onPressed: isSubmitting ? null : _submitManualEntry,
      child: isSubmitting
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
          : const Text(
              "Submit",
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
    );
  }

  Future<void> _submitManualEntry() async {
    if (textController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter property details')),
      );
      return;
    }

    setState(() => isSubmitting = true);

    try {
      final storage = SecureStorageService();
      final token = await storage.readToken();

      if (token == null || token.isEmpty) {
        throw Exception('Not authenticated');
      }

      // Parse the chat export and save listings
      final result = await ListingsApiService.parseChatExport(
        token,
        textController.text,
        save: true,
      );

      if (!mounted) return;

      final saved = result['saved'] as int;
      final total = result['total'] as int;
      final duplicates = result['duplicates'] as int? ?? 0;
      final message = result['message'] as String;

      if (saved == 0 && message.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      } else if (saved > 0) {
        String successMessage = 'Successfully created $saved listing${saved > 1 ? 's' : ''}!';
        if (duplicates > 0) {
          successMessage += '\n$duplicates duplicate${duplicates > 1 ? 's' : ''} skipped.';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(successMessage),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );

        Navigator.pushNamedAndRemoveUntil(
          context,
          '/navigation',
          (route) => false,
        );
      } else if (duplicates > 0 && saved == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('All $duplicates listing${duplicates > 1 ? 's' : ''} already exist in your database'),
            duration: const Duration(seconds: 3),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No property listings found in the text'),
          ),
        );
      }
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
}
