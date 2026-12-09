import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_client.dart';
import '../utils/arabic.dart';

/// "الأكتر طبخاً النهارده" on the home screen. Empty when offline or nobody
/// cooked yet today, so the section simply hides.
final trendingTodayProvider = FutureProvider<List<TrendingDish>>((ref) async {
  try {
    return await ref.read(apiClientProvider).fetchTrendingToday();
  } catch (_) {
    return const [];
  }
});

/// "طبخها واحد" / "طبخها ٥".
String cooksLabel(int cooks) => cooks == 1 ? 'طبخها واحد' : 'طبخها ${arNum(cooks)}';
