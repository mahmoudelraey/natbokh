import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../state/ai_state.dart';
import '../../models/dish.dart';
import '../../services/api_client.dart';
import '../../services/device_id.dart';
import '../../services/step_speaker.dart';
import '../../state/history_state.dart';
import '../../state/menu_state.dart';
import '../../state/session_state.dart';
import '../../app/router.dart';
import '../../utils/arabic.dart';
import '../../widgets/common.dart';

/// Step-by-step cook mode. Intentionally has NO ads.
class CookScreen extends ConsumerStatefulWidget {
  const CookScreen({super.key, required this.dishId, this.menu = false});

  final String dishId;

  /// Cooking "منيو النهارده": when this dish is done, the next one opens.
  final bool menu;

  @override
  ConsumerState<CookScreen> createState() => _CookScreenState();
}

class _CookScreenState extends ConsumerState<CookScreen> {
  Dish? _dish;
  int _step = 0;
  int _remaining = 0;
  int _total = 0;
  Timer? _timer;

  /// When cooking started: a completion only counts after a realistic time.
  final DateTime _startedAt = DateTime.now();

  bool get _running => _timer?.isActive ?? false;

  /// "صوت": reads each step aloud (remembered for next time).
  late final StepSpeaker _speaker;
  bool _voiceOn = false;

  @override
  void initState() {
    super.initState();
    _dish = findDish(ref, widget.dishId);
    _speaker = StepSpeaker(api: ref.read(apiClientProvider));
    if (_dish != null) {
      _remaining = _total = _dish!.steps.first.seconds;
    }
    // TODO: keep the screen awake while cooking (wakelock_plus package).
    StepSpeaker.savedChoice().then((on) {
      if (!mounted || !on || _dish == null) return;
      setState(() => _voiceOn = true);
      _readStep();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _speaker.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    _timer?.cancel();
    setState(() {
      _step = index;
      _remaining = _total = _dish!.steps[index].seconds;
    });
    _readStep();
  }

  /// Reads [say] when the voice is on; turns the voice off if the phone can't.
  Future<void> _speak(Future<void> Function() say) async {
    if (!_voiceOn) return;
    try {
      await say();
    } catch (e) {
      if (!mounted) return;
      setState(() => _voiceOn = false);
      StepSpeaker.saveChoice(false);
      showSoon(context, e is SpeakerException ? e.message : 'الصوت مش شغال على الموبايل ده');
    }
  }

  /// Current step, then downloads the next one so it plays instantly.
  void _readStep() {
    final dish = _dish;
    if (dish == null) return;
    final index = _step;
    _speak(() => _speaker.sayStep(dish, index));
    if (_voiceOn) _speaker.prefetchStep(dish, index + 1);
  }

  Future<void> _toggleVoice() async {
    final on = !_voiceOn;
    setState(() => _voiceOn = on);
    StepSpeaker.saveChoice(on);
    if (on) {
      _readStep();
    } else {
      await _speaker.stop();
    }
  }

  /// Last step done. For AI dishes ask "الأكلة نجحت معاك؟": enough real
  /// completions with 👍 make the dish trusted for everyone.
  Future<void> _finish() async {
    _timer?.cancel();
    _saveToHistory();
    final id = widget.dishId;
    if (isAiDish(id)) {
      final seconds = DateTime.now().difference(_startedAt).inSeconds;
      final liked = await showModalBottomSheet<bool?>(
        context: context,
        showDragHandle: true,
        builder: (_) => const _DidItWorkSheet(),
      );
      // Fire and forget: the user goes home right away. (Read the client now:
      // `ref` can't be used after this screen is closed.)
      final api = ref.read(apiClientProvider);
      unawaited(() async {
        await api.sendAiFeedback(
          dishId: id,
          deviceId: await deviceId(),
          completed: true,
          seconds: seconds,
          liked: liked,
        );
      }());
      if (!mounted) return;
      if (liked != null) {
        showSoon(context, liked ? 'شكرًا! هنرشّحها لناس أكتر 💚' : 'شكرًا، هنحسّن الاقتراحات');
      }
    }
    if (!mounted) return;

    // "منيو النهارده": tick this dish and go on to the next one.
    final menu = ref.read(menuProvider.notifier);
    menu.markCooked(id);
    final state = ref.read(menuProvider);
    if (widget.menu || state.contains(id)) {
      final next = state.next;
      if (next != null && widget.menu) {
        showSoon(context, 'خلصت ${_dish?.name ?? 'الأكلة'} 👏 يلا على ${next.name}');
        context.pushReplacement('/cook/${next.id}?menu=1');
        return;
      }
      if (next == null && state.dishes.isNotEmpty) {
        showSoon(context, 'طبخت المنيو كله… بالهنا والشفا 🎉');
        await menu.clear();
        if (mounted) context.go('/');
        return;
      }
    }
    if (mounted) context.go('/');
  }

  /// "أكلاتي": remember this dish for a logged-in user (fire and forget).
  /// Not logged in: a hint with a shortcut to log in.
  void _saveToHistory() {
    final dish = _dish;
    if (dish == null) return;
    final session = ref.read(sessionProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    if (session == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('سجّل برقم موبايلك عشان نحفظلك الأكلات اللي بتطبخها'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(label: 'سجّل', onPressed: () => appRouter.push('/login?next=/history')),
      ));
      return;
    }
    final api = ref.read(apiClientProvider);
    unawaited(() async {
      try {
        await api.recordCooked(session.token, dish);
        container.invalidate(historyProvider);
      } on UnauthorizedApiException {
        await container.read(sessionProvider.notifier).expired();
      } catch (_) {
        // Offline: not saved this time.
      }
    }());
  }

  void _addMinute() => setState(() {
        _remaining += 60;
        _total += 60;
      });

  void _toggleTimer() {
    if (_running) {
      _timer!.cancel();
      setState(() {});
      return;
    }
    if (_remaining <= 0) {
      setState(() => _remaining = _total);
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_remaining <= 1) {
        t.cancel();
        HapticFeedback.heavyImpact();
        setState(() => _remaining = 0);
        showSoon(context, 'الوقت خلص!');
        _speak(() => _speaker.sayPhrase('time-up', 'الوقت خلص'));
      } else {
        setState(() => _remaining--);
      }
    });
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dish = _dish;
    if (dish == null) {
      return const Scaffold(body: Center(child: Text('الوصفة مش موجودة')));
    }

    final step = dish.steps[_step];
    final isLast = _step == dish.steps.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'اقفل وضع الطبخ',
                    size: 60,
                    onTap: () => context.pop(),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          dish.name,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: p.text),
                        ),
                        // "الأكلة ٢ من ٣ في المنيو" while cooking the menu.
                        if (widget.menu)
                          Builder(builder: (context) {
                            final menu = ref.watch(menuProvider);
                            final i = menu.dishes.indexWhere((d) => d.id == dish.id);
                            if (i < 0) return const SizedBox.shrink();
                            return Text(
                              'الأكلة ${arNum(i + 1)} من ${arNum(menu.dishes.length)} في المنيو',
                              style: TextStyle(fontSize: 13, color: p.muted),
                            );
                          }),
                      ],
                    ),
                  ),
                  Semantics(
                    button: true,
                    toggled: _voiceOn,
                    label: _voiceOn ? 'اقفل قراية الخطوات' : 'اقرا الخطوات بصوت عالي',
                    child: Material(
                      color: _voiceOn ? AppColors.lime : p.surface2,
                      borderRadius: BorderRadius.circular(28),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(28),
                        onTap: _toggleVoice,
                        // Long press: read the current step again.
                        onLongPress: _voiceOn ? _readStep : null,
                        child: Container(
                          height: 56,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            children: [
                              Icon(
                                  _voiceOn
                                      ? Icons.volume_up_rounded
                                      : Icons.volume_off_outlined,
                                  size: 20,
                                  color: _voiceOn ? const Color(0xFF0C0C0E) : p.text),
                              const SizedBox(width: 8),
                              Text('صوت',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: _voiceOn ? const Color(0xFF0C0C0E) : p.text)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  for (var i = 0; i < dish.steps.length; i++) ...[
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: 8,
                        decoration: BoxDecoration(
                          color: i < _step
                              ? AppColors.lime
                              : i == _step
                                  ? p.contrast
                                  : p.surface2,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    if (i != dish.steps.length - 1) const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 28),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionLabel(
                        'الخطوة ${arNum(_step + 1)} من ${arNum(dish.steps.length)}',
                        size: 17,
                      ),
                      const SizedBox(height: 10),
                      _StepNumberRow(number: _step + 1, uses: step.uses),
                      const SizedBox(height: 22),
                      Text(
                        step.text,
                        style: TextStyle(
                          fontSize: 30,
                          height: 1.5,
                          fontWeight: FontWeight.w700,
                          color: p.text,
                        ),
                      ),
                      if (step.seconds > 0) ...[
                        const SizedBox(height: 26),
                        _TimerCard(
                          remaining: _remaining,
                          total: _total,
                          running: _running,
                          onToggle: _toggleTimer,
                          onAddMinute: _addMinute,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  CircleIconButton(
                    // chevron_left is mirrored in RTL: points right = previous.
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'الخطوة اللي فاتت',
                    size: 68,
                    onTap: _step == 0 ? null : () => _goTo(_step - 1),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(34),
                        boxShadow: [
                          BoxShadow(
                              color: p.limeGlow,
                              blurRadius: 26,
                              spreadRadius: -6),
                        ],
                      ),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(68),
                          backgroundColor: AppColors.lime,
                          foregroundColor: AppColors.ink,
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                              fontSize: 19, fontWeight: FontWeight.w700),
                        ),
                        onPressed: isLast ? _finish : () => _goTo(_step + 1),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(isLast ? 'بالهنا والشفا' : 'الخطوة الجاية'),
                            if (!isLast) ...[
                              const SizedBox(width: 8),
                              const Icon(Icons.chevron_right_rounded,
                                  size: 26),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Big step number + lime diamond + the ingredients used in this step.
class _StepNumberRow extends StatelessWidget {
  const _StepNumberRow({required this.number, required this.uses});

  final int number;
  final List<String> uses;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final chips = <Widget>[];
    for (var i = 0; i < uses.length; i++) {
      chips.add(Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: p.surface2,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text(uses[i], style: TextStyle(fontSize: 17, color: p.muted)),
      ));
      if (i != uses.length - 1) {
        chips.add(Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: p.muted, shape: BoxShape.circle),
        ));
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          arNum(number),
          style: TextStyle(
            fontSize: 110,
            height: 1,
            fontWeight: FontWeight.w800,
            color: p.isDark ? AppColors.lime : p.limeText,
          ),
        ),
        const SizedBox(width: 8),
        Transform.rotate(
          angle: 0.785398, // 45°
          child: Container(
            width: 22,
            height: 22,
            color: p.isDark ? AppColors.lime : p.limeText,
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: chips,
          ),
        ),
      ],
    );
  }
}

class _TimerCard extends StatelessWidget {
  const _TimerCard({
    required this.remaining,
    required this.total,
    required this.running,
    required this.onToggle,
    required this.onAddMinute,
  });

  final int remaining;
  final int total;
  final bool running;
  final VoidCallback onToggle;
  final VoidCallback onAddMinute;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: p.limeGlow, blurRadius: 24)],
            ),
            child: SizedBox(
              width: 80,
              height: 80,
              child: CircularProgressIndicator(
                value: total == 0 ? 0 : remaining / total,
                strokeWidth: 8,
                strokeCap: StrokeCap.round,
                color: AppColors.lime,
                backgroundColor: p.surface2,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('المؤقت', size: 16),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    arClock(remaining),
                    style: TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w700,
                      color: p.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: 'زوّد دقيقة',
            child: GestureDetector(
              onTap: onAddMinute,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: p.limeText, width: 1.5),
                ),
                child: Text(
                  '+${arNum(1)} د',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: p.limeText,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          CircleIconButton(
            icon: running ? Icons.pause_rounded : Icons.play_arrow_rounded,
            tooltip: running ? 'وقّف المؤقت' : 'شغّل المؤقت',
            size: 56,
            background: p.contrast,
            iconColor: p.onContrast,
            bordered: false,
            onTap: onToggle,
          ),
        ],
      ),
    );
  }
}

/// "الأكلة نجحت معاك؟" — returns true (👍), false (👎) or null (skipped).
class _DidItWorkSheet extends StatelessWidget {
  const _DidItWorkSheet();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget choice(String emoji, String label, bool value, Color color) => Expanded(
          child: Material(
            color: color,
            borderRadius: BorderRadius.circular(26),
            child: InkWell(
              borderRadius: BorderRadius.circular(26),
              onTap: () => Navigator.of(context).pop(value),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Column(
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 34)),
                    const SizedBox(height: 6),
                    Text(label,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink)),
                  ],
                ),
              ),
            ),
          ),
        );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('الأكلة نجحت معاك؟',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: p.text)),
            const SizedBox(height: 6),
            Text('رأيك بيخلّي الوصفة الحلوة توصل لناس أكتر',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: p.muted)),
            const SizedBox(height: 18),
            Row(
              children: [
                choice('👍', 'نجحت', true, AppColors.lime),
                const SizedBox(width: 12),
                choice('👎', 'منفعتش', false, AppColors.coral),
              ],
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('تخطّي', style: TextStyle(fontSize: 15, color: p.muted)),
            ),
          ],
        ),
      ),
    );
  }
}
