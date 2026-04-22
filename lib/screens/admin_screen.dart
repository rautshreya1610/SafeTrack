import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({Key? key}) : super(key: key);
  @override
  _AdminScreenState createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;
  String _search = '';

  @override
  void initState() { super.initState(); _tab = TabController(length: 3, vsync: this); }
  @override
  void dispose() { _tab.dispose(); super.dispose(); }

  Future<void> _approveDriver(String uid) async {
    await FirebaseFirestore.instance.collection('users').doc(uid).update({
      'status': 'approved', 'licenseVerified': true,
    });
    _snack('✅ Driver approved & verified!', Colors.green);
  }

  Future<void> _rejectUser(String uid) async {
    await FirebaseFirestore.instance.collection('users').doc(uid).update({'status': 'rejected'});
    _snack('❌ User rejected', Colors.red);
  }

  Future<void> _approveParent(String uid, bool feesPaid) async {
    await FirebaseFirestore.instance.collection('users').doc(uid).update({
      'status': 'approved', 'feesPaid': feesPaid,
    });
    _snack(feesPaid ? '✅ Parent approved with fees paid!' : '✅ Parent approved (fees pending)', Colors.green);
  }

  Future<void> _toggleFees(String uid, bool current) async {
    await FirebaseFirestore.instance.collection('users').doc(uid).update({'feesPaid': !current});
    _snack(!current ? '💰 Fees marked as PAID — parent can now access portal' : '🚫 Fees marked as UNPAID — portal access blocked', !current ? Colors.green : Colors.orange);
  }

  void _snack(String msg, Color color) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(msg), backgroundColor: color, behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D1B2A),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        title: const Row(children: [
          Icon(Icons.shield_rounded, color: Color(0xFF1E88E5), size: 22),
          SizedBox(width: 10),
          Text('SafeTrack Admin', style: TextStyle(fontWeight: FontWeight.bold)),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (mounted) Navigator.pushReplacementNamed(context, '/login');
            }),
        ],
        bottom: TabBar(
          controller: _tab,
          indicatorColor: const Color(0xFF1E88E5),
          labelColor: const Color(0xFF1E88E5),
          unselectedLabelColor: Colors.white38,
          tabs: const [
            Tab(icon: Icon(Icons.pending_actions_rounded, size: 18), text: 'PENDING'),
            Tab(icon: Icon(Icons.directions_bus_rounded,  size: 18), text: 'DRIVERS'),
            Tab(icon: Icon(Icons.family_restroom_rounded, size: 18), text: 'PARENTS'),
          ],
        ),
      ),
      body: Column(children: [
        _StatsBar(),
        // Search
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: TextField(
            onChanged: (v) => setState(() => _search = v.toLowerCase()),
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Search by name or email…',
              hintStyle: const TextStyle(color: Colors.white38),
              prefixIcon: const Icon(Icons.search, color: Colors.white38),
              filled: true, fillColor: const Color(0xFF0D1B2A),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ),
        Expanded(child: TabBarView(
          controller: _tab,
          children: [
            _PendingList(search: _search, onApproveDriver: _approveDriver, onApproveParent: _approveParent, onReject: _rejectUser),
            _DriverList( search: _search, onReject: _rejectUser),
            _ParentList( search: _search, onToggleFees: _toggleFees, onReject: _rejectUser),
          ],
        )),
      ]),
    );
  }
}

// ─────────────────────────────
//  STATS BAR
// ─────────────────────────────
class _StatsBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot>(
    stream: FirebaseFirestore.instance.collection('users').snapshots(),
    builder: (_, snap) {
      if (!snap.hasData) return const SizedBox.shrink();
      final docs      = snap.data!.docs.map((d) => d.data() as Map<String, dynamic>).toList();
      final pending   = docs.where((d) => d['status'] == 'pending').length;
      final drivers   = docs.where((d) => d['role']   == 'Driver').length;
      final parents   = docs.where((d) => d['role']   == 'Parent').length;
      final paidFees  = docs.where((d) => d['role']   == 'Parent' && d['feesPaid'] == true).length;
      return Container(
        color: const Color(0xFF0D1B2A),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _Stat('⏳ Pending', pending.toString(),  Colors.orange),
          _Stat('🚌 Drivers', drivers.toString(),  Colors.blueAccent),
          _Stat('👨‍👩‍👧 Parents', parents.toString(),  Colors.purpleAccent),
          _Stat('💰 Fees Paid', '$paidFees/$parents', Colors.greenAccent),
        ]),
      );
    },
  );
}

class _Stat extends StatelessWidget {
  final String label, value; final Color color;
  const _Stat(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) => Column(children: [
    Text(value, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold)),
    Text(label,  style: const TextStyle(color: Colors.white38, fontSize: 10)),
  ]);
}

// ─────────────────────────────
//  PENDING TAB
// ─────────────────────────────
class _PendingList extends StatelessWidget {
  final String search;
  final Future<void> Function(String) onApproveDriver;
  final Future<void> Function(String, bool) onApproveParent;
  final Future<void> Function(String) onReject;
  const _PendingList({required this.search, required this.onApproveDriver, required this.onApproveParent, required this.onReject});

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot>(
    stream: FirebaseFirestore.instance.collection('users').where('status', isEqualTo: 'pending').snapshots(),
    builder: (_, snap) {
      if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: Color(0xFF1E88E5)));
      if (!snap.hasData || snap.data!.docs.isEmpty) return _empty('No pending approvals 🎉', 'All users have been reviewed.');
      var docs = _filterDocs(snap.data!.docs, search);
      if (docs.isEmpty) return _empty('No results', 'Try a different search.');
      return ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: docs.length,
        itemBuilder: (_, i) {
          final uid  = docs[i].id;
          final data = docs[i].data() as Map<String, dynamic>;
          final role = data['role'] as String? ?? 'Parent';
          return _PendingCard(uid: uid, data: data, role: role,
            onApproveDriver: onApproveDriver, onApproveParent: onApproveParent, onReject: onReject);
        },
      );
    },
  );
}

class _PendingCard extends StatefulWidget {
  final String uid, role;
  final Map<String, dynamic> data;
  final Future<void> Function(String) onApproveDriver;
  final Future<void> Function(String, bool) onApproveParent;
  final Future<void> Function(String) onReject;
  const _PendingCard({required this.uid, required this.data, required this.role,
    required this.onApproveDriver, required this.onApproveParent, required this.onReject});
  @override State<_PendingCard> createState() => _PendingCardState();
}

class _PendingCardState extends State<_PendingCard> {
  bool _feesPaid = false;

  @override
  Widget build(BuildContext context) {
    final isDriver = widget.role == 'Driver';
    final name  = isDriver ? (widget.data['driverName'] ?? 'Driver') : 'Parent of ${widget.data['childName'] ?? '?'}';
    final email = widget.data['email'] ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1B2A), borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.withAlpha(60))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header
        Row(children: [
          CircleAvatar(radius: 20,
            backgroundColor: (isDriver ? Colors.amber : Colors.purple).withAlpha(30),
            child: Text(name[0].toUpperCase(), style: TextStyle(color: isDriver ? Colors.amber : Colors.purpleAccent, fontWeight: FontWeight.bold))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
            Text(email, style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ])),
          _roleBadge(widget.role),
        ]),
        const SizedBox(height: 12),
        // Details
        if (isDriver) _driverDetails(widget.data)
        else          _parentDetails(widget.data),
        const SizedBox(height: 12),
        // For parents — fee toggle before approving
        if (!isDriver) Row(children: [
          const Icon(Icons.account_balance_wallet_rounded, color: Colors.amber, size: 16),
          const SizedBox(width: 8),
          const Text('Bus Fees Paid?', style: TextStyle(color: Colors.white70, fontSize: 13)),
          const Spacer(),
          Switch(
            value: _feesPaid,
            activeColor: Colors.greenAccent,
            onChanged: (v) => setState(() => _feesPaid = v),
          ),
          Text(_feesPaid ? 'YES ✅' : 'NO ❌', style: TextStyle(color: _feesPaid ? Colors.greenAccent : Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 12)),
        ]),
        if (!isDriver) const SizedBox(height: 10),
        // Actions
        Row(children: [
          Expanded(child: _actionBtn(
            isDriver ? '✅ Approve Driver' : '✅ Approve Parent',
            Colors.greenAccent,
            () => isDriver ? widget.onApproveDriver(widget.uid) : widget.onApproveParent(widget.uid, _feesPaid),
          )),
          const SizedBox(width: 10),
          _rejectBtn(() => widget.onReject(widget.uid)),
        ]),
      ]),
    );
  }
}

// ─────────────────────────────
//  DRIVER LIST TAB
// ─────────────────────────────
class _DriverList extends StatelessWidget {
  final String search;
  final Future<void> Function(String) onReject;
  const _DriverList({required this.search, required this.onReject});

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot>(
    stream: FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'Driver').snapshots(),
    builder: (_, snap) {
      if (!snap.hasData || snap.data!.docs.isEmpty) return _empty('No drivers registered yet.','');
      final docs = _filterDocs(snap.data!.docs, search);
      return ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: docs.length,
        itemBuilder: (_, i) {
          final uid  = docs[i].id;
          final data = docs[i].data() as Map<String, dynamic>;
          final status   = data['status']   as String? ?? 'pending';
          final verified = data['licenseVerified'] as bool? ?? false;
          return _InfoCard(
            avatar: (data['driverName'] ?? 'D')[0].toUpperCase(),
            avatarColor: Colors.amber,
            title: data['driverName'] ?? 'Unknown',
            subtitle: data['email'] ?? '',
            badge: status,
            badgeColor: status == 'approved' ? Colors.greenAccent : status == 'rejected' ? Colors.redAccent : Colors.orange,
            details: [
              _kv('📞 Phone', data['driverPhone'] ?? '—'),
              _kv('🚌 Bus No', data['busNumber'] ?? '—'),
              _kv('🪪 License', verified ? '✅ Verified' : '⏳ Pending'),
            ],
            extraWidget: null,
          );
        },
      );
    },
  );
  String get role => '';
}

// ─────────────────────────────
//  PARENT LIST TAB
// ─────────────────────────────
class _ParentList extends StatelessWidget {
  final String search;
  final Future<void> Function(String, bool) onToggleFees;
  final Future<void> Function(String) onReject;
  const _ParentList({required this.search, required this.onToggleFees, required this.onReject});

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot>(
    stream: FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'Parent').snapshots(),
    builder: (_, snap) {
      if (!snap.hasData || snap.data!.docs.isEmpty) return _empty('No parents registered yet.','');
      final docs = _filterDocs(snap.data!.docs, search);
      return ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: docs.length,
        itemBuilder: (_, i) {
          final uid      = docs[i].id;
          final data     = docs[i].data() as Map<String, dynamic>;
          final feesPaid = data['feesPaid'] as bool? ?? false;
          final status   = data['status']   as String? ?? 'pending';
          return _ParentCard(uid: uid, data: data, feesPaid: feesPaid, status: status, onToggleFees: onToggleFees);
        },
      );
    },
  );
}

class _ParentCard extends StatelessWidget {
  final String uid, status;
  final Map<String, dynamic> data;
  final bool feesPaid;
  final Future<void> Function(String, bool) onToggleFees;
  const _ParentCard({required this.uid, required this.data, required this.feesPaid, required this.status, required this.onToggleFees});

  @override
  Widget build(BuildContext context) {
    final childName = data['childName'] ?? '—';
    final email     = data['email'] ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1B2A), borderRadius: BorderRadius.circular(16),
        border: Border.all(color: feesPaid ? Colors.greenAccent.withAlpha(40) : Colors.redAccent.withAlpha(40))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(radius: 20, backgroundColor: Colors.purple.withAlpha(30),
            child: Text(childName[0].toUpperCase(), style: const TextStyle(color: Colors.purpleAccent, fontWeight: FontWeight.bold))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Parent of $childName', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
            Text(email, style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ])),
          _roleBadge(status == 'approved' ? '✅ Active' : status == 'pending' ? '⏳ Pending' : '❌ Rejected',
            status == 'approved' ? Colors.greenAccent : status == 'pending' ? Colors.orange : Colors.redAccent),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          _kv('📍 Pickup', data['pickupLocationName'] ?? '—'),
          const SizedBox(width: 20),
          _kv('🏫 Drop', data['dropLocation'] ?? '—'),
        ]),
        const Divider(color: Colors.white12, height: 20),
        // Fee toggle
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: feesPaid ? Colors.green.withAlpha(20) : Colors.red.withAlpha(20),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: feesPaid ? Colors.greenAccent.withAlpha(80) : Colors.redAccent.withAlpha(80))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(feesPaid ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: feesPaid ? Colors.greenAccent : Colors.redAccent, size: 14),
              const SizedBox(width: 6),
              Text(feesPaid ? 'Fees PAID — Portal Active' : 'Fees UNPAID — Portal Blocked',
                style: TextStyle(color: feesPaid ? Colors.greenAccent : Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold)),
            ]),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => onToggleFees(uid, feesPaid),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: feesPaid ? Colors.red.withAlpha(20) : Colors.green.withAlpha(20),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: feesPaid ? Colors.redAccent.withAlpha(60) : Colors.greenAccent.withAlpha(60))),
              child: Text(feesPaid ? 'Mark Unpaid' : 'Mark as Paid',
                style: TextStyle(color: feesPaid ? Colors.redAccent : Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ),
        ]),
      ]),
    );
  }
}

// ─────────────────────────────
//  SHARED HELPERS & WIDGETS
// ─────────────────────────────
Widget _roleBadge(String label, [Color color = Colors.amber]) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(99), border: Border.all(color: color.withAlpha(60))),
  child: Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
);

Widget _driverDetails(Map<String, dynamic> d) => Wrap(spacing: 20, runSpacing: 6, children: [
  _kv('📞 Phone',    d['driverPhone'] ?? '—'),
  _kv('🚌 Bus',    d['busNumber']   ?? '—'),
  _kv('🎂 Age',     d['driverAge']  ?? '—'),
]);

Widget _parentDetails(Map<String, dynamic> d) => Wrap(spacing: 20, runSpacing: 6, children: [
  _kv('👶 Child',   d['childName']          ?? '—'),
  _kv('📍 Pickup',  d['pickupLocationName'] ?? '—'),
  _kv('🏫 Drop',   d['dropLocation']        ?? '—'),
]);

Widget _kv(String k, String v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
  Text(k, style: const TextStyle(color: Colors.white24, fontSize: 9)),
  Text(v, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
]);

Widget _actionBtn(String label, Color color, VoidCallback onTap) => GestureDetector(
  onTap: onTap,
  child: Container(
    padding: const EdgeInsets.symmetric(vertical: 10),
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withAlpha(80))),
    child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
  ),
);

Widget _rejectBtn(VoidCallback onTap) => GestureDetector(
  onTap: onTap,
  child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    decoration: BoxDecoration(color: Colors.red.withAlpha(15), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.redAccent.withAlpha(60))),
    child: const Text('Reject', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
  ),
);

List<QueryDocumentSnapshot> _filterDocs(List<QueryDocumentSnapshot> docs, String search) {
  if (search.isEmpty) return docs;
  return docs.where((d) {
    final data  = d.data() as Map<String, dynamic>;
    final name  = (data['driverName'] ?? data['childName'] ?? '').toString().toLowerCase();
    final email = (data['email'] ?? '').toString().toLowerCase();
    return name.contains(search) || email.contains(search);
  }).toList();
}

Widget _empty(String title, String sub) => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
  const Icon(Icons.people_outline, color: Colors.white12, size: 60),
  const SizedBox(height: 14),
  Text(title, style: const TextStyle(color: Colors.white38, fontSize: 17, fontWeight: FontWeight.bold)),
  if (sub.isNotEmpty) Text(sub, style: const TextStyle(color: Colors.white24, fontSize: 13)),
]));

// Dummy class used by _InfoCard (simple non-interactive display card)
class _InfoCard extends StatelessWidget {
  final String avatar, title, subtitle, badge;
  final Color avatarColor, badgeColor;
  final List<Widget> details;
  final Widget? extraWidget;
  const _InfoCard({required this.avatar, required this.avatarColor, required this.title,
    required this.subtitle, required this.badge, required this.badgeColor,
    required this.details, required this.extraWidget});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: const Color(0xFF0D1B2A), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white12)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        CircleAvatar(radius: 20, backgroundColor: avatarColor.withAlpha(30),
          child: Text(avatar, style: TextStyle(color: avatarColor, fontWeight: FontWeight.bold))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
          Text(subtitle, style: const TextStyle(color: Colors.white38, fontSize: 11)),
        ])),
        if (badge.isNotEmpty) _roleBadge(badge, badgeColor),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 20, runSpacing: 6, children: details),
      if (extraWidget != null) ...[const SizedBox(height: 10), extraWidget!],
    ]),
  );
}
