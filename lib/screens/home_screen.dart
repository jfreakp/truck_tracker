import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/location_service.dart';
import 'setup_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _locationService = LocationService();

  static const _green = Color(0xFF0f5238);
  static const _red = Color(0xFFba1a1a);

  bool _isRunning = false;
  bool _hasPermission = false;
  int _intervalSeconds = 10;

  double? _lastLat;
  double? _lastLng;
  DateTime? _lastSent;
  String? _lastError;
  int _totalSent = 0;

  String _serverUrl = '';
  String _deviceToken = '';

  // Log de los últimos envíos
  final List<_LogEntry> _log = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _serverUrl = prefs.getString('server_url') ?? '';
      _deviceToken = prefs.getString('device_token') ?? '';
    });
    final granted = await _locationService.requestPermission();
    setState(() => _hasPermission = granted);
  }

  void _startTracking() {
    if (!_hasPermission) {
      _showPermissionDialog();
      return;
    }
    setState(() {
      _isRunning = true;
      _lastError = null;
    });
    _locationService.start(
      intervalSeconds: _intervalSeconds,
      onSuccess: (lat, lng) {
        final now = DateTime.now();
        setState(() {
          _lastLat = lat;
          _lastLng = lng;
          _lastSent = now;
          _lastError = null;
          _totalSent++;
          _log.insert(
            0,
            _LogEntry(
              lat: lat,
              lng: lng,
              time: now,
              success: true,
            ),
          );
          if (_log.length > 50) _log.removeLast();
        });
      },
      onError: (err) {
        final now = DateTime.now();
        setState(() {
          _lastError = err;
          _log.insert(
            0,
            _LogEntry(
              lat: _lastLat,
              lng: _lastLng,
              time: now,
              success: false,
              error: err,
            ),
          );
          if (_log.length > 50) _log.removeLast();
        });
      },
    );
  }

  void _stopTracking() {
    _locationService.stop();
    setState(() => _isRunning = false);
  }

  Future<void> _showPermissionDialog() async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Permiso de ubicación'),
        content: const Text(
          'La app necesita acceso a la ubicación GPS para funcionar. '
          'Habilitalo en Ajustes del sistema.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await Geolocator.openLocationSettings();
            },
            child: const Text('Abrir Ajustes'),
          ),
        ],
      ),
    );
  }

  Future<void> _resetConfig() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restablecer configuración'),
        content: const Text(
          '¿Querés borrar el token y la URL del servidor?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restablecer'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    _stopTracking();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('device_token');
    await prefs.remove('server_url');
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const SetupScreen()),
    );
  }

  String _maskToken(String token) {
    if (token.length <= 8) return '••••••••';
    return '${token.substring(0, 6)}••••••••${token.substring(token.length - 4)}';
  }

  @override
  void dispose() {
    _locationService.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFf9f9ff),
      appBar: AppBar(
        backgroundColor: _green,
        foregroundColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.local_shipping, size: 22),
            SizedBox(width: 10),
            Text('EcoTrack — Camión',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Reconfigurar',
            onPressed: _isRunning ? null : _resetConfig,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Estado principal ─────────────────────────────────────────
              _StatusCard(
                isRunning: _isRunning,
                hasPermission: _hasPermission,
                lastLat: _lastLat,
                lastLng: _lastLng,
                lastSent: _lastSent,
                lastError: _lastError,
                totalSent: _totalSent,
              ),
              const SizedBox(height: 16),

              // ── Intervalo ────────────────────────────────────────────────
              _SectionCard(
                title: 'Intervalo de envío',
                icon: Icons.timer_outlined,
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Cada $_intervalSeconds segundos',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF111c2c)),
                        ),
                        Text(
                          _intervalSeconds < 10
                              ? 'Muy frecuente'
                              : _intervalSeconds <= 30
                                  ? 'Recomendado'
                                  : 'Ahorra batería',
                          style: TextStyle(
                            fontSize: 11,
                            color: _intervalSeconds <= 30
                                ? _green
                                : const Color(0xFF707973),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _intervalSeconds.toDouble(),
                      min: 5,
                      max: 60,
                      divisions: 11,
                      activeColor: _green,
                      label: '$_intervalSeconds s',
                      onChanged: _isRunning
                          ? null
                          : (v) => setState(
                              () => _intervalSeconds = v.round()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Configuración activa ─────────────────────────────────────
              _SectionCard(
                title: 'Dispositivo configurado',
                icon: Icons.phonelink_outlined,
                child: Column(
                  children: [
                    _ConfigRow(label: 'Servidor', value: _serverUrl),
                    const SizedBox(height: 8),
                    _ConfigRow(
                        label: 'Token',
                        value: _maskToken(_deviceToken)),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── Botón principal ──────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  onPressed: _isRunning ? _stopTracking : _startTracking,
                  style: FilledButton.styleFrom(
                    backgroundColor: _isRunning ? _red : _green,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: Icon(
                    _isRunning ? Icons.stop_circle : Icons.play_circle,
                    size: 24,
                  ),
                  label: Text(
                    _isRunning ? 'Detener envío' : 'Iniciar envío GPS',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ── Log de envíos ────────────────────────────────────────────
              if (_log.isNotEmpty) ...[
                const Text(
                  'Historial de envíos',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFe2e8f0)),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _log.length,
                    separatorBuilder: (_, __) => const Divider(
                        height: 1, color: Color(0xFFf0f3ff)),
                    itemBuilder: (_, i) => _LogTile(entry: _log[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Widgets auxiliares ───────────────────────────────────────────────────────

class _StatusCard extends StatelessWidget {
  final bool isRunning;
  final bool hasPermission;
  final double? lastLat;
  final double? lastLng;
  final DateTime? lastSent;
  final String? lastError;
  final int totalSent;

  const _StatusCard({
    required this.isRunning,
    required this.hasPermission,
    required this.lastLat,
    required this.lastLng,
    required this.lastSent,
    required this.lastError,
    required this.totalSent,
  });

  static const _green = Color(0xFF0f5238);

  @override
  Widget build(BuildContext context) {
    final statusColor = isRunning ? _green : const Color(0xFF707973);
    final statusLabel = isRunning ? 'Enviando GPS' : 'Detenido';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFe2e8f0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                  boxShadow: isRunning
                      ? [BoxShadow(color: _green.withAlpha(80), blurRadius: 6, spreadRadius: 2)]
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                statusLabel,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: statusColor,
                ),
              ),
              if (!hasPermission) ...[
                const SizedBox(width: 8),
                const Chip(
                  label: Text('Sin permiso GPS',
                      style: TextStyle(fontSize: 11, color: Color(0xFFba1a1a))),
                  backgroundColor: Color(0xFFfff5f5),
                  side: BorderSide(color: Color(0xFFfecaca)),
                  padding: EdgeInsets.zero,
                ),
              ],
            ],
          ),
          if (lastLat != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                _StatBox(
                  label: 'Latitud',
                  value: lastLat!.toStringAsFixed(6),
                ),
                const SizedBox(width: 12),
                _StatBox(
                  label: 'Longitud',
                  value: lastLng!.toStringAsFixed(6),
                ),
                const SizedBox(width: 12),
                _StatBox(
                  label: 'Enviados',
                  value: '$totalSent',
                ),
              ],
            ),
          ],
          if (lastSent != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.schedule, size: 14, color: Color(0xFF707973)),
                const SizedBox(width: 4),
                Text(
                  'Último envío: ${_formatTime(lastSent!)}',
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF707973)),
                ),
              ],
            ),
          ],
          if (lastError != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFfff5f5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFfecaca)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline,
                      size: 16, color: Color(0xFFba1a1a)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      lastError!,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF7f1d1d)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  const _StatBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFf0f3ff),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF707973))),
            const SizedBox(height: 2),
            Text(value,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF111c2c))),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  const _SectionCard(
      {required this.title, required this.icon, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFe2e8f0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: const Color(0xFF475569)),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF475569),
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _ConfigRow extends StatelessWidget {
  final String label;
  final String value;
  const _ConfigRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(label,
              style: const TextStyle(
                  fontSize: 12, color: Color(0xFF707973))),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF111c2c)),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _LogEntry {
  final double? lat;
  final double? lng;
  final DateTime time;
  final bool success;
  final String? error;

  _LogEntry({
    this.lat,
    this.lng,
    required this.time,
    required this.success,
    this.error,
  });
}

class _LogTile extends StatelessWidget {
  final _LogEntry entry;
  const _LogTile({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final h = entry.time.hour.toString().padLeft(2, '0');
    final m = entry.time.minute.toString().padLeft(2, '0');
    final s = entry.time.second.toString().padLeft(2, '0');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(
            entry.success ? Icons.check_circle : Icons.cancel,
            size: 16,
            color: entry.success
                ? const Color(0xFF22c55e)
                : const Color(0xFFba1a1a),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.success && entry.lat != null
                      ? '${entry.lat!.toStringAsFixed(5)}, ${entry.lng!.toStringAsFixed(5)}'
                      : entry.error ?? 'Error desconocido',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: entry.success
                        ? const Color(0xFF111c2c)
                        : const Color(0xFF7f1d1d),
                  ),
                ),
              ],
            ),
          ),
          Text(
            '$h:$m:$s',
            style: const TextStyle(fontSize: 11, color: Color(0xFFbfc9c1)),
          ),
        ],
      ),
    );
  }
}
