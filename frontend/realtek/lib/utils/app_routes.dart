import 'package:flutter/material.dart';
import 'package:realtek/ui/auth/sign_up_screen.dart';
import 'package:realtek/ui/location_detection_screen.dart';
import 'package:realtek/ui/main/home/notification_screen.dart';
import 'package:realtek/ui/main/home/search/edit_listing_screen.dart';
import 'package:realtek/ui/main/home/search/property_detail_screen.dart';
import 'package:realtek/ui/main/home/search/search_result_screen.dart';
import 'package:realtek/ui/main/home/search/search_screen.dart';
import 'package:realtek/ui/main/myListings/addListing/guided_form_entry_screen.dart';
import 'package:realtek/ui/main/myListings/addListing/manual_entry_screen.dart';
import 'package:realtek/ui/main/profile/edit_profile_screen.dart';
import 'package:realtek/ui/main/home/pricing_screen.dart';
import 'package:realtek/ui/main/profile/settings/help_support_screen.dart';
import 'package:realtek/ui/main/profile/settings/settings_screen.dart';
import 'package:realtek/ui/main/profile/settings/upload_history_screen.dart';
import 'package:realtek/ui/onboarding_screen.dart';
import 'package:realtek/ui/splash_screen.dart';

import '../models/listing_model.dart';
import '../ui/auth/sign_in_screen.dart';
import '../ui/auth/register_screen.dart';
import '../ui/main/navigation_screen.dart';
import '../ui/main/myListings/my_listing_screen.dart';
import '../ui/main/leads/leads_screen.dart';

class AppRoutes {
  static const String splash = '/';
  static const String onboardScreen = '/onboardScreen';
  static const String locationDetection = '/locationDetection';
  static const String signIn = '/signIn';
  static const String signUp = '/signUp';
  static const String navigation = '/navigation';
  static const String searchScreen = '/searchScreen';
  static const String searchResult = '/searchResult';
  static const String propertyDetail = '/propertyDetail';
  static const String editListing = '/editListing';
  static const String editProfile = '/editProfile';
  static const String settingsScreen = '/settingsScreen';
  static const String helpSupport = '/helpSupport';
  static const String notification = '/notification';
  static const String uploadHistory = '/uploadHistory';
  static const String guidedForm = '/guidedForm';
  static const String manualEntry = '/manualEntry';
  static const String register = '/register';
  static const String pricing = '/pricing';
  static const String myListings = '/myListings';
  static const String leads = '/leads';

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case splash:
        return MaterialPageRoute(builder: (_) => const LeaseSellSplashScreen());
      case locationDetection:
        final fromHome = settings.arguments as bool? ?? false;
        return MaterialPageRoute(
          builder: (_) => LocationDetectionScreen(fromHome: fromHome),
        );
      case onboardScreen:
        return MaterialPageRoute(builder: (_) => const OnboardingScreen());
      case signIn:
        return MaterialPageRoute(builder: (_) => const SignInScreen());
      case signUp:
        return MaterialPageRoute(
          builder: (_) => const SignUpScreen(),
        );
      case navigation:
        final args = settings.arguments;
        int initialIndex = 0;
        String? successMessage;
        
        if (args is String) {
          successMessage = args;
        } else if (args is Map<String, dynamic>) {
          initialIndex = args['initialIndex'] as int? ?? 0;
          successMessage = args['successMessage'] as String?;
        }
        
        return MaterialPageRoute(
          builder: (_) => NavigationScreen(
            successMessage: successMessage,
            initialIndex: initialIndex,
          ),
        );
      case searchScreen:
        return MaterialPageRoute(builder: (_) => const SearchScreen());
      case searchResult:
        final args = settings.arguments as Map<String, dynamic>?;
        return MaterialPageRoute(
          builder: (_) => SearchResultScreen(
            initialQuery: args?['query'] as String?,
            nlMode: args?['nl'] as bool? ?? false,
          ),
        );
      case propertyDetail:
        final listing = settings.arguments as ListingModel?;
        return MaterialPageRoute(
          builder: (_) => PropertyDetailScreen(listing: listing),
        );
      case editListing:
        final listing = settings.arguments as ListingModel?;
        return MaterialPageRoute(
          builder: (_) => EditListingScreen(listing: listing),
        );
      case editProfile:
        return MaterialPageRoute(builder: (_) => const EditProfileScreen());
      case settingsScreen:
        return MaterialPageRoute(builder: (_) => const SettingsScreen());
      case helpSupport:
        return MaterialPageRoute(builder: (_) => const HelpSupportScreen());
      case notification:
        return MaterialPageRoute(builder: (_) => const NotificationScreen());
      case uploadHistory:
        return MaterialPageRoute(builder: (_) => const UploadHistoryScreen());
      case guidedForm:
        return MaterialPageRoute(builder: (_) => const GuidedFormStep1());
      case manualEntry:
        return MaterialPageRoute(builder: (_) => const ManualEntryScreen());
      case register:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const RegisterScreen(),
        );
      case pricing:
        return MaterialPageRoute(builder: (_) => const PricingScreen());
      case myListings:
        return MaterialPageRoute(builder: (_) => const MyListingScreen());
      case leads:
        return MaterialPageRoute(builder: (_) => const LeadsScreen());
      default:
        return MaterialPageRoute(
          builder: (_) =>
              const Scaffold(body: Center(child: Text('Route not found'))),
        );
    }
  }
}
