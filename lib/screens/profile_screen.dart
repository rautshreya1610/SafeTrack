import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ProfileScreen extends StatefulWidget {
  final String role;
  const ProfileScreen({Key? key, required this.role}) : super(key: key);
  @override
  _ProfileScreenState createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic> _data = {};
  bool _loading = true;
  bool _editing = false;

  // Edit controllers
  final _childNameCtrl  = TextEditingController();
  final _driverNameCtrl = TextEditingController();
  final _phoneCtrl      = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists && mounted) {
      setState(() {
        _data = doc.data()!;
        _loading = false;
        _childNameCtrl.text  = _data['childName']   ?? '';
        _driverNameCtrl.text = _data['driverName']  ?? '';
        _phoneCtrl.text      = _data['driverPhone'] ?? '';
      });
    }
  }

  Future<void> _saveProfile() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    Map<String, dynamic> updates = {};
    if (widget.role == 'Parent') {
      updates['childName'] = _childNameCtrl.text.trim();
    } else {
      updates['driverName']  = _driverNameCtrl.text.trim();
      updates['driverPhone'] = _phoneCtrl.text.trim();
    }
    await FirebaseFirestore.instance.collection('users').doc(uid).update(updates);
    setState(() { _editing = false; _data.addAll(updates); });
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated!'), backgroundColor: Colors.green));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(backgroundColor: Color(0xFF0A0E1A), body: Center(child: CircularProgressIndicator()));
    final isParent = widget.role == 'Parent';
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D1B2A),
        foregroundColor: Colors.white,
        title: const Text('My Profile', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: Icon(_editing ? Icons.close : Icons.edit_rounded), onPressed: () => setState(() => _editing = !_editing)),
          if (_editing) IconButton(icon: const Icon(Icons.check_rounded, color: Colors.greenAccent), onPressed: _saveProfile),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          const SizedBox(height: 10),

          // Avatar
          CircleAvatar(
            radius: 52,
            backgroundColor: const Color(0xFF1E88E5).withAlpha(40),
            child: Text(
              isParent ? (_data['childName'] ?? 'P')[0].toUpperCase() : (_data['driverName'] ?? 'D')[0].toUpperCase(),
              style: const TextStyle(fontSize: 42, fontWeight: FontWeight.bold, color: Color(0xFF1E88E5)),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            isParent ? (_data['childName'] ?? 'Parent') : (_data['driverName'] ?? 'Driver'),
            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
          ),
          Text(_data['email'] ?? '', style: const TextStyle(color: Colors.white38, fontSize: 13)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(color: isParent ? Colors.blue.withAlpha(30) : Colors.amber.withAlpha(30), borderRadius: BorderRadius.circular(99)),
            child: Text(widget.role, style: TextStyle(color: isParent ? Colors.blueAccent : Colors.amber, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 30),

          // Info Cards
          if (isParent) ...[
            _SectionHeader('Child Information'),
            _EditTile(label: 'Child\'s Name', value: _data['childName'] ?? '—', icon: Icons.child_care, editing: _editing, ctrl: _childNameCtrl),
            _InfoTile(label: 'Pickup Location', value: _data['pickupLocationName'] ?? '—', icon: Icons.location_on, color: Colors.orangeAccent),
            _InfoTile(label: 'Drop College', value: _data['dropLocation'] ?? '—', icon: Icons.school, color: Colors.purpleAccent),
            _InfoTile(label: 'Member Since', value: _formatDate(_data['createdAt']), icon: Icons.calendar_today, color: Colors.tealAccent),
          ] else ...[
            _SectionHeader('Driver Information'),
            _EditTile(label: 'Full Name', value: _data['driverName'] ?? '—', icon: Icons.person, editing: _editing, ctrl: _driverNameCtrl),
            _EditTile(label: 'Phone Number', value: _data['driverPhone'] ?? '—', icon: Icons.phone, editing: _editing, ctrl: _phoneCtrl),
            _InfoTile(label: 'Bus Number', value: _data['busNumber'] ?? '—', icon: Icons.directions_bus, color: Colors.amber),
            _InfoTile(label: 'Age', value: _data['driverAge'] ?? '—', icon: Icons.cake, color: Colors.pinkAccent),
            _SectionHeader('Verification Status'),
            _VerificationCard(verified: _data['licenseVerified'] ?? false),
          ],

          const SizedBox(height: 30),
          _SectionHeader('Account Security'),
          _InfoTile(label: 'Email', value: _data['email'] ?? '—', icon: Icons.email_outlined, color: Colors.blueAccent),
          _InfoTile(label: 'Account Type', value: widget.role, icon: Icons.badge_outlined, color: Colors.greenAccent),
          _InfoTile(label: 'UID (Secure)', value: '${(FirebaseAuth.instance.currentUser?.uid ?? '').substring(0, 8)}****', icon: Icons.security, color: Colors.white38),
        ]),
      ),
    );
  }

  String _formatDate(dynamic ts) {
    if (ts == null) return '—';
    try { final dt = (ts as dynamic).toDate(); return '${dt.day}/${dt.month}/${dt.year}'; } catch (_) { return '—'; }
  }
}

// ─────────────────────────────
//  WIDGETS
// ─────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 10),
    child: Row(children: [
      Text(title, style: const TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.2)),
      const SizedBox(width: 10),
      Expanded(child: Divider(color: Colors.white12)),
    ]),
  );
}

class _InfoTile extends StatelessWidget {
  final String label, value; final IconData icon; final Color color;
  const _InfoTile({required this.label, required this.value, required this.icon, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(color: const Color(0xFF0D1B2A), borderRadius: BorderRadius.circular(14)),
    child: Row(children: [
      Icon(icon, color: color, size: 20),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 11)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
      ])),
    ]),
  );
}

class _EditTile extends StatelessWidget {
  final String label, value; final IconData icon; final bool editing; final TextEditingController ctrl;
  const _EditTile({required this.label, required this.value, required this.icon, required this.editing, required this.ctrl});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: EdgeInsets.symmetric(horizontal: 16, vertical: editing ? 8 : 14),
    decoration: BoxDecoration(color: const Color(0xFF0D1B2A), borderRadius: BorderRadius.circular(14), border: Border.all(color: editing ? const Color(0xFF1E88E5).withAlpha(100) : Colors.transparent)),
    child: Row(children: [
      Icon(icon, color: const Color(0xFF1E88E5), size: 20),
      const SizedBox(width: 14),
      Expanded(child: editing
          ? TextField(controller: ctrl, style: const TextStyle(color: Colors.white, fontSize: 15), decoration: InputDecoration(labelText: label, labelStyle: const TextStyle(color: Colors.white38), border: InputBorder.none, isDense: true))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(color: Colors.white38, fontSize: 11)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
            ])),
      if (editing) const Icon(Icons.edit_note, color: Colors.white24, size: 16),
    ]),
  );
}

class _VerificationCard extends StatelessWidget {
  final bool verified;
  const _VerificationCard({required this.verified});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: verified ? Colors.green.withAlpha(20) : Colors.orange.withAlpha(20),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: verified ? Colors.greenAccent.withAlpha(80) : Colors.orange.withAlpha(80)),
    ),
    child: Row(children: [
      Icon(verified ? Icons.verified_rounded : Icons.pending_rounded, color: verified ? Colors.greenAccent : Colors.orange, size: 28),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(verified ? 'License Verified ✅' : 'Pending Verification', style: TextStyle(color: verified ? Colors.greenAccent : Colors.orange, fontWeight: FontWeight.bold, fontSize: 14)),
        Text(verified ? 'You are cleared to operate this route.' : 'Admin will verify your documents shortly.', style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ])),
    ]),
  );
}
