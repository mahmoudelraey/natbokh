import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/countries.dart';
import '../../state/session_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/common.dart';

/// Register / log in with a mobile number. The first login creates the account.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.next});

  /// Where to go after logging in (e.g. "/history"); back to the previous screen when null.
  final String? next;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phone = TextEditingController();
  final _name = TextEditingController();
  Country _country = kDefaultCountry;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _phone.addListener(() => setState(() => _error = null));
  }

  @override
  void dispose() {
    _phone.dispose();
    _name.dispose();
    super.dispose();
  }

  /// Right length for the picked country; the server does the final check.
  bool get _looksValid => phoneLooksValid(_country, _phone.text);

  Future<void> _pickCountry() async {
    final picked = await showModalBottomSheet<Country>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CountrySheet(selected: _country),
    );
    if (picked != null) setState(() => _country = picked);
  }

  Future<void> _submit() async {
    if (!_looksValid || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).login(fullPhone(_country, _phone.text), name: _name.text);
      if (!mounted) return;
      final next = widget.next;
      if (next != null && kTabRoutes.contains(next)) {
        context.go(next); // a bottom-navigation tab: switch to it
      } else if (next != null) {
        context.pushReplacement(next);
      } else {
        context.pop();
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
    InputDecoration field(String label, String hint, IconData? icon) => InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: icon == null ? null : Icon(icon, color: p.muted),
          filled: true,
          fillColor: p.surface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: p.border)),
          enabledBorder:
              OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: p.border)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: AppColors.green, width: 1.6)),
        );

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
                onTap: () => context.pop(),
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
            Text('سجّل برقم موبايلك',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 8),
            Text('عشان نحفظلك الأكلات اللي طبختها وتشوفها بالأيام، الأسبوع ده واللي فات.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.5, color: p.muted)),
            const SizedBox(height: 28),
            // Phone numbers read left to right: [🇪🇬 +20 ▾] [10 1234 5678]
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CountryButton(country: _country, onTap: _busy ? null : _pickCountry),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      textAlign: TextAlign.left,
                      autofillHints: const [AutofillHints.telephoneNumberNational],
                      textInputAction: TextInputAction.next,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹+ \-]')),
                        LengthLimitingTextInputFormatter(20),
                      ],
                      style: TextStyle(fontSize: 20, letterSpacing: 1, color: p.text),
                      decoration: field('رقم الموبايل', _country.hint, null),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              inputFormatters: [LengthLimitingTextInputFormatter(60)],
              style: TextStyle(fontSize: 17, color: p.text),
              decoration: field('اسمك (اختياري)', 'مثلًا: محمود', Icons.person_outline_rounded),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: p.coralText, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 26),
            PrimaryCta(
              label: _busy ? 'ثانية واحدة…' : 'ادخل',
              icon: Icons.login_rounded,
              onTap: _looksValid && !_busy ? _submit : null,
            ),
            const SizedBox(height: 14),
            Text('أول مرة؟ هنعملك حساب على طول. اختار دولتك واكتب رقمك، بالصفر أو من غيره.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 1.5, color: p.subtle)),
          ],
        ),
      ),
    );
  }
}

/// [🇪🇬 +20 ▾] next to the phone field.
class _CountryButton extends StatelessWidget {
  const _CountryButton({required this.country, required this.onTap});

  final Country country;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(20);
    return Semantics(
      button: true,
      label: 'كود الدولة: ${country.name} ${country.plusCode}، غيّره',
      excludeSemantics: true,
      child: Material(
        color: p.surface,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(borderRadius: radius, border: Border.all(color: p.border)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(country.flag, style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 6),
                Text(country.plusCode,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.text)),
                Icon(Icons.arrow_drop_down_rounded, color: p.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Searchable country list (Arabic name, code or "+code").
class _CountrySheet extends StatefulWidget {
  const _CountrySheet({required this.selected});

  final Country selected;

  @override
  State<_CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends State<_CountrySheet> {
  String _query = '';

  List<Country> get _filtered {
    final q = _query.trim();
    if (q.isEmpty) return kCountries;
    final digits = phoneDigits(q);
    return [
      for (final c in kCountries)
        if (arMatches(c.name, q) || (digits.isNotEmpty && c.dialCode.startsWith(digits)) ||
            c.iso.toLowerCase() == q.toLowerCase())
          c,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final list = _filtered;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          children: [
            Text('اختار الدولة', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 12),
            TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'دوّر باسم الدولة أو الكود',
                prefixIcon: Icon(Icons.search_rounded, color: p.muted),
                filled: true,
                fillColor: p.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: p.border)),
                enabledBorder:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: p.border)),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: list.isEmpty
                  ? Center(child: Text('مفيش دولة بالاسم ده', style: TextStyle(color: p.muted)))
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final c = list[i];
                        final selected = c.iso == widget.selected.iso;
                        return ListTile(
                          leading: Text(c.flag, style: const TextStyle(fontSize: 26)),
                          title: Text(c.name,
                              style: TextStyle(
                                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500, color: p.text)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(c.plusCode,
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(fontSize: 15, color: p.muted)),
                              if (selected) ...[
                                const SizedBox(width: 8),
                                const Icon(Icons.check_circle_rounded, color: AppColors.green),
                              ],
                            ],
                          ),
                          onTap: () => Navigator.pop(context, c),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
