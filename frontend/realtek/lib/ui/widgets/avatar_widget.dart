import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// A circular avatar widget that displays initials extracted from a contact name
class AvatarWidget extends StatelessWidget {
  final String contactName;
  final double size;
  final Color? backgroundColor;
  final Color? textColor;

  const AvatarWidget({
    super.key,
    required this.contactName,
    this.size = 40,
    this.backgroundColor,
    this.textColor,
  });

  /// Extract up to 2 initials from the contact name
  /// - Single word: returns first character (e.g., "Alice" → "A")
  /// - Multiple words: returns first character of first and second words (e.g., "John Doe" → "JD")
  String _extractInitials(String name) {
    if (name.isEmpty) return '';
    
    // Split by whitespace and filter out empty strings
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    
    if (words.isEmpty) return '';
    
    if (words.length == 1) {
      // Single word: return first character
      return words[0][0].toUpperCase();
    } else {
      // Multiple words: return first character of first and second words
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    final initials = _extractInitials(contactName);
    final bgColor = backgroundColor ?? const Color(0xFF1F6DB2); // AppColors.primaryBlue
    final txtColor = textColor ?? Colors.white;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bgColor,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: GoogleFonts.inter(
          fontSize: size * 0.4, // Scale font size with avatar size
          fontWeight: FontWeight.w600,
          color: txtColor,
        ),
      ),
    );
  }
}
