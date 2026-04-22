import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class DriverScreen extends StatefulWidget {
  const DriverScreen({Key? key}) : super(key: key);
  @override
  _DriverScreenState createState() => _DriverScreenState();
}

class _DriverScreenState extends State<DriverScreen> with TickerProviderStateMixin {
  bool _isTracking = false;
  String _currentTripStatus = "Waiting to Start";
  StreamSubscription<Position>? _positionStream;
  late AnimationController _pulseController;

  LatLng _currentLocation = const LatLng(18.4529, 73.8340);
  final LatLng _sinhgadLocation = const LatLng(18.4655, 73.8366);
  final LatLng _vitLocation    = const LatLng(18.4636, 73.8682);
  final LatLng _dmartStartLocation = const LatLng(18.4529, 73.8340);

  final Map<String, LatLng> _destinations = {
    'Sinhgad Vadgaon': const LatLng(18.4655, 73.8366),
    'VIT Bibwewadi':   const LatLng(18.4636, 73.8682),
  };
  String _selectedDestination = 'Sinhgad Vadgaon';

  // Students (live stream from Firestore)
  Map<String, LatLng>  _studentStops = {};
  Map<String, String>  _studentDrops = {};
  List<String>         _boardedStudents = [];
  List<String>         _absentStudents  = [];

  List<LatLng>  _routePoints      = [];
  List<LatLng>  _snappedRoadPoints = [];

  final MapController _mapController = MapController();
  final String _busId = 'bus_1';
  bool _hasEnteredGeofence = false;

  // Driver profile
  String _driverName  = 'Driver';
  String _driverPhone = '';
  String _busNumber   = 'BUS-01';
  String _driverAge   = '';

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat(reverse: true);
    _checkLocationPermission();
    _listenToStudents();
    _listenToBusDoc();
    _loadDriverProfile();
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  // ──────────────────────────────────────────────
  //  LOAD DRIVER PROFILE
  // ──────────────────────────────────────────────
  void _loadDriverProfile() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists && mounted) {
      final d = doc.data()!;
      setState(() {
        _driverName  = d['driverName']  ?? 'Driver';
        _driverPhone = d['driverPhone'] ?? '';
        _busNumber   = d['busNumber']   ?? 'BUS-01';
        _driverAge   = d['driverAge']   ?? '';
      });
    }
  }

  // ──────────────────────────────────────────────
  //  LIVE STUDENT LISTENER  (real-time, no reload)
  // ──────────────────────────────────────────────
  void _listenToStudents() {
    FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'Parent')
        .snapshots()
        .listen((snapshot) {
      final Map<String, LatLng> stops = {};
      final Map<String, String> drops = {};
      for (var doc in snapshot.docs) {
        final d = doc.data();
        if (d.containsKey('childName') && d.containsKey('homeLatitude')) {
          final name = d['childName'] as String;
          stops[name] = LatLng((d['homeLatitude'] as num).toDouble(), (d['homeLongitude'] as num).toDouble());
          drops[name] = d.containsKey('dropLocation') ? d['dropLocation'] : 'Sinhgad Vadgaon';
        }
      }
      if (stops.isEmpty) {
        stops.addAll({'Atharva': const LatLng(18.4550, 73.8360), 'Shreya': const LatLng(18.4580, 73.8390)});
        drops.addAll({'Atharva': 'Sinhgad Vadgaon', 'Shreya': 'VIT Bibwewadi'});
      }
      if (mounted) {
        setState(() { _studentStops = stops; _studentDrops = drops; });
        _fetchRoadSnappedRoute();
      }
    });
  }

  // ──────────────────────────────────────────────
  //  BUS DOC LISTENER  (syncs boarded / absent lists)
  // ──────────────────────────────────────────────
  void _listenToBusDoc() {
    FirebaseFirestore.instance.collection('buses').doc(_busId).snapshots().listen((doc) {
      if (!doc.exists || !mounted) return;
      final data = doc.data()!;
      setState(() {
        _boardedStudents = List<String>.from(data['boardedStudents'] ?? []);
        _absentStudents  = List<String>.from(data['absentStudents']  ?? []);
        _currentTripStatus = data['tripStatus'] ?? _currentTripStatus;
      });
    });
  }

  // ──────────────────────────────────────────────
  //  NEAREST-NEIGHBOUR ROUTE OPTIMISER
  // ──────────────────────────────────────────────
  List<LatLng> _getOptimizedRoute() {
    final filtered = _studentStops.entries
        .where((e) => _studentDrops[e.key] == _selectedDestination && !_absentStudents.contains(e.key))
        .map((e) => e.value)
        .toList();

    if (filtered.isEmpty) return [_dmartStartLocation, _destinations[_selectedDestination]!];

    List<LatLng> unvisited = List.from(filtered);
    List<LatLng> optimized = [_dmartStartLocation];
    LatLng current = _dmartStartLocation;
    while (unvisited.isNotEmpty) {
      unvisited.sort((a, b) => const Distance().as(LengthUnit.Meter, current, a).compareTo(const Distance().as(LengthUnit.Meter, current, b)));
      current = unvisited.removeAt(0);
      optimized.add(current);
    }
    optimized.add(_destinations[_selectedDestination]!);
    return optimized;
  }

  // ──────────────────────────────────────────────
  //  OSRM ROAD-SNAPPING
  // ──────────────────────────────────────────────
  Future<void> _fetchRoadSnappedRoute() async {
    final pts = _getOptimizedRoute();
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

  Future<void> _checkLocationPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied) return;
    final pos = await Geolocator.getCurrentPosition();
    if (mounted) setState(() { _currentLocation = LatLng(pos.latitude, pos.longitude); _mapController.move(_currentLocation, 15); });
  }

  // ──────────────────────────────────────────────
  //  TRIP STATUS — writes to Firestore + snackbar
  // ──────────────────────────────────────────────
  void _updateTripStatus(String status) async {
    setState(() => _currentTripStatus = status);
    await FirebaseFirestore.instance.collection('buses').doc(_busId).set({
      'tripStatus': status,
      'statusTimestamp': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(status, style: const TextStyle(fontWeight: FontWeight.bold)),
      backgroundColor: status.contains('SOS') ? Colors.red : const Color(0xFF1565C0),
      behavior: SnackBarBehavior.floating,
    ));
  }

  void _toggleTracking() async {
    if (_isTracking) {
      _positionStream?.cancel();
      await FirebaseFirestore.instance.collection('buses').doc(_busId).set({
        'active': false, 'tripStatus': 'Trip Ended', 'lastUpdate': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      setState(() { _isTracking = false; _currentTripStatus = 'Trip Ended'; _routePoints.clear(); });
    } else {
      setState(() { _isTracking = true; _currentTripStatus = 'In Transit'; _routePoints = [_currentLocation]; _hasEnteredGeofence = false; });
      await FirebaseFirestore.instance.collection('buses').doc(_busId).set({
        'tripStatus': 'In Transit', 'active': true,
        // Publish driver identity so parents can see it
        'driverName':  _driverName,
        'driverPhone': _driverPhone,
        'busNumber':   _busNumber,
        'driverUid':   FirebaseAuth.instance.currentUser?.uid,
        'tripStartTime': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      _positionStream = Geolocator.getPositionStream(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 5)).listen((pos) {
        if (!mounted) return;
        final newPos = LatLng(pos.latitude, pos.longitude);
        final speedKmh = pos.speed * 3.6;
        if (speedKmh > 60) _updateTripStatus('⚠️ OVER SPEED LIMIT! (${speedKmh.toStringAsFixed(0)} km/h)');
        final distSinhgad = const Distance().as(LengthUnit.Meter, newPos, _sinhgadLocation);
        final distVIT     = const Distance().as(LengthUnit.Meter, newPos, _vitLocation);
        if (distSinhgad < 200 && !_hasEnteredGeofence && _selectedDestination.contains('Sinhgad')) {
          _hasEnteredGeofence = true; _updateTripStatus('🏫 Bus arrived at Sinhgad!');
        } else if (distVIT < 200 && !_hasEnteredGeofence && _selectedDestination.contains('VIT')) {
          _hasEnteredGeofence = true; _updateTripStatus('🎓 Bus arrived at VIT!');
        }
        setState(() { _currentLocation = newPos; _routePoints.add(newPos); });
        _mapController.move(newPos, 16);
        FirebaseFirestore.instance.collection('buses').doc(_busId).set({
          'active': true, 'latitude': pos.latitude, 'longitude': pos.longitude,
          'speed': pos.speed, 'lastUpdate': FieldValue.serverTimestamp(),
          'driverUid': FirebaseAuth.instance.currentUser?.uid,
        }, SetOptions(merge: true));
      });
    }
  }

  void _logout() async {
    _positionStream?.cancel();
    if (_isTracking) await FirebaseFirestore.instance.collection('buses').doc(_busId).set({'active': false}, SetOptions(merge: true));
    await FirebaseAuth.instance.signOut();
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
  }

  void _resetDay() async {
    await FirebaseFirestore.instance.collection('buses').doc(_busId).set({
      'absentStudents': [], 'boardedStudents': [], 'tripStatus': 'Waiting to Start',
    }, SetOptions(merge: true));
    setState(() { _routePoints.clear(); });
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Day Reset! Board cleared.'), backgroundColor: Colors.orange));
  }

  // ──────────────────────────────────────────────
  //  MARK STUDENT BOARDED / DROPPED
  // ──────────────────────────────────────────────
  void _openStudentList(String action) async {
    final relevant = _studentStops.keys.where((k) => _studentDrops[k] == _selectedDestination).toList();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _StudentManifestSheet(
        students: relevant,
        boarded: _boardedStudents,
        absent: _absentStudents,
        action: action,
        onSelect: (childName) async {
          Navigator.pop(ctx);
          final now = DateTime.now();
          final timeStr = '${now.hour.toString().padLeft(2,'0')}:${now.minute.toString().padLeft(2,'0')}';
          if (action == 'Boarded') {
            await FirebaseFirestore.instance.collection('buses').doc(_busId).set({
              'boardedStudents': FieldValue.arrayUnion([childName])
            }, SetOptions(merge: true));
            // Auto-log to tripLogs collection
            await FirebaseFirestore.instance.collection('tripLogs').add({
              'childName':  childName,
              'pickup':     _studentDrops[childName] == 'VIT Bibwewadi' ? 'En route to VIT' : 'En route to Sinhgad',
              'drop':       _studentDrops[childName] ?? _selectedDestination,
              'boardedAt':  timeStr,
              'droppedAt':  '—',
              'driverName': _driverName,
              'busNumber':  _busNumber,
              'status':     'In Progress',
              'timestamp':  FieldValue.serverTimestamp(),
            });
            _updateTripStatus('🚌 $childName has boarded the bus!');
          } else {
            await FirebaseFirestore.instance.collection('buses').doc(_busId).set({
              'boardedStudents': FieldValue.arrayRemove([childName])
            }, SetOptions(merge: true));
            // Update existing log if any
            final logs = await FirebaseFirestore.instance.collection('tripLogs')
                .where('childName', isEqualTo: childName)
                .where('status', isEqualTo: 'In Progress')
                .limit(1).get();
            if (logs.docs.isNotEmpty) {
              await logs.docs.first.reference.update({'droppedAt': timeStr, 'status': 'Completed'});
            }
            _updateTripStatus('🏠 $childName safely dropped home!');
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final routePts = _snappedRoadPoints.isNotEmpty ? _snappedRoadPoints : _getOptimizedRoute();
    final isEmergency = _currentTripStatus.contains('SOS') || _currentTripStatus.contains('EMERGENCY');
    final onRoute  = _studentStops.keys.where((k) => _studentDrops[k] == _selectedDestination && !_absentStudents.contains(k)).length;
    final boarded  = _boardedStudents.where((k) => _studentDrops[k] == _selectedDestination).length;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D1B2A),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Row(children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: _isTracking ? Colors.greenAccent : Colors.grey, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          DropdownButton<String>(
            value: _selectedDestination,
            dropdownColor: const Color(0xFF0D1B2A),
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            underline: const SizedBox(),
            icon: const Icon(Icons.expand_more, color: Colors.white),
            onChanged: (v) {
              if (v != null) {
                setState(() { _selectedDestination = v; _snappedRoadPoints.clear(); });
                FirebaseFirestore.instance.collection('buses').doc(_busId).set({'targetDestination': v}, SetOptions(merge: true));
                _fetchRoadSnappedRoute();
              }
            },
            items: _destinations.keys.map((v) => DropdownMenuItem(value: v, child: Text('→ $v'))).toList(),
          ),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _resetDay, tooltip: 'Reset Day'),
          IconButton(
            icon: Icon(isEmergency ? Icons.health_and_safety : Icons.warning_amber_rounded, color: isEmergency ? Colors.greenAccent : Colors.orangeAccent),
            onPressed: () => _updateTripStatus(isEmergency ? 'Crisis Resolved ✅' : '🚨 SOS EMERGENCY! 🚨'),
          ),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: Stack(children: [
        // MAP
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(initialCenter: _currentLocation, initialZoom: 14.5),
          children: [
            TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.example.safetrack'),
            // Planned road-snapped route
            PolylineLayer(polylines: [
              Polyline(points: routePts, color: const Color(0xFF1E88E5), strokeWidth: 5.0),
              Polyline(points: _routePoints, color: Colors.blueGrey.withAlpha(200), strokeWidth: 5.0),
            ]),
            MarkerLayer(markers: [
              // D-Mart depot
              Marker(point: _dmartStartLocation, width: 90, height: 55, child: _MapPin(icon: Icons.store, label: 'D-Mart', color: Colors.teal)),
              // Student stops filtered by route
              ..._studentStops.entries
                  .where((e) => _studentDrops[e.key] == _selectedDestination && !_absentStudents.contains(e.key))
                  .map((e) => Marker(
                    point: e.value, width: 80, height: 55,
                    child: _MapPin(
                      icon: _boardedStudents.contains(e.key) ? Icons.check_circle : Icons.person_pin_circle,
                      label: e.key,
                      color: _boardedStudents.contains(e.key) ? Colors.greenAccent : const Color(0xFF1E88E5),
                    ),
                  )),
              // Destination marker
              Marker(
                point: _destinations[_selectedDestination]!,
                width: 100, height: 60,
                child: _MapPin(
                  icon: _selectedDestination.contains('VIT') ? Icons.account_balance : Icons.school,
                  label: _selectedDestination,
                  color: _selectedDestination.contains('VIT') ? Colors.purpleAccent : Colors.indigoAccent,
                ),
              ),
              // Live bus position
              Marker(point: _currentLocation, width: 56, height: 56, child: AnimatedBuilder(
                animation: _pulseController,
                builder: (_, __) => Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: (isEmergency ? Colors.red : Colors.blue).withAlpha((_pulseController.value * 200).toInt()), blurRadius: 20, spreadRadius: 6)],
                  ),
                  child: Icon(Icons.directions_bus_rounded, color: isEmergency ? Colors.red : Colors.amber, size: 44),
                ),
              )),
            ]),
          ],
        ),

        // TOP STATS BAR
        Positioned(
          top: 12, left: 16, right: 16,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.black.withAlpha(160),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withAlpha(30)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _StatChip(label: 'On Route', value: '$onRoute', icon: Icons.group, color: Colors.blueAccent),
                    _StatChip(label: 'Boarded', value: '$boarded', icon: Icons.check_circle, color: Colors.greenAccent),
                    _StatChip(label: 'Absent', value: '${_absentStudents.length}', icon: Icons.person_off, color: Colors.orangeAccent),
                  ],
                ),
              ),
            ),
          ),
        ),

        // BOTTOM CONTROL PANEL
        Positioned(
          bottom: 0, left: 0, right: 0,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(240),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4))),
                  Padding(padding: const EdgeInsets.only(bottom: 14), child: _DriverProfileCard(name: _driverName, phone: _driverPhone, busNo: _busNumber)),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_isTracking ? 'LIVE • ${_selectedDestination}' : 'Ready to Start', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _isTracking ? const Color(0xFF1E88E5) : Colors.black87)),
                      Text(_currentTripStatus, style: TextStyle(fontSize: 13, color: isEmergency ? Colors.red : Colors.grey.shade600)),
                    ]),
                    ElevatedButton.icon(
                      onPressed: _toggleTracking,
                      icon: Icon(_isTracking ? Icons.stop_rounded : Icons.sensors_rounded),
                      label: Text(_isTracking ? 'Stop Trip' : 'Start Trip'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isTracking ? Colors.red.shade600 : const Color(0xFF1E88E5),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ]),
                  if (_isTracking) ...[
                    const SizedBox(height: 20),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                      _UberActionBtn(icon: Icons.person_add_alt_1_rounded, label: 'Boarded', color: const Color(0xFF1E88E5), onTap: () => _openStudentList('Boarded')),
                      _UberActionBtn(icon: Icons.home_rounded, label: 'Dropped', color: Colors.green.shade600, onTap: () => _openStudentList('Dropped')),
                      _UberActionBtn(icon: Icons.flag_rounded, label: 'All Arrived', color: Colors.indigo, onTap: () => _updateTripStatus('✅ All students safely arrived!')),
                    ]),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

// ──────────────────────────────────────────────
//  STUDENT MANIFEST BOTTOM SHEET
// ──────────────────────────────────────────────
class _StudentManifestSheet extends StatelessWidget {
  final List<String> students, boarded, absent;
  final String action;
  final void Function(String) onSelect;
  const _StudentManifestSheet({required this.students, required this.boarded, required this.absent, required this.action, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 12), decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4))),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text(action == 'Boarded' ? '🚌 Mark Boarded' : '🏠 Mark Dropped', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        ),
        ...students.map((name) {
          final isAbsent  = absent.contains(name);
          final isBoarded = boarded.contains(name);
          Color statusColor = isAbsent ? Colors.grey : (isBoarded ? Colors.green : Colors.blueAccent);
          String statusLabel = isAbsent ? 'Absent' : (isBoarded ? 'Onboard' : 'Waiting');
          return ListTile(
            leading: CircleAvatar(backgroundColor: statusColor.withAlpha(40), child: Icon(isAbsent ? Icons.person_off : (isBoarded ? Icons.check : Icons.person), color: statusColor)),
            title: Text(name, style: TextStyle(fontWeight: FontWeight.bold, decoration: isAbsent ? TextDecoration.lineThrough : null)),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: statusColor.withAlpha(30), borderRadius: BorderRadius.circular(99)),
              child: Text(statusLabel, style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            onTap: isAbsent ? null : () => onSelect(name),
          );
        }),
        const SizedBox(height: 16),
      ]),
    );
  }
}

// ──────────────────────────────────────────────
//  SMALL REUSABLE WIDGETS
// ──────────────────────────────────────────────
class _MapPin extends StatelessWidget {
  final IconData icon; final String label; final Color color;
  const _MapPin({required this.icon, required this.label, required this.color});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, color: color, size: 28, shadows: [Shadow(color: Colors.black54, blurRadius: 6)]),
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(color: Colors.white.withAlpha(220), borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.black87)),
    ),
  ]);
}

class _StatChip extends StatelessWidget {
  final String label, value; final IconData icon; final Color color;
  const _StatChip({required this.label, required this.value, required this.icon, required this.color});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    Row(children: [Icon(icon, color: color, size: 16), const SizedBox(width: 4), Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 18))]),
    Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11)),
  ]);
}

class _UberActionBtn extends StatelessWidget {
  final IconData icon; final String label; final Color color; final VoidCallback onTap;
  const _UberActionBtn({required this.icon, required this.label, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withAlpha(80))),
      child: Row(children: [Icon(icon, color: color, size: 20), const SizedBox(width: 6), Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold))]),
    ),
  );
}

class _DriverProfileCard extends StatelessWidget {
  final String name, phone, busNo;
  const _DriverProfileCard({required this.name, required this.phone, required this.busNo});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(color: const Color(0xFF0D1B2A), borderRadius: BorderRadius.circular(14)),
    child: Row(children: [
      CircleAvatar(radius: 22, backgroundColor: const Color(0xFF1E88E5).withAlpha(40), child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'D', style: const TextStyle(color: Color(0xFF1E88E5), fontWeight: FontWeight.bold, fontSize: 18))),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
        Text(phone.isNotEmpty ? '📞 $phone' : 'No phone set', style: const TextStyle(color: Colors.white54, fontSize: 11)),
      ])),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Colors.amber.withAlpha(30), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.amber.withAlpha(100))),
        child: Column(children: [
          const Text('BUS', style: TextStyle(color: Colors.amber, fontSize: 9, fontWeight: FontWeight.bold)),
          Text(busNo, style: const TextStyle(color: Colors.amber, fontSize: 13, fontWeight: FontWeight.bold)),
        ]),
      ),
    ]),
  );
}
