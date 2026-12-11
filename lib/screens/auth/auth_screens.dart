import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/api_client.dart';
import '../../api/models.dart';
import '../../config.dart';
import '../../state/auth_controller.dart';
import '../../state/theme_controller.dart';
import '../../utils/pow_solver.dart';
import '../../widgets/common.dart';
import '../../brand.dart';

/// Shared frame for the sign-in screens: logo, heading and a scrolling form.
class _AuthFrame extends StatelessWidget {
  const _AuthFrame({
    required this.title,
    required this.subtitle,
    required this.children,
    this.showBack = false,
  });
  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        automaticallyImplyLeading: showBack,
        actions: const [_ThemeButton(), SizedBox(width: 8)],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: GlowBackground(
          child: SafeArea(
            bottom: false,
            child: Center(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  32 +
                      (bottomInset > 0
                          ? bottomInset
                          : MediaQuery.paddingOf(context).bottom),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const FadeSlideIn(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Wordmark(height: 40),
                          ),
                        ),
                      ),
                      const SizedBox(height: 36),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 80),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: Theme.of(context).textTheme.headlineLarge
                                    ?.copyWith(fontSize: 34),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                subtitle,
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 160),
                        child: GlassPanel(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: children,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cycles System, Light and Dark before signing in; Account has the full switch.
class _ThemeButton extends StatelessWidget {
  const _ThemeButton();

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    final (icon, label, next) = switch (theme.mode) {
      ThemeMode.system => (
        Icons.brightness_auto_outlined,
        'Theme: system',
        ThemeMode.light,
      ),
      ThemeMode.light => (
        Icons.light_mode_outlined,
        'Theme: light',
        ThemeMode.dark,
      ),
      ThemeMode.dark => (
        Icons.dark_mode_outlined,
        'Theme: dark',
        ThemeMode.system,
      ),
    };
    return IconButton(
      tooltip: label,
      icon: Icon(icon),
      onPressed: () => theme.setMode(next),
    );
  }
}

class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.controller,
    this.label = 'Password',
    this.validator,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final VoidCallback? onSubmitted;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      autofillHints: const [AutofillHints.password],
      textInputAction: widget.onSubmitted != null
          ? TextInputAction.done
          : TextInputAction.next,
      onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      validator:
          widget.validator ??
          (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _hidden ? 'Show password' : 'Hide password',
          icon: Icon(
            _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          ),
          onPressed: () => setState(() => _hidden = !_hidden),
        ),
      ),
    );
  }
}

String? _validateEmail(String? v) {
  final value = v?.trim() ?? '';
  if (value.isEmpty) return 'Enter your email';
  if (!emailPattern.hasMatch(value)) return 'Enter a valid email address';
  return null;
}

String? _validateNewPassword(String? v) {
  if (v == null || v.isEmpty) return 'Enter a password';
  return null;
}

/// Horizontal "── or ──" divider used between primary and secondary actions.
class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('or', style: TextStyle(color: scheme.onSurfaceVariant)),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/* ------------------------------------------------------------------ */

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthController>().login(_email.text, _password.text);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e is ApiException && e.status == 401
            ? 'Email or password is incorrect.'
            : errorMessage(e),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notice = context.select<AuthController, String?>((a) => a.notice);
    return _AuthFrame(
      title: 'Welcome back',
      subtitle: 'Sign in to your ${AppBrand.name} account.',
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (notice != null && _error == null) ...[
                  Notice(message: notice, tone: Tone.info),
                  const SizedBox(height: 16),
                ],
                if (_error != null) ...[
                  Notice(message: _error!),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  validator: _validateEmail,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 22),
                _PasswordField(controller: _password, onSubmitted: _submit),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        settings: const RouteSettings(
                          name: 'ForgotPasswordScreen',
                        ),
                        builder: (_) => const ForgotPasswordScreen(),
                      ),
                    ),
                    child: const Text('Forgot password?'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 52,
                  child: LoadingButton(
                    label: 'Sign in',
                    loading: _busy,
                    onPressed: _submit,
                  ),
                ),
                const SizedBox(height: 20),
                const _OrDivider(),
                const SizedBox(height: 4),
                // Wraps onto two lines with large text sizes instead of overflowing.
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text("Don't have an account?"),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          settings: const RouteSettings(name: 'RegisterScreen'),
                          builder: (_) => const RegisterScreen(),
                        ),
                      ),
                      child: const Text('Create one'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/* ------------------------------------------------------------------ */

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  AuthChallenge? _prefetchedChallenge;
  DateTime? _prefetchedAt;

  @override
  void initState() {
    super.initState();
    _prefetchChallenge();
  }

  Future<void> _prefetchChallenge() async {
    try {
      final challenge = await context
          .read<AuthController>()
          .api
          .authChallenge();
      if (!mounted) return;
      _prefetchedChallenge = challenge;
      _prefetchedAt = DateTime.now();
    } catch (_) {
      // Quietly fall back to fetching on submit if offline or in navigation widget tests.
    }
  }

  Future<(AuthChallenge, DateTime)> _consumeOrFetchChallenge() async {
    final cached = _prefetchedChallenge;
    final fetchedAt = _prefetchedAt;
    _prefetchedChallenge = null;
    _prefetchedAt = null;

    if (cached != null && fetchedAt != null) {
      final ageSeconds = DateTime.now().difference(fetchedAt).inSeconds;
      if (ageSeconds < (cached.expiresInSeconds - 20)) {
        return (cached, fetchedAt);
      }
    }

    final freshAt = DateTime.now();
    final fresh = await context.read<AuthController>().api.authChallenge();
    return (fresh, freshAt);
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthController>();
      final (challenge, issuedLocallyAt) = await _consumeOrFetchChallenge();
      final powSolution = await PowSolver.solve(
        challengeId: challenge.challengeId,
        nonce: challenge.nonce,
        difficulty: challenge.difficulty,
      );

      String? turnstileToken;
      if (challenge.turnstileRequired &&
          AppConfig.turnstileTokenProvider != null) {
        turnstileToken = await AppConfig.turnstileTokenProvider!(
          challenge.turnstileSiteKey,
        );
      }

      String? appCheckToken;
      if (challenge.appCheckRequired &&
          AppConfig.appCheckTokenProvider != null) {
        appCheckToken = await AppConfig.appCheckTokenProvider!();
      }

      // Ensure human behavioral timing floor is satisfied on quick retries.
      final elapsedMs = DateTime.now()
          .difference(issuedLocallyAt)
          .inMilliseconds;
      final remainingMs = challenge.minSolveTimeMs - elapsedMs;
      if (remainingMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: remainingMs + 40));
      }

      // The backend takes one name field, so first and last name are joined.
      final name = '${_firstName.text.trim()} ${_lastName.text.trim()}';
      final email = _email.text.trim();
      final password = _password.text;

      final pending = await auth.initiateRegistration(
        name: name,
        email: email,
        password: password,
        challengeId: challenge.challengeId,
        powSolution: powSolution,
        turnstileToken: turnstileToken,
        appCheckToken: appCheckToken,
      );

      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          settings: const RouteSettings(name: 'VerifyRegistrationScreen'),
          builder: (_) => VerifyRegistrationScreen(
            name: name,
            email: pending.email.isNotEmpty ? pending.email : email,
            password: password,
            initialCooldownSeconds: pending.resendCooldownSeconds,
            initialMessage: pending.message,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e is ApiException && e.status == 409
            ? 'An account with this email already exists.'
            : errorMessage(e),
      );
      _prefetchChallenge();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthFrame(
      showBack: true,
      title: 'Create your account',
      subtitle: 'Create your ${AppBrand.name} account and start making videos.',
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  Notice(message: _error!),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _firstName,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.givenName],
                  textInputAction: TextInputAction.next,
                  validator: (v) => (v?.trim() ?? '').isEmpty
                      ? 'Enter your first name'
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'First name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 22),
                TextFormField(
                  controller: _lastName,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.familyName],
                  textInputAction: TextInputAction.next,
                  validator: (v) =>
                      (v?.trim() ?? '').isEmpty ? 'Enter your last name' : null,
                  decoration: const InputDecoration(
                    labelText: 'Last name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 22),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  validator: _validateEmail,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 22),
                _PasswordField(
                  controller: _password,
                  validator: _validateNewPassword,
                ),
                const SizedBox(height: 22),
                _PasswordField(
                  controller: _confirm,
                  label: 'Confirm password',
                  validator: (v) =>
                      v != _password.text ? 'Passwords do not match' : null,
                  onSubmitted: _submit,
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 52,
                  child: LoadingButton(
                    label: 'Create account',
                    loading: _busy,
                    onPressed: _submit,
                  ),
                ),
                const SizedBox(height: 14),
                const _LegalNotice(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Consent line under sign-up, linking to the Terms and Privacy Policy.
class _LegalNotice extends StatelessWidget {
  const _LegalNotice();

  Future<void> _open(BuildContext context, String path) async {
    final ok = await launchUrl(
      Uri.parse('${AppConfig.websiteUrl}$path'),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && context.mounted) {
      showMessage(context, 'Could not open ${AppConfig.websiteUrl}$path.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
    Widget link(String label, String path) => InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: () => _open(context, path),
      child: Text(
        label,
        style: TextStyle(
          color: scheme.primary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      runSpacing: 4,
      children: [
        Text('By creating an account, you agree to the ', style: muted),
        link('Terms of Service', '/terms'),
        Text(' and ', style: muted),
        link('Privacy Policy', '/privacy'),
        Text('.', style: muted),
      ],
    );
  }
}

/* ------------------------------------------------------------------ */

class VerifyRegistrationScreen extends StatefulWidget {
  const VerifyRegistrationScreen({
    super.key,
    required this.name,
    required this.email,
    required this.password,
    this.initialCooldownSeconds = 60,
    this.initialMessage,
  });

  final String name;
  final String email;
  final String password;
  final int initialCooldownSeconds;
  final String? initialMessage;

  @override
  State<VerifyRegistrationScreen> createState() =>
      _VerifyRegistrationScreenState();
}

class _VerifyRegistrationScreenState extends State<VerifyRegistrationScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  Timer? _cooldownTimer;
  late int _cooldownRemaining = widget.initialCooldownSeconds;
  bool _busy = false;
  bool _resending = false;
  String? _error;
  late String? _info = widget.initialMessage;

  @override
  void initState() {
    super.initState();
    _startCooldown(widget.initialCooldownSeconds);
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownRemaining = seconds.clamp(0, 600));
    if (_cooldownRemaining <= 0) return;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownRemaining <= 1) {
        timer.cancel();
        setState(() => _cooldownRemaining = 0);
      } else {
        setState(() => _cooldownRemaining -= 1);
      }
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthController>().verifyRegistration(
        widget.email,
        _code.text.trim(),
      );
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendCode() async {
    if (_cooldownRemaining > 0 || _resending || _busy) return;
    setState(() {
      _resending = true;
      _error = null;
      _info = null;
    });
    try {
      final auth = context.read<AuthController>();
      final issuedLocallyAt = DateTime.now();
      final challenge = await auth.api.authChallenge();
      final powSolution = await PowSolver.solve(
        challengeId: challenge.challengeId,
        nonce: challenge.nonce,
        difficulty: challenge.difficulty,
      );

      String? turnstileToken;
      if (challenge.turnstileRequired &&
          AppConfig.turnstileTokenProvider != null) {
        turnstileToken = await AppConfig.turnstileTokenProvider!(
          challenge.turnstileSiteKey,
        );
      }

      String? appCheckToken;
      if (challenge.appCheckRequired &&
          AppConfig.appCheckTokenProvider != null) {
        appCheckToken = await AppConfig.appCheckTokenProvider!();
      }

      final elapsedMs = DateTime.now()
          .difference(issuedLocallyAt)
          .inMilliseconds;
      final remainingMs = challenge.minSolveTimeMs - elapsedMs;
      if (remainingMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: remainingMs + 40));
      }

      final pending = await auth.initiateRegistration(
        name: widget.name,
        email: widget.email,
        password: widget.password,
        challengeId: challenge.challengeId,
        powSolution: powSolution,
        turnstileToken: turnstileToken,
        appCheckToken: appCheckToken,
      );

      if (!mounted) return;
      setState(
        () => _info = 'A fresh 6-digit code was sent to ${widget.email}.',
      );
      _startCooldown(pending.resendCooldownSeconds);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthFrame(
      showBack: true,
      title: 'Verify your email',
      subtitle: 'Enter the 6-digit verification code sent to ${widget.email}.',
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_info != null && _error == null) ...[
                Notice(message: _info!, tone: Tone.info),
                const SizedBox(height: 16),
              ],
              if (_error != null) ...[
                Notice(message: _error!),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _code,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 8,
                ),
                onFieldSubmitted: (_) => _verify(),
                validator: (v) {
                  final digits = v?.trim() ?? '';
                  if (digits.length != 6) {
                    return 'Enter the 6-digit verification code';
                  }
                  return null;
                },
                decoration: const InputDecoration(
                  labelText: '6-digit code',
                  hintText: '000000',
                  prefixIcon: Icon(Icons.verified_user_outlined),
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                height: 52,
                child: LoadingButton(
                  label: 'Verify & create account',
                  loading: _busy,
                  onPressed: _verify,
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: (_cooldownRemaining > 0 || _resending || _busy)
                    ? null
                    : _resendCode,
                child: Text(
                  _resending
                      ? 'Sending new code…'
                      : _cooldownRemaining > 0
                      ? 'Resend code in ${_cooldownRemaining}s'
                      : 'Resend verification code',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/* ------------------------------------------------------------------ */

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthController>().api.forgotPassword(
        _email.text.trim(),
      );
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthFrame(
      showBack: true,
      title: 'Reset your password',
      subtitle: "Enter your email and we'll send you a reset code.",
      children: [
        if (_sent) ...[
          const Notice(
            tone: Tone.success,
            title: 'Check your email',
            message:
                'If an account exists for that email, a reset link is on its way. '
                'It contains a code you can paste on the next screen.',
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                settings: const RouteSettings(name: 'ResetPasswordScreen'),
                builder: (_) => const ResetPasswordScreen(),
              ),
            ),
            child: const Text('I have a reset code'),
          ),
        ] else
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  Notice(message: _error!),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  validator: _validateEmail,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 52,
                  child: LoadingButton(
                    label: 'Send reset link',
                    loading: _busy,
                    onPressed: _submit,
                  ),
                ),
                const SizedBox(height: 12),
                const _OrDivider(),
                TextButton(
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      settings: const RouteSettings(
                        name: 'ResetPasswordScreen',
                      ),
                      builder: (_) => const ResetPasswordScreen(),
                    ),
                  ),
                  child: const Text('I already have a code'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/* ------------------------------------------------------------------ */

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, this.token});
  final String? token;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _token = TextEditingController(text: widget.token ?? '');
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _token.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  /// Accepts the bare code or the whole link from the email.
  String _extractToken(String raw) {
    final value = raw.trim();
    final uri = Uri.tryParse(value);
    return uri?.queryParameters['token'] ?? value;
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthController>().api.resetPassword(
        _extractToken(_token.text),
        _password.text,
      );
      if (!mounted) return;
      showMessage(context, 'Password updated. Log in with your new password.');
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException && e.status == 400
              ? 'That reset code is invalid or has expired. Request a new one.'
              : errorMessage(e),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthFrame(
      showBack: true,
      title: 'Choose a new password',
      subtitle: 'Paste the code or the link from your email.',
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Notice(message: _error!),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _token,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Paste your reset code'
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Reset code or link',
                ),
              ),
              const SizedBox(height: 22),
              _PasswordField(
                controller: _password,
                label: 'New password',
                validator: _validateNewPassword,
              ),
              const SizedBox(height: 22),
              _PasswordField(
                controller: _confirm,
                label: 'Confirm new password',
                validator: (v) =>
                    v != _password.text ? 'Passwords do not match' : null,
                onSubmitted: _submit,
              ),
              const SizedBox(height: 22),
              SizedBox(
                height: 52,
                child: LoadingButton(
                  label: 'Update password',
                  loading: _busy,
                  onPressed: _submit,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
