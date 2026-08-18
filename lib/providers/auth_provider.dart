import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/api_config.dart';
import '../models/app_models.dart';

class AuthProvider extends ChangeNotifier {
  AppUser? _currentUser;
  String? _profileId;
  String _schoolName = '';
  String? _lastLoginError;

  AppUser? get currentUser => _currentUser;
  String? get profileId => _profileId;
  bool get isLoggedIn => _currentUser != null;
  String get schoolName => _schoolName;
  UserRole get role => _currentUser?.role ?? UserRole.parent;

  /// Set only when [login] fails for a reason other than the backend
  /// rejecting the credentials (e.g. no network/server reachable) — null
  /// otherwise, so the UI can fall back to the generic "check your details"
  /// message for an actual auth rejection.
  String? get lastLoginError => _lastLoginError;

  /// Resolves [phone]+[schoolName] to a real backend account and signs in.
  /// [schoolName] is matched against the school's slug, code, or name
  /// (case-insensitive) — the login screen's "School Name" field is a real
  /// input, not decorative, since a Super Admin can create schools this
  /// app build was never configured with. Falls back to the build's
  /// configured default school if the field is left blank. Returns false
  /// for any failure (unknown phone, wrong school, wrong password) without
  /// distinguishing which — the backend's /auth/login always returns the
  /// same generic failure, so a failed login can never be used to
  /// enumerate registered phone numbers.
  Future<bool> login({
    required String schoolName,
    required String phone,
    required String password,
  }) async {
    _lastLoginError = null;
    try {
      final response = await ApiClient.post('/auth/login', body: {
        'schoolSlug': schoolName.trim().isNotEmpty ? schoolName.trim() : ApiConfig.schoolSlug,
        'phone': phone,
        'password': password,
      });
      await ApiClient.setToken(response['token'] as String);
      _applyProfile(response['profile'] as Map<String, dynamic>, response['school_name'] as String? ?? '');
      return true;
    } on ApiException catch (e) {
      debugPrint('LOGIN DEBUG: API EXCEPTION: $e');
      return false;
    } catch (e) {
      debugPrint('LOGIN DEBUG: EXCEPTION: $e');
      _lastLoginError = 'Could not reach the server: $e';
      return false;
    }
  }

  /// Restores a previously-persisted session on app start, if any.
  Future<bool> restoreSession() async {
    if (ApiClient.token == null) return false;
    try {
      final response = await ApiClient.get('/auth/me');
      _applyProfile(response['profile'] as Map<String, dynamic>, response['school_name'] as String? ?? '');
      return true;
    } catch (_) {
      await ApiClient.clearToken();
      return false;
    }
  }

  void _applyProfile(Map<String, dynamic> profileRow, String schoolName) {
    _schoolName = schoolName;
    _currentUser = AppUser(
      name: profileRow['name'] as String,
      email: (profileRow['contact_email'] as String?) ?? '',
      phone: profileRow['phone'] as String,
      role: UserRoleWire.fromWire(profileRow['role'] as String),
      designation: (profileRow['designation'] as String?) ?? '',
    );
    _profileId = profileRow['id'] as String;
    notifyListeners();
  }

  Future<void> changePassword(String newPassword) async {
    await ApiClient.patch('/auth/password', body: {'newPassword': newPassword});
  }

  Future<void> logout() async {
    // Best-effort audit hook for admin/super-admin logouts — never blocks
    // clearing the local session even if the request fails.
    try {
      await ApiClient.post('/auth/logout');
    } catch (_) {}
    await ApiClient.clearToken();
    _currentUser = null;
    _profileId = null;
    notifyListeners();
  }
}
