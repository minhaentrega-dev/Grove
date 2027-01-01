import 'package:local_auth/local_auth.dart';

class GroveBiometrics {
  GroveBiometrics._();
  static final GroveBiometrics instance = GroveBiometrics._();

  final _auth = LocalAuthentication();

  Future<bool> get isAvailable async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      return canCheck && isSupported;
    } catch (_) {
      return false;
    }
  }

  /// True when the device has any lock (biometric or PIN/pattern).
  /// When false there is nothing to authenticate against, so the
  /// app gate must let the user in instead of locking them out.
  Future<bool> get isDeviceSupported async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticate({String reason = 'Unlock Grove'}) async {
    try {
      return await _auth.authenticate(localizedReason: reason);
    } catch (_) {
      return false;
    }
  }
}
