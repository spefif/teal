import 'dart:async';
import 'dart:ui' show lerpDouble;
import 'package:material_ui/material_ui.dart';
import 'package:stocklite/assets/splash_art_data.dart';
import 'package:stocklite/config/supabase_config.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/duck_logo.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Unified Option B -> Option C Launch & Real Supabase Sign-In Screen (v4.0).
///
/// - Starts on recolored Option B artwork (embedded bytes, exact SVG Milk duck,
///   TEAL / by spefifjid — NO loader).
/// - If this device already has an encrypted local session (`fastReturningDevice`),
///   holds Option B briefly and calls [onFastUnlockFinished] straight into the shop.
/// - Otherwise morphs smoothly into Option C (rising curved Plum dome + duck glide)
///   with real Supabase Google/Gmail OAuth & Email/Password authentication.
/// - ZERO demo accounts, ZERO hardcoded credentials, ZERO pre-login role picker.
class LaunchAuthScreen extends StatefulWidget {
  final StockStore store;
  final bool playIntroSplash;
  final bool fastReturningDevice;
  final VoidCallback? onFastUnlockFinished;
  final Duration splashHoldDuration;

  const LaunchAuthScreen({
    super.key,
    required this.store,
    this.playIntroSplash = true,
    this.fastReturningDevice = false,
    this.onFastUnlockFinished,
    this.splashHoldDuration = const Duration(milliseconds: 1450),
  });

  @override
  State<LaunchAuthScreen> createState() => _LaunchAuthScreenState();
}

class _LaunchAuthScreenState extends State<LaunchAuthScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introCtrl;
  late final AnimationController _morphCtrl;
  late final Animation<double> _introFade;
  late final Animation<double> _introScale;
  late final Animation<double> _domeCurve;
  late final Animation<double> _formCurve;

  Timer? _holdTimer;
  bool _morphStarted = false;

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isCreateAccountMode = false;
  bool _obscurePassword = true;
  bool _isAuthenticating = false;

  @override
  void initState() {
    super.initState();

    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    _introFade = CurvedAnimation(
      parent: _introCtrl,
      curve: Curves.easeOut,
    );
    _introScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: Curves.easeOutCubic,
      ),
    );

    _morphCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 960),
    );
    _domeCurve = CurvedAnimation(
      parent: _morphCtrl,
      curve: const Interval(0.0, 0.78, curve: Curves.easeInOutCubic),
    );
    _formCurve = CurvedAnimation(
      parent: _morphCtrl,
      curve: const Interval(0.42, 1.0, curve: Curves.easeOutCubic),
    );

    if (widget.playIntroSplash) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _introCtrl.forward();
        final Duration hold = widget.fastReturningDevice
            ? const Duration(milliseconds: 950)
            : widget.splashHoldDuration;
        _holdTimer = Timer(hold, _onSplashHoldComplete);
      });
    } else {
      _introCtrl.value = 1.0;
      _morphCtrl.value = 1.0;
      _morphStarted = true;
    }
  }

  void _onSplashHoldComplete() {
    if (!mounted) return;
    _holdTimer?.cancel();
    if (widget.fastReturningDevice && widget.onFastUnlockFinished != null) {
      widget.onFastUnlockFinished!();
      return;
    }
    if (_morphStarted) return;
    _morphStarted = true;
    _morphCtrl.forward();
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _introCtrl.dispose();
    _morphCtrl.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _openSupabaseConfigDialog() async {
    final TextEditingController urlCtrl =
        TextEditingController(text: SupabaseConfig.activeUrl);
    final TextEditingController keyCtrl =
        TextEditingController(text: SupabaseConfig.activePublishableKey);

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Connect Supabase Server'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Paste your Supabase Project URL and Publishable Key (from Project Settings → API). Saved encrypted on this device.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Project URL',
                  hintText: 'https://xxxx.supabase.co',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: keyCtrl,
                decoration: const InputDecoration(
                  labelText: 'Publishable Key (or Anon Key)',
                  hintText: 'sb_publishable_...',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save & Connect'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final bool ok = await widget.store.configureSupabaseServer(
        url: urlCtrl.text,
        publishableKey: keyCtrl.text,
      );
      if (mounted) {
        showAppSnack(
          context,
          ok
              ? 'Supabase server connected.'
              : 'Invalid URL or key. URL must start with https://',
          isError: !ok,
        );
      }
    }
    urlCtrl.dispose();
    keyCtrl.dispose();
  }

  Future<void> _handleGmailSignIn() async {
    if (!widget.store.isSupabaseReady) {
      await _openSupabaseConfigDialog();
      return;
    }
    setState(() => _isAuthenticating = true);
    final AuthActionResult res = await widget.store.signInWithGmailOAuth();
    if (!mounted) return;
    setState(() => _isAuthenticating = false);
    showAppSnack(context, res.message, isError: !res.succeeded);
  }

  Future<void> _handleEmailAuth() async {
    if (!widget.store.isSupabaseReady) {
      await _openSupabaseConfigDialog();
      return;
    }
    final String email = _emailController.text.trim();
    final String password = _passwordController.text;
    if (email.isEmpty || !email.contains('@')) {
      showAppSnack(context, 'Enter a valid email address.', isError: true);
      return;
    }
    if (password.length < 6) {
      showAppSnack(
        context,
        'Enter your password (at least 6 characters).',
        isError: true,
      );
      return;
    }

    setState(() => _isAuthenticating = true);
    final AuthActionResult res = _isCreateAccountMode
        ? await widget.store.signUpWithEmailPassword(
            email: email,
            password: password,
          )
        : await widget.store.signInWithEmailPassword(
            email: email,
            password: password,
          );
    if (!mounted) return;
    setState(() => _isAuthenticating = false);
    if (!res.succeeded || res.awaitingEmailConfirmation) {
      showAppSnack(context, res.message, isError: !res.succeeded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool serverReady = widget.store.isSupabaseReady;

    return Scaffold(
      backgroundColor: AppColors.milkBackdrop,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Container(
            width: double.infinity,
            height: double.infinity,
            color: AppColors.plum,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints box) {
                final double h = box.maxHeight;
                return AnimatedBuilder(
                  animation: Listenable.merge(<Listenable>[
                    _introCtrl,
                    _morphCtrl,
                  ]),
                  builder: (BuildContext context, _) {
                    final double dT = _domeCurve.value;
                    final double fT = _formCurve.value;

                    final double domeTopY =
                        lerpDouble(h * 0.96, h * 0.245, dT)!;
                    final double domeOpacity = (dT * 3.0).clamp(0.0, 1.0);

                    final double duckStartTop = (h * 0.64).clamp(320.0, h - 220);
                    final double duckEndTop = (h * 0.285).clamp(155.0, 235.0);
                    final double duckTop =
                        lerpDouble(duckStartTop, duckEndTop, dT)!;
                    final double duckHeight = lerpDouble(68.0, 52.0, dT)!;

                    final double splashTextOpacity =
                        (_introFade.value * (1.0 - (dT * 2.4).clamp(0.0, 1.0)))
                            .clamp(0.0, 1.0);

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // Layer 1: Recolored Option B drawing (always embedded)
                        Positioned.fill(
                          child: Image.memory(
                            kSplashArtBytes,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            gaplessPlayback: true,
                          ),
                        ),

                        // Layer 2: Rising Option C Curved Plum (#381932) Dome
                        if (domeOpacity > 0.001)
                          Positioned.fill(
                            child: Opacity(
                              opacity: domeOpacity,
                              child: CustomPaint(
                                painter: _RisingPlumDomePainter(
                                  crestY: domeTopY,
                                ),
                              ),
                            ),
                          ),

                        // Layer 3: Gliding Exact SVG Milk Duck + Splash Wordmark
                        if (fT < 0.999)
                          Positioned(
                            top: duckTop,
                            left: 0,
                            right: 0,
                            child: IgnorePointer(
                              child: Opacity(
                                opacity: _introFade.value,
                                child: Transform.scale(
                                  scale: _introScale.value,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      DuckLogo(
                                        height: duckHeight,
                                        milkVariant: true,
                                      ),
                                      if (splashTextOpacity > 0.01) ...[
                                        const SizedBox(height: 16),
                                        Opacity(
                                          opacity: splashTextOpacity,
                                          child: const Column(
                                            children: [
                                              Text(
                                                'TEAL',
                                                style: TextStyle(
                                                  fontSize: 38,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.milk,
                                                  letterSpacing: 2.2,
                                                  height: 1.0,
                                                ),
                                              ),
                                              SizedBox(height: 6),
                                              Text(
                                                'by spefifjid',
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w500,
                                                  color: AppColors.warmGold,
                                                  letterSpacing: 0.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // Layer 4: Tap anywhere during splash to transition immediately
                        if (!_morphStarted)
                          Positioned.fill(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _onSplashHoldComplete,
                              child: const SizedBox.expand(),
                            ),
                          ),

                        // Layer 5: Option C Real Supabase Auth Form
                        if (fT > 0.01)
                          Positioned.fill(
                            child: SafeArea(
                              child: SingleChildScrollView(
                                padding:
                                    const EdgeInsets.fromLTRB(24, 0, 24, 28),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SizedBox(
                                      height: (duckEndTop -
                                              MediaQuery.of(context)
                                                  .padding
                                                  .top)
                                          .clamp(0.0, h),
                                    ),
                                    Center(
                                      child: Opacity(
                                        opacity: fT >= 0.999 ? 1.0 : 0.0,
                                        child: const DuckLogo(
                                          height: 52,
                                          milkVariant: true,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Opacity(
                                      opacity: fT,
                                      child: Transform.translate(
                                        offset: Offset(0, (1.0 - fT) * 28.0),
                                        child: IgnorePointer(
                                          ignoring: fT < 0.85,
                                          child: _buildAuthForm(serverReady),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAuthForm(bool serverReady) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _isCreateAccountMode ? 'Create Teal Account' : 'Sign in to Teal',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppColors.milk,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Your shop role & access load automatically after sign-in.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.milkMutedText,
          ),
        ),
        const SizedBox(height: 16),

        if (!serverReady) ...[
          InkWell(
            borderRadius: BorderRadius.circular(AppRadii.md),
            onTap: _openSupabaseConfigDialog,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.plumElevated,
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(color: const Color(0x88F0D9B5)),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.cloud_outlined,
                    size: 18,
                    color: AppColors.warmGold,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tap here to connect your Supabase Project URL & Publishable Key.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.warmGold,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: AppColors.warmGold,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Continue with Gmail (Real Supabase Google OAuth)
        SizedBox(
          height: 50,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.milk,
              foregroundColor: AppColors.plum,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
            ),
            onPressed: _isAuthenticating ? null : _handleGmailSignIn,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _GoogleGMark(size: 18),
                SizedBox(width: 10),
                Text(
                  'Continue with Gmail',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.plum,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        const Row(
          children: [
            Expanded(child: Divider(color: AppColors.dividerOnDark)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'OR',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.milkMutedText,
                  letterSpacing: 1.0,
                ),
              ),
            ),
            Expanded(child: Divider(color: AppColors.dividerOnDark)),
          ],
        ),
        const SizedBox(height: 14),

        Text(
          'EMAIL ADDRESS',
          style: AppText.microLabel(color: AppColors.warmGold),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          style: const TextStyle(color: AppColors.milk, fontSize: 13.5),
          decoration: _darkInputDecoration('you@email.com'),
        ),
        const SizedBox(height: 12),

        Text(
          'PASSWORD',
          style: AppText.microLabel(color: AppColors.warmGold),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          style: const TextStyle(color: AppColors.milk, fontSize: 13.5),
          decoration: _darkInputDecoration('Enter password').copyWith(
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: AppColors.milkMutedText,
                size: 19,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          onSubmitted: (_) => _handleEmailAuth(),
        ),
        const SizedBox(height: 14),

        SizedBox(
          height: 50,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.terracotta,
              foregroundColor: AppColors.milkPure,
            ),
            onPressed: _isAuthenticating ? null : _handleEmailAuth,
            child: _isAuthenticating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.milk,
                    ),
                  )
                : Text(
                    _isCreateAccountMode ? 'Create Account' : 'Sign In',
                  ),
          ),
        ),
        const SizedBox(height: 10),

        Center(
          child: TextButton(
            onPressed: _isAuthenticating
                ? null
                : () => setState(
                      () => _isCreateAccountMode = !_isCreateAccountMode,
                    ),
            child: Text(
              _isCreateAccountMode
                  ? 'Already have an account? Sign In'
                  : 'New to Teal? Create Account',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.warmGold,
              ),
            ),
          ),
        ),

        if (serverReady)
          Center(
            child: TextButton(
              onPressed: _openSupabaseConfigDialog,
              child: const Text(
                'Change Supabase Server',
                style: TextStyle(
                  fontSize: 10.5,
                  color: AppColors.milkMutedText,
                ),
              ),
            ),
          ),

        const SizedBox(height: 4),
        const Text(
          'Encrypted on this device after first login • Syncs silently in background',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10,
            color: AppColors.milkMutedText,
          ),
        ),
      ],
    );
  }

  InputDecoration _darkInputDecoration(String hint) {
    return InputDecoration(
      filled: true,
      fillColor: AppColors.plumElevated,
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0x99E8D5E3), fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: const BorderSide(color: Color(0x44FFF3E6)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: const BorderSide(color: Color(0x44FFF3E6)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: const BorderSide(color: AppColors.warmGold, width: 1.5),
      ),
    );
  }
}

class _RisingPlumDomePainter extends CustomPainter {
  final double crestY;
  const _RisingPlumDomePainter({required this.crestY});

  @override
  void paint(Canvas canvas, Size size) {
    final double sideDrop = size.width * 0.16;
    final Path dome = Path()
      ..moveTo(0, crestY + sideDrop)
      ..quadraticBezierTo(
        size.width * 0.5,
        crestY - sideDrop * 0.65,
        size.width,
        crestY + sideDrop,
      )
      ..lineTo(size.width, size.height + 20)
      ..lineTo(0, size.height + 20)
      ..close();

    canvas.drawPath(
      dome,
      Paint()
        ..color = AppColors.plum
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _RisingPlumDomePainter oldDelegate) =>
      oldDelegate.crestY != crestY;
}

class _GoogleGMark extends StatelessWidget {
  final double size;
  const _GoogleGMark({this.size = 18});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _GoogleGPainter(),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Rect r = Offset.zero & size;
    final double stroke = size.width * 0.21;
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    final Rect arcRect = r.deflate(stroke / 2);
    p.color = const Color(0xFFEA4335);
    canvas.drawArc(arcRect, -2.35, 1.57, false, p);
    p.color = const Color(0xFFFBBC05);
    canvas.drawArc(arcRect, 2.35, 1.58, false, p);
    p.color = const Color(0xFF34A853);
    canvas.drawArc(arcRect, 0.78, 1.57, false, p);
    p.color = const Color(0xFF4285F4);
    canvas.drawArc(arcRect, -0.05, 0.85, false, p);

    final Paint bar = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    canvas.drawLine(
      Offset(size.width * 0.50, size.height * 0.50),
      Offset(size.width - stroke * 0.15, size.height * 0.50),
      bar,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
