import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'data/complaint_api.dart';
import 'models/complaint.dart';
import 'models/user.dart';

void main() => runApp(const PeduliWargaApp());

const navy = Color(0xFF173B57);
const teal = Color(0xFF16A6A1);
const bg = Color(0xFFF3F7FA);

class PeduliWargaApp extends StatefulWidget {
  const PeduliWargaApp({
    super.key,
    this.loadToken,
    this.saveToken,
    this.clearToken,
  });

  final Future<String?> Function()? loadToken;
  final Future<void> Function(String)? saveToken;
  final Future<void> Function()? clearToken;

  @override
  State<PeduliWargaApp> createState() => _PeduliWargaAppState();
}

class _PeduliWargaAppState extends State<PeduliWargaApp> {
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  final ComplaintApi complaintApi = ComplaintApi();
  final FlutterSecureStorage secureStorage = const FlutterSecureStorage();
  User? user;
  bool restoringSession = true;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final token = await (widget.loadToken?.call() ??
          secureStorage.read(key: 'peduliwarga_token'));
      if (token != null && token.isNotEmpty) {
        complaintApi.setToken(token);
        user = await complaintApi.currentUser();
      }
    } on Exception {
      complaintApi.setToken(null);
      await (widget.clearToken?.call() ??
          secureStorage.delete(key: 'peduliwarga_token'));
    }
    if (mounted) setState(() => restoringSession = false);
  }

  Future<void> _completeLogin(AuthSession session) async {
    await (widget.saveToken?.call(session.token) ??
        secureStorage.write(key: 'peduliwarga_token', value: session.token));
    if (!mounted) return;
    setState(() => user = session.user);
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomePage(
          user: session.user,
          api: complaintApi,
          onLogout: _logout,
        ),
      ),
      (_) => false,
    );
  }

  Future<void> _logout() async {
    try {
      await complaintApi.logout();
    } on ComplaintApiException {
      complaintApi.setToken(null);
    } finally {
      await (widget.clearToken?.call() ??
          secureStorage.delete(key: 'peduliwarga_token'));
    }
    if (!mounted) return;
    setState(() => user = null);
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => LoginPage(api: complaintApi, onLogin: _completeLogin),
      ),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'PeduliWarga',
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: bg,
          colorScheme: ColorScheme.fromSeed(seedColor: teal),
          appBarTheme: const AppBarTheme(
              backgroundColor: bg,
              foregroundColor: navy,
              elevation: 0,
              centerTitle: false),
          cardTheme: CardThemeData(
            color: Colors.white,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE2E9F0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: teal, width: 1.5),
            ),
          ),
          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: Colors.white,
            elevation: 0,
            indicatorColor: teal.withValues(alpha: .12),
            labelTextStyle: WidgetStateProperty.all(
              const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        navigatorKey: navigatorKey,
        home: restoringSession
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : user == null
                ? SplashPage(
                    onContinue: () => navigatorKey.currentState!
                        .pushReplacement(MaterialPageRoute(
                            builder: (_) => LoginPage(
                                  api: complaintApi,
                                  onLogin: _completeLogin,
                                ))),
                  )
                : HomePage(user: user!, api: complaintApi, onLogout: _logout),
      );
}

class SplashPage extends StatelessWidget {
  final VoidCallback onContinue;
  const SplashPage({super.key, required this.onContinue});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
                gradient: LinearGradient(
                    colors: [navy, Color(0xFF236B78)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight)),
            child: SafeArea(
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                  Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .16),
                          borderRadius: BorderRadius.circular(30)),
                      child: const Icon(Icons.people_alt_rounded,
                          color: Colors.white, size: 65)),
                  const SizedBox(height: 24),
                  const Text('PeduliWarga',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  const Text('Suara warga, lingkungan lebih baik',
                      style: TextStyle(color: Colors.white70, fontSize: 15)),
                  const SizedBox(height: 48),
                  FilledButton(
                      onPressed: onContinue,
                      style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: navy,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 48, vertical: 15)),
                      child: const Text('Mulai Sekarang',
                          style: TextStyle(fontWeight: FontWeight.bold))),
                ]))),
      );
}

class LoginPage extends StatefulWidget {
  final ComplaintApi api;
  final Future<void> Function(AuthSession) onLogin;
  const LoginPage({super.key, required this.api, required this.onLogin});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool hide = true;
  bool loading = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (email.text.trim().isEmpty || password.text.isEmpty) {
      setState(() => error = 'Email dan password wajib diisi.');
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final session = await widget.api.login(
        email: email.text,
        password: password.text,
      );
      await widget.onLogin(session);
    } on ComplaintApiException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
          body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [navy, Color(0xFF236B78), bg],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, .38, .38],
          ),
        ),
        child: SafeArea(
            child: Center(
                child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(children: [
              const Icon(Icons.location_city_rounded,
                  color: Colors.white, size: 50),
              const SizedBox(height: 8),
              const Text('PEDULIWARGA',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      letterSpacing: 3,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 26),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                        color: navy.withValues(alpha: .14),
                        blurRadius: 28,
                        offset: const Offset(0, 12))
                  ],
                ),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Masuk ke akun',
                          style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: navy)),
                      const SizedBox(height: 6),
                      const Text(
                          'Pantau laporan dan layanan di lingkungan Anda.',
                          style: TextStyle(color: Color(0xFF5A6B7A))),
                      const SizedBox(height: 24),
                      field('Email', email, Icons.email_outlined),
                      const SizedBox(height: 14),
                      TextField(
                          controller: password,
                          obscureText: hide,
                          decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                  onPressed: () => setState(() => hide = !hide),
                                  icon: Icon(hide
                                      ? Icons.visibility
                                      : Icons.visibility_off)))),
                      if (error != null) ...[
                        const SizedBox(height: 12),
                        _InlineError(message: error!),
                      ],
                      const SizedBox(height: 22),
                      SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                              onPressed: loading ? null : _submit,
                              style: FilledButton.styleFrom(
                                  backgroundColor: navy,
                                  padding: const EdgeInsets.all(16)),
                              child: Text(
                                  loading ? 'Memeriksa akun...' : 'Masuk',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)))),
                      const SizedBox(height: 12),
                      Center(
                          child: TextButton(
                              onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => RegisterPage(
                                            api: widget.api,
                                            onRegistered: widget.onLogin,
                                          ))),
                              child: const Text(
                                  'Belum punya akun? Daftar di sini'))),
                      const Center(
                          child: Text(
                              'Peran akun ditentukan oleh administrator.',
                              style:
                                  TextStyle(color: Colors.grey, fontSize: 12))),
                    ]),
              ),
            ]),
          ),
        ))),
      ));
  Widget field(String label, TextEditingController c, IconData icon) =>
      TextField(
          controller: c,
          decoration: InputDecoration(
              labelText: label,
              prefixIcon: Icon(icon),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(14))));
}

class RegisterPage extends StatefulWidget {
  final ComplaintApi api;
  final Future<void> Function(AuthSession) onRegistered;
  const RegisterPage({
    super.key,
    required this.api,
    required this.onRegistered,
  });
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      email = TextEditingController(),
      phone = TextEditingController();
  final pass = TextEditingController(), confirmPass = TextEditingController();
  bool saving = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    pass.dispose();
    confirmPass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final session = await widget.api.register(
        name: name.text,
        email: email.text,
        phone: phone.text,
        password: pass.text,
      );
      await widget.onRegistered(session);
    } on ComplaintApiException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Buat Akun Baru')),
        body: SafeArea(
            child: Center(
                child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [teal, Color(0xFF117B82)]),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.person_add_alt_1_rounded,
                              color: Colors.white, size: 38),
                          SizedBox(height: 14),
                          Text('Gabung bersama warga',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.bold)),
                          SizedBox(height: 6),
                          Text(
                              'Daftarkan diri untuk menyampaikan aspirasi dan mengikuti perkembangan lingkungan.',
                              style: TextStyle(color: Colors.white)),
                        ]),
                  ),
                  const SizedBox(height: 18),
                  Card(
                      child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                        key: form,
                        child: Column(children: [
                          _registerField(
                              'Nama lengkap', name, Icons.person_outline),
                          const SizedBox(height: 14),
                          _registerField(
                              'Email aktif', email, Icons.email_outlined,
                              validator: (v) => v == null ||
                                      !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                          .hasMatch(v.trim())
                                  ? 'Masukkan email yang valid'
                                  : null),
                          const SizedBox(height: 14),
                          _registerField(
                              'Nomor telepon', phone, Icons.phone_outlined),
                          const SizedBox(height: 14),
                          _registerField('Password', pass, Icons.lock_outline,
                              obscure: true,
                              validator: (v) => v == null || v.length < 8
                                  ? 'Password minimal 8 karakter'
                                  : null),
                          const SizedBox(height: 14),
                          _registerField('Konfirmasi password', confirmPass,
                              Icons.lock_reset,
                              obscure: true,
                              validator: (v) => v != pass.text
                                  ? 'Password belum sama'
                                  : null),
                          const SizedBox(height: 20),
                          if (error != null) ...[
                            _InlineError(message: error!),
                            const SizedBox(height: 12),
                          ],
                          SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: saving ? null : _submit,
                                icon: const Icon(Icons.person_add_alt_1),
                                label: Text(saving
                                    ? 'Mendaftarkan...'
                                    : 'Daftar sekarang'),
                                style: FilledButton.styleFrom(
                                    backgroundColor: teal,
                                    padding: const EdgeInsets.all(16)),
                              )),
                          const SizedBox(height: 8),
                          TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text(
                                  'Sudah punya akun? Kembali ke login')),
                        ])),
                  )),
                ]),
          ),
        ))),
      );
  Widget _registerField(
          String label, TextEditingController controller, IconData icon,
          {bool obscure = false, String? Function(String?)? validator}) =>
      TextFormField(
        controller: controller,
        obscureText: obscure,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        validator: validator ??
            (v) => v == null || v.trim().isEmpty ? '$label wajib diisi' : null,
      );
}

class HomePage extends StatefulWidget {
  final User user;
  final ComplaintApi api;
  final Future<void> Function() onLogout;
  const HomePage({
    super.key,
    required this.user,
    required this.api,
    required this.onLogout,
  });
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int index = 0;
  List<Complaint> complaints = [];
  bool loading = true;
  String? loadError;

  @override
  void initState() {
    super.initState();
    _loadComplaints();
  }

  Future<void> _loadComplaints() async {
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final result = await widget.api.listComplaints();
      if (!mounted) return;
      setState(() {
        complaints = result;
        loading = false;
      });
    } on ComplaintApiException catch (error) {
      if (!mounted) return;
      setState(() {
        loadError = error.message;
        loading = false;
      });
    }
  }

  Future<Complaint> _createComplaint({
    required String title,
    required String category,
    required String location,
    required String description,
    XFile? photo,
  }) async {
    final created = await widget.api.createComplaint(
      title: title,
      category: category,
      location: location,
      description: description,
      photo: photo,
    );
    if (mounted) setState(() => complaints.insert(0, created));
    return created;
  }

  Future<Complaint> _updateComplaintStatus(
    Complaint complaint,
    String status,
    String response,
    XFile? completionPhoto,
  ) async {
    final updated = await widget.api.updateStatus(
      id: complaint.id,
      status: status,
      response: response,
      completionPhoto: completionPhoto,
    );
    if (mounted) {
      setState(() {
        final index = complaints.indexWhere((item) => item.id == updated.id);
        if (index >= 0) complaints[index] = updated;
      });
    }
    return updated;
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (loadError != null) {
      return Scaffold(
        body: _ErrorState(message: loadError!, onRetry: _loadComplaints),
      );
    }
    final isCitizen = widget.user.role == 'Warga';
    final isAdmin = widget.user.role == 'Admin';
    final pages = isCitizen
        ? [
            CitizenDashboard(
                name: widget.user.name,
                complaints: complaints,
                onAdd: _createComplaint),
            ComplaintList(
                complaints: complaints,
                role: widget.user.role,
                api: widget.api,
                onStatus: _updateComplaintStatus,
                onRefresh: _loadComplaints),
            const AnnouncementPage(),
            ProfilePage(
                name: widget.user.name,
                role: widget.user.role,
                onLogout: widget.onLogout)
          ]
        : [
            AdminDashboard(complaints: complaints, api: widget.api),
            ComplaintList(
                complaints: complaints,
                role: widget.user.role,
                api: widget.api,
                onStatus: _updateComplaintStatus,
                onRefresh: _loadComplaints),
            ComplaintReportPage(complaints: complaints),
            ProfilePage(
                name: widget.user.name,
                role: widget.user.role,
                onLogout: widget.onLogout)
          ];
    final destinations = isAdmin
        ? const [
            NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: 'Dashboard'),
            NavigationDestination(
                icon: Icon(Icons.assignment_outlined),
                selectedIcon: Icon(Icons.assignment),
                label: 'Pengaduan'),
            NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined),
                selectedIcon: Icon(Icons.bar_chart),
                label: 'Rekap'),
            NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profil'),
          ]
        : [
            const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Beranda'),
            const NavigationDestination(
                icon: Icon(Icons.assignment_outlined),
                selectedIcon: Icon(Icons.assignment),
                label: 'Riwayat'),
            const NavigationDestination(
                icon: Icon(Icons.campaign_outlined),
                selectedIcon: Icon(Icons.campaign),
                label: 'Info'),
            const NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profil'),
          ];
    return Scaffold(
        body: pages[index],
        bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (v) => setState(() => index = v),
            destinations: destinations));
  }
}

class CitizenDashboard extends StatelessWidget {
  final String name;
  final List<Complaint> complaints;
  final Future<Complaint> Function({
    required String title,
    required String category,
    required String location,
    required String description,
    XFile? photo,
  }) onAdd;
  const CitizenDashboard(
      {super.key,
      required this.name,
      required this.complaints,
      required this.onAdd});
  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(children: [
              const CircleAvatar(
                  backgroundColor: navy,
                  child: Icon(Icons.people, color: Colors.white)),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    const Text('Selamat datang,',
                        style: TextStyle(color: Colors.grey)),
                    Text(name,
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: navy)),
                  ])),
              IconButton(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Belum ada notifikasi baru.'))),
                icon: const Icon(Icons.notifications_none),
              ),
            ]),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [navy, teal]),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Peduli lingkungan dimulai dari kita.',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold)),
                    SizedBox(height: 8),
                    Text(
                        'Laporkan masalah di sekitar Anda agar dapat segera ditindaklanjuti.',
                        style: TextStyle(color: Colors.white70)),
                  ]),
            ),
            const SizedBox(height: 22),
            const Text('Layanan Pengaduan',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold, color: navy)),
            const SizedBox(height: 12),
            SizedBox(
              height: 112,
              child: FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ComplaintForm(
                      onSave: onAdd,
                    ),
                  ),
                ),
                icon: const Icon(Icons.add_circle_outline, size: 28),
                label: const Text('Buat Pengaduan Baru',
                    style: TextStyle(fontSize: 17)),
                style: FilledButton.styleFrom(
                  backgroundColor: teal,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Ringkasan Laporan',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold, color: navy)),
              Text('${complaints.length} laporan',
                  style: const TextStyle(color: Colors.grey)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              statCard(
                  'Menunggu',
                  complaints.where((c) => c.status == 'Menunggu').length,
                  Colors.orange),
              const SizedBox(width: 10),
              statCard(
                  'Diproses',
                  complaints.where((c) => c.status == 'Diproses').length,
                  Colors.blue),
              const SizedBox(width: 10),
              statCard(
                  'Selesai',
                  complaints.where((c) => c.status == 'Selesai').length,
                  Colors.green),
            ]),
            const SizedBox(height: 22),
            const Text('Laporan Terbaru',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold, color: navy)),
            ...complaints.take(3).map((c) => ComplaintTile(item: c)),
          ],
        ),
      );
}

Widget statCard(String label, int value, Color color) => Expanded(
    child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(15)),
        child: Column(children: [
          Text('$value',
              style: TextStyle(
                  fontSize: 23, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: const TextStyle(fontSize: 11))
        ])));

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(message, style: const TextStyle(color: Colors.red)),
      );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined,
                      size: 52, color: Colors.redAccent),
                  const SizedBox(height: 12),
                  const Text(
                    'Data pengaduan tidak dapat dimuat',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: navy, fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  _InlineError(message: message),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class ComplaintForm extends StatefulWidget {
  final Future<Complaint> Function({
    required String title,
    required String category,
    required String location,
    required String description,
    XFile? photo,
  }) onSave;
  const ComplaintForm({super.key, required this.onSave});
  @override
  State<ComplaintForm> createState() => _ComplaintFormState();
}

class _ComplaintFormState extends State<ComplaintForm> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController(),
      location = TextEditingController(),
      desc = TextEditingController();
  String category = 'Infrastruktur';
  XFile? photo;
  bool saving = false;
  String? error;

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final selected = await ImagePicker().pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (selected != null && mounted) setState(() => photo = selected);
    } on Exception catch (exception) {
      if (mounted) {
        setState(() => error = 'Foto tidak dapat dipilih. ($exception)');
      }
    }
  }

  Future<void> _submit() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.onSave(
        title: title.text.trim(),
        category: category,
        location: location.text.trim(),
        description: desc.text.trim(),
        photo: photo,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengaduan berhasil dikirim.')),
      );
      Navigator.pop(context);
    } on ComplaintApiException catch (exception) {
      if (mounted) {
        setState(() {
          error = exception.message;
          saving = false;
        });
      }
    }
  }

  @override
  void dispose() {
    title.dispose();
    location.dispose();
    desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Buat Pengaduan')),
      body: Form(
          key: form,
          child: ListView(padding: const EdgeInsets.all(20), children: [
            const Text('Sampaikan laporan Anda',
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.bold, color: navy)),
            const SizedBox(height: 6),
            const Text(
                'Isi informasi dengan jelas agar petugas mudah menindaklanjuti.'),
            const SizedBox(height: 20),
            input('Judul pengaduan', title, icon: Icons.edit, maxLength: 160),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
                initialValue: category,
                decoration: decoration('Kategori', Icons.category),
                items: [
                  'Infrastruktur',
                  'Kebersihan',
                  'Fasilitas Umum',
                  'Keamanan',
                  'Lingkungan',
                  'Lainnya'
                ]
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                    .toList(),
                onChanged: (v) => setState(() => category = v ?? category)),
            const SizedBox(height: 14),
            input('Lokasi kejadian', location,
                icon: Icons.location_on, maxLength: 200),
            const SizedBox(height: 14),
            TextFormField(
                controller: desc,
                maxLines: 5,
                maxLength: 10000,
                decoration:
                    decoration('Deskripsi pengaduan', Icons.description),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Deskripsi wajib diisi'
                    : null),
            const SizedBox(height: 18),
            const Text('Foto bukti (opsional, maksimal 5 MB)',
                style: TextStyle(fontWeight: FontWeight.w600, color: navy)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: saving ? null : () => _pickPhoto(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Ambil foto'),
              ),
              OutlinedButton.icon(
                onPressed:
                    saving ? null : () => _pickPhoto(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Pilih dari galeri'),
              ),
              if (photo != null)
                TextButton.icon(
                  onPressed: saving ? null : () => setState(() => photo = null),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Hapus'),
                ),
            ]),
            if (photo != null) ...[
              const SizedBox(height: 8),
              FutureBuilder(
                future: photo!.readAsBytes(),
                builder: (context, snapshot) => snapshot.hasData
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.memory(
                          snapshot.data!,
                          height: 190,
                          fit: BoxFit.cover,
                        ),
                      )
                    : const SizedBox(
                        height: 72,
                        child: Center(child: CircularProgressIndicator()),
                      ),
              ),
              const SizedBox(height: 6),
              Text(photo!.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 12),
            const SizedBox(height: 18),
            if (error != null) ...[
              _InlineError(message: error!),
              const SizedBox(height: 12),
            ],
            FilledButton.icon(
                onPressed: saving ? null : _submit,
                icon: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send_outlined),
                style: FilledButton.styleFrom(
                    backgroundColor: navy, padding: const EdgeInsets.all(16)),
                label: Text(saving ? 'Mengirim...' : 'Kirim Pengaduan')),
          ])));
  Widget input(String label, TextEditingController c,
          {required IconData icon, int? maxLength}) =>
      TextFormField(
          controller: c,
          maxLength: maxLength,
          decoration: decoration(label, icon),
          validator: (v) =>
              v == null || v.trim().isEmpty ? '$label wajib diisi' : null);
  InputDecoration decoration(String label, IconData icon) => InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)));
}

class ComplaintList extends StatefulWidget {
  final List<Complaint> complaints;
  final String role;
  final ComplaintApi api;
  final Future<Complaint> Function(Complaint, String, String, XFile?) onStatus;
  final Future<void> Function() onRefresh;
  const ComplaintList(
      {super.key,
      required this.complaints,
      required this.role,
      required this.api,
      required this.onStatus,
      required this.onRefresh});
  @override
  State<ComplaintList> createState() => _ComplaintListState();
}

class _ComplaintListState extends State<ComplaintList> {
  String statusFilter = 'Semua';
  String search = '';

  @override
  Widget build(BuildContext context) {
    final visibleComplaints = widget.complaints.where((complaint) {
      final matchesStatus =
          statusFilter == 'Semua' || complaint.status == statusFilter;
      final query = search.toLowerCase();
      final matchesSearch = query.isEmpty ||
          complaint.title.toLowerCase().contains(query) ||
          complaint.location.toLowerCase().contains(query);
      return matchesStatus && matchesSearch;
    }).toList();
    return SafeArea(
        child: RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Text(widget.role == 'Warga' ? 'Riwayat Pengaduan' : 'Kelola Pengaduan',
            style: const TextStyle(
                fontSize: 23, fontWeight: FontWeight.bold, color: navy)),
        const SizedBox(height: 6),
        Text(widget.role == 'Warga'
            ? 'Pilih laporan untuk melihat detail dan melacak statusnya.'
            : 'Pilih laporan untuk melihat detail atau memperbarui tindak lanjut.'),
        const SizedBox(height: 16),
        TextField(
          decoration: const InputDecoration(
            labelText: 'Cari judul atau lokasi',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) => setState(() => search = value.trim()),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: ['Semua', 'Menunggu', 'Diproses', 'Selesai']
              .map((status) => ChoiceChip(
                    label: Text(status),
                    selected: statusFilter == status,
                    onSelected: (_) => setState(() => statusFilter = status),
                  ))
              .toList(),
        ),
        const SizedBox(height: 10),
        if (visibleComplaints.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(widget.complaints.isEmpty
                  ? 'Belum ada pengaduan. Tarik layar untuk memuat ulang.'
                  : 'Tidak ada pengaduan yang sesuai dengan pencarian.'),
            ),
          ),
        ...visibleComplaints.map((c) => Card(
            color: Colors.white,
            child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ComplaintTile(item: c, compact: true),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => ComplaintDetailPage(
                                      complaint: c, api: widget.api))),
                          icon: const Icon(Icons.article_outlined),
                          label: const Text('Detail'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      ComplaintTrackingPage(complaint: c))),
                          icon: const Icon(Icons.timeline),
                          label: const Text('Lacak'),
                        ),
                        if (widget.role != 'Warga')
                          FilledButton.tonalIcon(
                            onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => AdminActionPage(
                                        complaint: c,
                                        onStatus: widget.onStatus))),
                            icon: const Icon(Icons.edit_note),
                            label: const Text('Tindak lanjuti'),
                          ),
                      ]),
                    ])))),
      ]),
    ));
  }
}

class ComplaintDetailPage extends StatelessWidget {
  final Complaint complaint;
  final ComplaintApi api;
  const ComplaintDetailPage({
    super.key,
    required this.complaint,
    required this.api,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Detail Pengaduan')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ComplaintTile(item: complaint, compact: true),
                      const Divider(height: 28),
                      _detailRow(Icons.category_outlined, 'Kategori',
                          complaint.category),
                      _detailRow(
                          Icons.place_outlined, 'Lokasi', complaint.location),
                      _detailRow(Icons.calendar_today_outlined, 'Tanggal',
                          complaint.date),
                      const SizedBox(height: 16),
                      const Text('Keterangan laporan',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, color: navy)),
                      const SizedBox(height: 6),
                      Text(complaint.description),
                      if (complaint.hasPhoto) ...[
                        const SizedBox(height: 18),
                        const Text('Foto bukti laporan',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, color: navy)),
                        const SizedBox(height: 8),
                        _ComplaintPhoto(id: complaint.id, api: api),
                      ],
                      if (complaint.hasCompletionPhoto) ...[
                        const SizedBox(height: 18),
                        const Text('Foto bukti penyelesaian',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, color: navy)),
                        const SizedBox(height: 8),
                        _ComplaintPhoto(
                          id: complaint.id,
                          api: api,
                          completion: true,
                        ),
                      ],
                      if (complaint.response.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text('Tanggapan petugas',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, color: navy)),
                        const SizedBox(height: 6),
                        Text(complaint.response),
                      ],
                    ],
                  ))),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        ComplaintTrackingPage(complaint: complaint))),
            icon: const Icon(Icons.timeline),
            label: const Text('Lacak perkembangan'),
            style: FilledButton.styleFrom(
                backgroundColor: navy, padding: const EdgeInsets.all(16)),
          ),
        ]),
      );
}

class _ComplaintPhoto extends StatelessWidget {
  const _ComplaintPhoto({
    required this.id,
    required this.api,
    this.completion = false,
  });

  final int id;
  final ComplaintApi api;
  final bool completion;

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: completion ? api.completionPhoto(id) : api.complaintPhoto(id),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const _InlineError(
                message: 'Foto bukti gagal dimuat. Coba muat ulang halaman.');
          }
          if (!snapshot.hasData) {
            return const SizedBox(
              height: 160,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(
              snapshot.data!,
              width: double.infinity,
              height: 240,
              fit: BoxFit.cover,
            ),
          );
        },
      );
}

Widget _detailRow(IconData icon, String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        Icon(icon, size: 19, color: teal),
        const SizedBox(width: 10),
        Text('$label: ', style: const TextStyle(fontWeight: FontWeight.w600)),
        Expanded(child: Text(value)),
      ]),
    );

class ComplaintTrackingPage extends StatelessWidget {
  final Complaint complaint;
  const ComplaintTrackingPage({super.key, required this.complaint});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Pelacakan Pengaduan')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(complaint.title,
                          style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: navy)),
                      const SizedBox(height: 6),
                      Text('${complaint.location} · ${complaint.date}'),
                      const SizedBox(height: 8),
                      Text('Status saat ini: ${complaint.status}',
                          style: const TextStyle(
                              color: teal, fontWeight: FontWeight.bold)),
                      const Divider(height: 28),
                      const Text('Riwayat perubahan status',
                          style: TextStyle(
                              fontSize: 16,
                              color: navy,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 14),
                      if (complaint.history.isEmpty)
                        const Text('Belum ada catatan status.'),
                      ...complaint.history.asMap().entries.map((entry) {
                        final update = entry.value;
                        final last = entry.key == complaint.history.length - 1;
                        final icon = update.status == 'Selesai'
                            ? Icons.task_alt
                            : update.status == 'Diproses'
                                ? Icons.engineering_outlined
                                : Icons.mark_email_read_outlined;
                        final time = update.createdAt.toLocal();
                        final timestamp =
                            '${time.day.toString().padLeft(2, '0')}/'
                            '${time.month.toString().padLeft(2, '0')}/'
                            '${time.year} ${time.hour.toString().padLeft(2, '0')}:'
                            '${time.minute.toString().padLeft(2, '0')}';
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 32,
                              child: Column(children: [
                                Icon(icon, color: teal, size: 22),
                                if (!last)
                                  Container(
                                    width: 2,
                                    height: 48,
                                    color: teal.withValues(alpha: .25),
                                  ),
                              ]),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.only(top: 2, bottom: 18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(update.status,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: navy)),
                                    Text(timestamp,
                                        style: const TextStyle(
                                            fontSize: 12, color: Colors.grey)),
                                    if (update.note.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 5),
                                        child: Text(update.note),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
                  ))),
        ]),
      );
}

class AdminActionPage extends StatefulWidget {
  final Complaint complaint;
  final Future<Complaint> Function(Complaint, String, String, XFile?) onStatus;
  const AdminActionPage(
      {super.key, required this.complaint, required this.onStatus});
  @override
  State<AdminActionPage> createState() => _AdminActionPageState();
}

class _AdminActionPageState extends State<AdminActionPage> {
  late String status = widget.complaint.status;
  late final note = TextEditingController(text: widget.complaint.response);
  XFile? completionPhoto;
  bool saving = false;
  String? error;

  Future<void> _pickCompletionPhoto(ImageSource source) async {
    try {
      final selected = await ImagePicker().pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (selected != null && mounted) {
        setState(() {
          completionPhoto = selected;
          error = null;
        });
      }
    } on Exception catch (exception) {
      if (mounted) {
        setState(() => error = 'Foto tidak dapat dipilih. ($exception)');
      }
    }
  }

  Future<void> _save() async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.onStatus(
        widget.complaint,
        status,
        note.text.trim(),
        completionPhoto,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tindak lanjut berhasil diperbarui.')),
      );
      Navigator.pop(context);
    } on ComplaintApiException catch (exception) {
      if (mounted) {
        setState(() {
          error = exception.message;
          saving = false;
        });
      }
    }
  }

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tindak Lanjut')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.complaint.title,
                          style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: navy)),
                      const SizedBox(height: 6),
                      Text(
                          '${widget.complaint.category} · ${widget.complaint.location}'),
                      const SizedBox(height: 16),
                      Text(widget.complaint.description),
                    ],
                  ))),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            initialValue: status,
            decoration: const InputDecoration(
                labelText: 'Status penanganan', prefixIcon: Icon(Icons.sync)),
            items: ['Menunggu', 'Diproses', 'Selesai']
                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                .toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  status = value;
                  if (value != 'Selesai') completionPhoto = null;
                });
              }
            },
          ),
          if (status == 'Selesai') ...[
            const SizedBox(height: 18),
            const Text(
              'Foto bukti penyelesaian (opsional, maksimal 5 MB)',
              style: TextStyle(fontWeight: FontWeight.w600, color: navy),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: saving
                    ? null
                    : () => _pickCompletionPhoto(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Ambil foto'),
              ),
              OutlinedButton.icon(
                onPressed: saving
                    ? null
                    : () => _pickCompletionPhoto(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Pilih dari galeri'),
              ),
              if (completionPhoto != null)
                TextButton.icon(
                  onPressed: saving
                      ? null
                      : () => setState(() => completionPhoto = null),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Hapus'),
                ),
            ]),
            if (completionPhoto != null) ...[
              const SizedBox(height: 8),
              FutureBuilder(
                future: completionPhoto!.readAsBytes(),
                builder: (context, snapshot) => snapshot.hasData
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.memory(
                          snapshot.data!,
                          height: 190,
                          fit: BoxFit.cover,
                        ),
                      )
                    : const SizedBox(
                        height: 72,
                        child: Center(child: CircularProgressIndicator()),
                      ),
              ),
              const SizedBox(height: 6),
              Text(
                completionPhoto!.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
          const SizedBox(height: 14),
          TextField(
              controller: note,
              maxLines: 4,
              maxLength: 2000,
              decoration: const InputDecoration(
                labelText: 'Catatan untuk pelapor',
                alignLabelWithHint: true,
                prefixIcon: Icon(Icons.chat_outlined),
              )),
          const SizedBox(height: 18),
          if (error != null) ...[
            _InlineError(message: error!),
            const SizedBox(height: 12),
          ],
          FilledButton.icon(
            onPressed: saving ? null : _save,
            icon: saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: Text(saving ? 'Menyimpan...' : 'Simpan tindak lanjut'),
            style: FilledButton.styleFrom(
                backgroundColor: navy, padding: const EdgeInsets.all(16)),
          ),
        ]),
      );
}

class ComplaintTile extends StatelessWidget {
  final Complaint item;
  final bool compact;
  const ComplaintTile({super.key, required this.item, this.compact = false});
  @override
  Widget build(BuildContext context) {
    Color color = item.status == 'Selesai'
        ? Colors.green
        : item.status == 'Diproses'
            ? Colors.blue
            : Colors.orange;
    return ListTile(
        contentPadding: compact
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        leading: CircleAvatar(
            backgroundColor: teal.withValues(alpha: .12),
            child: const Icon(Icons.assignment_outlined, color: teal)),
        title: Text(item.title,
            style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
        subtitle: Text('${item.category} • ${item.location}\n${item.date}'),
        isThreeLine: true,
        trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
                color: color.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(20)),
            child: Text(item.status,
                style: TextStyle(
                    color: color, fontSize: 11, fontWeight: FontWeight.bold))));
  }
}

class AdminDashboard extends StatelessWidget {
  final List<Complaint> complaints;
  final ComplaintApi api;
  const AdminDashboard(
      {super.key, required this.complaints, required this.api});
  @override
  Widget build(BuildContext context) => SafeArea(
          child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF182B49), Color(0xFF394F78)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.admin_panel_settings_outlined,
                      color: Colors.white, size: 38),
                  SizedBox(height: 14),
                  Text('Pusat Kendali Admin',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.bold)),
                  SizedBox(height: 6),
                  Text('Pantau kinerja layanan dan seluruh pengaduan warga.',
                      style: TextStyle(color: Colors.white70)),
                ]),
          ),
          const SizedBox(height: 20),
          const Text('Ikhtisar layanan',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: navy)),
          const SizedBox(height: 10),
          Row(children: [
            statCard('Total laporan', complaints.length, navy),
            const SizedBox(width: 8),
            statCard(
                'Menunggu',
                complaints.where((c) => c.status == 'Menunggu').length,
                Colors.orange),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            statCard(
                'Diproses',
                complaints.where((c) => c.status == 'Diproses').length,
                Colors.blue),
            const SizedBox(width: 8),
            statCard(
                'Selesai',
                complaints.where((c) => c.status == 'Selesai').length,
                Colors.green),
          ]),
          const SizedBox(height: 22),
          InkWell(
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          ComplaintReportPage(complaints: complaints))),
              child: const Card(
                  child: ListTile(
                leading: CircleAvatar(
                    backgroundColor: Color(0xFFEAF2FF),
                    child: Icon(Icons.bar_chart, color: navy)),
                title: Text('Analitik pengaduan',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('Lihat ringkasan status dan kategori laporan.'),
                trailing: Icon(Icons.chevron_right),
              ))),
          Card(
              child: ListTile(
            leading: const CircleAvatar(
                backgroundColor: Color(0xFFE8F6F4),
                child: Icon(Icons.manage_accounts_outlined, color: teal)),
            title: const Text('Manajemen pengguna',
                style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Kelola akun warga dan administrator.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => UserManagementPage(api: api))),
          )),
          const SizedBox(height: 18),
          const Text('Aktivitas terbaru',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: navy)),
          ...complaints.take(4).map((c) => Card(
                margin: const EdgeInsets.only(top: 10),
                child: ComplaintTile(item: c, compact: true),
              )),
        ],
      ));
}

class UserManagementPage extends StatefulWidget {
  const UserManagementPage({super.key, required this.api});

  final ComplaintApi api;

  @override
  State<UserManagementPage> createState() => _UserManagementPageState();
}

class _UserManagementPageState extends State<UserManagementPage> {
  List<ManagedUser> users = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.api.listUsers();
      if (mounted) setState(() => users = result);
    } on ComplaintApiException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _createUser() async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    final password = TextEditingController();
    var role = 'Warga';
    String? dialogError;
    var saving = false;
    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Tambah akun'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Nama'),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                              ? 'Nama wajib diisi.'
                              : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (value) => value == null ||
                              !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                  .hasMatch(value.trim())
                          ? 'Email tidak valid.'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                          labelText: 'Nomor telepon (opsional)'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: password,
                      obscureText: true,
                      decoration: const InputDecoration(
                          labelText: 'Password (min. 8 karakter)'),
                      validator: (value) => value == null || value.length < 8
                          ? 'Password minimal 8 karakter.'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: role,
                      decoration: const InputDecoration(labelText: 'Peran'),
                      items: const ['Warga', 'Admin']
                          .map((item) => DropdownMenuItem(
                                value: item,
                                child: Text(item),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => role = value);
                        }
                      },
                    ),
                    if (dialogError != null) ...[
                      const SizedBox(height: 12),
                      _InlineError(message: dialogError!),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed:
                  saving ? null : () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() {
                        saving = true;
                        dialogError = null;
                      });
                      try {
                        await widget.api.createManagedUser(
                          name: name.text,
                          email: email.text,
                          phone: phone.text,
                          password: password.text,
                          role: role,
                        );
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } on ComplaintApiException catch (exception) {
                        setDialogState(() {
                          saving = false;
                          dialogError = exception.message;
                        });
                      }
                    },
              child: Text(saving ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    email.dispose();
    phone.dispose();
    password.dispose();
    if (created == true) await _loadUsers();
  }

  Future<void> _updateUser(ManagedUser user, String role, bool isActive) async {
    try {
      final updated = await widget.api.updateManagedUser(
        id: user.id,
        role: role,
        isActive: isActive,
      );
      if (mounted) {
        setState(() {
          users = users
              .map((item) => item.id == updated.id ? updated : item)
              .toList();
        });
      }
    } on ComplaintApiException catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Manajemen Pengguna'),
          actions: [
            IconButton(
              onPressed: loading ? null : _loadUsers,
              tooltip: 'Muat ulang',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? _ErrorState(message: error!, onRetry: _loadUsers)
                : RefreshIndicator(
                    onRefresh: _loadUsers,
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        FilledButton.icon(
                          onPressed: _createUser,
                          icon: const Icon(Icons.person_add_alt_1),
                          label: const Text('Tambah akun warga/admin'),
                        ),
                        const SizedBox(height: 14),
                        if (users.isEmpty)
                          const Card(
                            child: Padding(
                              padding: EdgeInsets.all(18),
                              child: Text('Belum ada akun pengguna.'),
                            ),
                          ),
                        ...users.map((user) => Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  children: [
                                    ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: CircleAvatar(
                                        backgroundColor:
                                            teal.withValues(alpha: .12),
                                        child: Icon(
                                          user.role == 'Admin'
                                              ? Icons.admin_panel_settings
                                              : Icons.person_outline,
                                          color: teal,
                                        ),
                                      ),
                                      title: Text(user.name),
                                      subtitle: Text(
                                        '${user.email}\n${user.isActive ? 'Aktif' : 'Nonaktif'}'
                                        '${user.phone == null ? '' : ' · ${user.phone}'}',
                                      ),
                                      isThreeLine: true,
                                    ),
                                    Row(
                                      children: [
                                        Expanded(
                                          child:
                                              DropdownButtonFormField<String>(
                                            initialValue: user.role,
                                            decoration: const InputDecoration(
                                                labelText: 'Peran'),
                                            items: const ['Warga', 'Admin']
                                                .map((role) => DropdownMenuItem(
                                                      value: role,
                                                      child: Text(role),
                                                    ))
                                                .toList(),
                                            onChanged: user.isActive
                                                ? (role) {
                                                    if (role != null &&
                                                        role != user.role) {
                                                      _updateUser(
                                                          user, role, true);
                                                    }
                                                  }
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Switch(
                                          value: user.isActive,
                                          onChanged: (active) => _updateUser(
                                              user, user.role, active),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            )),
                      ],
                    ),
                  ),
      );
}

class ComplaintReportPage extends StatelessWidget {
  final List<Complaint> complaints;
  const ComplaintReportPage({super.key, required this.complaints});
  @override
  Widget build(BuildContext context) {
    final categories = <String, int>{};
    for (final complaint in complaints) {
      categories.update(complaint.category, (count) => count + 1,
          ifAbsent: () => 1);
    }
    return SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Rekap Pengaduan',
          style: TextStyle(
              fontSize: 24, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 6),
      const Text('Ringkasan laporan berdasarkan status dan kategori.'),
      const SizedBox(height: 18),
      Card(
          child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Status laporan',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: navy)),
                  const SizedBox(height: 14),
                  _reportBar(
                      'Menunggu',
                      complaints.where((c) => c.status == 'Menunggu').length,
                      complaints.length,
                      Colors.orange),
                  _reportBar(
                      'Diproses',
                      complaints.where((c) => c.status == 'Diproses').length,
                      complaints.length,
                      Colors.blue),
                  _reportBar(
                      'Selesai',
                      complaints.where((c) => c.status == 'Selesai').length,
                      complaints.length,
                      Colors.green),
                ],
              ))),
      const SizedBox(height: 14),
      Card(
          child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Kategori laporan',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: navy)),
                  const SizedBox(height: 8),
                  if (categories.isEmpty) const Text('Belum ada data laporan.'),
                  ...categories.entries.map((entry) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading:
                            const Icon(Icons.folder_open_outlined, color: teal),
                        title: Text(entry.key),
                        trailing: Text('${entry.value}',
                            style: const TextStyle(
                                color: navy,
                                fontWeight: FontWeight.bold,
                                fontSize: 16)),
                      )),
                ],
              ))),
    ]));
  }
}

Widget _reportBar(String label, int count, int total, Color color) {
  final ratio = total == 0 ? 0.0 : count / total;
  return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        children: [
          Row(children: [
            Expanded(child: Text(label)),
            Text('$count',
                style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: ratio,
            backgroundColor: color.withValues(alpha: .12),
            color: color,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
          ),
        ],
      ));
}

class AnnouncementPage extends StatelessWidget {
  const AnnouncementPage({super.key});
  @override
  Widget build(BuildContext context) => SafeArea(
          child: ListView(padding: const EdgeInsets.all(20), children: [
        const Text('Informasi & Pengumuman',
            style: TextStyle(
                fontSize: 23, fontWeight: FontWeight.bold, color: navy)),
        const SizedBox(height: 14),
        announcement(
            'Kerja Bakti Lingkungan',
            'Warga diimbau mengikuti kegiatan kerja bakti pada hari Minggu pukul 07.00.',
            '02 Nov 2026',
            Icons.cleaning_services),
        announcement(
            'Pemeliharaan Jalan',
            'Perbaikan jalan lingkungan akan dilakukan secara bertahap.',
            '30 Okt 2026',
            Icons.construction),
        announcement(
            'Layanan Pengaduan',
            'Sampaikan laporan melalui menu Buat Pengaduan Baru.',
            '28 Okt 2026',
            Icons.info_outline),
      ]));
}

Widget announcement(String title, String body, String date, IconData icon) =>
    Card(
        color: Colors.white,
        child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            leading: CircleAvatar(
                backgroundColor: teal.withValues(alpha: .12),
                child: Icon(icon, color: teal)),
            title: Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, color: navy)),
            subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('$body\n$date'))));

class ProfilePage extends StatelessWidget {
  final String name, role;
  final Future<void> Function() onLogout;
  const ProfilePage({
    super.key,
    required this.name,
    required this.role,
    required this.onLogout,
  });
  @override
  Widget build(BuildContext context) => SafeArea(
          child: ListView(padding: const EdgeInsets.all(20), children: [
        const Text('Profil Pengguna',
            style: TextStyle(
                fontSize: 23, fontWeight: FontWeight.bold, color: navy)),
        const SizedBox(height: 20),
        const CircleAvatar(
            radius: 42,
            backgroundColor: navy,
            child: Icon(Icons.person, color: Colors.white, size: 48)),
        const SizedBox(height: 12),
        Center(
            child: Text(name,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold))),
        Center(child: Text(role, style: const TextStyle(color: Colors.grey))),
        const SizedBox(height: 24),
        const Card(
            child: ListTile(
                leading: Icon(Icons.person_outline),
                title: Text('Data akun'),
                subtitle: Text('Informasi profil pengguna'))),
        Card(
            child: ListTile(
                leading: const Icon(Icons.star_outline),
                title: const Text('Penilaian Pelayanan'),
                subtitle:
                    const Text('Berikan penilaian terhadap layanan petugas.'),
                onTap: () => showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                            title: const Text('Penilaian Pelayanan'),
                            content: const Text(
                                'Terima kasih telah menggunakan layanan PeduliWarga. Fitur penilaian dapat dikembangkan lebih lanjut.'),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Tutup'))
                            ])))),
        const Card(
            child: ListTile(
                leading: Icon(Icons.settings_outlined),
                title: Text('Pengaturan'))),
        const SizedBox(height: 16),
        OutlinedButton.icon(
            onPressed: onLogout,
            icon: const Icon(Icons.logout),
            label: const Text('Keluar')),
      ]));
}
