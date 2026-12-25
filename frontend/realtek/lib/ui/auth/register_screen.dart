import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/auth_api_service.dart';
import '../../data/providers/user_profile_provider.dart';
import '../../data/secure_storage_service.dart';
import '../../utils/app_colors.dart';
import '../widgets/avatar_picker.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _reraController = TextEditingController();
  final _secondaryPhoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _websiteController = TextEditingController();

  bool _isSaving = false;
  String? _avatarUrl;
  String? _email;
  String? _password;

  // Track per-field errors
  final Map<String, String?> _errors = {};

  bool _argsLoaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argsLoaded) return;
    _argsLoaded = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      if (args != null && args['email'] != null && args['password'] != null) {
        // New registration flow — use the email/password from signup
        setState(() {
          _email = args['email'] as String;
          _password = args['password'] as String;
          _emailController.text = _email!;
        });
      } else {
        // Existing user updating profile
        final profile = ref.read(userProfileProvider).value;
        if (profile != null) {
          setState(() {
            _emailController.text = profile.email;
            _fullNameController.text = profile.fullName;
            _phoneController.text = profile.phone;
            _reraController.text = profile.rera;
            _secondaryPhoneController.text = profile.secondaryPhone;
            _addressController.text = profile.address;
            _websiteController.text = profile.website;
            if (profile.avatarUrl.isNotEmpty) {
              _avatarUrl = profile.avatarUrl;
            }
          });
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _reraController.dispose();
    _secondaryPhoneController.dispose();
    _addressController.dispose();
    _websiteController.dispose();
    super.dispose();
  }

  Future<void> _onCompleteRegistration() async {
    // Validate all fields
    final newErrors = <String, String?>{};
    final missingFields = <String>[];

    if (_fullNameController.text.trim().isEmpty) {
      newErrors['fullName'] = 'Full name is required';
      missingFields.add('Full Name');
    }
    if (_phoneController.text.trim().isEmpty) {
      newErrors['phone'] = 'Phone number is required';
      missingFields.add('Phone Number');
    }
    if (_reraController.text.trim().isEmpty) {
      newErrors['rera'] = 'RERA number is required';
      missingFields.add('RERA Number');
    }
    if (_addressController.text.trim().isEmpty) {
      newErrors['address'] = 'Address is required';
      missingFields.add('Address');
    }

    if (newErrors.isNotEmpty) {
      setState(() => _errors
        ..clear()
        ..addAll(newErrors));
      final errorMessage = missingFields.length == 1
          ? 'Please fill in ${missingFields[0]}'
          : 'Please fill in: ${missingFields.join(', ')}';
      _showSnackBar(errorMessage);
      return;
    }

    setState(() {
      _errors.clear();
      _isSaving = true;
    });
    
    try {
      // Guard: if email/password weren't passed via route args, something went wrong
      if (_email == null || _password == null) {
        _showSnackBar('Session expired. Please go back and try again.');
        setState(() => _isSaving = false);
        return;
      }

      // New user registration - create user with complete profile
      final authApi = AuthApiService();
      final response = await authApi.signUpComplete(
        email: _email!,
        password: _password!,
        fullName: _fullNameController.text.trim(),
        phone: _phoneController.text.trim(),
        rera: _reraController.text.trim(),
        secondaryPhone: _secondaryPhoneController.text.trim(),
        address: _addressController.text.trim(),
        website: _websiteController.text.trim(),
        avatarUrl: _avatarUrl,
      );

      // Save token
      final secureStorage = SecureStorageService();
      await secureStorage.writeToken(response.token);

      // Load profile
      await ref.read(userProfileProvider.notifier).loadProfile();

      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
          context, '/navigation', (route) => false);
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(e.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required String fieldKey,
    String? hintText,
    IconData? prefixIcon,
    TextInputType keyboardType = TextInputType.text,
    bool readOnly = false,
  }) {
    final error = _errors[fieldKey];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.dark)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          readOnly: readOnly,
          onChanged: (_) {
            if (_errors.containsKey(fieldKey)) {
              setState(() => _errors.remove(fieldKey));
            }
          },
          style: GoogleFonts.inter(fontSize: 15, color: AppColors.dark),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: GoogleFonts.inter(
                fontSize: 14, color: AppColors.darkSecondary),
            filled: true,
            fillColor: readOnly
                ? const Color(0xFFF0F0F0)
                : const Color(0xFFF9F9F9),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, color: AppColors.darkSecondary, size: 20)
                : null,
            errorText: error,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: error != null
                  ? const BorderSide(color: Colors.red, width: 1)
                  : BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.dark),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Complete Your Profile",
          style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.dark),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Avatar picker ──────────────────────────────
                    Center(
                      child: Column(
                        children: [
                          AvatarPicker(
                            currentUrl: _avatarUrl,
                            radius: 45,
                            onUploaded: (url) {
                              setState(() {
                                _avatarUrl = url;
                                _errors.remove('avatar');
                              });
                            },
                          ),
                          const SizedBox(height: 6),
                          Text(
                            "Tap to upload photo (optional)",
                            style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppColors.darkSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Divider(color: Color(0xFFEEEEEE)),
                    const SizedBox(height: 20),

                    Text(
                      "PERSONAL INFORMATION",
                      style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryBlue,
                          letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 20),

                    _buildTextField(
                      label: "Full Name",
                      controller: _fullNameController,
                      fieldKey: 'fullName',
                      hintText: "Rajesh Kumar",
                      prefixIcon: Icons.person_outline,
                    ),
                    _buildTextField(
                      label: "Email Address",
                      controller: _emailController,
                      fieldKey: 'email',
                      prefixIcon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      readOnly: true,
                    ),
                    _buildTextField(
                      label: "Phone Number",
                      controller: _phoneController,
                      fieldKey: 'phone',
                      hintText: "+91 - 9876543210",
                      prefixIcon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                    ),
                    _buildTextField(
                      label: "RERA Number",
                      controller: _reraController,
                      fieldKey: 'rera',
                      hintText: "764636328",
                    ),
                    _buildTextField(
                      label: "Secondary Phone Number (optional)",
                      controller: _secondaryPhoneController,
                      fieldKey: 'secondaryPhone',
                      hintText: "+91 - 9876543210",
                      prefixIcon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                    ),
                    _buildTextField(
                      label: "Address",
                      controller: _addressController,
                      fieldKey: 'address',
                      hintText: "123 Main St, New York, NY 10001",
                      prefixIcon: Icons.location_on_outlined,
                    ),
                    _buildTextField(
                      label: "Website (optional)",
                      controller: _websiteController,
                      fieldKey: 'website',
                      hintText: "www.webinix.in",
                      prefixIcon: Icons.language_outlined,
                      keyboardType: TextInputType.url,
                    ),
                  ],
                ),
              ),
            ),

            // ── Sticky bottom button ───────────────────────────────
            Container(
              padding: const EdgeInsets.all(24.0),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _onCompleteRegistration,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2.5),
                        )
                      : Text(
                          "Complete Registration",
                          style: GoogleFonts.inter(
                              fontSize: 16,
                              color: Colors.white,
                              fontWeight: FontWeight.w600),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
