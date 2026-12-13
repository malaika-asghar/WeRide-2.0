
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const Color purple = Color(0xFF7C3AED);
  static const Color lavender = Color(0xFFEDE5FF);
  static const Color darkText = Color(0xFF17121F);
  static const Color mutedText = Color(0xFF777080);

  bool _isCheckingSession = false;

  Future<void> _checkSession() async {
    if (_isCheckingSession) return;

    setState(() {
      _isCheckingSession = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/auth');
        return;
      }

      await user.reload();

      final currentUser = FirebaseAuth.instance.currentUser;

      if (!mounted) return;

      if (currentUser != null && currentUser.emailVerified) {
        Navigator.pushReplacementNamed(context, '/home');
      } else {
        await FirebaseAuth.instance.signOut();

        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/auth');
      }
    } catch (e) {
      if (!mounted) return;

      Navigator.pushReplacementNamed(context, '/auth');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFFE9DFFF),
              Color(0xFFF5F0FF),
              Color(0xFFFFFFFF),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 550),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 24,
                    ),
                    child: Column(
                      children: [
                        const Spacer(),

                        // WeRide logo
                        Container(
                          padding: const EdgeInsets.all(25),
                          decoration: BoxDecoration(
                            color: purple,
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: [
                              BoxShadow(
                                color: purple.withValues(alpha: 0.22),
                                blurRadius: 25,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.directions_car_filled_rounded,
                            size: 65,
                            color: Colors.white,
                          ),
                        ),

                        const SizedBox(height: 25),

                        // App name
                        const Text(
                          'WeRide',
                          style: TextStyle(
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            color: darkText,
                            letterSpacing: -1.5,
                          ),
                        ),

                        const SizedBox(height: 10),

                        const Text(
                          'Your campus. Your people. Your ride.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            color: mutedText,
                            fontWeight: FontWeight.w500,
                          ),
                        ),

                        const Spacer(),

                        // Get Started button
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton(
                            onPressed: _isCheckingSession
                                ? null
                                : _checkSession,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: purple,
                              foregroundColor: Colors.white,
                              elevation: 3,
                              shadowColor: purple.withValues(alpha: 0.25),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: _isCheckingSession
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'Get Started',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 22),

                        const Text(
                          'STUDENT CARPOOLING MADE SIMPLE',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: mutedText,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}


