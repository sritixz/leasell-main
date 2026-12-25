import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../utils/app_colors.dart';

class UploadHistoryScreen extends StatefulWidget {
  const UploadHistoryScreen({super.key});

  @override
  State<UploadHistoryScreen> createState() => _UploadHistoryScreenState();
}

class _UploadHistoryScreenState extends State<UploadHistoryScreen> {
  TextEditingController searchController = TextEditingController();

  /// ============================
  /// MASTER LIST OF UPLOAD HISTORY
  /// ============================
  List<Map<String, dynamic>> uploadList = [
    {
      "title": "WhatsApp Upload",
      "date": "28 Oct 2025, 10:30 AM",
      "status": "Completed",
      "statusColor": Colors.green,
      "icon": Icons.check_circle,
      "messages": "1247 messages",
      "listings": "89 listings parsed",
    },
    {
      "title": "Manual Entry",
      "date": "27 Oct 2025, 03:15 PM",
      "status": "Completed",
      "statusColor": Colors.green,
      "icon": Icons.check_circle,
      "messages": "1 listings parsed",
      "listings": "",
    },
    {
      "title": "WhatsApp Upload",
      "date": "25 Oct 2025, 11:00 AM",
      "status": "Partial",
      "statusColor": Colors.orange,
      "icon": Icons.warning_amber_rounded,
      "messages": "456 messages",
      "listings": "32 listings parsed",
    },
  ];

  /// FILTERED LIST
  List<Map<String, dynamic>> filteredList = [];

  @override
  void initState() {
    super.initState();
    filteredList = uploadList; // default list
  }

  /// SEARCH FUNCTION
  void filterSearch(String query) {
    List<Map<String, dynamic>> results = [];

    if (query.isEmpty) {
      results = uploadList;
    } else {
      results = uploadList.where((item) {
        return item["title"].toLowerCase().contains(query.toLowerCase()) ||
            item["messages"].toLowerCase().contains(query.toLowerCase()) ||
            item["listings"].toLowerCase().contains(query.toLowerCase()) ||
            item["status"].toLowerCase().contains(query.toLowerCase()) ||
            item["date"].toLowerCase().contains(query.toLowerCase());
      }).toList();
    }

    setState(() {
      filteredList = results;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        titleSpacing: 0,
        title: Text(
          "Upload History",
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.dark,
          ),
        ),
      ),

      /// MAIN BODY WITH PROPER SCROLLVIEW
      body: SafeArea(
        child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            /// Title
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Text(
                "Upload History",
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: AppColors.dark,
                ),
              ),
            ),

            const SizedBox(height: 10),

            /// Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                height: 42,
                child: TextField(
                  controller: searchController,
                  onChanged: filterSearch,
                  decoration: InputDecoration(
                    hintText: "Search...",
                    hintStyle: GoogleFonts.poppins(fontSize: 14),
                    prefixIcon: const Icon(Icons.search, size: 22),
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    filled: true,
                    fillColor: const Color(0xfff3f4f6),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 15),

            /// Upload History Cards (Dynamic)
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredList.length,
              itemBuilder: (context, index) {
                final item = filteredList[index];

                return UploadCard(
                  title: item["title"],
                  date: item["date"],
                  status: item["status"],
                  statusColor: item["statusColor"],
                  icon: item["icon"],
                  messages: item["messages"],
                  listings: item["listings"],
                );
              },
            ),

            const SizedBox(height: 30),
          ],
        ),
        ),
      ),

      /// Bottom Navigation Bar
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        type: BottomNavigationBarType.fixed,
        elevation: 5,
        selectedItemColor: AppColors.primaryBlue,
        unselectedItemColor: AppColors.dark,
        showUnselectedLabels: true,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: "Home"),
          BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: "My Listing"),
          BottomNavigationBarItem(icon: Icon(Icons.assignment), label: "Leads"),
          BottomNavigationBarItem(icon: Icon(Icons.favorite_border), label: "Matches"),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: "Profile"),
        ],
      ),
    );
  }
}

// ====================== UPLOAD CARD WIDGET ========================

class UploadCard extends StatelessWidget {
  final String title;
  final String date;
  final String status;
  final Color statusColor;
  final IconData icon;
  final String messages;
  final String listings;

  const UploadCard({
    super.key,
    required this.title,
    required this.date,
    required this.status,
    required this.statusColor,
    required this.icon,
    required this.messages,
    required this.listings,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: Colors.white,
        border: Border.all(color: const Color(0xffe5e7eb)),
        boxShadow: [
          BoxShadow(
            color: AppColors.dark.withOpacity(0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          )
        ],
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            date,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.darkSecondary,
            ),
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              Icon(icon, color: statusColor, size: 18),
              const SizedBox(width: 6),
              Text(
                "Status: $status",
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: statusColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          Text(
            messages,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.dark,
            ),
          ),

          listings.isEmpty
              ? const SizedBox()
              : Text(
            listings,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.dark,
            ),
          ),
        ],
      ),
    );
  }
}
