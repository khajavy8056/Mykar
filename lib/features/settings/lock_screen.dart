import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';

/// قفل برنامه: PIN (در صورت فعال بودن) یا اثر انگشت دستگاه
class LockScreen extends StatefulWidget {
  final Widget child;
  const LockScreen({super.key, required this.child});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _checking = true;
  bool _locked = false;
  String? _savedPin;
  final _pinCtrl = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    bool enabled = false;
    String? pin;
    try {
      final prefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 8));
      enabled = prefs.getBool('pin_enabled') ?? false;
      pin = prefs.getString('app_pin');
    } catch (_) {
      // اگر تنظیمات خوانده نشد، قفل نباید مانع ورود شود
      enabled = false;
      pin = null;
    }
    if (!mounted) return;
    if (enabled && pin != null && pin.isNotEmpty) {
      setState(() { _locked = true; _savedPin = pin; _checking = false; });
      _tryBiometric();
    } else {
      setState(() { _checking = false; });
    }
  }

  Future<void> _tryBiometric() async {
    try {
      final auth = LocalAuthentication();
      final available = (await auth.canCheckBiometrics.timeout(const Duration(seconds: 4))) ||
          (await auth.isDeviceSupported().timeout(const Duration(seconds: 4)));
      if (!available) return;
      final ok = await auth.authenticate(localizedReason: 'ورود به برنامه', options: const AuthenticationOptions(biometricOnly: false, stickyAuth: true));
      if (ok && mounted) setState(() => _locked = false);
    } catch (_) {
      // بیومتریک در دسترس نیست — ورود با PIN
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!_locked) return widget.child;

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(gradient: AppColors.primaryGradient, shape: BoxShape.circle),
              child: const Icon(Icons.lock_outline, color: Colors.white, size: 34),
            ),
            const SizedBox(height: 18),
            const Text('برنامه قفل است', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('برای ادامه PIN خود را وارد کنید', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            const SizedBox(height: 20),
            TextField(
              controller: _pinCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              textAlign: TextAlign.center,
              maxLength: 6,
              decoration: InputDecoration(hintText: '••••', errorText: _error, counterText: ''),
            ),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, height: 48, child: ElevatedButton(onPressed: _unlock, child: const Text('باز کردن'))),
            const SizedBox(height: 8),
            TextButton.icon(onPressed: _tryBiometric, icon: const Icon(Icons.fingerprint), label: const Text('ورود با اثر انگشت')),
          ]),
        ),
      ),
    );
  }

  void _unlock() {
    if (_pinCtrl.text == _savedPin) {
      setState(() { _locked = false; _error = null; });
    } else {
      setState(() => _error = 'PIN نادرست است');
    }
  }
}
