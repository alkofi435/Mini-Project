// main.dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'screens/splash.dart';
import 'screens/onboarding.dart';
import 'screens/login.dart';
import 'screens/home.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const HandsOnApp());
}

class HandsOnApp extends StatelessWidget {
  const HandsOnApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Inter',
        primaryColor: const Color.fromRGBO(80, 172, 238, 1),
      ),
      home: const AppNavigator(),
    );
  }
}

// Centralized navigation logic
class AppNavigator extends StatefulWidget {
  const AppNavigator({super.key});

  @override
  State<AppNavigator> createState() => _AppNavigatorState();
}

class _AppNavigatorState extends State<AppNavigator> {
  bool _isLoading = true;
  Widget? _currentScreen;

  @override
  void initState() {
    super.initState();
    _determineInitialScreen();
  }

  Future<void> _determineInitialScreen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isFirstLaunch = prefs.getBool('isFirstLaunch') ?? true;
      final hasSeenOnboarding = prefs.getBool('hasSeenOnboarding') ?? false;
      final user = FirebaseAuth.instance.currentUser;

      Widget nextScreen;

      if (isFirstLaunch) {
        // First time opening app - show splash then onboarding
        nextScreen = SplashScreen(
          onSplashComplete: () => _showOnboarding(),
        );
      } else if (!hasSeenOnboarding) {
        // App opened before but onboarding not completed
        nextScreen = OnboardingScreen(
          onOnboardingComplete: () => _completeOnboarding(),
        );
      } else if (user != null) {
        // User is logged in
        nextScreen = const HomeScreen();
      } else {
        // User not logged in
        nextScreen = const LoginScreen();
      }

      if (mounted) {
        setState(() {
          _currentScreen = nextScreen;
          _isLoading = false;
        });
      }
    } catch (e) {
      // Handle error - default to login
      if (mounted) {
        setState(() {
          _currentScreen = const LoginScreen();
          _isLoading = false;
        });
      }
    }
  }

  void _showOnboarding() async {
    // Mark that we've seen the splash
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isFirstLaunch', false);

    if (mounted) {
      setState(() {
        _currentScreen = OnboardingScreen(
          onOnboardingComplete: () => _completeOnboarding(),
        );
      });
    }
  }

  void _completeOnboarding() async {
    // Mark onboarding as seen
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasSeenOnboarding', true);

    if (mounted) {
      setState(() {
        _currentScreen = const LoginScreen();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return _currentScreen ?? const LoginScreen();
  }
}
