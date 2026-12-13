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
import '../../services/timer_notifications.dart';
import '../../services/timer_sounds.dart';
import '../../state/cooked_actions.dart';
import '../../state/menu_state.dart';
import '../../services/app_review.dart';
import '../../state/session_state.dart';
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

class _CookScreenState extends ConsumerState<CookScreen> with WidgetsBindingObserver {
  Dish? _dish;
  int _step = 0;
  int _remaining = 0;
  int _total = 0;
  Timer? _timer;

  /// When cooking started: a completion only counts after a realistic time.
  final DateTime _startedAt = DateTime.now();

  bool get _running => _timer?.isActive ?? false;

  /// When the running timer ends. The time left is counted from it, so it
  /// stays right while the phone is locked or the app is in the background.
  DateTime? _endsAt;

  int _secondsLeft() {
    final ms = _endsAt!.difference(DateTime.now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  /// "صوت": reads each step aloud (remembered for next time).
  late final StepSpeaker _speaker;
  bool _voiceOn = false;

  /// Countdown beeps (last 5 seconds) and the time's-up alarm.
  final _sounds = TimerSounds();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    TimerNotifications.cancel();
    _speaker.dispose();
    _sounds.dispose();
    super.dispose();
  }

  /// Leaving the app with a timer running: the phone rings at the end time.
  /// Back in the app: the timer's own alarm takes over.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      TimerNotifications.cancel();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (_running && _endsAt != null) TimerNotifications.schedule(_endsAt!, dishName: _dish?.name);
    }
  }

  void _stopTimer() {
    _timer?.cancel();
    _endsAt = null;
    TimerNotifications.cancel();
  }

  void _goTo(int index) {
    _stopTimer();
    _sounds.stopRinging();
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

  /// Last step done: "قيّم الأكلة" (stars + an optional comment) for every dish.
  /// For AI dishes the stars also count as 👍 (4–5) / 👎 (1–2): enough real
  /// completions with 👍 make the dish trusted for everyone.
  Future<void> _finish() async {
    _stopTimer();
    _sounds.stopRinging();
    // Saved while the user rates; the result is told at the end
    // (an earlier hint would be hidden by the sheet and the "thanks" message).
    final saving = _saveToHistory();
    final id = widget.dishId;
    final dish = _dish;
    final seconds = DateTime.now().difference(_startedAt).inSeconds;
    final rating = dish == null
        ? null
        : await showModalBottomSheet<_Rating>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            builder: (_) => _RateDishSheet(dishName: dish.name),
          );
    // Fire and forget: the user goes home right away. (Read everything now:
    // `ref` can't be used after this screen is closed.)
    final api = ref.read(apiClientProvider);
    final token = ref.read(sessionProvider)?.token;
    if (dish != null && rating != null) {
      unawaited(() async {
        try {
          await api.rateDish(dish, stars: rating.stars, comment: rating.comment, token: token);
        } catch (_) {
          // Offline: the rating is lost, the cook still counts.
        }
      }());
    }
    if (isAiDish(id)) {
      final liked = rating == null || rating.stars == 3 ? null : rating.stars >= 4;
      unawaited(() async {
        await api.sendAiFeedback(
          dishId: id,
          deviceId: await deviceId(),
          completed: true,
          seconds: seconds,
          liked: liked,
        );
      }());
    }
    if (!mounted) return;
    if (rating != null) {
      showSoon(context, rating.stars >= 4 ? 'شكرًا! هنرشّحها لناس أكتر 💚' : 'شكرًا، رأيك بيحسّن الاقتراحات');
      if (rating.stars >= 4) unawaited(AppReview.afterGoodCook());
    }
    final saved = await saving;
    if (!mounted) return;

    // "منيو النهارده": tick this dish and go on to the next one.
    final menu = ref.read(menuProvider.notifier);
    menu.markCooked(id);
    final state = ref.read(menuProvider);
    if (widget.menu || state.contains(id)) {
      final next = state.next;
      if (next != null && widget.menu) {
        showSoon(context, 'خلصت ${_dish?.name ?? 'الأكلة'} 👏 يلا على ${next.name}');
        _tellIfNotSaved(saved);
        context.pushReplacement('/cook/${next.id}?menu=1');
        return;
      }
      if (next == null && state.dishes.isNotEmpty) {
        showSoon(context, 'طبخت المنيو كله… بالهنا والشفا 🎉');
        _tellIfNotSaved(saved);
        await menu.clear();
        if (mounted) context.go('/');
        return;
      }
    }
    _tellIfNotSaved(saved);
    if (mounted) context.go('/');
  }

  /// Not saved in "وصفاتي" (so it doesn't count on "الأكتر طبخاً النهارده"
  /// either): say so last, so no other message hides it.
  void _tellIfNotSaved(SaveCookedResult? result) {
    switch (result) {
      case SaveCookedResult.notLoggedIn:
        showLoginToSave(context);
      case SaveCookedResult.failed:
        showSoon(context, 'مقدرناش نحفظ الأكلة في وصفاتي، اتأكد من النت');
      case SaveCookedResult.saved || null:
        break;
    }
  }

  /// "وصفاتي": remember this dish for a logged-in user.
  /// Null when there is no dish, or the server is too slow to answer
  /// (the save still goes on in the background).
  Future<SaveCookedResult?> _saveToHistory() async {
    final dish = _dish;
    if (dish == null) return null;
    return saveCooked(ProviderScope.containerOf(context, listen: false), dish)
        .then<SaveCookedResult?>((r) => r)
        .timeout(const Duration(seconds: 5), onTimeout: () => null);
  }


  void _addMinute() => setState(() {
        _remaining += 60;
        _total += 60;
        if (_endsAt != null) _endsAt = _endsAt!.add(const Duration(minutes: 1));
      });

  void _toggleTimer() {
    if (_running) {
      final left = _secondsLeft();
      _stopTimer();
      setState(() => _remaining = left);
      return;
    }
    if (_remaining <= 0) {
      setState(() => _remaining = _total);
    }
    // First timer: ask to allow notifications, so it can ring when locked.
    TimerNotifications.askPermission();
    _endsAt = DateTime.now().add(Duration(seconds: _remaining));
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _endsAt == null) {
        t.cancel();
        return;
      }
      final left = _secondsLeft();
      if (left <= 0) {
        // More than a few seconds late = the app was away and the phone's
        // notification already rang: show the sheet without ringing again.
        final late = DateTime.now().difference(_endsAt!) > const Duration(seconds: 3);
        _stopTimer();
        setState(() => _remaining = 0);
        _timeUp(ring: !late);
      } else {
        final before = _remaining;
        setState(() => _remaining = left);
        // A beep for each of the last 5 seconds.
        if (left <= 5 && left < before) _sounds.tick();
      }
    });
    setState(() {});
  }

  /// Rings the alarm and shows "الوقت خلص" until the user answers
  /// (it stops by itself after a minute).
  Future<void> _timeUp({bool ring = true}) async {
    if (ring) _sounds.ring();
    final more = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (_) => const _TimeUpSheet(),
    );
    _sounds.stopRinging();
    if (!mounted) return;
    if (more == true) {
      _addMinute();
      _toggleTimer();
    } else {
      _speak(() => _speaker.sayPhrase('time-up', 'الوقت خلص'));
    }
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
                    round: true,
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'الخطوة اللي فاتت',
                    size: 68,
                    onTap: _step == 0 ? null : () => _goTo(_step - 1),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                              color: p.accent.withValues(alpha: p.isDark ? 0.22 : 0.45),
                              blurRadius: 22,
                              offset: const Offset(0, 8)),
                        ],
                      ),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(60),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
        borderRadius: BorderRadius.circular(24),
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
            round: true,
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

/// What the user gave the dish in "قيّم الأكلة".
class _Rating {
  const _Rating(this.stars, this.comment);

  final int stars;
  final String? comment;
}

/// "قيّم الأكلة": 1–5 stars and an optional comment. Null when skipped.
class _RateDishSheet extends StatefulWidget {
  const _RateDishSheet({required this.dishName});

  final String dishName;

  @override
  State<_RateDishSheet> createState() => _RateDishSheetState();
}

class _RateDishSheetState extends State<_RateDishSheet> {
  static const _labels = ['', 'منفعتش 😕', 'مش أوي', 'كويسة', 'حلوة 😋', 'تحفة! 🤩'];

  int _stars = 0;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(22, 0, 22, 18 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('الأكلة نجحت معاك؟',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 6),
              Text('قيّم ${widget.dishName}، رأيك بيخلّي الوصفة الحلوة توصل لناس أكتر',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, height: 1.5, color: p.muted)),
              const SizedBox(height: 16),
              // Stars read right to left in Arabic, like the rest of the screen.
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= 5; i++)
                    Semantics(
                      button: true,
                      selected: _stars == i,
                      label: '$i من ٥',
                      excludeSemantics: true,
                      child: IconButton(
                        iconSize: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        onPressed: () => setState(() => _stars = i),
                        icon: Icon(
                          i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: i <= _stars ? AppColors.amber : p.faint,
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(
                height: 24,
                child: Text(_labels[_stars],
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _comment,
                maxLength: 300,
                minLines: 2,
                maxLines: 4,
                textInputAction: TextInputAction.newline,
                style: TextStyle(fontSize: 15, color: p.text),
                decoration: const InputDecoration(
                  hintText: 'اكتب تعليق للي هيطبخوها بعدك (اختياري)',
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _stars == 0
                    ? null
                    : () => Navigator.of(context).pop(_Rating(_stars, _comment.text.trim())),
                child: const Text('ابعت التقييم'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('تخطّي', style: TextStyle(fontSize: 15, color: p.muted)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown while the alarm rings: stop it, or add a minute.
class _TimeUpSheet extends StatelessWidget {
  const _TimeUpSheet();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: p.accent,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: p.accent.withValues(alpha: 0.4), blurRadius: 24)],
                ),
                child: const Icon(Icons.alarm_rounded, size: 40, color: AppColors.ink),
              ),
            ),
            const SizedBox(height: 16),
            Text('الوقت خلص! ⏰',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: p.text)),
            const SizedBox(height: 6),
            Text('بص على الأكل، ولو محتاج وقت زيادة زوّد دقيقة',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: p.muted)),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('تمام، وقّف المنبه'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.add_rounded),
              label: const Text('زوّد دقيقة'),
            ),
          ],
        ),
      ),
    );
  }
}
