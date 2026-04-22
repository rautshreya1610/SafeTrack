import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';

class DemoScreen extends StatefulWidget {
  const DemoScreen({Key? key}) : super(key: key);
  @override
  _DemoScreenState createState() => _DemoScreenState();
}

class _DemoScreenState extends State<DemoScreen> with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  late List<_DemoStep> _steps;

  @override
  void initState() {
    super.initState();
    _steps = [
      _DemoStep(
        icon: Icons.security,
        color: const Color(0xFF1E88E5),
        role: 'Welcome',
        title: 'SafeTrack – Child Transport Monitor',
        description: 'A real-time school bus tracker for parents and drivers. Know exactly where your child is, every second.',
        bullets: ['📍 Live GPS Tracking', '🛡️ Emergency SOS', '🗺️ Uber-style Routing', '🔔 Instant Notifications'],
        child: const _WelcomeAnim(),
      ),
      _DemoStep(
        icon: Icons.app_registration,
        color: const Color(0xFF43A047),
        role: 'Step 1 – Parent',
        title: 'Register Your Child',
        description: 'Parents sign up and choose a pickup location and destination college.',
        bullets: ['📧 Enter Email & Password', '👦 Enter Child\'s Name', '📍 Pick Pickup Area', '🎓 Choose VIT or Sinhgad'],
        child: const _RegistrationAnim(),
      ),
      _DemoStep(
        icon: Icons.map,
        color: const Color(0xFFFB8C00),
        role: 'Step 2 – Live Journey',
        title: 'Bus Journey – Driver & Parent View',
        description: 'Watch the bus move from D-Mart, picking up each student and delivering them to college.',
        bullets: [],
        child: const _BusJourneyFullAnim(),
        fullHeight: true,
      ),
      _DemoStep(
        icon: Icons.sync_rounded,
        color: const Color(0xFF8E24AA),
        role: 'Step 3 – Real-Time',
        title: 'Both Apps Stay in Sync',
        description: 'The moment the driver boards a student, the parent sees the update immediately.',
        bullets: [],
        child: const _SyncAnim(),
        fullHeight: true,
      ),
      _DemoStep(
        icon: Icons.warning_amber_rounded,
        color: const Color(0xFFE53935),
        role: 'Bonus – Safety',
        title: 'Emergency SOS Alerts',
        description: 'Speed detection + one-tap SOS broadcasts to all parents in red.',
        bullets: ['⚠️ Auto speed alert (>60 km/h)', '🚨 Driver taps ⚠️ for SOS', '🔴 All parents get red alert', '✅ Cleared by driver'],
        child: const _SOSAnim(),
      ),
    ];
  }

  void _goTo(int p) {
    setState(() => _currentPage = p);
    _pageController.animateToPage(p, duration: const Duration(milliseconds: 400), curve: Curves.easeInOut);
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_currentPage];
    final isLast = _currentPage == _steps.length - 1;
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.close, color: Colors.white54), onPressed: () => Navigator.pop(context)),
        title: const Text('How SafeTrack Works', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Skip', style: TextStyle(color: Colors.white38)))],
      ),
      body: Column(children: [
        // Dot progress
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_steps.length, (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == _currentPage ? 28 : 8, height: 8,
              decoration: BoxDecoration(color: i == _currentPage ? step.color : Colors.white24, borderRadius: BorderRadius.circular(99)),
            )),
          ),
        ),

        // Page
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (p) => setState(() => _currentPage = p),
            itemCount: _steps.length,
            itemBuilder: (_, i) {
              final s = _steps[i];
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 0, 20, s.fullHeight ? 0 : 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: s.color.withAlpha(40), borderRadius: BorderRadius.circular(99), border: Border.all(color: s.color.withAlpha(100))),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(s.icon, color: s.color, size: 14),
                      const SizedBox(width: 6),
                      Text(s.role, style: TextStyle(color: s.color, fontWeight: FontWeight.bold, fontSize: 12)),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Text(s.title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold, height: 1.2)),
                  const SizedBox(height: 8),
                  Text(s.description, style: const TextStyle(color: Colors.white54, fontSize: 13, height: 1.5)),
                  const SizedBox(height: 16),

                  // Animation widget
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      height: s.fullHeight ? 320 : 200,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [s.color.withAlpha(20), const Color(0xFF0D1B2A)]),
                        border: Border.all(color: s.color.withAlpha(50)),
                      ),
                      child: s.child,
                    ),
                  ),

                  if (s.bullets.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    ...s.bullets.map((b) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Text(b, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.5)),
                    )),
                  ],
                  const SizedBox(height: 24),
                ]),
              );
            },
          ),
        ),

        // Buttons
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Row(children: [
            if (_currentPage > 0) ...[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _goTo(_currentPage - 1),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white54, side: const BorderSide(color: Colors.white24), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  child: const Text('← Back'),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: isLast ? () => Navigator.pop(context) : () => _goTo(_currentPage + 1),
                style: ElevatedButton.styleFrom(backgroundColor: step.color, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                child: Text(isLast ? '🚀 Start Using SafeTrack' : 'Next →', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _DemoStep {
  final IconData icon;
  final Color color;
  final String role, title, description;
  final List<String> bullets;
  final Widget child;
  final bool fullHeight;
  const _DemoStep({required this.icon, required this.color, required this.role, required this.title, required this.description, required this.bullets, required this.child, this.fullHeight = false});
}

// ═══════════════════════════════════════════════════════════════════════
//  FULL BUS JOURNEY ANIMATION  (the core demo)
// ═══════════════════════════════════════════════════════════════════════
class _BusJourneyFullAnim extends StatefulWidget {
  const _BusJourneyFullAnim();
  @override State<_BusJourneyFullAnim> createState() => _BusJourneyFullAnimState();
}

class _BusJourneyFullAnimState extends State<_BusJourneyFullAnim> with SingleTickerProviderStateMixin {
  late AnimationController _c;

  // Route waypoints as fractions of canvas size
  static const List<Offset> _route = [
    Offset(0.08, 0.80),  // D-Mart (start)
    Offset(0.28, 0.60),  // Student 1 – Swarali
    Offset(0.48, 0.45),  // Student 2 – Om
    Offset(0.68, 0.35),  // Student 3 – Priya
    Offset(0.92, 0.18),  // College (VIT)
  ];
  static const List<String> _labels = ['D-Mart', 'Swarali', 'Om', 'Priya', 'VIT College'];
  static const List<Color> _markerColors = [Colors.teal, Color(0xFF1E88E5), Color(0xFF1E88E5), Color(0xFF1E88E5), Colors.purpleAccent];

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  }
  @override void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (ctx, _) {
        final t = _c.value; // 0 → 1 across the whole route
        final totalSegments = _route.length - 1;
        final globalProgress = t * totalSegments;
        final seg = globalProgress.floor().clamp(0, totalSegments - 1);
        final segT = globalProgress - seg;
        final busPos = Offset.lerp(_route[seg], _route[seg + 1], segT)!;
        final boardedCount = seg + (segT > 0.5 ? 1 : 0);

        return Stack(children: [
          // ── CANVAS MAP ──
          CustomPaint(
            painter: _JourneyPainter(route: _route, busPos: busPos, boardedCount: boardedCount, t: t),
            child: const SizedBox.expand(),
          ),

          // ── LABELS on top of canvas ──
          ..._route.asMap().entries.map((e) {
            final frac = e.key;
            final pt = e.value;
            final boarded = frac < boardedCount || frac == _route.length - 1;
            return LayoutBuilder(builder: (ctx, box) {
              final px = pt.dx * box.maxWidth;
              final py = pt.dy * box.maxHeight;
              return Positioned(
                left: px - 22, top: py - 42,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: boarded ? Colors.greenAccent.withAlpha(200) : Colors.white.withAlpha(200), borderRadius: BorderRadius.circular(8)),
                    child: Text(_labels[frac], style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: boarded ? Colors.black87 : Colors.black54)),
                  ),
                ]),
              );
            });
          }),

          // ── BOTTOM INFO STRIP ──
          Positioned(
            bottom: 0, left: 0, right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: Colors.black.withAlpha(180),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                _InfoChip(label: 'Students', value: '$boardedCount / ${_route.length - 2}', color: const Color(0xFF1E88E5)),
                _InfoChip(label: 'Status', value: boardedCount >= _route.length - 1 ? '✅ Arrived' : '🚌 En Route', color: Colors.greenAccent),
                _InfoChip(label: 'Progress', value: '${(t * 100).toStringAsFixed(0)}%', color: Colors.orangeAccent),
              ]),
            ),
          ),
        ]);
      },
    );
  }
}

class _JourneyPainter extends CustomPainter {
  final List<Offset> route;
  final Offset busPos;
  final int boardedCount;
  final double t;
  const _JourneyPainter({required this.route, required this.busPos, required this.boardedCount, required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final toReal = (Offset frac) => Offset(frac.dx * size.width, frac.dy * size.height);

    // ── Grid roads (background)
    final gridPaint = Paint()..color = const Color(0xFF1A2940)..strokeWidth = 1;
    for (double x = 0; x <= 1; x += 0.12) {
      canvas.drawLine(Offset(x * size.width, 0), Offset(x * size.width, size.height), gridPaint);
    }
    for (double y = 0; y <= 1; y += 0.12) {
      canvas.drawLine(Offset(0, y * size.height), Offset(size.width, y * size.height), gridPaint);
    }

    // ── Route line (planned, grey)
    final plannedPaint = Paint()..color = const Color(0xFF1E88E5).withAlpha(60)..strokeWidth = 4..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    final plannedPath = Path()..moveTo(toReal(route.first).dx, toReal(route.first).dy);
    for (int i = 1; i < route.length; i++) {
      final prev = toReal(route[i - 1]);
      final curr = toReal(route[i]);
      // Slight curve
      final cp = Offset((prev.dx + curr.dx) / 2, prev.dy * 0.4 + curr.dy * 0.6);
      plannedPath.quadraticBezierTo(cp.dx, cp.dy, curr.dx, curr.dy);
    }
    canvas.drawPath(plannedPath, plannedPaint);

    // ── Driven path (blue, follows actual bus progress)
    final drivenPaint = Paint()..color = const Color(0xFF1E88E5).withAlpha(200)..strokeWidth = 5..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
    final totalSeg = route.length - 1;
    final globalProgress = t * totalSeg;
    final drivenPath = Path()..moveTo(toReal(route.first).dx, toReal(route.first).dy);
    for (int i = 1; i <= totalSeg; i++) {
      final prev = toReal(route[i - 1]);
      final curr = toReal(route[i]);
      final cp = Offset((prev.dx + curr.dx) / 2, prev.dy * 0.4 + curr.dy * 0.6);
      final segProgress = (globalProgress - (i - 1)).clamp(0.0, 1.0);
      if (segProgress <= 0) break;
      final endPt = i <= globalProgress.floor() ? curr : Offset.lerp(prev, curr, segProgress)!;
      drivenPath.quadraticBezierTo(cp.dx * segProgress + prev.dx * (1 - segProgress), cp.dy * segProgress + prev.dy * (1 - segProgress), endPt.dx, endPt.dy);
    }
    canvas.drawPath(drivenPath, drivenPaint);

    // ── Markers
    for (int i = 0; i < route.length; i++) {
      final pt = toReal(route[i]);
      final isStart = i == 0;
      final isEnd = i == route.length - 1;
      final boarded = i < boardedCount && !isStart && !isEnd;
      final color = isEnd ? Colors.purpleAccent : (isStart ? Colors.teal : (boarded ? Colors.greenAccent : Colors.white54));
      canvas.drawCircle(pt, isStart || isEnd ? 10 : 8, Paint()..color = color.withAlpha(40));
      canvas.drawCircle(pt, isStart || isEnd ? 10 : 8, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2.5);
      if (boarded) {
        canvas.drawCircle(pt, 5, Paint()..color = Colors.greenAccent);
      }
    }

    // ── Bus icon (glowing dot)
    final busPx = Offset(busPos.dx * size.width, busPos.dy * size.height);
    canvas.drawCircle(busPx, 18, Paint()..color = Colors.amber.withAlpha(40)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    canvas.drawCircle(busPx, 12, Paint()..color = Colors.amber.withAlpha(160));
    canvas.drawCircle(busPx, 7, Paint()..color = Colors.white);
  }

  @override bool shouldRepaint(_JourneyPainter old) => old.t != t;
}

// ═══════════════════════════════════════════════════════════════════════
//  SYNC ANIMATION — Driver + Parent side by side
// ═══════════════════════════════════════════════════════════════════════
class _SyncAnim extends StatefulWidget {
  const _SyncAnim();
  @override State<_SyncAnim> createState() => _SyncAnimState();
}
class _SyncAnimState extends State<_SyncAnim> with SingleTickerProviderStateMixin {
  late AnimationController _c;
  @override void initState() { super.initState(); _c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat(); }
  @override void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, __) {
      final t = _c.value;
      final phase = (t * 3).floor(); // 0=waiting, 1=syncing, 2=onboard
      return Row(children: [
        // Driver phone
        Expanded(child: _PhoneScreen(
          color: const Color(0xFF0D1B2A),
          title: 'DRIVER',
          titleColor: Colors.amber,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.directions_bus_rounded, color: Colors.amber, size: 32),
            const SizedBox(height: 10),
            _AnimTile(label: 'Swarali', status: phase >= 1 ? 'Boarded ✅' : 'Waiting', statusColor: phase >= 1 ? Colors.greenAccent : Colors.white54),
            _AnimTile(label: 'Om', status: phase >= 2 ? 'Boarded ✅' : 'Waiting', statusColor: phase >= 2 ? Colors.greenAccent : Colors.white54),
          ]),
        )),
        // Arrow
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            child: Icon(Icons.sync_alt_rounded, color: phase == 1 ? Colors.blueAccent : Colors.white24, size: 28 + (phase == 1 ? 6 : 0).toDouble()),
          ),
          const SizedBox(height: 6),
          Text('Live', style: TextStyle(color: phase == 1 ? Colors.blueAccent : Colors.white24, fontSize: 10, fontWeight: FontWeight.bold)),
        ]),
        // Parent phone
        Expanded(child: _PhoneScreen(
          color: const Color(0xFF0D1B2A),
          title: 'PARENT',
          titleColor: const Color(0xFF1E88E5),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.person, color: phase >= 1 ? Colors.greenAccent : Colors.orangeAccent, size: 32),
            const SizedBox(height: 8),
            Text(phase == 0 ? '⏳ Waiting' : (phase == 1 ? '🚌 Onboard!' : '✅ Onboard'), style: TextStyle(color: phase >= 1 ? Colors.greenAccent : Colors.orangeAccent, fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            Text(phase >= 1 ? 'ETA to VIT: 8 min' : 'ETA to Pickup: 3 min', style: const TextStyle(color: Colors.purpleAccent, fontSize: 11)),
          ]),
        )),
      ]);
    },
  );
}

class _AnimTile extends StatelessWidget {
  final String label, status; final Color statusColor;
  const _AnimTile({required this.label, required this.status, required this.statusColor});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: Colors.white.withAlpha(10), borderRadius: BorderRadius.circular(10)),
    child: Row(children: [
      const Icon(Icons.person_pin, color: Colors.white38, size: 14),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
      const Spacer(),
      Text(status, style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold)),
    ]),
  );
}

Widget _PhoneScreen({required String title, required Color color, required Color titleColor, required Widget child}) =>
    Container(
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white24, width: 1.5)),
      child: Column(children: [
        Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(title, style: TextStyle(color: titleColor, fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 1.5))),
        Expanded(child: child),
      ]),
    );

// ═══════════════════════════════════════════════════════════════════════
//  WELCOME ANIM
// ═══════════════════════════════════════════════════════════════════════
class _WelcomeAnim extends StatefulWidget {
  const _WelcomeAnim();
  @override State<_WelcomeAnim> createState() => _WelcomeAnimState();
}
class _WelcomeAnimState extends State<_WelcomeAnim> with SingleTickerProviderStateMixin {
  late AnimationController _c;
  @override void initState() { super.initState(); _c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true); }
  @override void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, __) => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Stack(alignment: Alignment.center, children: [
        Container(width: 80 + _c.value * 20, height: 80 + _c.value * 20, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF1E88E5).withAlpha((_c.value * 60).toInt()))),
        const Icon(Icons.security, color: Color(0xFF1E88E5), size: 54),
      ]),
      const SizedBox(height: 16),
      Text('SafeTrack', style: TextStyle(color: Colors.white.withAlpha(180 + (_c.value * 60).toInt()), fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 2)),
      const SizedBox(height: 6),
      const Text('Every journey. Every child. Every second.', style: TextStyle(color: Colors.white38, fontSize: 12)),
    ])),
  );
}

// ═══════════════════════════════════════════════════════════════════════
//  REGISTRATION ANIM
// ═══════════════════════════════════════════════════════════════════════
class _RegistrationAnim extends StatefulWidget {
  const _RegistrationAnim();
  @override State<_RegistrationAnim> createState() => _RegistrationAnimState();
}
class _RegistrationAnimState extends State<_RegistrationAnim> with SingleTickerProviderStateMixin {
  late AnimationController _c;
  @override void initState() { super.initState(); _c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat(reverse: true); }
  @override void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, __) => Padding(
      padding: const EdgeInsets.all(16),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        _FakeFormField('parent@email.com', Icons.email, _c.value, filled: true),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _FakeFormField('Swarali', Icons.child_care, _c.value)),
          const SizedBox(width: 8),
          Expanded(child: _FakeFormField('Ambegaon', Icons.location_on, _c.value)),
        ]),
        const SizedBox(height: 8),
        _FakeFormField('VIT Bibwewadi', Icons.school, _c.value, highlight: true),
        const SizedBox(height: 12),
        AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
          decoration: BoxDecoration(color: const Color(0xFF43A047).withAlpha(150 + (_c.value * 80).toInt()), borderRadius: BorderRadius.circular(12)),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.check_rounded, color: Colors.white, size: 16), SizedBox(width: 6), Text('Register & Join Bus', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))]),
        ),
      ]),
    ),
  );
}

Widget _FakeFormField(String label, IconData icon, double anim, {bool filled = false, bool highlight = false}) =>
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFF1E88E5).withAlpha(30) : Colors.white.withAlpha(15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: highlight ? const Color(0xFF1E88E5).withAlpha(120) : Colors.white.withAlpha(30)),
      ),
      child: Row(children: [
        Icon(icon, color: highlight ? const Color(0xFF1E88E5) : Colors.white38, size: 14),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(color: highlight ? const Color(0xFF1E88E5) : Colors.white54, fontSize: 11, fontWeight: highlight ? FontWeight.bold : FontWeight.normal)),
      ]),
    );

// ═══════════════════════════════════════════════════════════════════════
//  SOS ANIM
// ═══════════════════════════════════════════════════════════════════════
class _SOSAnim extends StatefulWidget {
  const _SOSAnim();
  @override State<_SOSAnim> createState() => _SOSAnimState();
}
class _SOSAnimState extends State<_SOSAnim> with SingleTickerProviderStateMixin {
  late AnimationController _c;
  @override void initState() { super.initState(); _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat(reverse: true); }
  @override void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, __) => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Stack(alignment: Alignment.center, children: [
        Container(width: 90 + _c.value * 30, height: 90 + _c.value * 30, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.red.withAlpha((_c.value * 80).toInt()))),
        Container(width: 70, height: 70, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.red.withAlpha(100))),
        const Text('SOS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 22, letterSpacing: 2)),
      ]),
      const SizedBox(height: 16),
      Text('🚨 EMERGENCY BROADCAST', style: TextStyle(color: Color.lerp(Colors.orange, Colors.red, _c.value), fontSize: 14, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      const Text('All parents notified instantly', style: TextStyle(color: Colors.white38, fontSize: 12)),
    ])),
  );
}

// Util
class _InfoChip extends StatelessWidget {
  final String label, value; final Color color;
  const _InfoChip({required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13)),
    Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10)),
  ]);
}
