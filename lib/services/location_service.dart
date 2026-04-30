import 'dart:async';
import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class LocationService {
  Timer? _timer;
  bool _isRunning = false;

  bool get isRunning => _isRunning;

  /// Verifica y solicita permisos de ubicación.
  /// Devuelve true si el permiso fue concedido.
  Future<bool> requestPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  /// Obtiene la posición actual.
  Future<Position> getCurrentPosition() {
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
      ),
    );
  }

  /// Inicia el envío periódico cada [intervalSeconds] segundos.
  /// Llama a [onSuccess] o [onError] con cada resultado.
  void start({
    required int intervalSeconds,
    required void Function(double lat, double lng) onSuccess,
    required void Function(String error) onError,
  }) {
    if (_isRunning) return;
    _isRunning = true;

    Future<void> sendOnce() async {
      try {
        final position = await getCurrentPosition();
        final sent = await _sendLocation(position.latitude, position.longitude);
        if (sent) {
          onSuccess(position.latitude, position.longitude);
        } else {
          onError('El servidor rechazó la ubicación');
        }
      } catch (e) {
        onError(e.toString());
      }
    }

    // Envío inmediato y luego periódico
    sendOnce();
    _timer = Timer.periodic(Duration(seconds: intervalSeconds), (_) => sendOnce());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _isRunning = false;
  }

  Future<bool> _sendLocation(double lat, double lng) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('device_token') ?? '';
    final serverUrl = prefs.getString('server_url') ?? '';

    if (token.isEmpty || serverUrl.isEmpty) return false;

    final uri = Uri.parse('$serverUrl/api/trucks/location');
    final response = await http
        .post(
          uri,
          headers: {
            'X-Device-Token': token,
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'lat': lat, 'lng': lng}),
        )
        .timeout(const Duration(seconds: 10));

    return response.statusCode >= 200 && response.statusCode < 300;
  }
}
