import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../state/trending_state.dart';
import '../utils/arabic.dart';

/// "🔥 طبخها ٧   🕒 ٤٥ د" under a dish on "الأكتر طبخاً النهارده".
/// Icons instead of a "·" separator: a dot between two Arabic numbers looks
/// like the Arabic zero (٠), and "٧ · ٤٥" reads as one number.
class TrendingMeta extends StatelessWidget {
  const TrendingMeta({super.key, required this.cooks, required this.minutes});

  final int cooks;
  final int minutes;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = TextStyle(fontSize: 13, color: p.muted);
    return Row(
      children: [
        Icon(Icons.local_fire_department_rounded, size: 16, color: p.coralText),
        const SizedBox(width: 3),
        Flexible(child: Text(cooksLabel(cooks), maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
        const SizedBox(width: 10),
        Icon(Icons.schedule_rounded, size: 15, color: p.subtle),
        const SizedBox(width: 3),
        Text('${arNum(minutes)} د', maxLines: 1, style: style),
      ],
    );
  }
}
