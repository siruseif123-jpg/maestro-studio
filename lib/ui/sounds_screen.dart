import 'package:flutter/material.dart';

import '../model/sample_pack.dart';
import '../state/pack_store.dart';
import '../state/studio_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// The sound library: packs of real recorded samples, each with its licence,
/// its source and the hash of every file, plus the kits it unlocks.
class SoundsScreen extends StatefulWidget {
  const SoundsScreen({super.key});

  @override
  State<SoundsScreen> createState() => _SoundsScreenState();
}

class _SoundsScreenState extends State<SoundsScreen> {
  List<SamplePack> _packs = <SamplePack>[];
  final Map<String, bool> _installed = <String, bool>{};
  int _sel = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final packs = await PackCatalog.load();
    if (!mounted) return;
    setState(() {
      _packs = packs;
    });
    for (final p in packs) {
      for (final k in p.kits) {
        try {
          _installed['${p.id}/${k.id}'] = await PackStore.isInstalled(
            p.id,
            k.id,
          );
        } catch (_) {
          // No app storage here (widget tests): the catalogue still shows.
        }
      }
      for (final i in p.instruments) {
        try {
          _installed['${p.id}/${i.id}'] = await PackStore.instrumentInstalled(
            p.id,
            i.id,
          );
        } catch (_) {
          // Same: storage is not available in a widget test.
        }
      }
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    if (_packs.isEmpty) {
      return const Center(child: Text('بنقرأ المكتبة…', style: MT.label));
    }
    final pack = _packs[_sel];
    return AnimatedBuilder(
      animation: c,
      builder: (BuildContext context, Widget? _) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(width: 330, child: _packList(pack, c)),
            const SizedBox(width: 12),
            Expanded(child: _detail(pack, c)),
          ],
        );
      },
    );
  }

  Widget _packList(SamplePack pack, StudioController c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SectionTitle('مكتبة الأصوات'),
        const SizedBox(height: 8),
        Expanded(
          child: ListView(
            children: <Widget>[
              for (var i = 0; i < _packs.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: MPanel(
                    padding: const EdgeInsets.all(12),
                    color: i == _sel ? MColors.panelAlt : MColors.panel,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const Icon(
                              Icons.library_music_rounded,
                              size: 18,
                              color: MColors.mint,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(_packs[i].nameAr, style: MT.title),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_packs[i].licence} • ${_mb(_packs[i].totalBytes)}',
                          style: MT.label,
                        ),
                        const SizedBox(height: 8),
                        for (final kit in _packs[i].kits)
                          _kitRow(_packs[i], kit, c),
                        for (final inst in _packs[i].instruments)
                          _instrumentRow(_packs[i], inst, c),
                        if (i != _sel)
                          TextButton(
                            onPressed: () => setState(() => _sel = i),
                            child: const Text('التفاصيل والترخيص'),
                          ),
                      ],
                    ),
                  ),
                ),
              if (c.packNotice != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    c.packNotice!,
                    style: MT.label.copyWith(color: MColors.mint),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kitRow(SamplePack pack, PackKit kit, StudioController c) {
    final key = '${pack.id}/${kit.id}';
    final installed = _installed[key] ?? false;
    final active = c.pattern.kitId == 'pack:${pack.id}:${kit.id}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              kit.labelAr,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: active ? MColors.mint : MColors.text,
              ),
            ),
          ),
          if (c.packBusy && !installed)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else if (!installed)
            MChip(
              label: 'نزّل',
              dense: true,
              selected: false,
              color: MColors.accent,
              onTap: () async {
                await c.installPackKit(pack, kit);
                await _load();
              },
            )
          else ...<Widget>[
            MChip(
              label: active ? 'شغّال' : 'استخدم',
              dense: true,
              selected: active,
              onTap: () async {
                await c.setKit('pack:${pack.id}:${kit.id}');
                setState(() {});
              },
            ),
            const SizedBox(width: 4),
            MChip(
              label: 'امسح',
              dense: true,
              selected: false,
              color: MColors.danger,
              onTap: () async {
                await c.removePackKit(pack, kit);
                await _load();
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _instrumentRow(
    SamplePack pack,
    PackInstrument inst,
    StudioController c,
  ) {
    final key = '${pack.id}/${inst.id}';
    final installed = _installed[key] ?? false;
    final onBass = c.pattern.bassInstrument == key;
    final onLead = c.pattern.leadInstrument == key;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.piano_rounded, size: 15, color: MColors.amber),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  inst.labelAr,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: onBass || onLead ? MColors.mint : MColors.text,
                  ),
                ),
              ),
              Text(
                '${inst.notes.length} نوتة • '
                '${(inst.notes.fold<int>(0, (int a, PackInstrumentNote n) => a + n.bytes) / (1024 * 1024)).toStringAsFixed(1)} ميجا',
                style: MT.label,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              if (c.instrumentBusy && !installed)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (!installed)
                MChip(
                  label: 'نزّل الآلة',
                  dense: true,
                  selected: false,
                  color: MColors.accent,
                  onTap: () async {
                    await c.installInstrument(pack, inst, 'bass');
                    await _load();
                  },
                )
              else ...<Widget>[
                MChip(
                  label: onBass ? 'على الباس' : 'حطّها باس',
                  dense: true,
                  selected: onBass,
                  onTap: () async {
                    final files = await PackStore.instrumentFiles(
                      pack.id,
                      inst.id,
                    );
                    await StudioController.instance.engine.useInstrument(
                      'bass',
                      files,
                    );
                    c.pattern.bassInstrument = key;
                    c.notifyNow();
                  },
                ),
                const SizedBox(width: 4),
                MChip(
                  label: onLead ? 'على الليد' : 'حطّها ليد',
                  dense: true,
                  selected: onLead,
                  onTap: () async {
                    final files = await PackStore.instrumentFiles(
                      pack.id,
                      inst.id,
                    );
                    await StudioController.instance.engine.useInstrument(
                      'lead',
                      files,
                    );
                    c.pattern.leadInstrument = key;
                    c.notifyNow();
                  },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _detail(SamplePack pack, StudioController c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionTitle('${pack.nameAr} — الترخيص والملفات'),
        const SizedBox(height: 8),
        MPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _line('الترخيص', pack.licence),
              _line('المصدر', pack.author),
              _line('الرابط', pack.sourceUrl),
              _line('رخصة', pack.licenceUrl),
              const SizedBox(height: 6),
              Text(pack.noteAr, style: MT.label),
              if (c.packBusy) ...<Widget>[
                const SizedBox(height: 10),
                LinearProgressIndicator(value: c.packProgress),
                const SizedBox(height: 4),
                Text(c.packLabel, style: MT.label),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: MPanel(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(flex: 2, child: Text('الصوت', style: MT.label)),
                    Expanded(
                      flex: 5,
                      child: Text('الملف الأصلي', style: MT.label),
                    ),
                    Expanded(flex: 2, child: Text('الحجم', style: MT.label)),
                    Expanded(
                      flex: 4,
                      child: Text('sha256 (أول ١٢)', style: MT.label),
                    ),
                  ],
                ),
                const Divider(color: MColors.stroke, height: 12),
                Expanded(
                  child: ListView.builder(
                    itemCount: _rows(pack).length,
                    itemBuilder: (BuildContext ctx, int i) {
                      final s = _rows(pack)[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              flex: 2,
                              child: Text(
                                s.drumId,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            Expanded(
                              flex: 5,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 10),
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    s.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: MColors.muted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                '${(s.bytes / 1024).round()} ك',
                                style: MT.label,
                              ),
                            ),
                            Expanded(
                              flex: 4,
                              child: Text(
                                s.sha256.substring(0, 12),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: MColors.mint,
                                  fontFeatures: <FontFeature>[
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Drum samples for a drum pack, recorded notes for an instrument pack.
  List<PackSample> _rows(SamplePack pack) {
    if (pack.samples.isNotEmpty) return pack.samples;
    final out = <PackSample>[];
    for (final inst in pack.instruments) {
      for (final n in inst.notes) {
        out.add(
          PackSample(
            drumId: '${inst.id} ${n.midi}',
            variant: 0,
            name: n.name,
            sourcePath: n.sourcePath,
            url: n.url,
            sha256: n.sha256,
            bytes: n.bytes,
          ),
        );
      }
    }
    return out;
  }

  Widget _line(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: <Widget>[
          SizedBox(width: 70, child: Text(k, style: MT.label)),
          Expanded(
            // URLs and file names read left to right even inside the Arabic UI.
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                v,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 12, color: MColors.text),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _mb(int bytes) => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} ميجا';
}
