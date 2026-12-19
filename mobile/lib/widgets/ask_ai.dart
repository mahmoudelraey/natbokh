import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/theme.dart';
import '../services/api_client.dart';

/// Shown when a search finds nothing: a button that asks the AI for that dish's
/// recipe. Also tells the server about the search (its words only, once it has
/// stayed on screen a moment), so the admin knows which recipes people look for.
class AskAiForDish extends ConsumerStatefulWidget {
  const AskAiForDish({super.key, required this.query, this.message = 'مفيش أكلة بالاسم ده عندنا'});

  final String query;
  final String message;

  @override
  ConsumerState<AskAiForDish> createState() => _AskAiForDishState();
}

class _AskAiForDishState extends ConsumerState<AskAiForDish> {
  /// Searches already sent while the app is open.
  static final _sent = <String>{};
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(AskAiForDish old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) _schedule();
  }

  /// Waits until typing stops, so "ك", "كش", "كشك" count as one search.
  void _schedule() {
    _timer?.cancel();
    final q = widget.query.trim();
    if (q.length < 2) return;
    _timer = Timer(const Duration(seconds: 2), () {
      if (_sent.add(q)) ref.read(apiClientProvider).reportSearchMiss(q);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final q = widget.query.trim();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.message, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: p.muted)),
        if (q.length >= 2) ...[
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.auto_awesome),
            label: Text('اسأل الذكاء الاصطناعي عن «$q»', maxLines: 1, overflow: TextOverflow.ellipsis),
            onPressed: () => context.push('/ai?dish=${Uri.encodeQueryComponent(q)}'),
          ),
        ],
      ],
    );
  }
}
