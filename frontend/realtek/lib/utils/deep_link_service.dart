import 'package:url_launcher/url_launcher.dart';

/// Service for launching native device apps via deep links
/// Handles phone calls, WhatsApp, email, and SMS
class DeepLinkService {
  /// Launch the native phone dialer with the given phone number
  /// Uses tel: URI scheme
  static Future<bool> launchPhone(String phoneNumber) async {
    if (phoneNumber.isEmpty) return false;
    
    try {
      final uri = Uri.parse('tel:$phoneNumber');
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri);
      }
      return false;
    } catch (e) {
      print('Error launching phone: $e');
      return false;
    }
  }

  /// Normalise a phone number for WhatsApp (wa.me requires full international format).
  /// Strips all non-digit characters, then prepends '91' (India) when the
  /// number is 10 digits long and doesn't already carry a country code.
  static String _withCountryCode(String phoneNumber) {
    final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return digits;
    // Already has country code: starts with 91 and is 12 digits, or starts
    // with + and is longer than 10 digits.
    if (digits.length == 12 && digits.startsWith('91')) return digits;
    if (digits.length > 10) return digits; // some other country code present
    // Plain 10-digit Indian mobile number — prepend 91.
    return '91$digits';
  }

  /// Launch WhatsApp chat with the given phone number.
  /// Uses https://wa.me/ URL format with full international number (+91 for India).
  static Future<bool> launchWhatsApp(String phoneNumber) async {
    if (phoneNumber.isEmpty) return false;

    try {
      final e164 = _withCountryCode(phoneNumber);
      if (e164.isEmpty) return false;

      final uri = Uri.parse('https://wa.me/$e164');
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return false;
    } catch (e) {
      print('Error launching WhatsApp: $e');
      return false;
    }
  }

  /// Launch WhatsApp chat with the given phone number and a pre-filled message.
  /// Automatically prepends +91 country code for 10-digit Indian numbers.
  static Future<bool> launchWhatsAppWithMessage(
      String phoneNumber, String message) async {
    if (phoneNumber.isEmpty) return false;

    try {
      final e164 = _withCountryCode(phoneNumber);
      if (e164.isEmpty) return false;

      final encodedMessage = Uri.encodeComponent(message);
      final uri = Uri.parse('https://wa.me/$e164?text=$encodedMessage');
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return false;
    } catch (e) {
      print('Error launching WhatsApp with message: $e');
      return false;
    }
  }

  /// Launch the native email client with the given email address
  /// Uses mailto: URI scheme
  static Future<bool> launchEmail(String email) async {
    if (email.isEmpty) return false;
    
    try {
      final uri = Uri.parse('mailto:$email');
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri);
      }
      return false;
    } catch (e) {
      print('Error launching email: $e');
      return false;
    }
  }

  /// Launch the native SMS app with the given phone number
  /// Uses sms: URI scheme
  static Future<bool> launchSMS(String phoneNumber) async {
    if (phoneNumber.isEmpty) return false;
    
    try {
      final uri = Uri.parse('sms:$phoneNumber');
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri);
      }
      return false;
    } catch (e) {
      print('Error launching SMS: $e');
      return false;
    }
  }
}
