import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../utils/app_colors.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Toggle state variables
  bool push = true;
  bool whatsapp = true;
  bool email = false;
  bool sms = false;
  bool matchAlerts = true;
  bool listingUpdates = true;
  bool systemAnnouncements = true;

  bool showProfile = true;
  bool locationTracking = true;
  bool activityStatus = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          "Settings",
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0.3,
      ),

      body: SafeArea(
        child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // NOTIFICATIONS SECTION
            sectionTitle("Notifications"),
            toggleTile("Push Notifications", push, (v) => setState(() => push = v)),
            toggleTile("WhatsApp Notifications", whatsapp, (v) => setState(() => whatsapp = v)),
            toggleTile("Email Notifications", email, (v) => setState(() => email = v)),
            toggleTile("SMS Notifications", sms, (v) => setState(() => sms = v)),
            const Divider(height: 30),
            toggleTile("Match Alerts", matchAlerts, (v) => setState(() => matchAlerts = v)),
            toggleTile("Listing Updates", listingUpdates, (v) => setState(() => listingUpdates = v)),
            toggleTile("System Announcements", systemAnnouncements, (v) => setState(() => systemAnnouncements = v)),

            const SizedBox(height: 20),

            // PRIVACY SECTION
            sectionTitle("Privacy"),
            toggleTile("Show Profile to Matches", showProfile, (v) => setState(() => showProfile = v)),
            toggleTile("Location Tracking", locationTracking, (v) => setState(() => locationTracking = v)),
            toggleTile("Activity Status", activityStatus, (v) => setState(() => activityStatus = v)),

            const SizedBox(height: 20),

            // DATA & STORAGE
            sectionTitle("Data & Storage"),
            Text(
              "Storage Used",
              style: GoogleFonts.poppins(fontSize: 14),
            ),
            const SizedBox(height: 6),

            // STORAGE BAR
            buildStorageBar(),

            const SizedBox(height: 10),

            // CLEAR CACHE BUTTON
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.darkSecondary.withOpacity(0.03)),
              ),
              alignment: Alignment.center,
              child: Text(
                "Clear Cache",
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

            const SizedBox(height: 25),

            // ACCOUNT SECTION
            sectionTitle("Account"),
            settingsNavTile("Subscription Plan"),
            settingsNavTile("Delete Account", isRed: true),

            const SizedBox(height: 20),

            // ABOUT SECTION
            sectionTitle("About"),
            settingsNavTile("Terms of Service"),
            settingsNavTile("Privacy Policy"),

            const SizedBox(height: 10),
            Text(
              "App Version: 1.0.0",
              style: GoogleFonts.poppins(fontSize: 13, color: AppColors.darkSecondary),
            ),

            const SizedBox(height: 20),
          ],
        ),
        ),
      ),
    );
  }

  // SECTION TITLE WIDGET
  Widget sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 10),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // TOGGLE ROW
  Widget toggleTile(String title, bool value, Function(bool) onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(fontSize: 14),
          ),
          Transform.scale(
            scale: 0.75,
            child: Switch(
              value: value,
              onChanged: onChanged,
              activeColor: Colors.white,
              activeTrackColor: AppColors.dark,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: AppColors.darkSecondary.withOpacity(0.3),
            ),
          ),
        ],
      ),
    );
  }

  // STORAGE PROGRESS BAR
  Widget buildStorageBar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            Container(
              height: 6,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.darkSecondary.withOpacity(0.3),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            Container(
              height: 6,
              width: MediaQuery.of(context).size.width * 0.43,
              decoration: BoxDecoration(
                color: AppColors.dark,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          "45 MB / 100 MB",
          style: GoogleFonts.poppins(fontSize: 12, color: AppColors.darkSecondary),
        ),
      ],
    );
  }

  // NAVIGATION TILE
  Widget settingsNavTile(String title, {bool isRed = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.darkSecondary.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: isRed ? Colors.red : AppColors.dark,
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded, size: 16),
        ],
      ),
    );
  }
}
