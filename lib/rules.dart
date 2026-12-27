import 'dart:convert';

import 'package:flutter/material.dart';

import 'common.dart';

List<Map<String, dynamic>> loadRules() {
  try {
    return (jsonDecode(kv['rules'] ?? '[]') as List).cast<Map<String, dynamic>>();
  } catch (_) {
    return [];
  }
}

void saveRules(List<Map<String, dynamic>> r) {
  kv['rules'] = jsonEncode(r);
  saveLook();
}

String describeRule(Map r) {
  final t = '${r['text']}'.isEmpty ? 'any track' : '${r['field']} contains "${r['text']}"';
  final v = '${r['value'] ?? ''}';
  return 'When $t → ${r['action']}${v.isEmpty ? '' : ' ($v)'}';
}

class RulesPage extends StatefulWidget {
  const RulesPage({super.key});

  @override
  State<RulesPage> createState() => _RulesState();
}

class _RulesState extends State<RulesPage> {
  late final rules = loadRules();

  Future<void> _add() async {
    var field = 'artist', action = 'speed';
    final text = TextEditingController(), value = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (_, set) => AlertDialog(
          title: const Text('New rule'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Text('When '),
              DropdownButton<String>(
                value: field,
                items: const [DropdownMenuItem(value: 'artist', child: Text('artist')), DropdownMenuItem(value: 'title', child: Text('title'))],
                onChanged: (v) => set(() => field = v!),
              ),
              const Text(' contains'),
            ]),
            TextField(controller: text, decoration: const InputDecoration(hintText: 'text (empty = any track)')),
            DropdownButton<String>(
              value: action,
              isExpanded: true,
              items: const [
                DropdownMenuItem(value: 'speed', child: Text('Set speed (e.g. 1.25)')),
                DropdownMenuItem(value: 'volume', child: Text('Set volume 0-100')),
                DropdownMenuItem(value: 'favorite', child: Text('Add to favorites')),
                DropdownMenuItem(value: 'toast', child: Text('Show a message')),
                DropdownMenuItem(value: 'skip', child: Text('Skip the track')),
              ],
              onChanged: (v) => set(() => action = v!),
            ),
            TextField(controller: value, decoration: const InputDecoration(hintText: 'value / message')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    setState(() => rules.add({'field': field, 'text': text.text.trim(), 'action': action, 'value': value.text.trim()}));
    saveRules(rules);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Automations'), backgroundColor: Colors.transparent),
        floatingActionButton: FloatingActionButton(onPressed: _add, child: const Icon(Icons.add_rounded)),
        body: rules.isEmpty
            ? const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('No rules yet. Example: when artist contains "phonk" → set speed 1.25.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54))))
            : ListView(children: [
                for (var i = 0; i < rules.length; i++)
                  ListTile(
                    leading: Icon(Icons.bolt_rounded, color: accent),
                    title: Text(describeRule(rules[i])),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () {
                        setState(() => rules.removeAt(i));
                        saveRules(rules);
                      },
                    ),
                  ),
              ]),
      );
}
