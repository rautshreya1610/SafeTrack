import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'demo_screen.dart';
import 'admin_screen.dart';

// ─────────────────────────────────────────────
//  HARDCODED ADMIN CREDENTIALS
//  Create this account once in Firebase Console:
//  Auth → Add user → admin@safetrack.edu / SafeTrack@123
// ─────────────────────────────────────────────
const String _kAdminEmail    = 'admin@safetrack.edu';
const String _kAdminPassword = 'SafeTrack@123';

class LoginScreen extends StatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);
  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl       = TextEditingController();
  final _passwordCtrl    = TextEditingController();
  final _childNameCtrl   = TextEditingController();
  final _driverNameCtrl  = TextEditingController();
  final _driverPhoneCtrl = TextEditingController();
  final _busNumberCtrl   = TextEditingController();
  final _driverAgeCtrl   = TextEditingController();

  bool   _isLoading    = false;
  bool   _isLogin      = true;
  bool   _obscure      = true;
  String _selectedRole = 'Parent';
  String _selectedArea = 'Ambegaon Pathar';
  String _selectedDrop = 'Sinhgad Vadgaon';

  final Map<String, List<double>> _areaOptions = {
    'Ambegaon Pathar':             [18.4550, 73.8360],
    'Katraj Dairy':                [18.4480, 73.8560],
    'Dhankawadi':                  [18.4680, 73.8530],
    'Bharti Vidyapeeth':           [18.4560, 73.8520],
    'Vadgaon Budruk':              [18.4620, 73.8350],
    'Narhegaon':                   [18.4460, 73.8240],
    'Vidya Niketan Girls Hostel':  [18.4555, 73.8340],
    'Dominos (Katraj)':            [18.4485, 73.8565],
    'Pizza Hut (Katraj)':          [18.4482, 73.8570],
    'Laketown (Bibwewadi)':        [18.4610, 73.8640],
    'PICT College Pune':           [18.4575, 73.8508],
    'Navale Bridge':               [18.4490, 73.8250],
    'Wonder City (Katraj)':        [18.4510, 73.8530],
  };

  // ── Register fields builder (Parent / Driver only — no Admin)
  List<Widget> _buildRegisterFields() {
    final w = <Widget>[];

    // Role toggle — Parent | Driver only
    w.add(Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(12)),
      child: Row(children: ['Parent', 'Driver'].map((r) => Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _selectedRole = r),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: _selectedRole == r ? const Color(0xFF1E88E5) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(r, textAlign: TextAlign.center,
              style: TextStyle(color: _selectedRole == r ? Colors.white : Colors.grey, fontWeight: FontWeight.bold)),
          ),
        ),
      )).toList()),
    ));
    w.add(const SizedBox(height: 18));

    if (_selectedRole == 'Parent') {
      w.add(_field(ctrl: _childNameCtrl, label: "Child's Full Name", icon: Icons.child_care));
      w.add(const SizedBox(height: 12));
      w.add(_dropdown('Pickup Area', Icons.location_on, _selectedArea, _areaOptions.keys.toList(), (v) => setState(() => _selectedArea = v!)));
      w.add(const SizedBox(height: 12));
      w.add(_dropdown('Drop College', Icons.school, _selectedDrop, ['Sinhgad Vadgaon', 'VIT Bibwewadi'], (v) => setState(() => _selectedDrop = v!)));
      w.add(const SizedBox(height: 12));
      // Fee notice for parents
      w.add(_infoBox('💰 Bus fees must be paid to the institution before your account is activated.', Colors.amber));
    } else {
      w.add(_field(ctrl: _driverNameCtrl, label: 'Full Name *', icon: Icons.person));
      w.add(const SizedBox(height: 12));
      w.add(_field(ctrl: _driverPhoneCtrl, label: 'Phone Number *', icon: Icons.phone, type: TextInputType.phone));
      w.add(const SizedBox(height: 12));
      w.add(Row(children: [
        Expanded(child: _field(ctrl: _busNumberCtrl, label: 'Bus Number *', icon: Icons.directions_bus)),
        const SizedBox(width: 12),
        Expanded(child: _field(ctrl: _driverAgeCtrl, label: 'Age', icon: Icons.cake, type: TextInputType.number)),
      ]));
      w.add(const SizedBox(height: 12));
      w.add(_infoBox('🪪 Your license & driving record will be verified by the institution admin before you go live.', Colors.blueAccent));
    }
    w.add(const SizedBox(height: 18));
    return w;
  }

  Future<void> _submitAuth() async {
    final email = _emailCtrl.text.trim();
    final pass  = _passwordCtrl.text.trim();
    if (email.isEmpty || pass.isEmpty) { _snack('Enter email and password', Colors.red); return; }

    setState(() => _isLoading = true);
    try {
      if (_isLogin) {
        // ── ADMIN SHORTCUT (check hardcoded credentials)
        if (email == _kAdminEmail) {
          // Sign in with Firebase Auth — admin account must exist in Firebase
          await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: pass);
          // Seed admin doc if missing
          final user = FirebaseAuth.instance.currentUser;
          if (user == null) throw Exception('Login failed: User is null');
          final adminRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
          final adminDoc = await adminRef.get();
          if (!adminDoc.exists) {
            await adminRef.set({'email': email, 'role': 'Admin', 'status': 'approved', 'createdAt': FieldValue.serverTimestamp()});
          }
          if (mounted) Navigator.pushReplacementNamed(context, '/admin');
          return;
        }

        // ── REGULAR USER LOGIN
        final cred  = await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: pass);
        final doc   = await FirebaseFirestore.instance.collection('users').doc(cred.user!.uid).get();
        if (!doc.exists) throw Exception('User data missing.');
        final data   = doc.data()!;
        final role   = data['role']   as String? ?? 'Parent';
        final status = data['status'] as String? ?? 'pending';
        final feesPaid = data['feesPaid'] as bool? ?? false;
        if (!mounted) return;

        if (status == 'rejected') {
          await FirebaseAuth.instance.signOut();
          _snack('❌ Account rejected by admin. Contact the institution.', Colors.red);
        } else if (status == 'pending') {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PendingApprovalScreen(role: role)));
        } else if (role == 'Parent' && !feesPaid) {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => FeesPendingScreen()));
        } else {
          Navigator.pushReplacementNamed(context, role == 'Driver' ? '/driver' : '/parent');
        }

      } else {
        // ── REGISTER
        if (_selectedRole == 'Parent' && _childNameCtrl.text.trim().isEmpty) { _snack('Enter child\'s name', Colors.orange); return; }
        if (_selectedRole == 'Driver' && (_driverNameCtrl.text.trim().isEmpty || _busNumberCtrl.text.trim().isEmpty)) {
          _snack('Fill all required driver fields', Colors.orange); return;
        }

        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: pass);
        if (cred.user == null) throw Exception('Registration failed: User is null');
        final uid  = cred.user!.uid;
        final Map<String, dynamic> data = {
          'email': email, 'role': _selectedRole,
          'status': 'pending',   // Always pending — admin must approve
          'createdAt': FieldValue.serverTimestamp(),
        };
        if (_selectedRole == 'Parent') {
          data['childName']          = _childNameCtrl.text.trim();
          data['homeLatitude']       = _areaOptions[_selectedArea]![0];
          data['homeLongitude']      = _areaOptions[_selectedArea]![1];
          data['dropLocation']       = _selectedDrop;
          data['pickupLocationName'] = _selectedArea;
          data['feesPaid']           = false;   // Admin toggles this after fee confirmation
        } else {
          data['driverName']      = _driverNameCtrl.text.trim();
          data['driverPhone']     = _driverPhoneCtrl.text.trim();
          data['busNumber']       = _busNumberCtrl.text.trim();
          data['driverAge']       = _driverAgeCtrl.text.trim();
          data['licenseVerified'] = false;
        }
        await FirebaseFirestore.instance.collection('users').doc(uid).set(data);
        if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PendingApprovalScreen(role: _selectedRole)));
      }
    } on FirebaseAuthException catch (e) {
      _snack(e.message ?? 'Auth error', Colors.red);
    } catch (e) {
      _snack('Error: $e', Colors.red);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _snack(String msg, Color color) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(msg), backgroundColor: color, behavior: SnackBarBehavior.floating));

  // ── ADMIN LOGIN BOTTOM SHEET
  void _showAdminLoginSheet(BuildContext context) {
    final passCtrl = TextEditingController(text: _kAdminPassword);
    bool obscure   = true;
    bool loading   = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Color(0xFF0D1B2A),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // Handle
              Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),

              // Header
              const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.shield_rounded, color: Colors.redAccent, size: 28),
                SizedBox(width: 12),
                Text('Institution Admin Login', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              ]),
              const SizedBox(height: 6),
              const Text('Restricted access — authorised personnel only',
                style: TextStyle(color: Colors.white38, fontSize: 12), textAlign: TextAlign.center),
              const SizedBox(height: 24),

              // Pre-filled email (read-only)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  const Icon(Icons.email_outlined, color: Colors.white38, size: 20),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_kAdminEmail, style: const TextStyle(color: Colors.white70, fontSize: 14))),
                  const Icon(Icons.lock_outline, color: Colors.white24, size: 16),
                ]),
              ),
              const SizedBox(height: 12),

              // Password field
              TextField(
                controller: passCtrl,
                obscureText: obscure,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Admin Password',
                  labelStyle: const TextStyle(color: Colors.white38),
                  prefixIcon: const Icon(Icons.key_rounded, color: Colors.white38),
                  suffixIcon: IconButton(
                    icon: Icon(obscure ? Icons.visibility : Icons.visibility_off, color: Colors.white38),
                    onPressed: () => setLocal(() => obscure = !obscure),
                  ),
                  filled: true, fillColor: Colors.white10,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.redAccent)),
                ),
              ),
              const SizedBox(height: 20),

              // Login Button
              SizedBox(
                width: double.infinity, height: 50,
                child: ElevatedButton.icon(
                  icon: loading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.login_rounded),
                  label: Text(loading ? 'Signing in…' : 'Access Admin Panel',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent, foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: loading ? null : () async {
                    if (passCtrl.text.trim().isEmpty) return;
                    setLocal(() => loading = true);
                    try {
                      await FirebaseAuth.instance.signInWithEmailAndPassword(
                        email: _kAdminEmail, password: passCtrl.text.trim());
                      // Seed admin doc if missing
                      final uid = FirebaseAuth.instance.currentUser!.uid;
                      final adminRef = FirebaseFirestore.instance.collection('users').doc(uid);
                      if (!(await adminRef.get()).exists) {
                        await adminRef.set({'email': _kAdminEmail, 'role': 'Admin', 'status': 'approved', 'createdAt': FieldValue.serverTimestamp()});
                      }
                      if (ctx.mounted) { Navigator.pop(ctx); Navigator.pushReplacementNamed(ctx, '/admin'); }
                    } on FirebaseAuthException catch (e) {
                      setLocal(() => loading = false);
                      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text(e.message ?? 'Wrong credentials'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating));
                    }
                  },
                ),
              ),
              const SizedBox(height: 8),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        height: double.infinity,
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0D1B2A), Color(0xFF000000)],
          ),
        ),
        child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const _SafeTrackLogo(),
              const SizedBox(height: 12),
              const Text('SafeTrack', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -1)),
              const SizedBox(height: 6),
              Text(_isLogin ? 'Login to continue tracking' : 'Create your account',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: Colors.white54)),
              const SizedBox(height: 32),

              _field(ctrl: _emailCtrl, label: 'Email Address', icon: Icons.email_outlined, type: TextInputType.emailAddress),
              const SizedBox(height: 14),
              TextField(
                controller: _passwordCtrl, obscureText: _obscure,
                style: const TextStyle(color: Colors.white),
                decoration: _dec('Password', Icons.lock_outline, suffix: IconButton(
                  icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _obscure = !_obscure),
                )),
              ),
              const SizedBox(height: 18),

              if (!_isLogin) ..._buildRegisterFields(),

              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submitAuth,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E88E5), foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), elevation: 2),
                  child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                    : Text(_isLogin ? 'Login' : 'Register',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 14),

              if (_isLogin)
                TextButton(
                  onPressed: () => setState(() => _isLogin = false),
                  child: const Text("Don't have an account? Register",
                    style: TextStyle(color: Color(0xFF1E88E5))),
                )
              else
                TextButton(
                  onPressed: () => setState(() => _isLogin = true),
                  child: const Text("Already have an account? Login",
                    style: TextStyle(color: Color(0xFF1E88E5))),
                ),

              const Divider(height: 28, color: Colors.white10),

              // ── ADMIN LOGIN BUTTON
              GestureDetector(
                onTap: () => _showAdminLoginSheet(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 20),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.shield_rounded, color: Colors.redAccent, size: 20),
                    SizedBox(width: 10),
                    Text('Login as Institution Admin',
                      style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 14)),
                  ]),
                ),
              ),
              const SizedBox(height: 10),

              // Demo button
              GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DemoScreen())),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF0D1B2A), Color(0xFF1E3A5F)]),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF1E88E5).withAlpha(80)),
                  ),
                  child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.play_circle_fill_rounded, color: Color(0xFF1E88E5), size: 22),
                    SizedBox(width: 10),
                    Text('Watch Demo – How SafeTrack Works',
                      style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 14)),
                  ]),
                ),
              ),
            ]),
           ),
          ),
        ),
      ),
    );
  }

  Widget _field({required TextEditingController ctrl, required String label, required IconData icon, TextInputType type = TextInputType.text}) =>
      TextField(controller: ctrl, keyboardType: type, style: const TextStyle(color: Colors.white), decoration: _dec(label, icon));

  InputDecoration _dec(String label, IconData icon, {Widget? suffix}) => InputDecoration(
    labelText: label, labelStyle: const TextStyle(color: Colors.white54),
    prefixIcon: Icon(icon, color: Colors.white38), suffixIcon: suffix,
    filled: true, fillColor: Colors.white.withAlpha(10),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF1E88E5))),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
  );

  Widget _dropdown(String label, IconData icon, String value, List<String> items, void Function(String?) onChanged) =>
      DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14)),
        items: items.map((i) => DropdownMenuItem(value: i, child: Text(i))).toList(),
        onChanged: onChanged,
      );

  Widget _infoBox(String msg, Color color) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: color.withAlpha(15), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withAlpha(60))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(width: 6),
      Expanded(child: Text(msg, style: TextStyle(color: color, fontSize: 12, height: 1.4))),
    ]),
  );
}

// ─────────────────────────────────────────────
//  PENDING APPROVAL SCREEN
// ─────────────────────────────────────────────
class PendingApprovalScreen extends StatelessWidget {
  final String role;
  const PendingApprovalScreen({Key? key, required this.role}) : super(key: key);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0A0E1A),
    body: Center(child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.hourglass_top_rounded, size: 80, color: Colors.orange),
        const SizedBox(height: 24),
        const Text('Awaiting Admin Approval', textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Text(
          role == 'Driver'
            ? 'The institution admin is reviewing your driving license and bus assignment. You will receive access once verified.'
            : 'Your registration is under review. Once the admin confirms your child\'s enrollment and fee payment, you\'ll be activated.',
          style: const TextStyle(color: Colors.white54, fontSize: 14, height: 1.6),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32),
        _stepper(),
        const SizedBox(height: 32),
        TextButton.icon(
          onPressed: () async {
            await FirebaseAuth.instance.signOut();
            if (context.mounted) Navigator.pushReplacementNamed(context, '/login');
          },
          icon: const Icon(Icons.logout, color: Colors.white38),
          label: const Text('Back to Login', style: TextStyle(color: Colors.white38)),
        ),
      ]),
    )),
  );

  Widget _stepper() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: const Color(0xFF0D1B2A), borderRadius: BorderRadius.circular(16)),
    child: Column(children: [
      _step('1', 'Registration submitted ✅', done: true),
      const SizedBox(height: 10),
      _step('2', 'Admin verification in progress…', active: true),
      const SizedBox(height: 10),
      _step('3', 'Account activated & access granted', inactive: true),
    ]),
  );

  Widget _step(String n, String text, {bool done = false, bool active = false, bool inactive = false}) =>
      Row(children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: inactive ? Colors.white12 : active ? Colors.orange.withAlpha(40) : Colors.green.withAlpha(40),
          child: Text(n, style: TextStyle(
            color: inactive ? Colors.white24 : active ? Colors.orange : Colors.greenAccent,
            fontSize: 12, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: TextStyle(
          color: inactive ? Colors.white24 : active ? Colors.orange : Colors.white70, fontSize: 13))),
        if (done)   const Icon(Icons.check_circle, color: Colors.greenAccent, size: 16),
        if (active) const Icon(Icons.pending,       color: Colors.orange,      size: 16),
      ]);
}

// ─────────────────────────────────────────────
//  FEES PENDING SCREEN
// ─────────────────────────────────────────────
class FeesPendingScreen extends StatelessWidget {
  const FeesPendingScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0A0E1A),
    body: Center(child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.account_balance_wallet_outlined, size: 80, color: Colors.redAccent),
        const SizedBox(height: 24),
        const Text('Bus Fees Pending', textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        const Text(
          'Your child\'s bus transportation fee has not been paid yet.\n\nPlease visit the institution\'s accounts office or pay online to activate your SafeTrack portal access.',
          style: TextStyle(color: Colors.white54, fontSize: 14, height: 1.6),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.red.withAlpha(15), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.redAccent.withAlpha(60))),
          child: const Column(children: [
            Row(children: [
              Icon(Icons.close_rounded, color: Colors.redAccent, size: 18),
              SizedBox(width: 10),
              Expanded(child: Text('Portal access — BLOCKED', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold))),
            ]),
            SizedBox(height: 10),
            Row(children: [
              Icon(Icons.close_rounded, color: Colors.redAccent, size: 18),
              SizedBox(width: 10),
              Expanded(child: Text('Live bus tracking — BLOCKED', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold))),
            ]),
            SizedBox(height: 10),
            Row(children: [
              Icon(Icons.check_rounded, color: Colors.greenAccent, size: 18),
              SizedBox(width: 10),
              Expanded(child: Text('Pay fees → Instant access granted', style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold))),
            ]),
          ]),
        ),
        const SizedBox(height: 32),
        TextButton.icon(
          onPressed: () async {
            await FirebaseAuth.instance.signOut();
            if (context.mounted) Navigator.pushReplacementNamed(context, '/login');
          },
          icon: const Icon(Icons.logout, color: Colors.white38),
          label: const Text('Back to Login', style: TextStyle(color: Colors.white38)),
        ),
      ]),
    )),
  );
}

class _SafeTrackLogo extends StatelessWidget {
  const _SafeTrackLogo();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        height: 120,
        width: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E88E5), Color(0xFF0D47A1)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1E88E5).withAlpha(100),
              blurRadius: 20,
              spreadRadius: 5,
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Icon(
              Icons.shield_rounded,
              size: 80,
              color: Colors.white12,
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white24),
              ),
              child: const Icon(
                Icons.directions_bus_filled_rounded,
                size: 54,
                color: Color(0xFFFFD600), // School Bus Yellow
              ),
            ),
          ],
        ),
      ),
    );
  }
}
