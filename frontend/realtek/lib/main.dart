import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:realtek/ui/splash_screen.dart';
import 'package:realtek/utils/app_routes.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'dart:async';
import 'ui/main/myListings/whatsapp_import_options_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatefulWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late StreamSubscription _intentDataStreamSubscription;
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  List<SharedMediaFile>? _pendingSharedFiles;
  bool _isNavigationReady = false;

  @override
  void initState() {
    super.initState();
    
    // Listen for shared files when app is already running
    _intentDataStreamSubscription = ReceiveSharingIntent.instance.getMediaStream()
        .listen((List<SharedMediaFile> value) {
      print('📥 Received shared files while app running: ${value.length}');
      _handleSharedFiles(value);
    }, onError: (err) {
      print("❌ Error receiving shared files: $err");
    });

    // Check for shared files when app is launched
    ReceiveSharingIntent.instance.getInitialMedia().then((List<SharedMediaFile> value) {
      if (value.isNotEmpty) {
        print('📥 Received initial shared files: ${value.length}');
        // Store pending files and wait for navigation to be ready
        _pendingSharedFiles = value;
        
        // Try to handle after a delay
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (_pendingSharedFiles != null) {
            _handleSharedFiles(_pendingSharedFiles!);
            _pendingSharedFiles = null;
          }
        });
      }
    });
    
    // Mark navigation as ready after a delay
    Future.delayed(const Duration(milliseconds: 1000), () {
      if (mounted) {
        setState(() {
          _isNavigationReady = true;
        });
      }
    });
  }

  void _handleSharedFiles(List<SharedMediaFile> files) {
    if (files.isEmpty) {
      print('⚠️  No files to handle');
      return;
    }
    
    print('📥 Handling shared files: ${files.length}');
    files.forEach((file) {
      print('   - ${file.path}');
    });
    
    // Look for zip files
    final zipFile = files.firstWhere(
      (file) => file.path.toLowerCase().endsWith('.zip'),
      orElse: () => SharedMediaFile(
        path: '',
        thumbnail: null,
        duration: null,
        type: SharedMediaType.file,
      ),
    );
    
    if (zipFile.path.isEmpty) {
      print('⚠️  No zip file found in shared files');
      return;
    }
    
    print('📦 Found zip file: ${zipFile.path}');
    
    // Wait for navigation to be ready
    void attemptNavigation() {
      final context = navigatorKey.currentContext;
      if (context != null && mounted) {
        print('🚀 Navigating to WhatsApp import screen');
        
        // Use Navigator.of(context) to ensure proper navigation
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => WhatsAppImportOptionsScreen(filePath: zipFile.path),
          ),
        ).then((result) {
          print('🔙 Returned from WhatsApp import screen: $result');
          // Clear the shared files after handling
          ReceiveSharingIntent.instance.reset();
        });
      } else {
        print('⚠️  Navigation context not available, retrying...');
        // Retry after a short delay
        Future.delayed(const Duration(milliseconds: 500), attemptNavigation);
      }
    }
    
    // Start attempting navigation
    if (_isNavigationReady) {
      attemptNavigation();
    } else {
      // Wait for navigation to be ready
      Future.delayed(const Duration(milliseconds: 500), attemptNavigation);
    }
  }

  @override
  void dispose() {
    _intentDataStreamSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      onGenerateRoute: AppRoutes.onGenerateRoute,
      initialRoute: AppRoutes.splash,
      title: 'Realtek',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const LeaseSellSplashScreen(),
    );
  }
}
