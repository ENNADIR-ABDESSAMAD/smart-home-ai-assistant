import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:5000',
);

void main() {
  runApp(const SmartHomeApp());
}

class SmartHomeApp extends StatelessWidget {
  const SmartHomeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart Home AI',
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          brightness: Brightness.dark,
          seedColor: const Color(0xff38bdf8),
        ),
        scaffoldBackgroundColor: const Color(0xff020617),
        useMaterial3: true,
      ),
      home: const SmartHomeDashboard(),
    );
  }
}

class SmartHomeDashboard extends StatefulWidget {
  const SmartHomeDashboard({super.key});

  @override
  State<SmartHomeDashboard> createState() => _SmartHomeDashboardState();
}

class _SmartHomeDashboardState extends State<SmartHomeDashboard> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _commandController = TextEditingController();
  Timer? _timer;
  Timer? _drawerTimer;

  String _light = 'OFF';
  int _fanSpeed = 0;
  double? _temperature;
  List<double> _history = [];
  List<double> _predictions = [];
  String _reply = 'Assistant pret.';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _loadState());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _drawerTimer = Timer(const Duration(milliseconds: 700), () {
        if (mounted) {
          _scaffoldKey.currentState?.openDrawer();
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _drawerTimer?.cancel();
    _commandController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$apiBaseUrl$path');
    final response = method == 'POST'
        ? await http.post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body ?? {}),
          )
        : await http.get(uri);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Server error: ${response.statusCode}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> _loadState() async {
    try {
      final data = await _request('/api/state');
      _applyState(data);
      setState(() {
        _loading = false;
        _error = null;
      });
    } catch (_) {
      setState(() {
        _loading = false;
        _error = 'Backend Flask unavailable: $apiBaseUrl';
      });
    }
  }

  Future<void> _setLight(String action) async {
    final data = await _request(
      '/lamp',
      method: 'POST',
      body: {'action': action},
    );
    _applyState(data);
  }

  Future<void> _setFan(double value) async {
    final data = await _request(
      '/fan',
      method: 'POST',
      body: {'speed': value.round()},
    );
    _applyState(data);
  }

  Future<void> _sendCommand() async {
    final message = _commandController.text.trim();
    if (message.isEmpty) return;

    setState(() => _reply = 'Analyzing command...');
    try {
      final data = await _request(
        '/api/assistant',
        method: 'POST',
        body: {'message': message},
      );
      _applyState(data['state'] as Map<String, dynamic>);
      setState(() {
        _reply = data['reply'] as String? ?? 'Command executed.';
        _commandController.clear();
      });
    } catch (_) {
      setState(() => _reply = 'Error: assistant/backend not reachable.');
    }
  }

  void _applyState(Map<String, dynamic> data) {
    setState(() {
      _light = data['light'] as String? ?? 'OFF';
      _fanSpeed = (data['fan_speed'] as num?)?.round() ?? 0;
      _temperature = (data['temperature'] as num?)?.toDouble();
      _history = _extractValues(data['temperature_history']);
      _predictions = _extractValues(data['predictions']);
    });
  }

  List<double> _extractValues(Object? points) {
    if (points is! List) return [];
    return points
        .whereType<Map>()
        .map((point) => (point['value'] as num?)?.toDouble())
        .whereType<double>()
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: _ProfileDrawer(
        light: _light,
        fanSpeed: _fanSpeed,
        temperature: _temperature,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff082f49), Color(0xff020617), Color(0xff111827)],
          ),
        ),
        child: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _loadState,
                  child: ListView(
                    padding: const EdgeInsets.all(18),
                    children: [
                      _Header(
                        error: _error,
                        onMenu: () => _scaffoldKey.currentState?.openDrawer(),
                      ),
                      const SizedBox(height: 18),
                      _AssistantCard(
                        controller: _commandController,
                        reply: _reply,
                        onSend: _sendCommand,
                      ),
                      const SizedBox(height: 18),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final compact = constraints.maxWidth < 760;
                          final cards = [
                            _MetricCard(
                              title: 'Light',
                              value: _light,
                              icon: Icons.lightbulb,
                              color: _light == 'ON'
                                  ? Colors.amber
                                  : Colors.blueGrey,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: () => _setLight('ON'),
                                      child: const Text('Turn on'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => _setLight('OFF'),
                                      child: const Text('Turn off'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _MetricCard(
                              title: 'Fan',
                              value: '$_fanSpeed%',
                              icon: Icons.air,
                              color: Colors.cyanAccent,
                              child: Slider(
                                value: _fanSpeed.toDouble(),
                                min: 0,
                                max: 100,
                                divisions: 20,
                                label: '$_fanSpeed%',
                                onChanged: (value) =>
                                    setState(() => _fanSpeed = value.round()),
                                onChangeEnd: _setFan,
                              ),
                            ),
                            _MetricCard(
                              title: 'Temperature',
                              value: _temperature == null
                                  ? '-- C'
                                  : '${_temperature!.toStringAsFixed(1)} C',
                              icon: Icons.thermostat,
                              color: Colors.orangeAccent,
                              child: const Text(
                                'Data from ESP32 or demo values.',
                              ),
                            ),
                          ];

                          if (compact) {
                            return Column(
                              children: cards
                                  .map(
                                    (card) => Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: card,
                                    ),
                                  )
                                  .toList(),
                            );
                          }

                          return Row(
                            children: cards
                                .map(
                                  (card) => Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 12),
                                      child: card,
                                    ),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
                      const SizedBox(height: 18),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final compact = constraints.maxWidth < 860;
                          final charts = [
                            _ChartPanel(
                              title: 'Temperature history',
                              values: _history,
                              color: const Color(0xff38bdf8),
                            ),
                            _ChartPanel(
                              title: 'AI prediction 24h',
                              values: _predictions,
                              color: const Color(0xfff59e0b),
                            ),
                          ];
                          if (compact) {
                            return Column(
                              children: charts
                                  .map(
                                    (chart) => Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: chart,
                                    ),
                                  )
                                  .toList(),
                            );
                          }

                          return Row(
                            children: charts
                                .map(
                                  (chart) => Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 12),
                                      child: chart,
                                    ),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.error, required this.onMenu});

  final String? error;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _MenuButton(onPressed: onMenu),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Projet final IoT + IA',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Smart Home AI Assistant',
          style: Theme.of(
            context,
          ).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(
          'Flutter visualizer connected to the Flask backend for light, fan and temperature control.',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(color: Colors.white70),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(
            error!,
            style: const TextStyle(
              color: Colors.redAccent,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ],
    );
  }
}

class _AssistantCard extends StatelessWidget {
  const _AssistantCard({
    required this.controller,
    required this.reply,
    required this.onSend,
  });

  final TextEditingController controller;
  final String reply;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'AI command',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  onSubmitted: (_) => onSend(),
                  decoration: const InputDecoration(
                    hintText:
                        'Example: allume la lumiere et augmente la ventilation',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: onSend,
                icon: const Icon(Icons.send),
                label: const Text('Send'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(reply, style: const TextStyle(color: Color(0xffbae6fd))),
        ],
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: const SizedBox(
          height: 46,
          width: 46,
          child: Icon(Icons.menu_rounded),
        ),
      ),
    );
  }
}

class _ProfileDrawer extends StatelessWidget {
  const _ProfileDrawer({
    required this.light,
    required this.fanSpeed,
    required this.temperature,
  });

  final String light;
  final int fanSpeed;
  final double? temperature;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      width: 318,
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(14, 10, 0, 10),
          decoration: BoxDecoration(
            color: const Color(0xff172033).withValues(alpha: 0.96),
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(34),
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 35,
                offset: const Offset(12, 0),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(34),
            ),
            child: Column(
              children: [
                _ProfileHeader(
                  light: light,
                  fanSpeed: fanSpeed,
                  temperature: temperature,
                ),
                const SizedBox(height: 16),
                _DrawerItem(
                  icon: Icons.dashboard_rounded,
                  title: 'Dashboard',
                  subtitle: 'Live smart home overview',
                  selected: true,
                  onTap: () => Navigator.pop(context),
                ),
                _DrawerItem(
                  icon: Icons.devices_other_rounded,
                  title: 'Devices',
                  subtitle: 'ESP32, LED, fan, DHT22',
                  onTap: () => Navigator.pop(context),
                ),
                _DrawerItem(
                  icon: Icons.settings_rounded,
                  title: 'Settings',
                  subtitle: 'Backend and assistant setup',
                  onTap: () => Navigator.pop(context),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xff38bdf8).withValues(alpha: 0.16),
                      border: Border.all(
                        color: const Color(0xff38bdf8).withValues(alpha: 0.22),
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: Color(0xff38bdf8),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'AI assistant connected with Ollama llama3.2',
                            style: TextStyle(
                              color: Color(0xffbae6fd),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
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

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.light,
    required this.fanSpeed,
    required this.temperature,
  });

  final String light;
  final int fanSpeed;
  final double? temperature;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 210,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff082f49), Color(0xff0f172a), Color(0xff172033)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 72,
                width: 72,
                decoration: BoxDecoration(
                  color: Color(0xff0f172a),
                  shape: BoxShape.circle,
                  border: Border.all(color: Color(0xff38bdf8), width: 4),
                ),
                child: const Icon(
                  Icons.person_rounded,
                  color: Color(0xffbae6fd),
                  size: 42,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Abdessamad Ennadir',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Smart Home Owner',
            style: TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          Row(
            children: [
              _MiniStatus(label: 'Light', value: light),
              const SizedBox(width: 8),
              _MiniStatus(label: 'Fan', value: '$fanSpeed%'),
              const SizedBox(width: 8),
              _MiniStatus(
                label: 'Temp',
                value: temperature == null
                    ? '-- C'
                    : '${temperature!.toStringAsFixed(1)} C',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStatus extends StatelessWidget {
  const _MiniStatus({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xff38bdf8).withValues(alpha: 0.26),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Material(
        color: selected
            ? const Color(0xff38bdf8).withValues(alpha: 0.16)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: selected
                      ? const Color(0xff38bdf8)
                      : const Color(0xff94a3b8),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: selected
                              ? const Color(0xffbae6fd)
                              : Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xff94a3b8),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Color(0xff94a3b8),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.child,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 34),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _ChartPanel extends StatelessWidget {
  const _ChartPanel({
    required this.title,
    required this.values,
    required this.color,
  });

  final String title;
  final List<double> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 220,
            child: CustomPaint(
              painter: _LineChartPainter(values: values, color: color),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xff172033).withValues(alpha: 0.88),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 32,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()..color = const Color(0xff0b1120);
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = 1;
    final line = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(16),
    );
    canvas.drawRRect(rect, background);

    const padding = 28.0;
    for (var i = 1; i <= 4; i++) {
      final y = padding + (size.height - padding * 2) * i / 5;
      canvas.drawLine(
        Offset(padding, y),
        Offset(size.width - padding, y),
        grid,
      );
    }

    if (values.length < 2) return;

    final minValue = values.reduce((a, b) => a < b ? a : b) - 1;
    final maxValue = values.reduce((a, b) => a > b ? a : b) + 1;
    final range = maxValue - minValue == 0 ? 1 : maxValue - minValue;
    final path = Path();

    for (var i = 0; i < values.length; i++) {
      final x = padding + (size.width - padding * 2) * i / (values.length - 1);
      final y =
          size.height -
          padding -
          ((values[i] - minValue) / range) * (size.height - padding * 2);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.color != color;
  }
}
