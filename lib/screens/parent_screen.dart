import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

class ParentScreen extends StatefulWidget {
  const ParentScreen({Key? key}) : super(key: key);
  @override
  _ParentScreenState createState() => _ParentScreenState();
}

class _ParentScreenState extends State<ParentScreen> with TickerProviderStateMixin {
  final String _busId = 'bus_1';
  final MapController _mapController = MapController();
  late AnimationController _pulseController;

  final Map<String, LatLng> _destinations = {
    'Sinhgad Vadgaon': const LatLng(18.4655, 73.8366),
    'VIT Bibwewadi':   const LatLng(18.4636, 73.8682),
  };

  final LatLng _dmartStartLocation = const LatLng(18.4529, 73.8340);
  Map<String, LatLng> _studentStops = {};
  Map<String, String> _studentDrops = {};
  List<String> _boardedStudents = [];

  String _previousStatus = '';
  List<LatLng> _busRoute = [];
  List<LatLng> _snappedRoadPoints = [];
  String _cachedDriverTarget = '';

  // My profile
  String _myChildName = 'Loading...';
  String _myPickup    = 'Loading...';
  String _myDrop      = 'Loading...';
  LatLng? _myDropLatLng;
  LatLng? _myHomeLatLng;
  String _myBoardedTime = ''; // Set once boarding happens

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
    _loadMyProfile();
    _listenToStudents();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _loadMyProfile() async {
    final uid  = FirebaseAuth.instance.currentUser!.uid;
    final doc  = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists && mounted) {
      final d = doc.data()!;
      setState(() {
        _myChildName = d['childName']  ?? 'Unknown Passenger';
        _myPickup    = d['pickupLocationName'] ?? 'Unknown Pickup';
        _myDrop      = d['dropLocation'] ?? 'Sinhgad Vadgaon';
        _myDropLatLng = _destinations[_myDrop];
        if (d.containsKey('homeLatitude')) {
          _myHomeLatLng = LatLng((d['homeLatitude'] as num).toDouble(), (d['homeLongitude'] as num).toDouble());
        }
      });
    }
  }

  void _listenToStudents() {
    FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'Parent').snapshots().listen((snapshot) {
      final Map<String, LatLng> stops = {};
      final Map<String, String> drops = {};
      for (var doc in snapshot.docs) {
        final d = doc.data();
        if (d.containsKey('childName') && d.containsKey('homeLatitude')) {
          final n = d['childName'] as String;
          stops[n] = LatLng((d['homeLatitude'] as num).toDouble(), (d['homeLongitude'] as num).toDouble());
          drops[n] = d['dropLocation'] ?? 'Sinhgad Vadgaon';
        }
      }
      if (stops.isEmpty) {
        stops.addAll({'Atharva': const LatLng(18.455, 73.836), 'Shreya': const LatLng(18.458, 73.839)});
        drops.addAll({'Atharva': 'Sinhgad Vadgaon', 'Shreya': 'VIT Bibwewadi'});
      }
      if (mounted) setState(() { _studentStops = stops; _studentDrops = drops; });
    });
  }

  List<LatLng> _getOptimizedRoute(String driverRoute) {
    final filtered = _studentStops.entries
        .where((e) => _studentDrops[e.key] == driverRoute)
        .map((e) => e.value)
        .toList();

    if (filtered.isEmpty) return [_dmartStartLocation, _destinations[driverRoute] ?? _destinations['Sinhgad Vadgaon']!];
    List<LatLng> unvisited = List.from(filtered);
    List<LatLng> optimized = [_dmartStartLocation];
    LatLng current = _dmartStartLocation;
    while (unvisited.isNotEmpty) {
      unvisited.sort((a, b) => const Distance().as(LengthUnit.Meter, current, a).compareTo(const Distance().as(LengthUnit.Meter, current, b)));
      current = unvisited.removeAt(0);
      optimized.add(current);
    }
    optimized.add(_destinations[driverRoute] ?? _destinations['Sinhgad Vadgaon']!);
    return optimized;
  }

  Future<void> _fetchRoadSnappedRoute(String driverRoute) async {
    final pts = _getOptimizedRoute(driverRoute);
    if (pts.length < 2) return;
    final coords = pts.map((p) => '${p.longitude},${p.latitude}').join(';');
    try {
      final res = await http.get(Uri.parse('http://router.project-osrm.org/route/v1/driving/$coords?geometries=geojson'));
      if (res.statusCode == 200) {
        final body = json.decode(res.body);
        if ((body['routes'] as List).isNotEmpty) {
          final List raw = body['routes'][0]['geometry']['coordinates'];
          if (mounted) setState(() => _snappedRoadPoints = raw.map((c) => LatLng(c[1], c[0])).toList());
          return;
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _snappedRoadPoints = pts);
  }

  void _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
  }

  void _markAbsent() {
    final kids = _studentStops.keys.toList();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, margin: const EdgeInsets.symmetric(vertical: 12), decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4))),
          const Text('Mark Child Absent Today', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...kids.map((name) => ListTile(
            leading: const CircleAvatar(backgroundColor: Color(0xFFFFEBEE), child: Icon(Icons.event_busy, color: Colors.red)),
            title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              Navigator.pop(ctx);
              await FirebaseFirestore.instance.collection('buses').doc(_busId).set({
                'absentStudents': FieldValue.arrayUnion([name])
              }, SetOptions(merge: true));
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$name marked absent.'), backgroundColor: Colors.orange));
            },
          )),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('SafeTrack – $_myChildName', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        actions: [
          TextButton.icon(
            onPressed: _markAbsent,
            icon: const Icon(Icons.event_busy, color: Colors.white),
            label: const Text('Absent', style: TextStyle(color: Colors.white)),
          ),
          IconButton(icon: const Icon(Icons.logout, color: Colors.white), onPressed: _logout),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('buses').doc(_busId).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return _OfflineScreen(myChildName: _myChildName, myPickup: _myPickup, myDrop: _myDrop);
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final bool isActive    = data['active'] ?? false;
          final String tripStatus  = data['tripStatus'] ?? 'Waiting';
          final String driverTarget = data['targetDestination'] ?? 'Sinhgad Vadgaon';
          final bool isMyRoute   = (driverTarget == _myDrop);
          final bool isEmergency = tripStatus.contains('SOS') || tripStatus.contains('EMERGENCY');

          // Driver info from bus doc
          final String driverName  = data['driverName']  ?? 'Driver On Duty';
          final String driverPhone = data['driverPhone'] ?? 'N/A';
          final String busNumber   = data['busNumber']   ?? 'BUS-01';

          _boardedStudents = List<String>.from(data['boardedStudents'] ?? []);
          final bool isChildOnboard = _boardedStudents.contains(_myChildName);

          // Record boarding time (once)
          if (isChildOnboard && _myBoardedTime.isEmpty) {
            final now = DateTime.now();
            _myBoardedTime = '${now.hour.toString().padLeft(2,'0')}:${now.minute.toString().padLeft(2,'0')}';
          } else if (!isChildOnboard) {
            _myBoardedTime = '';
          }

          // Show snackbar for new driver status
          if (tripStatus != _previousStatus && !['In Transit', 'Trip Ended', 'Waiting to Start'].contains(tripStatus)) {
            _previousStatus = tripStatus;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Row(children: [
                  Icon(isEmergency ? Icons.warning_rounded : Icons.notifications_active_rounded, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(child: Text(tripStatus, style: const TextStyle(fontWeight: FontWeight.bold))),
                ]),
                backgroundColor: isEmergency ? Colors.red : const Color(0xFF1E88E5),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 5),
              ));
            });
          }

          // Refetch snapped route if driver switched destination
          if (driverTarget != _cachedDriverTarget) {
            _cachedDriverTarget = driverTarget;
            _snappedRoadPoints.clear();
            WidgetsBinding.instance.addPostFrameCallback((_) => _fetchRoadSnappedRoute(driverTarget));
          }

          if (!isActive || !data.containsKey('latitude')) {
            _busRoute.clear();
            return _OfflineScreen(myChildName: _myChildName, myPickup: _myPickup, myDrop: _myDrop);
          }

          final lat = (data['latitude'] as num).toDouble();
          final lng = (data['longitude'] as num).toDouble();
          final liveLocation = LatLng(lat, lng);

          // Two-phase targeting: before boarding → track to my *house*; after boarding → track to *college*
          LatLng targetLocation;
          String segmentLabel;
          if (isChildOnboard || _myHomeLatLng == null) {
            targetLocation = _myDropLatLng ?? _destinations['Sinhgad Vadgaon']!;
            segmentLabel   = 'to ${_myDrop}';
          } else {
            targetLocation = _myHomeLatLng!;
            segmentLabel   = 'to Pickup';
          }

          final distM = const Distance().as(LengthUnit.Meter, liveLocation, targetLocation).toDouble();
          final distText = distM > 1000 ? '${(distM / 1000).toStringAsFixed(1)} km' : '${distM.toStringAsFixed(0)} m';
          final speedKmh = ((data['speed'] as num?)?.toDouble() ?? 0) * 3.6;
          String etaText = '—';
          if (!isMyRoute) {
            etaText = 'Other Route';
          } else if (distM <= 50) {
            etaText = 'Arrived!';
          } else if (speedKmh > 3) {
            etaText = '${((distM / 1000) / speedKmh * 60).toStringAsFixed(0)} min';
          }

          if (_busRoute.isEmpty || _busRoute.last.latitude != lat || _busRoute.last.longitude != lng) {
            _busRoute.add(liveLocation);
          }
          WidgetsBinding.instance.addPostFrameCallback((_) {
            try { _mapController.move(liveLocation, 15.5); } catch (_) {}
          });

          final routePts = _snappedRoadPoints.isNotEmpty ? _snappedRoadPoints : _getOptimizedRoute(driverTarget);

          return Stack(children: [
            // ── MAP ──
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(initialCenter: liveLocation, initialZoom: 15.5),
              children: [
                TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.example.safetrack'),
                PolylineLayer(polylines: [
                  Polyline(points: routePts, color: isMyRoute ? const Color(0xFF1E88E5) : Colors.grey, strokeWidth: 5),
                  Polyline(points: _busRoute, color: Colors.blueGrey.withAlpha(200), strokeWidth: 4),
                ]),
                MarkerLayer(markers: [
                  Marker(point: _dmartStartLocation, width: 90, height: 55, child: const _MapPin(icon: Icons.store, label: 'D-Mart', color: Colors.teal)),
                  // PRIVACY: Only show MY child's stop, not other children
                  if (_myHomeLatLng != null)
                    Marker(
                      point: _myHomeLatLng!, width: 80, height: 55,
                      child: _MapPin(
                        icon: isChildOnboard ? Icons.check_circle : Icons.home_rounded,
                        label: 'My Stop',
                        color: isChildOnboard ? Colors.greenAccent : Colors.orangeAccent,
                      ),
                    ),
                  Marker(
                    point: _destinations[driverTarget] ?? _destinations['Sinhgad Vadgaon']!,
                    width: 100, height: 60,
                    child: _MapPin(icon: driverTarget.contains('VIT') ? Icons.account_balance : Icons.school, label: driverTarget, color: driverTarget.contains('VIT') ? Colors.purpleAccent : Colors.indigoAccent),
                  ),
                  // Animated bus icon
                  Marker(point: liveLocation, width: 60, height: 60, child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (_, __) => Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: (isEmergency ? Colors.red : Colors.amber).withAlpha((_pulseController.value * 180).toInt()), blurRadius: 20, spreadRadius: 8)],
                      ),
                      child: Icon(Icons.directions_bus_rounded, color: isEmergency ? Colors.red : Colors.amber, size: 46),
                    ),
                  )),
                ]),
              ],
            ),

            // ── PASSENGER HEADER ──
            Positioned(
              top: 0, left: 0, right: 0,
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: Container(
                    padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8, left: 16, right: 16, bottom: 12),
                    decoration: BoxDecoration(color: Colors.black.withAlpha(180)),
                    child: Row(children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: isChildOnboard ? Colors.green.withAlpha(50) : Colors.white12,
                        child: Icon(isChildOnboard ? Icons.check : Icons.person, color: isChildOnboard ? Colors.greenAccent : Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_myChildName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                        Text('Pickup: $_myPickup', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                      ])),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(isChildOnboard ? '✅ Onboard' : '⏳ Waiting', style: TextStyle(color: isChildOnboard ? Colors.greenAccent : Colors.orangeAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                        Text('→ $_myDrop', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                      ]),
                    ]),
                  ),
                ),
              ),
            ),

            // ── BOTTOM INFO CARD ──
            Positioned(
              bottom: 0, left: 0, right: 0,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                    decoration: BoxDecoration(color: Colors.white.withAlpha(230), borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 14), decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4))),

                      // ── DRIVER INFO CARD ──
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(color: const Color(0xFF0D1B2A), borderRadius: BorderRadius.circular(14)),
                        child: Row(children: [
                          CircleAvatar(radius: 20, backgroundColor: Colors.amber.withAlpha(40), child: Text(driverName.isNotEmpty ? driverName[0].toUpperCase() : 'D', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 16))),
                          const SizedBox(width: 12),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(driverName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                            Text('📞 $driverPhone', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                          ])),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                            decoration: BoxDecoration(color: Colors.amber.withAlpha(25), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.amber.withAlpha(80))),
                            child: Column(children: [
                              const Text('BUS', style: TextStyle(color: Colors.amber, fontSize: 8, fontWeight: FontWeight.bold)),
                              Text(busNumber, style: const TextStyle(color: Colors.amber, fontSize: 11, fontWeight: FontWeight.bold)),
                            ]),
                          ),
                        ]),
                      ),

                      // ── BOARDING TIME CHIP ──
                      if (_myBoardedTime.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(color: Colors.green.withAlpha(20), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.greenAccent.withAlpha(80))),
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            const Icon(Icons.check_circle, color: Colors.greenAccent, size: 16),
                            const SizedBox(width: 8),
                            Text('$_myChildName boarded at $_myBoardedTime', style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                          ]),
                        ),
                      Row(children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: 10, height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isEmergency ? Colors.red : (isActive ? Colors.green : Colors.grey),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(
                          isEmergency ? '🚨 EMERGENCY: $tripStatus' : tripStatus,
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: isEmergency ? Colors.red : Colors.black87),
                        )),
                        if (!isMyRoute) Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: Colors.orange.withAlpha(30), borderRadius: BorderRadius.circular(99)),
                          child: Text('Other Route', style: const TextStyle(color: Colors.orange, fontSize: 11, fontWeight: FontWeight.bold)),
                        ),
                      ]),

                      const SizedBox(height: 14),

                      // Metrics
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        _MetricTile(label: 'Speed', value: '${speedKmh.toStringAsFixed(0)} km/h', color: speedKmh > 60 ? Colors.red : Colors.green),
                        _MetricTile(label: 'Distance', value: distText, color: Colors.blueAccent),
                        _MetricTile(label: 'ETA ($segmentLabel)', value: etaText, color: Colors.purple),
                      ]),
                    ]),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

// ──────────────────────────────────────────────
//  OFFLINE SCREEN
// ──────────────────────────────────────────────
class _OfflineScreen extends StatelessWidget {
  final String myChildName, myPickup, myDrop;
  const _OfflineScreen({required this.myChildName, required this.myPickup, required this.myDrop});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0D1B2A), Color(0xFF1E3A5F)])),
      child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.directions_bus_outlined, color: Colors.white24, size: 80),
        const SizedBox(height: 20),
        const Text('Bus is Offline', style: TextStyle(color: Colors.white70, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text('Tracking will begin when the driver starts.', style: TextStyle(color: Colors.white38, fontSize: 14)),
        const SizedBox(height: 40),
        _InfoRow(icon: Icons.person, label: 'Passenger', value: myChildName),
        _InfoRow(icon: Icons.my_location, label: 'Pickup', value: myPickup),
        _InfoRow(icon: Icons.school, label: 'Drop', value: myDrop),
      ])),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon; final String label, value;
  const _InfoRow({required this.icon, required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 40),
    child: Row(children: [
      Icon(icon, color: Colors.white38, size: 18),
      const SizedBox(width: 10),
      Text('$label: ', style: const TextStyle(color: Colors.white38, fontSize: 13)),
      Text(value, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 13)),
    ]),
  );
}

// ──────────────────────────────────────────────
//  SHARED WIDGETS
// ──────────────────────────────────────────────
class _MapPin extends StatelessWidget {
  final IconData icon; final String label; final Color color;
  const _MapPin({required this.icon, required this.label, required this.color});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, color: color, size: 28, shadows: const [Shadow(color: Colors.black54, blurRadius: 6)]),
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(color: Colors.white.withAlpha(220), borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.black87)),
    ),
  ]);
}

class _MetricTile extends StatelessWidget {
  final String label, value; final Color color;
  const _MetricTile({required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
    Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 18)),
    Text(label, style: const TextStyle(color: Colors.black45, fontSize: 11)),
  ]);
}
