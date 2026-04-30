import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/home_screen.dart';
import 'screens/setup_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final token = prefs.getString('device_token') ?? '';
  final serverUrl = prefs.getString('server_url') ?? '';

  runApp(TruckTrackerApp(
    isConfigured: token.isNotEmpty && serverUrl.isNotEmpty,
  ));
}

class TruckTrackerApp extends StatelessWidget {
  final bool isConfigured;
  const TruckTrackerApp({super.key, required this.isConfigured});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EcoTrack — Camión',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0f5238),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: isConfigured ? const HomeScreen() : const SetupScreen(),
    );
  }
}
