import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../data/providers/user_profile_provider.dart';
import '../../../data/providers/home_stats_provider.dart';
import '../../../data/providers/sponsored_listings_provider.dart';
import '../../../data/secure_storage_service.dart';
import '../../../utils/app_colors.dart';
import '../../widgets/avatar_picker.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: profileAsync.when(
          loading: () =>
              const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    'Failed to load profile',
                    style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.red),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    e.toString(),
                    style: GoogleFonts.poppins(
                        fontSize: 13, color: Colors.grey.shade600),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () =>
                        ref.read(userProfileProvider.notifier).loadProfile(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (profile) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 16),

                /// PROFILE HEADER
                _ProfileHeader(profile: profile),

                const SizedBox(height: 20),

                /// PERSONAL INFO
                const _SectionTitle("PERSONAL INFORMATION"),
                _InfoCard(profile: profile),

                const SizedBox(height: 16),

                /// SETTINGS
                const _SectionTitle("SETTINGS"),
                const _SettingsCard(),

                const SizedBox(height: 20),

                /// LOGOUT
                TextButton.icon(
                  onPressed: () async {
                    ref.read(userProfileProvider.notifier).clear();
                    ref.read(homeStatsProvider.notifier).clear();
                    // Do NOT invalidate recommendedListingsProvider here —
                    // invalidating before the token is deleted causes an
                    // immediate rebuild with no token → empty state that
                    // persists into the next login session.
                    ref.invalidate(sponsoredListingsProvider);
                    await SecureStorageService().deleteToken();
                    if (context.mounted) {
                      Navigator.pushNamedAndRemoveUntil(
                          context, '/signIn', (route) => false);
                    }
                  },
                  icon: const Icon(Icons.logout, color: Colors.red),
                  label: Text(
                    "Log Out",
                    style: GoogleFonts.poppins(
                        color: Colors.red, fontSize: 15),
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

//
// ──────────────────────────────── COMPONENTS ────────────────────────────────
//

class _ProfileHeader extends ConsumerWidget {
  final UserProfile profile;
  const _ProfileHeader({required this.profile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        AvatarPicker(
          currentUrl:
              profile.avatarUrl.isNotEmpty ? profile.avatarUrl : null,
          radius: 45,
          onUploaded: (_) =>
              ref.read(userProfileProvider.notifier).loadProfile(),
        ),
        const SizedBox(height: 10),
        Text(
          profile.fullName.isNotEmpty ? profile.fullName : "Your Name",
          style:
              GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        Text(
          profile.email.isNotEmpty ? profile.email : '',
          style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => Navigator.pushNamed(context, '/editProfile'),
          style: OutlinedButton.styleFrom(
            padding:
                const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
          ),
          child: Text(
            "Edit Profile",
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.primaryBlue,
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 12),
        child: Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryBlue,
          ),
        ),
      ),
    );
  }
}

//
// ─────────────────────────────── PERSONAL INFO CARD ─────────────────────────
//

class _InfoCard extends StatelessWidget {
  final UserProfile profile;
  const _InfoCard({required this.profile});

  @override
  Widget build(BuildContext context) {
    return _CardContainer(
      child: Column(
        children: [
          _InfoField(
            icon: Icons.person_outline,
            label: "Full Name",
            value: profile.fullName.isNotEmpty ? profile.fullName : '—',
          ),
          const SizedBox(height: 12),
          _InfoField(
            icon: Icons.email_outlined,
            label: "Email Address",
            value: profile.email.isNotEmpty ? profile.email : '—',
          ),
          const SizedBox(height: 12),
          _InfoField(
            icon: Icons.phone_outlined,
            label: "Phone Number",
            value: profile.phone.isNotEmpty ? profile.phone : '—',
          ),
          if (profile.rera.isNotEmpty) ...[
            const SizedBox(height: 12),
            _InfoField(
              icon: Icons.badge_outlined,
              label: "RERA Number",
              value: profile.rera,
            ),
          ],
          if (profile.address.isNotEmpty) ...[
            const SizedBox(height: 12),
            _InfoField(
              icon: Icons.location_on_outlined,
              label: "Address",
              value: profile.address,
            ),
          ],
          if (profile.website.isNotEmpty) ...[
            const SizedBox(height: 12),
            _InfoField(
              icon: Icons.language_outlined,
              label: "Website",
              value: profile.website,
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoField extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoField({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: Colors.grey),
              const SizedBox(width: 10),
              Expanded(
                child: Text(value,
                    style: GoogleFonts.poppins(fontSize: 14)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}


//
// ─────────────────────────────── SETTINGS CARD ─────────────────────────────
//

class _SettingsCard extends StatelessWidget {
  const _SettingsCard();

  @override
  Widget build(BuildContext context) {
    return _CardContainer(
      padding: EdgeInsets.zero,
      child: Column(
        children: const [
          _SettingItem(Icons.share, "Share App", null),
          _SettingItem(
              Icons.settings_outlined, "Settings", "/settingsScreen"),
          _SettingItem(Icons.help_outline, "Help & Support", '/helpSupport'),
          _SettingItem(
            Icons.notifications_outlined,
            "Notification Preferences",
            null,
          ),
        ],
      ),
    );
  }
}

class _SettingItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? routeName;

  const _SettingItem(this.icon, this.title, this.routeName);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (routeName != null) Navigator.pushNamed(context, routeName!);
      },
      child: Column(
        children: [
          ListTile(
            leading: Icon(icon, color: AppColors.dark),
            title: Text(title, style: GoogleFonts.poppins(fontSize: 14)),
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Colors.grey,
            ),
          ),
          Container(height: 1, color: Colors.grey.shade200),
        ],
      ),
    );
  }
}

//
// ─────────────────────────────── REUSABLE CARD CONTAINER ───────────────────
//

class _CardContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const _CardContainer({
    required this.child,
    this.padding = const EdgeInsets.all(12),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            blurRadius: 4,
            color: Colors.grey.shade200,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}
