import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';

import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'screens/driver_screen.dart';
import 'screens/parent_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/history_screen.dart';
import 'screens/admin_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    debugPrint('Firebase init failed: $e');
  }
  runApp(const SafeTrackApp());
}

class SafeTrackApp extends StatelessWidget {
  const SafeTrackApp({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SafeTrack',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        textTheme: GoogleFonts.interTextTheme(Theme.of(context).textTheme),
        visualDensity: VisualDensity.adaptivePlatformDensity,
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1E88E5),
      ),
      initialRoute: '/login',
      routes: {
        '/login':  (_) => const LoginScreen(),
        '/driver': (_) => const _DriverShell(),
        '/parent': (_) => const _ParentShell(),
        '/admin':  (_) => const AdminScreen(),
      },
    );
  }
}

// ─────────────────────────────────────────────────────────
//  DRIVER SHELL — adds bottom nav: Map | History | Profile
// ─────────────────────────────────────────────────────────
class _DriverShell extends StatefulWidget {
  const _DriverShell();
  @override State<_DriverShell> createState() => _DriverShellState();
}
class _DriverShellState extends State<_DriverShell> {
  int _idx = 0;
  final List<Widget> _pages = [
    const DriverScreen(),
    const HistoryScreen(role: 'Driver'),
    const ProfileScreen(role: 'Driver'),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    body: _pages[_idx],
    bottomNavigationBar: NavigationBar(
      backgroundColor: const Color(0xFF0D1B2A),
      indicatorColor: const Color(0xFF1E88E5).withAlpha(80),
      selectedIndex: _idx,
      onDestinationSelected: (i) => setState(() => _idx = i),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.map_rounded, color: Colors.white54), selectedIcon: Icon(Icons.map_rounded, color: Color(0xFF1E88E5)), label: 'Map'),
        NavigationDestination(icon: Icon(Icons.history_rounded, color: Colors.white54), selectedIcon: Icon(Icons.history_rounded, color: Color(0xFF1E88E5)), label: 'History'),
        NavigationDestination(icon: Icon(Icons.person_rounded, color: Colors.white54), selectedIcon: Icon(Icons.person_rounded, color: Color(0xFF1E88E5)), label: 'Profile'),
      ],
    ),
  );
}

// ─────────────────────────────────────────────────────────
//  PARENT SHELL — adds bottom nav: Live | History | Profile
// ─────────────────────────────────────────────────────────
class _ParentShell extends StatefulWidget {
  const _ParentShell();
  @override State<_ParentShell> createState() => _ParentShellState();
}
class _ParentShellState extends State<_ParentShell> {
  int _idx = 0;
  final List<Widget> _pages = [
    const ParentScreen(),
    const HistoryScreen(role: 'Parent'),
    const ProfileScreen(role: 'Parent'),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    body: _pages[_idx],
    bottomNavigationBar: NavigationBar(
      backgroundColor: const Color(0xFF0D1B2A),
      indicatorColor: const Color(0xFF1E88E5).withAlpha(80),
      selectedIndex: _idx,
      onDestinationSelected: (i) => setState(() => _idx = i),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.gps_fixed, color: Colors.white54), selectedIcon: Icon(Icons.gps_fixed, color: Color(0xFF1E88E5)), label: 'Live'),
        NavigationDestination(icon: Icon(Icons.history_rounded, color: Colors.white54), selectedIcon: Icon(Icons.history_rounded, color: Color(0xFF1E88E5)), label: 'History'),
        NavigationDestination(icon: Icon(Icons.person_rounded, color: Colors.white54), selectedIcon: Icon(Icons.person_rounded, color: Color(0xFF1E88E5)), label: 'Profile'),
      ],
    ),
  );
}
