import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import '../../../core/providers/storage_provider.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../shared/models/user_model.dart';
import '../google/google_web_token.dart';
import '../services/auth_service.dart';

import '../../../l10n/l10n.dart';
import '../../../shared/money.dart';
enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
  error,
}

class AuthState {
  final AuthStatus status;
  final UserModel? user;
  final String? token;
  final String? activeWorkspaceId;
  final String? activeWorkspaceSlug;
  final String? errorMessage;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.token,
    this.activeWorkspaceId,
    this.activeWorkspaceSlug,
    this.errorMessage,
  });

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && token != null;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? token,
    String? activeWorkspaceId,
    String? activeWorkspaceSlug,
    String? errorMessage,
    bool clearUser = false,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      token: clearUser ? null : (token ?? this.token),
      activeWorkspaceId:
          clearUser ? null : (activeWorkspaceId ?? this.activeWorkspaceId),
      activeWorkspaceSlug:
          clearUser ? null : (activeWorkspaceSlug ?? this.activeWorkspaceSlug),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final Provider<AuthService> authServiceProvider = Provider<AuthService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AuthService(apiClient: apiClient);
});

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthService _authService;
  final SecureStorageService _storage;
  bool _expiring = false;

  AuthNotifier({
    required AuthService authService,
    required SecureStorageService storage,
  })  : _authService = authService,
        _storage = storage,
        super(const AuthState()) {
    initSession();
  }

  /// Every screen writes money in the currency of the business this session is in.
  @override
  set state(AuthState value) {
    Money.use(value.user?.currency);
    super.state = value;
  }

  /// Restores the saved session. The status stays `initial` until this resolves, so the router
  /// keeps showing the splash screen; `loading` is reserved for explicit sign-in attempts.
  Future<void> initSession() async {
    try {
      final token = await _storage.getToken();
      if (token == null || token.isEmpty) {
        state = state.copyWith(
            status: AuthStatus.unauthenticated, clearError: true);
        return;
      }
      state = state.copyWith(
        status: AuthStatus.authenticated,
        token: token,
        user: _storage.getCachedUser(),
        activeWorkspaceId: _storage.getActiveWorkspaceId(),
        activeWorkspaceSlug: _storage.getActiveWorkspaceSlug(),
      );
      // Non-blocking so startup never waits on the network; a revoked session is caught by the
      // interceptor (401 -> refresh -> expireSession).
      unawaited(_refreshUserProfile());
    } catch (_) {
      state =
          state.copyWith(status: AuthStatus.unauthenticated, clearError: true);
    }
  }

  /// Called if initial session check takes too long or user proceeds past splash.
  void forceResolveSession() {
    if (state.status == AuthStatus.initial) {
      state = state.copyWith(status: AuthStatus.unauthenticated, clearError: true);
    }
  }

  Future<void> _refreshUserProfile() async {
    try {
      final me = await _authService.getMe();
      await _storage.saveUser(me);
      if (mounted && state.isAuthenticated) state = state.copyWith(user: me);
    } catch (_) {
      // Offline or transient failure: keep the cached profile.
    }
  }

  /// Persists a successful sign-in/registration and moves to `authenticated`.
  /// The user always comes from the server; a profile is never invented client-side.
  Future<void> _establishSession(AuthResponse response,
      {String? fallbackSlug}) async {
    if (response.accessToken.isEmpty) {
      throw ApiError(
          message: L10n.current.authNoSession);
    }
    await _storage.saveToken(response.accessToken);
    final refresh = response.refreshToken;
    if (refresh != null && refresh.isNotEmpty) {
      await _storage.saveRefreshToken(refresh);
    }

    final workspaceId = response.workspaceId ?? response.workspace?.id;
    final slug =
        response.workspaceSlug ?? response.workspace?.slug ?? fallbackSlug;
    await _storage.saveActiveWorkspaceId(workspaceId ?? '');
    await _storage.saveActiveWorkspaceSlug(slug ?? '');

    final user = response.user ?? await _authService.getMe();
    await _storage.saveUser(user);

    state = AuthState(
      status: AuthStatus.authenticated,
      token: response.accessToken,
      user: user,
      activeWorkspaceId: workspaceId,
      activeWorkspaceSlug: slug,
    );
  }

  /// Adopts a session the server issued mid-flow (e.g. gym setup re-scopes the token to the new
  /// gym). The user and workspace come from the server's response, never from the client.
  Future<void> adoptSession(Map<String, dynamic> json) async {
    await _establishSession(AuthResponse.fromJson(json));
  }

  /// Opens an account read-only for Repsi support (super admin, 30 minutes, audited). The saved
  /// session goes first: its refresh token must never renew a support session.
  Future<void> startSupportSession(String token) async {
    await _storage.clearAll();
    await _storage.saveToken(token);
    final UserModel me;
    try {
      me = await _authService.getMe();
    } catch (_) {
      await _storage.clearAll();
      state = const AuthState(status: AuthStatus.unauthenticated);
      rethrow;
    }
    await _establishSession(AuthResponse(
        accessToken: token, user: me, workspaceId: me.workspaceId));
  }

  Future<bool> _guarded(
      Future<void> Function() action, String fallbackMessage) async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    try {
      await action();
      return true;
    } on ApiError catch (e) {
      await _storage.clearAll();
      state = AuthState(status: AuthStatus.error, errorMessage: e.message);
      return false;
    } catch (_) {
      await _storage.clearAll();
      state =
          AuthState(status: AuthStatus.error, errorMessage: fallbackMessage);
      return false;
    }
  }

  Future<bool> login({
    required String email,
    required String password,
    String? workspaceSlug,
  }) async {
    if (state.status == AuthStatus.loading) return false;
    return _guarded(() async {
      final response = await _authService.login(
          email: email, password: password, workspaceSlug: workspaceSlug);
      await _establishSession(response, fallbackSlug: workspaceSlug);
    }, L10n.current.authSignInFailed);
  }

  /// Asks Google for an access token (the backend checks it). Null when the person closed the window.
  Future<String?> googleAccessToken() async {
    if (kIsWeb) return requestGoogleWebAccessToken();
    final account = await GoogleSignIn(scopes: const ['email', 'profile']).signIn();
    return account == null ? null : (await account.authentication).accessToken ?? '';
  }

  Future<bool> loginWithGoogle({String? accountType}) async {
    if (state.status == AuthStatus.loading) return false;
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    try {
      // The backend validates an OAuth *access* token with Google (tokeninfo), not an ID token.
      final token = await googleAccessToken();
      if (token == null) {
        // Closed the Google window: back to the form, no error.
        state = const AuthState(status: AuthStatus.unauthenticated);
        return false;
      }
      if (token.isEmpty) {
        throw ApiError(
            message:
                L10n.current.authGoogleNoToken);
      }
      final response = await _authService.loginWithGoogle(token: token, accountType: accountType);
      await _establishSession(response);
      return true;
    } on ApiError catch (e) {
      await _storage.clearAll();
      state = AuthState(status: AuthStatus.error, errorMessage: e.message);
      return false;
    } on GoogleWebSignInError catch (e) {
      state = AuthState(status: AuthStatus.error, errorMessage: e.message);
      return false;
    } catch (e) {
      // Type only: the exception text can carry account details.
      debugPrint('Google sign-in failed: ${e.runtimeType}');
      await _storage.clearAll();
      state = AuthState(
        status: AuthStatus.error,
        errorMessage:
            L10n.current.authGoogleFailed,
      );
      return false;
    }
  }

  Future<bool> signupWithEmailOtp({
    required String fullName,
    required String email,
    required String password,
    required String emailCode,
    String? phone,
    String accountType = 'independent',
  }) {
    if (state.status == AuthStatus.loading) return Future.value(false);
    return _guarded(() async {
      final response = await _authService.signupWithEmailOtp(
        fullName: fullName,
        email: email,
        password: password,
        emailCode: emailCode,
        phone: phone,
        accountType: accountType,
      );
      await _establishSession(response);
    }, L10n.current.authCreateAccountFailed);
  }

  /// Checks a WhatsApp code. Signs in when the phone belongs to an account; otherwise returns the
  /// registration token for [completePhoneSignup] and leaves the user signed out.
  Future<PhoneVerification> verifyPhoneOtp({required String phone, required String code}) async {
    final result = await _authService.verifyPhoneOtp(phone: phone, code: code);
    final session = result.session;
    if (session != null) {
      try {
        await _establishSession(session);
      } catch (_) {
        await _storage.clearAll();
        rethrow;
      }
    }
    return result;
  }

  Future<bool> completePhoneSignup({
    required String registrationToken,
    required String fullName,
    required String email,
    String? accountType,
  }) {
    if (state.status == AuthStatus.loading) return Future.value(false);
    return _guarded(() async {
      final response = await _authService.signupWithVerifiedPhone(
        registrationToken: registrationToken,
        fullName: fullName,
        email: email,
        accountType: accountType,
      );
      await _establishSession(response);
    }, L10n.current.authCreateAccountFailed);
  }

  Future<bool> activateIndependentMode() {
    if (state.status == AuthStatus.loading) return Future.value(false);
    return _guarded(() async {
      final response = await _authService.activateIndependentMode();
      await _establishSession(response);
    }, L10n.current.authSignInFailed);
  }

  Future<bool> switchWorkspace(String? workspaceId) async {
    try {
      final response = await _authService.switchWorkspace(workspaceId: workspaceId);
      await _establishSession(response);
      return true;
    } on ApiError catch (e) {
      state = state.copyWith(errorMessage: e.message);
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>?> joinGymByCode(String code, {String? message, String asRole = 'member'}) async {
    final result = await _authService.joinGymByCode(code: code, message: message, asRole: asRole);
    final rawSession = result['session'];
    if (rawSession is Map<String, dynamic>) {
      await _establishSession(AuthResponse.fromJson(rawSession));
    } else if (rawSession is Map) {
      await _establishSession(AuthResponse.fromJson(Map<String, dynamic>.from(rawSession)));
    }
    return result;
  }

  /// Replaces the profile photo; the server's copy of the profile becomes the cached one.
  Future<void> updateAvatar(List<int> bytes, String filename) async {
    final user = await _authService.uploadAvatar(bytes, filename);
    await _storage.saveUser(user);
    if (mounted && state.isAuthenticated) state = state.copyWith(user: user);
  }

  /// After the email code is confirmed: update the cached user so the verify prompt goes away.
  /// The goal question was asked: remember it on the account (every device) and locally.
  Future<void> markGoalPrompted() async {
    final user = state.user;
    if (user == null || user.goalPrompted) return;
    final updated = user.copyWith(goalPrompted: true);
    await _storage.saveUser(updated);
    if (mounted && state.isAuthenticated) state = state.copyWith(user: updated);
    try {
      await _authService.markGoalPrompted();
    } catch (_) {
      // Offline: this device still remembers; the server learns on the next prompt.
    }
  }

  Future<void> markEmailVerified() async {
    final user = state.user;
    if (user == null) return;
    final updated = user.copyWith(emailVerified: true);
    await _storage.saveUser(updated);
    if (mounted && state.isAuthenticated) state = state.copyWith(user: updated);
  }

  Future<void> removeAvatar() async {
    final user = await _authService.removeAvatar();
    await _storage.saveUser(user);
    if (mounted && state.isAuthenticated) state = state.copyWith(user: user);
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required String gymName,
    String? gymPhone,
    String? gymCity,
  }) {
    return _guarded(() async {
      final response = await _authService.register(
        fullName: fullName,
        email: email,
        password: password,
        gymName: gymName,
        gymPhone: gymPhone,
        gymCity: gymCity,
      );
      await _establishSession(response);
    }, L10n.current.authRegistrationFailed);
  }

  Future<bool> registerMember({
    required String fullName,
    required String email,
    required String password,
    String? workspaceSlug,
    String? phone,
    String accountType = 'gym_member',
  }) {
    return _guarded(() async {
      final response = await _authService.registerMember(
        fullName: fullName,
        email: email,
        password: password,
        workspaceSlug: workspaceSlug,
        phone: phone,
        accountType: accountType,
      );
      await _establishSession(response, fallbackSlug: workspaceSlug);
    }, L10n.current.authRegistrationFailed);
  }

  Future<void> updateActiveWorkspace(String workspaceId, String slug) async {
    await _storage.saveActiveWorkspaceId(workspaceId);
    await _storage.saveActiveWorkspaceSlug(slug);
    state = state.copyWith(
      activeWorkspaceId: workspaceId,
      activeWorkspaceSlug: slug,
    );
  }

  /// Called by the network layer when the refresh token is rejected (revoked or expired session).
  Future<void> expireSession() async {
    if (_expiring || !state.isAuthenticated) return;
    _expiring = true;
    try {
      await _storage.clearAll();
      if (mounted) {
        state = AuthState(
          status: AuthStatus.unauthenticated,
          errorMessage: L10n.current.errorSessionExpired,
        );
      }
    } finally {
      _expiring = false;
    }
  }

  /// Returns null on success, otherwise the message to show the user.
  Future<String?> deleteAccount({String? password, required String confirm}) async {
    try {
      await _authService.deleteAccount(password: password, confirm: confirm);
    } on ApiError catch (e) {
      return e.message;
    } catch (_) {
      return L10n.current.authDeleteFailed;
    }
    try {
      if (!kIsWeb) await GoogleSignIn().signOut();
    } catch (_) {}
    await _storage.clearAll();
    state = const AuthState(status: AuthStatus.unauthenticated);
    return null;
  }

  Future<void> logout() async {
    await _authService.logout();
    try {
      if (!kIsWeb) await GoogleSignIn().signOut();
    } catch (_) {}
    await _storage.clearAll();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

final StateNotifierProvider<AuthNotifier, AuthState> authProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final authService = ref.watch(authServiceProvider);
  final storage = ref.watch(secureStorageServiceProvider);
  return AuthNotifier(authService: authService, storage: storage);
});
