import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HistoryScreen extends StatefulWidget {
  final String role;
  const HistoryScreen({Key? key, required this.role}) : super(key: key);
  @override
  _HistoryScreenState createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _myChildName = '';

  @override
  void initState() {
    super.initState();
    if (widget.role == 'Parent') _loadChildName();
  }

  Future<void> _loadChildName() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists && mounted) setState(() => _myChildName = doc['childName'] ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D1B2A),
        foregroundColor: Colors.white,
        title: Text(widget.role == 'Parent' ? 'My Child\'s Attendance' : 'Trip History', style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('tripLogs')
            .orderBy('timestamp', descending: true)
            .limit(30)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF1E88E5)));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return _EmptyState(role: widget.role);
          }

          final docs = snapshot.data!.docs;
          // For parents, filter to show only their child's logs
          final filtered = widget.role == 'Parent'
              ? docs.where((d) => (d.data() as Map)['childName'] == _myChildName).toList()
              : docs;

          if (filtered.isEmpty) return _EmptyState(role: widget.role);

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length,
            itemBuilder: (_, i) {
              final d = filtered[i].data() as Map<String, dynamic>;
              return _TripLogCard(data: d, role: widget.role);
            },
          );
        },
      ),
    );
  }
}

class _TripLogCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String role;
  const _TripLogCard({required this.data, required this.role});

  @override
  Widget build(BuildContext context) {
    final childName  = data['childName']    ?? 'Unknown';
    final pickup     = data['pickup']       ?? '—';
    final drop       = data['drop']         ?? '—';
    final boardTime  = data['boardedAt']    ?? '—';
    final droppedAt  = data['droppedAt']    ?? '—';
    final date       = _formatDate(data['timestamp']);
    final status     = data['status']       ?? 'Completed';
    final driverName = data['driverName']   ?? 'N/A';
    final busNo      = data['busNumber']    ?? 'N/A';

    final isToday = date == _formatDate(null, today: true);
    final statusColor = status == 'Completed' ? Colors.greenAccent : Colors.orangeAccent;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1B2A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isToday ? const Color(0xFF1E88E5).withAlpha(80) : Colors.white12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header row
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: statusColor.withAlpha(30), borderRadius: BorderRadius.circular(99)),
            child: Text(status, style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11)),
          ),
          const Spacer(),
          if (isToday) Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: const Color(0xFF1E88E5).withAlpha(40), borderRadius: BorderRadius.circular(99)),
            child: const Text('TODAY', style: TextStyle(color: Color(0xFF1E88E5), fontWeight: FontWeight.bold, fontSize: 10)),
          ),
          const SizedBox(width: 6),
          Text(date, style: const TextStyle(color: Colors.white38, fontSize: 12)),
        ]),
        const SizedBox(height: 12),

        // Child name (only show in driver view for privacy)
        if (role == 'Driver')
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              const Icon(Icons.person, color: Color(0xFF1E88E5), size: 16),
              const SizedBox(width: 6),
              Text(childName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
            ]),
          ),

        // Route
        Row(children: [
          const Icon(Icons.circle, color: Colors.greenAccent, size: 10),
          const SizedBox(width: 8),
          Text(pickup, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ]),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Container(width: 2, height: 16, color: Colors.white12, margin: const EdgeInsets.symmetric(vertical: 2)),
        ),
        Row(children: [
          const Icon(Icons.location_on, color: Colors.purpleAccent, size: 10),
          const SizedBox(width: 8),
          Text(drop, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ]),

        const Divider(color: Colors.white12, height: 20),

        // Times
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          _TimeChip(label: 'Boarded', time: boardTime, color: Colors.blueAccent),
          _TimeChip(label: 'Dropped', time: droppedAt, color: Colors.greenAccent),
          if (role == 'Parent') _TimeChip(label: 'Driver', time: driverName, color: Colors.amber),
          if (role == 'Driver') _TimeChip(label: 'Bus', time: busNo, color: Colors.amber),
        ]),
      ]),
    );
  }

  String _formatDate(dynamic ts, {bool today = false}) {
    final dt = today ? DateTime.now() : (ts != null ? (ts as dynamic).toDate() : DateTime.now());
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

class _TimeChip extends StatelessWidget {
  final String label, time; final Color color;
  const _TimeChip({required this.label, required this.time, required this.color});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
    Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10)),
    const SizedBox(height: 2),
    Text(time, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
  ]);
}

class _EmptyState extends StatelessWidget {
  final String role;
  const _EmptyState({required this.role});
  @override
  Widget build(BuildContext context) => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    const Icon(Icons.history_toggle_off_rounded, color: Colors.white12, size: 80),
    const SizedBox(height: 20),
    Text(role == 'Parent' ? 'No trip records yet' : 'No trips logged yet', style: const TextStyle(color: Colors.white38, fontSize: 18, fontWeight: FontWeight.bold)),
    const SizedBox(height: 8),
    const Text('Trip history will appear here after the\nfirst completed journey.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white24, fontSize: 13)),
  ]));
}
