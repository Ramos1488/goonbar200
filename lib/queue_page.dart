import 'package:flutter/material.dart';

import 'common.dart';

class QueuePage extends StatefulWidget {
  final List<String> Function() queue;
  final int Function() current;
  final Future<void> Function(int, int) onMove;
  final Future<void> Function(int) onRemove, onJump;
  const QueuePage({super.key, required this.queue, required this.current, required this.onMove, required this.onRemove, required this.onJump});

  @override
  State<QueuePage> createState() => _QueuePageState();
}

class _QueuePageState extends State<QueuePage> {
  @override
  Widget build(BuildContext context) {
    final q = widget.queue(), cur = widget.current();
    return Scaffold(
      appBar: AppBar(title: Text('Queue · ${q.length}'), backgroundColor: Colors.transparent),
      body: q.isEmpty
          ? const Center(child: Text('Queue is empty', style: TextStyle(color: Colors.white54)))
          : ReorderableListView.builder(
              itemCount: q.length,
              onReorder: (a, b) async {
                if (b > a) b--;
                await widget.onMove(a, b);
                if (mounted) setState(() {});
              },
              itemBuilder: (_, i) => Dismissible(
                key: ValueKey('${i}_${q[i]}'),
                background: Container(color: Colors.red.withValues(alpha: .4)),
                onDismissed: (_) async {
                  await widget.onRemove(i);
                  if (mounted) setState(() {});
                },
                child: ListTile(
                  leading: coverBox(q[i], 44, i == cur),
                  title: Text(title(q[i]), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: i == cur ? accent : null)),
                  subtitle: artistOf(q[i]).isEmpty ? null : Text(artistOf(q[i]), maxLines: 1, style: const TextStyle(color: Colors.white38)),
                  onTap: () async {
                    await widget.onJump(i);
                    if (mounted) setState(() {});
                  },
                ),
              ),
            ),
    );
  }
}
