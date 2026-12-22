import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import 'common.dart';

class FxSheet extends StatelessWidget {
  const FxSheet({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Platform.isAndroid) {
      return const Padding(padding: EdgeInsets.all(32), child: Text('Equalizer is Android-only for now 🗿'));
    }
    var bass = 0.0;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: StatefulBuilder(
          builder: (_, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Equalizer', style: TextStyle(fontWeight: FontWeight.w700)),
              value: eqFx.enabled,
              onChanged: (v) async {
                await eqFx.setEnabled(v);
                set(() {});
              },
            ),
            FutureBuilder<AndroidEqualizerParameters>(
              future: eqFx.parameters,
              builder: (_, s) {
                final p = s.data;
                if (p == null) return const SizedBox();
                return Column(children: [
                  for (final b in p.bands)
                    Row(children: [
                      SizedBox(width: 70, child: Text('${b.centerFrequency.round()} Hz', style: const TextStyle(fontSize: 12, color: Colors.white54))),
                      Expanded(
                        child: Slider(
                          min: p.minDecibels,
                          max: p.maxDecibels,
                          value: b.gain.clamp(p.minDecibels, p.maxDecibels).toDouble(),
                          onChanged: (v) {
                            b.setGain(v);
                            set(() {});
                          },
                        ),
                      ),
                    ]),
                ]);
              },
            ),
            const SizedBox(height: 12),
            const Text('Bass boost / loudness', style: TextStyle(fontWeight: FontWeight.w700)),
            Slider(
              min: 0,
              max: 8,
              value: bass,
              onChanged: (v) {
                bass = v;
                loudFx.setEnabled(v > 0);
                loudFx.setTargetGain(v);
                set(() {});
              },
            ),
          ]),
        ),
      ),
    );
  }
}
