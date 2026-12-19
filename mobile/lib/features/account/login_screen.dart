import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../services/google_auth.dart';
import '../../state/session_state.dart';
import '../../widgets/common.dart';

/// Log in with Google. The first login creates the account.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.next});

  /// Where to go after logging in (e.g. "/history"); back to the previous screen when null.
  final String? next;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _google() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await ref.read(sessionProvider.notifier).loginWithGoogle();
      if (!ok || !mounted) return; // picker closed: stay here
      final next = widget.next;
      if (next != null && kTabRoutes.contains(next)) {
        context.go(next); // a bottom-navigation tab: switch to it
      } else if (next != null) {
        context.pushReplacement(next);
      } else if (context.canPop()) {
        context.pop();
      } else {
        context.go('/');
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: CircleIconButton(
                icon: Icons.close_rounded,
                tooltip: 'اقفل',
                size: 52,
                onTap: () => context.canPop() ? context.pop() : context.go('/'),
              ),
            ),
            const SizedBox(height: 18),
            // The full logo: "نطبخ ايه النهارده؟ · أفكار لذيذة… بكل سهولة"
            Center(
              child: Image.asset(
                'assets/images/logo_full.png',
                height: 190,
                fit: BoxFit.contain,
                semanticLabel: 'نطبخ إيه النهارده؟',
              ),
            ),
            const SizedBox(height: 18),
            Text('ادخل بحساب جوجل',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 8),
            Text('عشان نحفظلك الأكلات اللي طبختها وتشوفها بالأيام، الأسبوع ده واللي فات.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.5, color: p.muted)),
            const SizedBox(height: 30),
            GoogleButton(busy: _busy, onTap: GoogleAuth.supported ? _google : null),
            if (_error != null) ...[
              const SizedBox(height: 14),
              // Selectable: the user can copy Google's reason and send it.
              SelectableText(_error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: p.coralText, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 16),
            Text(
              GoogleAuth.supported
                  ? 'أول مرة؟ هنعملك حساب على طول. بناخد اسمك وإيميلك بس، ومش بننشر أي حاجة.'
                  : GoogleAuth.missingClientId
                      ? 'الدخول بجوجل مش شغال في النسخة دي من التطبيق. نزّل آخر نسخة.'
                      : 'الدخول بجوجل متاح من تطبيق الموبايل بس.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.5, color: p.subtle),
            ),
          ],
        ),
      ),
    );
  }
}

/// White "Continue with Google" button (Google's look: white, grey border, the four-colour G).
class GoogleButton extends StatelessWidget {
  const GoogleButton({super.key, required this.busy, required this.onTap, this.label = 'كمّل بحساب جوجل'});

  final bool busy;
  final VoidCallback? onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    final radius = BorderRadius.circular(18);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: Material(
          color: Colors.white,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: enabled ? onTap : null,
            child: Container(
              height: 58,
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: const Color(0xFFDADCE0)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF4285F4)),
                    )
                  else
                    const _GoogleG(),
                  const SizedBox(width: 12),
                  Text(busy ? 'ثانية واحدة…' : label,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF1F1F1F))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Google's "G" drawn with its four colours.
class _GoogleG extends StatelessWidget {
  const _GoogleG();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 24, height: 24, child: CustomPaint(painter: _GPainter()));
}

class _GPainter extends CustomPainter {
  const _GPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.2;
    final rect = Rect.fromCircle(center: Offset(s / 2, s / 2), radius: (s - stroke) / 2);
    Paint arc(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    const deg = 3.14159265 / 180;
    // Angles clockwise from 3 o'clock; the gap for the bar is at the right.
    canvas.drawArc(rect, -40 * deg, -100 * deg, false, arc(const Color(0xFFEA4335))); // red, top
    canvas.drawArc(rect, -140 * deg, -90 * deg, false, arc(const Color(0xFFFBBC05))); // yellow, left
    canvas.drawArc(rect, 130 * deg, -90 * deg, false, arc(const Color(0xFF34A853))); // green, bottom
    canvas.drawArc(rect, 40 * deg, -40 * deg, false, arc(const Color(0xFF4285F4))); // blue, lower right
    canvas.drawRect(
      Rect.fromLTWH(s / 2, s / 2 - stroke / 2, s / 2 - stroke / 4, stroke),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
