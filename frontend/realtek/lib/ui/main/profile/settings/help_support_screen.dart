import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../utils/app_colors.dart';

class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  final List<bool> faqOpen = [false, false, false, false, false];

  final List<String> faqQuestions = const [
    "How to upload WhatsApp chats?",
    "How does matching work?",
    "What is confidence score?",
    "How to edit my listings?",
    "How to contact matched users?",
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _buildAppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle("Frequently Asked Questions"),
              const SizedBox(height: 12),

              ...List.generate(
                faqQuestions.length,
                    (index) => _FaqTile(
                  question: faqQuestions[index],
                  isOpen: faqOpen[index],
                  onToggle: (value) => setState(() => faqOpen[index] = value),
                ),
              ),

              const SizedBox(height: 28),
              _sectionTitle("Video Tutorials"),
              const SizedBox(height: 14),

              const _VideoTile(
                title: "Getting Started Guide",
                duration: "3:45",
              ),
              const SizedBox(height: 12),
              const _VideoTile(
                title: "How to Upload Data",
                duration: "2:30",
              ),

              const SizedBox(height: 28),
              _sectionTitle("Contact Support"),
              const SizedBox(height: 16),

              const _ContactTile(
                icon: Icons.email_outlined,
                iconColor: AppColors.primaryBlue,
                title: "Email Support",
                subtitle: "support@leasell.com",
              ),
              SizedBox(height: 12),
              const _ContactTile(
                icon: Icons.chat_bubble_outline,
                iconColor: Colors.green,
                title: "Chat with Us",
                subtitle: "Available 9 AM - 6 PM",
              ),
              SizedBox(height: 12),
              const _ContactTile(
                icon: Icons.call_outlined,
                iconColor: Colors.red,
                title: "Call Support",
                subtitle: "+91-80-12345678",
              ),
            ],
          ),
        ),
      ),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      elevation: 0.3,
      backgroundColor: Colors.white,
      centerTitle: true,
      title: Text(
        "Help & Support",
        style: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.dark,
      ),
    );
  }
}

//
// ----------------- COMPONENTS -----------------
//

class _FaqTile extends StatelessWidget {
  final String question;
  final bool isOpen;
  final ValueChanged<bool> onToggle;

  const _FaqTile({
    required this.question,
    required this.isOpen,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: _boxBorder(),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        title: Text(
          question,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.dark,
          ),
        ),
        onExpansionChanged: onToggle,
        children: [
          Text(
            "Lorem ipsum dolor sit amet, consectetur adipiscing elit. Quisque.",
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.darkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoTile extends StatelessWidget {
  final String title;
  final String duration;

  const _VideoTile({required this.title, required this.duration});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _boxBorder(),
      child: Row(
        children: [
          _playBox(),
          const SizedBox(width: 14),
          Expanded(child: _videoDetails()),
          const Icon(Icons.arrow_forward_ios, size: 16),
        ],
      ),
    );
  }

  Widget _playBox() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F0FF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.play_arrow,
        size: 26,
        color: AppColors.primaryBlue,
      ),
    );
  }

  Widget _videoDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.video_collection_outlined, size: 15),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.dark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          "Duration: $duration",
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: AppColors.darkSecondary,
          ),
        ),
      ],
    );
  }
}

class _ContactTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color iconColor;

  const _ContactTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 70,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: _boxBorder(),
      child: Row(
        children: [
          Icon(icon, size: 24, color: iconColor),
          const SizedBox(width: 18),
          _contactInfo(),
        ],
      ),
    );
  }

  Widget _contactInfo() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.dark,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: AppColors.darkSecondary,
          ),
        ),
      ],
    );
  }
}

//
// ---------- SHARED BOX STYLE ----------
//
BoxDecoration _boxBorder() {
  return BoxDecoration(
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: const Color(0xFFE5E5E5)),
  );
}
