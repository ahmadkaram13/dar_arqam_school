
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:async';
import '../models/auth_user_model.dart';
import '../services/local_storage_service.dart';
import '../services/supabase_service.dart';

class AuthController extends GetxController {
  final SupabaseClient _client = SupabaseService.client;
  final LocalStorageService _storage = LocalStorageService();
  final isPasswordRecovery = false.obs;

  late final StreamSubscription<AuthState> _authSubscription;
  final isLoading = false.obs;
  final errorMessage = ''.obs;
  final pendingEmail = ''.obs;
  @override
  void onInit() {
    super.onInit();

    _authSubscription =
        _client.auth.onAuthStateChange.listen((data) {
          if (data.event == AuthChangeEvent.passwordRecovery) {
            isPasswordRecovery.value = true;
          }
        });
  }

  @override
  void onClose() {
    _authSubscription.cancel();
    super.onClose();
  }
  User? get currentUser => _client.auth.currentUser;

  Future<String> getActiveSchoolId() async {
    final user = currentUser;

    if (user == null) {
      throw StateError('Please log in first.');
    }

    final memberships = await _client
        .from('school_memberships')
        .select('school_id')
        .eq('user_id', user.id)
        .eq('status', 'active');

    if (memberships.isEmpty) {
      throw StateError('No active school membership found.');
    }

    if (memberships.length > 1) {
      throw StateError(
        'Multiple active school memberships found. '
            'Please contact your administrator.',
      );
    }

    return memberships.first['school_id'] as String;
  }

  bool get isEmailVerified =>
      currentUser?.emailConfirmedAt != null;

  // Platform-specific authentication redirect URL
  String get _authRedirectUrl {
    if (kIsWeb) {
      return Uri.base.origin;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'darearqam://login-callback';
    }

    return 'http://localhost:8080';
  }
  // Student registration
  Future<bool> register(
      String fullName,
      String email,
      String password,
      String confirmPassword,
      ) async {
    errorMessage.value = '';

    if (fullName.trim().isEmpty ||
        email.trim().isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      errorMessage.value = 'All fields are required.';
      return false;
    }

    if (!GetUtils.isEmail(email.trim())) {
      errorMessage.value = 'Enter a valid email.';
      return false;
    }

    if (password.length < 6) {
      errorMessage.value =
      'Password must contain at least 6 characters.';
      return false;
    }

    if (password != confirmPassword) {
      errorMessage.value = 'Passwords do not match.';
      return false;
    }

    try {
      isLoading.value = true;

      final response = await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': fullName.trim()},
        emailRedirectTo: _authRedirectUrl,
      );

      final user = response.user;
      pendingEmail.value = email.trim();

      if (user == null) {
        errorMessage.value =
        'Registration could not be completed.';
        return false;
      }

      await _storage.saveUser(
        AuthUserModel(
          uid: user.id,
          fullName: fullName.trim(),
          email: email.trim(),
        ),
      );

      return true;
    } on AuthException catch (e) {
      errorMessage.value = _getError(e.message);
      return false;
    } catch (_) {
      errorMessage.value =
      'Registration failed. Please try again.';
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // Login
  Future<bool> login(String email, String password) async {
    errorMessage.value = '';

    if (email.trim().isEmpty || password.isEmpty) {
      errorMessage.value =
      'Email and password are required.';
      return false;
    }

    if (!GetUtils.isEmail(email.trim())) {
      errorMessage.value = 'Enter a valid email.';
      return false;
    }

    try {
      isLoading.value = true;

      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final user = response.user;

      if (user == null) {
        errorMessage.value =
        'Login failed. Please try again.';
        return false;
      }

      await _storage.saveUser(
        AuthUserModel(
          uid: user.id,
          fullName:
          user.userMetadata?['full_name']?.toString() ?? '',
          email: user.email ?? email.trim(),
        ),
      );

      return true;
    } on AuthException catch (e) {
      errorMessage.value = _getError(e.message);
      return false;
    } catch (_) {
      errorMessage.value =
      'Login failed. Please try again.';
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // Check email verification
  Future<bool> checkEmailVerification() async {
    errorMessage.value = '';

    try {
      if (_client.auth.currentSession == null) {
        errorMessage.value =
        'After clicking the verification link, please sign in with your email and password.';
        return false;
      }

      await _client.auth.refreshSession();

      final user = _client.auth.currentUser;
      final verified = user?.emailConfirmedAt != null;

      if (verified && user != null) {
        await _storage.saveUser(
          AuthUserModel(
            uid: user.id,
            fullName:
            user.userMetadata?['full_name']?.toString() ?? '',
            email: user.email ?? '',
          ),
        );

        pendingEmail.value = '';
      } else {
        errorMessage.value =
        'Your email is not verified yet. Please check your inbox.';
      }

      return verified;
    } on AuthException catch (e) {
      errorMessage.value = _getError(e.message);
      return false;
    } catch (_) {
      errorMessage.value =
      'Unable to check email verification.';
      return false;
    }
  }

  // Resend verification email
  Future<bool> resendVerification() async {
    errorMessage.value = '';

    final email = currentUser?.email ?? pendingEmail.value;

    if (email.isEmpty) {
      errorMessage.value =
      'Please register or enter your email first.';
      return false;
    }

    try {
      await _client.auth.resend(
        type: OtpType.signup,
        email: email,
        emailRedirectTo: _authRedirectUrl,
      );

      return true;
    } on AuthException catch (e) {
      errorMessage.value = _getError(e.message);
      return false;
    } catch (_) {
      errorMessage.value =
      'Unable to resend verification email.';
      return false;
    }
  }

  // Forgot password
  Future<bool> resetPassword(String email) async {
    errorMessage.value = '';

    if (!GetUtils.isEmail(email.trim())) {
      errorMessage.value = 'Enter a valid email.';
      return false;
    }

    try {
      isLoading.value = true;

      await _client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: _authRedirectUrl,
      );

      return true;
    } on AuthException catch (e) {
      errorMessage.value = _getError(e.message);
      return false;
    } catch (_) {
      errorMessage.value =
      'Password reset request failed.';
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // Update password
  Future<bool> updatePassword(String newPassword) async {
    errorMessage.value = '';

    if (!isPasswordRecovery.value ||
        _client.auth.currentSession == null) {
      errorMessage.value =
      'Please open the password reset link from your email first.';
      return false;
    }

    try {
      isLoading.value = true;

      await _client.auth.updateUser(
        UserAttributes(password: newPassword),
      );

      isPasswordRecovery.value = false;
      return true;
    } on AuthException catch (e) {
      errorMessage.value = _getError(e.message);
      return false;
    } catch (_) {
      errorMessage.value = 'Unable to update password.';
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // Logout
  Future<void> logout() async {
    await _client.auth.signOut();
    await _storage.clearUser();
  }

  // Retrieve locally stored profile
  Future<AuthUserModel?> getLocalUser() async {
    final profile = await _storage.getUser();

    if (profile?.uid != currentUser?.id) {
      return null;
    }

    return profile;
  }

  // Authentication error messages
  String _getError(String message) {
    final error = message.toLowerCase();

    if (error.contains('already registered') ||
        error.contains('already been registered')) {
      return 'This email is already registered.';
    }

    if (error.contains('invalid login credentials')) {
      return 'Incorrect email or password.';
    }

    if (error.contains('invalid email')) {
      return 'Invalid email address.';
    }

    if (error.contains('password should be at least') ||
        error.contains('weak password')) {
      return 'Password is too weak.';
    }

    if (error.contains('email not confirmed')) {
      return 'Please verify your email before logging in.';
    }

    if (error.contains('rate limit') ||
        error.contains('too many requests')) {
      return 'Too many attempts. Try again later.';
    }

    if (error.contains('network') ||
        error.contains('socket')) {
      return 'Check your internet connection.';
    }

    return message.isNotEmpty
        ? message
        : 'Authentication failed. Please try again.';
  }
}
