import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../data/providers/user_profile_provider.dart';
import '../../../utils/app_colors.dart';
import '../../widgets/avatar_picker.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _fullNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _altPhoneCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _reraCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();

  bool _initialized = false;
  bool _isSaving = false;
  String? _avatarUrl;

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _companyCtrl.dispose();
    _altPhoneCtrl.dispose();
    _websiteCtrl.dispose();
    _locationCtrl.dispose();
    _reraCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  void _initFields(UserProfile profile) {
    if (_initialized) return;
    _initialized = true;
    _fullNameCtrl.text = profile.fullName;
    _phoneCtrl.text = profile.phone;
    _emailCtrl.text = profile.email;
    _altPhoneCtrl.text = profile.secondaryPhone;
    _websiteCtrl.text = profile.website;
    _locationCtrl.text = profile.address;
    _reraCtrl.text = profile.rera;
    // avatarUrl is managed separately via _avatarUrl state
    if (_avatarUrl == null && profile.avatarUrl.isNotEmpty) {
      _avatarUrl = profile.avatarUrl;
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      await ref.read(userProfileProvider.notifier).saveProfile({
        'fullName': _fullNameCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'secondaryPhone': _altPhoneCtrl.text.trim(),
        'website': _websiteCtrl.text.trim(),
        'address': _locationCtrl.text.trim(),
        'rera': _reraCtrl.text.trim(),
        if (_avatarUrl != null) 'avatarUrl': _avatarUrl,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text("Edit Profile",
            style: GoogleFonts.poppins(
                fontSize: 16, fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      backgroundColor: Colors.white,
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text('Failed to load profile',
              style: GoogleFonts.poppins(color: Colors.red)),
        ),
        data: (profile) {
          _initFields(profile);
          return SafeArea(
            child: SingleChildScrollView(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Avatar ──────────────────────────────────────
                  Center(
                    child: Column(
                      children: [
                        AvatarPicker(
                          currentUrl: _avatarUrl,
                          radius: 45,
                          onUploaded: (url) {
                            setState(() => _avatarUrl = url);
                          },
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "Tap to change photo",
                          style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: AppColors.darkSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  _buildFormFields(),
                  const SizedBox(height: 20),
                  _buildPrimaryButton(),
                  const SizedBox(height: 10),
                  _buildCancelButton(),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFormFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label("Full Name *"),
        _input(_fullNameCtrl, "Enter your full name"),
        _label("Phone Number *"),
        _input(_phoneCtrl, "Enter your primary phone number",
            keyboardType: TextInputType.phone),
        _label("Email Address *"),
        _input(_emailCtrl, "Enter your email address",
            keyboardType: TextInputType.emailAddress),
        _label("Company Name"),
        _input(_companyCtrl, "Enter your company or organization name"),
        _label("Alternate Phone"),
        _input(_altPhoneCtrl, "Enter your alternate phone number (optional)",
            keyboardType: TextInputType.phone),
        _label("Website"),
        _input(_websiteCtrl, "Enter your website URL",
            keyboardType: TextInputType.url),
        _label("Location"),
        _input(_locationCtrl, "Enter your city & state"),
        _label("RERA Number"),
        _input(_reraCtrl, "Enter your RERA registration number"),
        _label("Bio"),
        _input(_bioCtrl, "Write a short introduction about yourself",
            maxLines: 4),
      ],
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 12),
      child: Text(text,
          style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.dark)),
    );
  }

  Widget _input(TextEditingController controller, String hint,
      {int maxLines = 1,
      TextInputType keyboardType = TextInputType.text}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle:
            GoogleFonts.poppins(color: Colors.grey.shade500, fontSize: 14),
        filled: true,
        fillColor: Colors.grey.shade100,
        contentPadding:
            const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildPrimaryButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 15),
          backgroundColor: AppColors.primaryBlue,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: _isSaving ? null : _save,
        child: _isSaving
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2))
            : Text("Save Changes",
                style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white)),
      ),
    );
  }

  Widget _buildCancelButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 15),
          side: const BorderSide(color: Colors.grey),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: _isSaving ? null : () => Navigator.pop(context),
        child: Text("Cancel",
            style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.dark)),
      ),
    );
  }
}
