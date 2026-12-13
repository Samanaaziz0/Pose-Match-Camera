import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../shared/widgets.dart';
import 'home_screen.dart';

Widget _nextPage(AppState app) {
  if (!app.settings.onboarded) return const OnboardingScreen();
  if (app.cloud.user == null && !app.settings.guest) return const AuthScreen();
  return const HomeScreen();
}

void _replaceAll(BuildContext context, Widget page) {
  Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => page), (_) => false);
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final app = AppScope.read(context);
    try {
      await Future.wait([
        app.init(),
        Future<void>.delayed(const Duration(milliseconds: 1200)),
      ]);
      if (mounted) _replaceAll(context, _nextPage(app));
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not start the app: $e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => Opacity(
          opacity: v.clamp(0.0, 1.0).toDouble(),
          child: Transform.scale(scale: 0.8 + 0.2 * v, child: child),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const LogoMark(size: 120),
          const SizedBox(height: 20),
          Text('PoseMatch Camera',
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(_error ?? 'Recreate any pose, hands-free',
              textAlign: TextAlign.center),
        ]),
      ),
    ),
  );
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pages = [
    (Icons.accessibility_new_rounded, 'Welcome to PoseMatch',
    'Take pose-guided photos without needing anyone to hold the camera.'),
    (Icons.add_photo_alternate_rounded, 'Pick an inspiration',
    'Upload a photo with a pose you love. One person, clearly visible.'),
    (Icons.insights_rounded, 'Live pose detection',
    'A pretrained model compares your joints with the target in real time.'),
    (Icons.record_voice_over_rounded, 'Voice guidance',
    'Spoken instructions are on by default. You can switch them off.'),
    (Icons.camera_rounded, 'Automatic capture',
    'Hold the pose and the photo is taken. Your face, clothes and background are never edited.'),
  ];

  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int i) => _controller.animateToPage(i,
      duration: const Duration(milliseconds: 300), curve: Curves.easeOut);

  Future<void> _done() async {
    final app = AppScope.read(context);
    await app.update((s) => s.onboarded = true);
    if (mounted) _replaceAll(context, _nextPage(app));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final last = _page == _pages.length - 1;
    return PopScope(
      // Back goes to the previous page; on the first page it leaves the app.
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _goTo(_page - 1);
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(children: [
                if (_page > 0)
                  TextButton.icon(
                    onPressed: () => _goTo(_page - 1),
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: const Text('Back'),
                  )
                else
                  const SizedBox(height: 48),
                const Spacer(),
                TextButton(onPressed: _done, child: const Text('Skip')),
              ]),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  final (icon, title, body) = _pages[i];
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 170,
                          height: 170,
                          decoration: BoxDecoration(
                            gradient: Brand.gradient,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Brand.violet.withValues(alpha: 0.35),
                                blurRadius: 30,
                                offset: const Offset(0, 14),
                              ),
                            ],
                          ),
                          child: Icon(icon, size: 84, color: Colors.white),
                        ),
                        const SizedBox(height: 36),
                        Text(title,
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        Text(body,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge),
                      ]),
                    ),
                  );
                },
              ),
            ),
            Semantics(
              label: 'Page ${_page + 1} of ${_pages.length}',
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    height: 8,
                    width: i == _page ? 26 : 8,
                    decoration: BoxDecoration(
                      color: i == _page ? scheme.primary : scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: last ? _done : () => _goTo(_page + 1),
                  child: Text(last ? 'Get started' : 'Next'),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String _friendly(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'Email or password is incorrect. Check them and try again.';
        case 'invalid-email':
          return 'That email address does not look right.';
        case 'email-already-in-use':
          return 'An account with this email already exists. Try logging in instead.';
        case 'weak-password':
          return 'Choose a stronger password with at least 6 characters.';
        case 'network-request-failed':
          return 'No internet connection. Check your network and try again.';
        case 'too-many-requests':
          return 'Too many attempts. Please wait a few minutes and try again.';
        case 'user-disabled':
          return 'This account has been disabled.';
        case 'operation-not-allowed':
          return 'This sign-in method is not turned on in Firebase yet.';
        case 'web-context-canceled':
        case 'canceled':
        case 'popup-closed-by-user':
          return 'Sign-in was cancelled.';
        default:
          return 'Sign-in failed (${e.code}). Please try again.';
      }
    }
    return 'Something went wrong. Please try again.';
  }

  Future<void> _run(Future<void> Function() action, {bool goHome = true}) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (goHome && mounted) _replaceAll(context, const HomeScreen());
    } catch (e) {
      debugPrint('Auth error: $e');
      if (mounted) setState(() => _error = _friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final app = AppScope.read(context);
    final name = _name.text.trim();
    _run(() async {
      if (_register) {
        await app.cloud.register(name, _email.text.trim(), _password.text);
        await app.update((s) => s.displayName = name);
      } else {
        await app.cloud.signIn(_email.text.trim(), _password.text);
      }
    });
  }

  void _reset() {
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = 'Type your email address above first, then tap "Forgot password?".');
      return;
    }
    _run(() async {
      await AppScope.read(context).cloud.resetPassword(email);
      if (mounted) showMessage(context, 'Password reset email sent. Check your inbox.');
    }, goHome: false);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusScope.of(context).unfocus(),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: LogoMark(size: 72)),
                    const SizedBox(height: 14),
                    Text(
                      _register ? 'Create your account' : 'Welcome back',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _register
                          ? 'Sign up to back up your poses and photos.'
                          : 'Log in to pick up where you left off.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 22),
                    if (!app.cloud.available)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.info_outline_rounded),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                    'Accounts are switched off in this build, but every camera feature works as a guest. '
                                        '(Developer note: run the app with --dart-define-from-file=firebase.env.json to turn accounts on.)'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Form(
                        key: _form,
                        child: AutofillGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SegmentedButton<bool>(
                                expandedInsets: EdgeInsets.zero,
                                showSelectedIcon: false,
                                segments: const [
                                  ButtonSegment(value: false, label: Text('Log in')),
                                  ButtonSegment(value: true, label: Text('Sign up')),
                                ],
                                selected: {_register},
                                onSelectionChanged: _busy
                                    ? null
                                    : (v) => setState(() {
                                  _register = v.first;
                                  _error = null;
                                }),
                              ),
                              const SizedBox(height: 18),
                              if (_register) ...[
                                TextFormField(
                                  controller: _name,
                                  enabled: !_busy,
                                  textCapitalization: TextCapitalization.words,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.name],
                                  decoration: const InputDecoration(
                                    labelText: 'Your name',
                                    prefixIcon: Icon(Icons.person_outline_rounded),
                                  ),
                                  validator: (v) => (v ?? '').trim().isEmpty
                                      ? 'Enter your name'
                                      : null,
                                ),
                                const SizedBox(height: 12),
                              ],
                              TextFormField(
                                controller: _email,
                                enabled: !_busy,
                                keyboardType: TextInputType.emailAddress,
                                autocorrect: false,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.email],
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  prefixIcon: Icon(Icons.mail_outline_rounded),
                                ),
                                validator: (v) {
                                  final value = (v ?? '').trim();
                                  if (value.isEmpty) return 'Enter your email';
                                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                      .hasMatch(value)) {
                                    return 'Enter a valid email like name@example.com';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _password,
                                enabled: !_busy,
                                obscureText: _hide,
                                textInputAction: TextInputAction.done,
                                autofillHints: [
                                  _register
                                      ? AutofillHints.newPassword
                                      : AutofillHints.password,
                                ],
                                onFieldSubmitted: (_) => _busy ? null : _submit(),
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  helperText:
                                  _register ? 'At least 6 characters' : null,
                                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                                  suffixIcon: IconButton(
                                    tooltip: _hide ? 'Show password' : 'Hide password',
                                    icon: Icon(_hide
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined),
                                    onPressed: () => setState(() => _hide = !_hide),
                                  ),
                                ),
                                validator: (v) {
                                  final value = v ?? '';
                                  if (value.isEmpty) return 'Enter your password';
                                  if (value.length < 6) return 'Use at least 6 characters';
                                  return null;
                                },
                              ),
                              if (!_register)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: _busy ? null : _reset,
                                    child: const Text('Forgot password?'),
                                  ),
                                )
                              else
                                const SizedBox(height: 12),
                              if (_error != null)
                                Semantics(
                                  liveRegion: true,
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: scheme.errorContainer,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Row(children: [
                                      Icon(Icons.error_outline_rounded,
                                          color: scheme.onErrorContainer),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(_error!,
                                            style: TextStyle(
                                                color: scheme.onErrorContainer)),
                                      ),
                                    ]),
                                  ),
                                ),
                              FilledButton(
                                onPressed: _busy ? null : _submit,
                                child: _busy
                                    ? const SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2.5),
                                )
                                    : Text(_register ? 'Create account' : 'Log in'),
                              ),
                              const SizedBox(height: 16),
                              Row(children: [
                                const Expanded(child: Divider()),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  child: Text('or', style: theme.textTheme.bodySmall),
                                ),
                                const Expanded(child: Divider()),
                              ]),
                              const SizedBox(height: 16),
                              OutlinedButton.icon(
                                onPressed:
                                _busy ? null : () => _run(app.cloud.signInWithGoogle),
                                icon: const Icon(Icons.login_rounded),
                                label: const Text('Continue with Google'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    FilledButton.tonal(
                      onPressed: _busy
                          ? null
                          : () => _run(() => app.update((s) => s.guest = true)),
                      child: const Text('Continue as guest'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No account needed. Your photos stay on this phone.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}