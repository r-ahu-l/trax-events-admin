import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/utils/navigation/app_routes.dart';
import 'package:trax_admin_portal/utils/navigation/navigation_keys.dart';
import 'package:trax_admin_portal/utils/navigation/routes.dart';
import 'package:trax_admin_portal/widgets/dialogs/dialogs.dart';

class InactivityController extends GetxController {
  InactivityController({
    Duration timeout = const Duration(minutes: 30),
    Duration warningOffset = const Duration(minutes: 5),
    bool showWarningPopup = true,
  })  : _timeout = timeout,
        _warningOffset = warningOffset,
        _showWarningPopup = showWarningPopup;

  final AuthController _authController = Get.find<AuthController>();
  final Duration _timeout;
  final Duration _warningOffset;
  final bool _showWarningPopup;
  final Duration _activityDebounce = const Duration(seconds: 1);

  Timer? _logoutTimer;
  Timer? _warningTimer;
  StreamSubscription<User?>? _authSubscription;
  Worker? _sessionStateWorker;
  DateTime? _lastActivityAt;
  bool _warningDialogOpen = false;
  bool _logoutInProgress = false;

  bool get _hasAuthenticatedUser =>
      _authController.firebaseAuth.currentUser != null;

  bool get _hasSupportedPortalRole =>
      _authController.isSuperAdmin || _authController.isSalesPerson;

  bool get _warningsEnabled =>
      _showWarningPopup &&
      _warningOffset > Duration.zero &&
      _warningOffset < _timeout;

  bool get _shouldTrackSession =>
      _hasAuthenticatedUser &&
      _hasSupportedPortalRole &&
      !_authController.isLoading.value &&
      !_logoutInProgress &&
      !_authController.isAccountDisabled;

  @override
  void onInit() {
    super.onInit();

    _authSubscription = _authController.firebaseAuth.authStateChanges().listen(
          (_) => _syncTrackingState(forceReset: true),
        );

    _sessionStateWorker = everAll(
      [
        _authController.userRole,
        _authController.accountDisabledState,
        _authController.isLoading,
      ],
      (_) => _syncTrackingState(),
    );

    _syncTrackingState(forceReset: true);
  }

  @override
  void onClose() {
    _authSubscription?.cancel();
    _sessionStateWorker?.dispose();
    _clearTimers();
    super.onClose();
  }

  void registerActivity({bool force = false}) {
    if (!_shouldTrackSession || _warningDialogOpen) {
      return;
    }

    final now = DateTime.now();
    if (!force &&
        _lastActivityAt != null &&
        now.difference(_lastActivityAt!) < _activityDebounce) {
      return;
    }

    _lastActivityAt = now;
    _scheduleTimers();
  }

  void staySignedInFromWarning() {
    _warningDialogOpen = false;
    registerActivity(force: true);
  }

  Future<void> logoutDueToInactivity() async {
    if (_logoutInProgress) {
      return;
    }

    _logoutInProgress = true;
    _warningDialogOpen = false;
    _dismissWarningDialogIfNeeded();
    _clearTimers();

    try {
      await _authController.logout();
    } finally {
      _logoutInProgress = false;
    }

    final navContext = rootNavigatorKey.currentContext;
    if (navContext != null && navContext.mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = rootNavigatorKey.currentContext;
        if (context != null && context.mounted) {
          pushAndRemoveAllRoute(AppRoute.welcome, context);
        }
      });
    }
  }

  void _syncTrackingState({bool forceReset = false}) {
    if (!_shouldTrackSession) {
      _dismissWarningDialogIfNeeded();
      _clearTimers();
      _lastActivityAt = null;
      return;
    }

    if (forceReset || _logoutTimer == null) {
      registerActivity(force: true);
    }
  }

  void _scheduleTimers() {
    _clearTimers();

    if (_warningsEnabled) {
      final warningDelay = _timeout - _warningOffset;
      _warningTimer = Timer(warningDelay, _showWarningDialog);
    }

    _logoutTimer = Timer(_timeout, () {
      unawaited(logoutDueToInactivity());
    });
  }

  void _showWarningDialog() {
    if (!_shouldTrackSession || _warningDialogOpen) {
      return;
    }

    final context = rootNavigatorKey.currentContext;
    if (context == null || !context.mounted) {
      return;
    }

    _warningDialogOpen = true;

    Dialogs.showInactivityWarningDialog(
      context,
      remaining: _warningOffset,
      onStaySignedIn: staySignedInFromWarning,
      onLogoutNow: () {
        unawaited(logoutDueToInactivity());
      },
    ).whenComplete(() {
      _warningDialogOpen = false;
    });
  }

  void _dismissWarningDialogIfNeeded() {
    if (!_warningDialogOpen) {
      return;
    }

    _warningDialogOpen = false;
    final navigator = rootNavigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    }
  }

  void _clearTimers() {
    _warningTimer?.cancel();
    _warningTimer = null;
    _logoutTimer?.cancel();
    _logoutTimer = null;
  }
}
