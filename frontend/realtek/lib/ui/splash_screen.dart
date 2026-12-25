import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:convert';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import '../data/providers/location_provider.dart';
import '../data/secure_storage_service.dart';

/// ------------------------- CONSTANTS -------------------------
const _logoAnimDuration = Duration(milliseconds: 900);
const _textAnimDuration = Duration(milliseconds: 900);
const _splashDelay = Duration(seconds: 4);

class LeaseSellSplashScreen extends ConsumerStatefulWidget {
  const LeaseSellSplashScreen({super.key});

  @override
  ConsumerState<LeaseSellSplashScreen> createState() =>
      _LeaseSellSplashScreenState();
}

class _LeaseSellSplashScreenState extends ConsumerState<LeaseSellSplashScreen>
    with TickerProviderStateMixin {

  late final AnimationController _logoController;
  late final AnimationController _textController;

  @override
  void initState() {
    super.initState();

    _logoController = AnimationController(
      vsync: this,
      duration: _logoAnimDuration,
    )..forward();

    _textController = AnimationController(
      vsync: this,
      duration: _textAnimDuration,
    );

    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _textController.forward();
    });

    Future.delayed(_splashDelay, _navigateAfterSplash);
  }

  Future<void> _navigateAfterSplash() async {
    if (!mounted) return;
    
    // Check if there are pending shared files
    print('🔍 Checking for pending shared files before navigation...');
    final sharedFiles = await ReceiveSharingIntent.instance.getInitialMedia();
    final hasSharedZip = sharedFiles.any((file) => file.path.toLowerCase().endsWith('.zip'));
    
    if (hasSharedZip) {
      print('📦 Found shared zip file, skipping normal navigation');
      // Don't navigate - let main.dart handle the shared file
      return;
    }
    
    final authenticated = await _isAuthenticated();
    if (!mounted) return;
    if (authenticated) {
      // Restore persisted location into provider
      final saved = await loadPersistedLocation();
      if (saved != null && mounted) {
        await ref.read(locationProvider.notifier).setLocation(saved);
      }
      if (mounted) Navigator.pushReplacementNamed(context, '/navigation');
    } else {
      Navigator.pushReplacementNamed(context, '/onboardScreen');
    }
  }

  /// Returns true if a valid, non-expired JWT is stored.
  Future<bool> _isAuthenticated() async {
    try {
      final token = await SecureStorageService().readToken();
      if (token == null || token.isEmpty) return false;

      final parts = token.split('.');
      if (parts.length != 3) return false;

      String pad(String s) {
        final rem = s.length % 4;
        return rem == 0 ? s : s + '=' * (4 - rem);
      }

      final payloadJson = utf8.decode(base64Url.decode(pad(parts[1])));
      final payload = jsonDecode(payloadJson) as Map<String, dynamic>;
      final exp = payload['exp'] as int?;
      if (exp == null) return false;

      return DateTime.fromMillisecondsSinceEpoch(exp * 1000)
          .isAfter(DateTime.now());
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _logoController.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF155DFC), Color(0xFF193CB8)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [

                /// ---- LOGO ----
                ScaleTransition(
                  scale: CurvedAnimation(
                    parent: _logoController,
                    curve: Curves.easeOutBack,
                  ),
                  child: FadeTransition(
                    opacity: _logoController,
                    child: const _LogoCard(),
                  ),
                ),

                const SizedBox(height: 28),

                /// ---- TITLE ----
                FadeTransition(
                  opacity: _textController,
                  child: Text(
                    "Real Estate Lead\nGeneration Platform",
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      color: Colors.white,
                      height: 1.35,
                    ),
                  ),
                ),

                const SizedBox(height: 26),

                /// ---- LOADING DOTS ----
                const _AnimatedDots(),

                const SizedBox(height: 20),

                /// ---- LOADING TEXT ----
                FadeTransition(
                  opacity: _textController,
                  child: Text(
                    "Loading...",
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ------------------------- LOGO CARD -------------------------
class _LogoCard extends StatelessWidget {
  const _LogoCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      width: 140,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            'assets/images/building.png',
            height: 55,
          ),
          const SizedBox(height: 8),
          Text(
            "LEASELL",
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}

/// ------------------------- ANIMATED DOTS -------------------------
class _AnimatedDots extends StatefulWidget {
  const _AnimatedDots();

  @override
  State<_AnimatedDots> createState() => _AnimatedDotsState();
}

class _AnimatedDotsState extends State<_AnimatedDots>
    with SingleTickerProviderStateMixin {

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _dot(double scale) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.symmetric(horizontal: 4),
      width: 8 + (4 * scale),
      height: 8 + (4 * scale),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withOpacity(0.7 + (0.3 * scale)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final v = _controller.value;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _dot(v),
            _dot((v + 0.33) % 1),
            _dot((v + 0.66) % 1),
          ],
        );
      },
    );
  }
}
