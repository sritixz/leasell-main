import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../utils/app_colors.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  List<Map<String, dynamic>> notifications = [
    {
      "title": "New Match Found!",
      "subtitle": "92% match for your 3BHK Villa requirement in Whitefield",
      "time": "2h",
      "button": "View Match",
      "icon": Icons.track_changes_rounded,
      "read": false,
      "section": "Today",
    },
    {
      "title": "Processing Complete",
      "subtitle": "Your WhatsApp upload has been processed. 89 listings created.",
      "time": "5h",
      "button": "View Listings",
      "icon": Icons.verified_rounded,
      "read": false,
      "section": "Today",
    },
    {
      "title": "New Contact",
      "subtitle": "Someone viewed your 2BHK listing in Indiranagar",
      "time": "1d",
      "button": "View Listing",
      "icon": Icons.call_outlined,
      "read": true,
      "section": "Yesterday",
    },
    {
      "title": "Match Reminder",
      "subtitle": "You have 3 unviewed matches",
      "time": "1d",
      "button": "View Matches",
      "icon": Icons.track_changes_rounded,
      "read": true,
      "section": "Yesterday",
    },
    {
      "title": "Account Verified",
      "subtitle": "Your RERA number has been verified by admin",
      "time": "3d",
      "button": null,
      "icon": Icons.verified_rounded,
      "read": true,
      "section": "Older",
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          "Notifications (3)",
          style: GoogleFonts.poppins(
              fontSize: 18, fontWeight: FontWeight.w600, color: Colors.black),
        ),
        centerTitle: false,
        actions: [
          TextButton(
            onPressed: () {},
            child: Text(
              "Mark all read",
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: AppColors.primaryBlue,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
        elevation: 0,
        backgroundColor: Colors.white,
      ),

      body: SafeArea(
        child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          buildSection("Today"),
          buildSection("Yesterday"),
          buildSection("Older"),
        ],
        ),
      ),
    );
  }

  Widget buildSection(String section) {
    final items =
    notifications.where((n) => n["section"] == section).toList();

    if (items.isEmpty) return const SizedBox();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          section,
          style: GoogleFonts.poppins(
              fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black87),
        ),
        const SizedBox(height: 10),

        ...items.map((n) => buildNotificationCard(n)),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget buildNotificationCard(Map<String, dynamic> data) {
    bool read = data["read"];

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: read ? Colors.white : AppColors.primaryBlue.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: read ? Colors.grey.shade300 : Colors.transparent,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title + time
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                data["icon"],
                size: 22,
                color: read ? AppColors.primaryBlue : Colors.red,
              ),
              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  data["title"],
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                ),
              ),

              Text(
                data["time"],
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          Text(
            data["subtitle"],
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey[700],
              height: 1.3,
            ),
          ),

          if (data["button"] != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: 150,
              height: 38,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Colors.grey),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  elevation: 0,
                ),
                onPressed: () {},
                child: Text(
                  data["button"],
                  style: GoogleFonts.poppins(
                      color: Colors.black,
                      fontSize: 13,
                      fontWeight: FontWeight.w500),
                ),
              ),
            )
          ]
        ],
      ),
    );
  }
}
