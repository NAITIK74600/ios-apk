import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_brand_mark.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';
import 'auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _employeeIdController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _showOptionalEmployeeId = false;
  bool _biometricLinked = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_hydrateSavedState);
  }

  Future<void> _hydrateSavedState() async {
    final ctrl = ref.read(authControllerProvider.notifier);
    final savedId = await ctrl.readRememberedIdentifier();
    final linked = await ctrl.isBiometricPasskeyLinked();
    if (!mounted) return;
    setState(() {
      if (savedId != null &&
          savedId.isNotEmpty &&
          _identifierController.text.isEmpty) {
        _identifierController.text = savedId;
      }
      _biometricLinked = linked;
    });
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    _employeeIdController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    final expectedEmpId = _employeeIdController.text.trim();
    await ref.read(authControllerProvider.notifier).login(
          identifier: _identifierController.text.trim(),
          password: _passwordController.text,
          expectedEmployeeId: expectedEmpId.isEmpty ? null : expectedEmpId,
          rememberMe: _rememberMe,
          enableBiometric: _rememberMe,
        );
  }

  Future<void> _triggerFingerprintLogin() async {
    FocusScope.of(context).unfocus();
    await ref.read(authControllerProvider.notifier).loginWithBiometrics();
  }

  Future<void> _openForgotPasswordSheet() async {
    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => _ForgotPasswordSheet(
        initialIdentifier: _identifierController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final tokens = EdufyiThemeTokens.of(context);
    final isDark = tokens.isDark;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Scaffold(
      backgroundColor: tokens.canvasBg,
      body: EdufyiAmbientBackground(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Top-right subtle campus photography faded cleanly into Alabaster backdrop
            Positioned(
              top: 0,
              right: 0,
              width: 240,
              height: 240,
              child: IgnorePointer(
                child: ShaderMask(
                  shaderCallback: (Rect bounds) => const RadialGradient(
                    center: Alignment.topRight,
                    radius: 1.0,
                    colors: <Color>[
                      Color(0x55FFFFFF),
                      Color(0x00FFFFFF),
                    ],
                  ).createShader(bounds),
                  blendMode: BlendMode.dstIn,
                  child: Opacity(
                    opacity: isDark ? 0.14 : 0.24,
                    child: Image.asset(
                      'assets/images/login_campus_bg.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
            Column(
              children: <Widget>[
                Expanded(
                  child: SafeArea(
                    bottom: false,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 430),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(
                              begin: disableAnim ? 1.0 : 0.0,
                              end: 1.0,
                            ),
                            duration: disableAnim
                                ? Duration.zero
                                : const Duration(milliseconds: 420),
                            curve: Curves.easeOutCubic,
                            builder: (
                              BuildContext context,
                              double value,
                              Widget? child,
                            ) {
                              return Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, (1.0 - value) * 16),
                                  child: child,
                                ),
                              );
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    EdufyiHorizontalLogo(
                                      height: 36,
                                      onDark: isDark,
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: tokens.softAccent,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: tokens.accent
                                              .withValues(alpha: 0.25),
                                        ),
                                      ),
                                      child: Text(
                                        'Edufyi HR ONE',
                                        style: TextStyle(
                                          color: tokens.accent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  'Welcome Back!',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineLarge
                                      ?.copyWith(
                                        fontSize: 30,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.7,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: <Widget>[
                                    Container(
                                      width: 32,
                                      height: 4,
                                      decoration: BoxDecoration(
                                        color: tokens.accent,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      width: 14,
                                      height: 4,
                                      decoration: BoxDecoration(
                                        color: tokens.softAccent,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Sign in to mark attendance, request leave, view payslips & track daily targets.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: tokens.textMuted,
                                      ),
                                ),
                                const SizedBox(height: 18),
                                GlassCard(
                                  useBlur: true,
                                  blurSigma: 20,
                                  borderRadius: 24,
                                  padding: const EdgeInsets.all(20),
                                  child: Form(
                                    key: _formKey,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: <Widget>[
                                        if (authState.errorMessage !=
                                            null) ...<Widget>[
                                          Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? const Color(0x28DC2626)
                                                  : AppColors.dangerSoft,
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              border: Border.all(
                                                color: AppColors.danger
                                                    .withValues(alpha: 0.4),
                                              ),
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: <Widget>[
                                                Icon(
                                                  Icons.error_outline_rounded,
                                                  color: isDark
                                                      ? const Color(0xFFFCA5A5)
                                                      : AppColors.danger,
                                                  size: 18,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    authState.errorMessage!,
                                                    style: TextStyle(
                                                      color: isDark
                                                          ? const Color(
                                                              0xFFFEE2E2)
                                                          : AppColors.danger,
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                                InkWell(
                                                  onTap: () => ref
                                                      .read(
                                                        authControllerProvider
                                                            .notifier,
                                                      )
                                                      .clearError(),
                                                  child: Icon(
                                                    Icons.close_rounded,
                                                    size: 16,
                                                    color: isDark
                                                        ? const Color(
                                                            0xFFFCA5A5)
                                                        : AppColors.danger,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                        ],
                                        PremiumInput(
                                          controller: _identifierController,
                                          enabled: !authState.isSubmitting,
                                          label:
                                              'Work Email, Username, or Employee ID',
                                          hint: 'name@edufyitech.in or ETS21201',
                                          prefixIcon: Icons.badge_outlined,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          textInputAction: TextInputAction.next,
                                          autofillHints: const <String>[
                                            AutofillHints.username,
                                            AutofillHints.email,
                                          ],
                                          validator:
                                              Validators.validateIdentifier,
                                        ),
                                        const SizedBox(height: 13),
                                        PremiumInput(
                                          controller: _passwordController,
                                          enabled: !authState.isSubmitting,
                                          obscureText: _obscurePassword,
                                          label: 'Password',
                                          hint: 'Enter your HR ONE password',
                                          prefixIcon:
                                              Icons.lock_outline_rounded,
                                          textInputAction:
                                              _showOptionalEmployeeId
                                                  ? TextInputAction.next
                                                  : TextInputAction.done,
                                          autofillHints: const <String>[
                                            AutofillHints.password,
                                          ],
                                          onFieldSubmitted: (_) {
                                            if (!_showOptionalEmployeeId) {
                                              _submit();
                                            }
                                          },
                                          suffixIcon: IconButton(
                                            onPressed: () {
                                              setState(() {
                                                _obscurePassword =
                                                    !_obscurePassword;
                                              });
                                            },
                                            tooltip: _obscurePassword
                                                ? 'Show password'
                                                : 'Hide password',
                                            icon: Icon(
                                              _obscurePassword
                                                  ? Icons.visibility_outlined
                                                  : Icons
                                                      .visibility_off_outlined,
                                              color: tokens.textMuted,
                                            ),
                                          ),
                                          validator:
                                              Validators.validatePassword,
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: <Widget>[
                                            InkWell(
                                              onTap: authState.isSubmitting
                                                  ? null
                                                  : () => setState(() {
                                                        _rememberMe =
                                                            !_rememberMe;
                                                      }),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: <Widget>[
                                                  SizedBox(
                                                    width: 24,
                                                    height: 24,
                                                    child: Checkbox(
                                                      value: _rememberMe,
                                                      activeColor:
                                                          tokens.accent,
                                                      shape:
                                                          RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                      ),
                                                      onChanged: authState
                                                              .isSubmitting
                                                          ? null
                                                          : (bool? v) {
                                                              setState(() {
                                                                _rememberMe =
                                                                    v ?? true;
                                                              });
                                                            },
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    'Remember Me',
                                                    style: TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color:
                                                          tokens.textSecondary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const Spacer(),
                                            TextButton(
                                              onPressed: authState.isSubmitting
                                                  ? null
                                                  : _openForgotPasswordSheet,
                                              style: TextButton.styleFrom(
                                                foregroundColor: tokens.accent,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                ),
                                                minimumSize: const Size(0, 34),
                                              ),
                                              child: const Text(
                                                'Forgot password?',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: TextButton(
                                            onPressed: authState.isSubmitting
                                                ? null
                                                : () => setState(() {
                                                      _showOptionalEmployeeId =
                                                          !_showOptionalEmployeeId;
                                                    }),
                                            style: TextButton.styleFrom(
                                              foregroundColor: tokens.textMuted,
                                              padding: EdgeInsets.zero,
                                              minimumSize: const Size(0, 30),
                                            ),
                                            child: Text(
                                              _showOptionalEmployeeId
                                                  ? 'Hide Employee ID verification'
                                                  : 'Verify Employee ID on this device',
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (_showOptionalEmployeeId) ...<Widget>[
                                          const SizedBox(height: 6),
                                          PremiumInput(
                                            controller: _employeeIdController,
                                            enabled: !authState.isSubmitting,
                                            textCapitalization:
                                                TextCapitalization.characters,
                                            textInputAction:
                                                TextInputAction.done,
                                            onFieldSubmitted: (_) => _submit(),
                                            label:
                                                'Confirm Employee ID (Optional)',
                                            hint: 'ETS21201',
                                            helperText:
                                                'Verifies this device binds strictly to your Employee ID',
                                            prefixIcon:
                                                Icons.verified_user_outlined,
                                            validator: Validators
                                                .validateOptionalEmployeeId,
                                          ),
                                        ],
                                        const SizedBox(height: 16),
                                        ElevatedButton(
                                          onPressed: authState.isSubmitting
                                              ? null
                                              : _submit,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                AppColors.primaryDeep,
                                            foregroundColor: Colors.white,
                                            minimumSize:
                                                const Size.fromHeight(50),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                          ),
                                          child: authState.isSubmitting
                                              ? const SizedBox(
                                                  width: 20,
                                                  height: 20,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2.2,
                                                    color: Colors.white,
                                                  ),
                                                )
                                              : const Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: <Widget>[
                                                    Text(
                                                      'Sign In',
                                                      style: TextStyle(
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                    SizedBox(width: 8),
                                                    Icon(
                                                      Icons
                                                          .arrow_forward_rounded,
                                                      size: 18,
                                                    ),
                                                  ],
                                                ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                // Biometric Fingerprint Trigger Section (Stitch screen 1)
                                Column(
                                  children: <Widget>[
                                    InkWell(
                                      onTap: authState.isSubmitting
                                          ? null
                                          : _triggerFingerprintLogin,
                                      borderRadius: BorderRadius.circular(999),
                                      child: Container(
                                        width: 68,
                                        height: 68,
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: tokens.glassSurface,
                                          border: Border.all(
                                            color: tokens.accent
                                                .withValues(alpha: 0.28),
                                            width: 1.4,
                                          ),
                                          boxShadow: <BoxShadow>[
                                            BoxShadow(
                                              color: tokens.accent
                                                  .withValues(alpha: 0.16),
                                              blurRadius: 18,
                                              offset: const Offset(0, 6),
                                            ),
                                          ],
                                        ),
                                        child: Container(
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: <Color>[
                                                AppColors.primaryBright,
                                                AppColors.primaryDeep,
                                              ],
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.fingerprint_rounded,
                                            color: Colors.white,
                                            size: 30,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      _biometricLinked
                                          ? 'Tap Fingerprint to Instant Unlock'
                                          : 'Login with Fingerprint',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: _biometricLinked
                                                ? tokens.accent
                                                : null,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _biometricLinked
                                          ? 'PASSKEY READY  •  1-TAP BIOMETRIC ACCESS'
                                          : 'QUICK  •  SECURE  •  EASY',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.1,
                                        color: tokens.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Signature Dark Security Bar (#053336 from EduFyiBiometricLogin.html)
                Container(
                  width: double.infinity,
                  color: AppColors.primaryDeep,
                  padding: EdgeInsets.fromLTRB(
                    16,
                    11,
                    16,
                    11 + MediaQuery.viewPaddingOf(context).bottom,
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        Icons.verified_user_rounded,
                        size: 14,
                        color: AppColors.electricCyan,
                      ),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Protected by 256-bit Encryption & Geofenced Access',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xE6FFFFFF),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ForgotPasswordSheet extends ConsumerStatefulWidget {
  const _ForgotPasswordSheet({required this.initialIdentifier});

  final String initialIdentifier;

  @override
  ConsumerState<_ForgotPasswordSheet> createState() =>
      _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends ConsumerState<_ForgotPasswordSheet> {
  late final TextEditingController _identifierCtrl;
  final TextEditingController _otpCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _statusMsg;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _identifierCtrl = TextEditingController(text: widget.initialIdentifier);
  }

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _otpCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final id = _identifierCtrl.text.trim();
    if (id.isEmpty) {
      setState(() {
        _isError = true;
        _statusMsg = 'Enter your work email or Employee ID.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _statusMsg = null;
      _isError = false;
    });
    try {
      final msg = await ref
          .read(authControllerProvider.notifier)
          .requestPasswordResetOtp(id);
      if (mounted) {
        setState(() {
          _busy = false;
          _codeSent = true;
          _statusMsg = msg;
          _isError = false;
        });
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMsg = e.message;
          _isError = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMsg = 'Unable to send reset code right now.';
          _isError = true;
        });
      }
    }
  }

  Future<void> _resetPassword() async {
    final id = _identifierCtrl.text.trim();
    final otp = _otpCtrl.text.trim();
    final newPass = _passwordCtrl.text.trim();
    if (id.isEmpty || otp.isEmpty || newPass.length < 8) {
      setState(() {
        _isError = true;
        _statusMsg =
            'Enter the 6-digit email code and a new password (min 8 chars).';
      });
      return;
    }
    setState(() {
      _busy = true;
      _statusMsg = null;
      _isError = false;
    });
    try {
      final msg = await ref
          .read(authControllerProvider.notifier)
          .completePasswordResetOtp(
            identifier: id,
            otp: otp,
            newPassword: newPass,
          );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMsg = e.message;
          _isError = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMsg = 'Unable to verify code. Check your OTP and retry.';
          _isError = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    return GlassBottomSheet(
      title: 'Reset Password',
      subtitle: _codeSent
          ? 'Enter the 6-digit verification code sent to your work email along with your new password.'
          : 'We will email a 6-digit verification code to your registered work email.',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_statusMsg != null) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _isError
                    ? const Color(0x28DC2E3F)
                    : const Color(0x2810B981),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isError
                      ? AppColors.danger.withValues(alpha: 0.45)
                      : AppColors.success.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                _statusMsg!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _isError
                      ? (tokens.isDark
                          ? const Color(0xFFFCA5A5)
                          : AppColors.danger)
                      : (tokens.isDark
                          ? const Color(0xFF6EE7B7)
                          : AppColors.success),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          PremiumInput(
            controller: _identifierCtrl,
            enabled: !_busy && !_codeSent,
            label: 'Work Email or Employee ID',
            prefixIcon: Icons.mail_outline_rounded,
          ),
          if (_codeSent) ...<Widget>[
            const SizedBox(height: 12),
            PremiumInput(
              controller: _otpCtrl,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              label: '6-digit verification code',
              prefixIcon: Icons.pin_outlined,
            ),
            const SizedBox(height: 12),
            PremiumInput(
              controller: _passwordCtrl,
              enabled: !_busy,
              obscureText: true,
              label: 'New Password (min 8 characters)',
              prefixIcon: Icons.lock_reset_rounded,
            ),
          ],
          const SizedBox(height: 18),
          GradientButton(
            label: _codeSent ? 'Reset Password' : 'Send Verification Code',
            isLoading: _busy,
            onPressed: _codeSent ? _resetPassword : _sendCode,
          ),
        ],
      ),
    );
  }
}
