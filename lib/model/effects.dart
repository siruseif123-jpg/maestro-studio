import 'dart:math' as math;

/// Every effect Maestro can put on a channel chain or on the master chain.
/// Each type maps to one native SoLoud filter, so the audio stays on the
/// engine's own thread and never touches Dart while playing.
enum EffectType {
  eq,
  compressor,
  saturation,
  reverb,
  delay,
  filter,
  chorus,
  bitcrush,
  limiter,
}

class ParamSpec {
  const ParamSpec(this.key, this.labelAr, this.min, this.max, this.def,
      {this.unit = ''});

  final String key;
  final String labelAr;
  final double min;
  final double max;
  final double def;
  final String unit;
}

class EffectMeta {
  const EffectMeta({
    required this.type,
    required this.labelAr,
    required this.labelEn,
    required this.icon,
    required this.params,
  });

  final EffectType type;
  final String labelAr;
  final String labelEn;
  final String icon;
  final List<ParamSpec> params;

  static const List<EffectMeta> all = <EffectMeta>[
    EffectMeta(
      type: EffectType.eq,
      labelAr: 'إيكولايزر',
      labelEn: 'EQ',
      icon: 'eq',
      params: <ParamSpec>[
        ParamSpec('low', 'لو', -12, 12, 0, unit: 'dB'),
        ParamSpec('mid', 'ميد', -12, 12, 0, unit: 'dB'),
        ParamSpec('high', 'هاي', -12, 12, 0, unit: 'dB'),
      ],
    ),
    EffectMeta(
      type: EffectType.compressor,
      labelAr: 'كومبريسر',
      labelEn: 'Compressor',
      icon: 'comp',
      params: <ParamSpec>[
        ParamSpec('threshold', 'العتبة', -40, 0, -12, unit: 'dB'),
        ParamSpec('ratio', 'النسبة', 1, 10, 3),
        ParamSpec('attack', 'أتاك', 0, 100, 10, unit: 'ms'),
        ParamSpec('release', 'ريليز', 10, 500, 120, unit: 'ms'),
      ],
    ),
    EffectMeta(
      type: EffectType.saturation,
      labelAr: 'ساتشوريشن',
      labelEn: 'Saturation',
      icon: 'sat',
      params: <ParamSpec>[
        ParamSpec('amount', 'الشدة', 0, 1, 0.3),
      ],
    ),
    EffectMeta(
      type: EffectType.reverb,
      labelAr: 'ريفيرب',
      labelEn: 'Reverb',
      icon: 'verb',
      params: <ParamSpec>[
        ParamSpec('room', 'حجم الأوضة', 0, 1, 0.5),
        ParamSpec('damp', 'امتصاص', 0, 1, 0.5),
        ParamSpec('wet', 'الخلط', 0, 1, 0.25),
      ],
    ),
    EffectMeta(
      type: EffectType.delay,
      labelAr: 'ديلي',
      labelEn: 'Delay',
      icon: 'delay',
      params: <ParamSpec>[
        ParamSpec('time', 'الوقت', 0.02, 1.0, 0.28, unit: 's'),
        ParamSpec('feedback', 'التكرار', 0, 0.95, 0.35),
        ParamSpec('wet', 'الخلط', 0, 1, 0.3),
      ],
    ),
    EffectMeta(
      type: EffectType.filter,
      labelAr: 'فلتر',
      labelEn: 'Filter',
      icon: 'filter',
      params: <ParamSpec>[
        ParamSpec('freq', 'التردد', 80, 18000, 1200, unit: 'Hz'),
        ParamSpec('res', 'الرنين', 0.1, 12, 1.5),
        ParamSpec('mode', 'النوع', 0, 2, 0),
      ],
    ),
    EffectMeta(
      type: EffectType.chorus,
      labelAr: 'كورس',
      labelEn: 'Chorus',
      icon: 'chorus',
      params: <ParamSpec>[
        ParamSpec('rate', 'السرعة', 0.05, 5, 0.6, unit: 'Hz'),
        ParamSpec('depth', 'العمق', 0.001, 0.05, 0.01, unit: 's'),
        ParamSpec('wet', 'الخلط', 0, 1, 0.4),
      ],
    ),
    EffectMeta(
      type: EffectType.bitcrush,
      labelAr: 'لوفي',
      labelEn: 'Lo-Fi',
      icon: 'lofi',
      params: <ParamSpec>[
        ParamSpec('rate', 'السامبل ريت', 1000, 22050, 8000, unit: 'Hz'),
        ParamSpec('bits', 'البتس', 1, 16, 6),
      ],
    ),
    EffectMeta(
      type: EffectType.limiter,
      labelAr: 'ليميتر',
      labelEn: 'Limiter',
      icon: 'limit',
      params: <ParamSpec>[
        ParamSpec('threshold', 'العتبة', -40, 0, -3, unit: 'dB'),
        ParamSpec('ceiling', 'السقف', -40, 0, -1, unit: 'dB'),
        ParamSpec('release', 'ريليز', 1, 500, 80, unit: 'ms'),
      ],
    ),
  ];

  static EffectMeta byType(EffectType t) =>
      all.firstWhere((EffectMeta m) => m.type == t);
}

class Effect {
  Effect({required this.type, Map<String, double>? params, this.enabled = true})
      : params = params ?? <String, double>{
          for (final ParamSpec p in EffectMeta.byType(type).params) p.key: p.def,
        };

  final EffectType type;
  bool enabled;
  final Map<String, double> params;

  double param(String key) {
    final spec = EffectMeta.byType(type)
        .params
        .firstWhere((ParamSpec p) => p.key == key);
    return (params[key] ?? spec.def).clamp(spec.min, spec.max);
  }

  void set(String key, double v) {
    final spec = EffectMeta.byType(type)
        .params
        .firstWhere((ParamSpec p) => p.key == key);
    params[key] = v.clamp(spec.min, spec.max);
  }

  Effect copy() => Effect(type: type, enabled: enabled, params: Map<String, double>.from(params));

  Map<String, dynamic> toJson() => <String, dynamic>{
        'type': type.name,
        'enabled': enabled,
        'params': params,
      };

  static Effect fromJson(Map<String, dynamic> j) {
    final type = EffectType.values.firstWhere(
      (EffectType t) => t.name == j['type'],
      orElse: () => EffectType.eq,
    );
    final e = Effect(type: type);
    final raw = j['params'] as Map<String, dynamic>? ?? <String, dynamic>{};
    raw.forEach((String k, dynamic v) {
      if (v is num) e.params[k] = v.toDouble();
    });
    e.enabled = j['enabled'] as bool? ?? true;
    return e;
  }
}

/// An ordered chain of effects. Used per channel and on the master bus.
class EffectChain {
  EffectChain({List<Effect>? effects}) : effects = effects ?? <Effect>[];

  final List<Effect> effects;

  bool get isEmpty => effects.isEmpty;

  void add(EffectType type) {
    if (effects.length >= 6) return;
    effects.add(Effect(type: type));
  }

  void removeAt(int i) {
    if (i < 0 || i >= effects.length) return;
    effects.removeAt(i);
  }

  void move(int from, int to) {
    if (from < 0 || from >= effects.length) return;
    final e = effects.removeAt(from);
    effects.insert(math.min(math.max(to, 0), effects.length), e);
  }

  EffectChain copy() =>
      EffectChain(effects: effects.map((Effect e) => e.copy()).toList());

  List<Map<String, dynamic>> toJson() =>
      effects.map((Effect e) => e.toJson()).toList();

  static EffectChain fromJson(List<dynamic>? list) => EffectChain(
        effects: (list ?? <dynamic>[])
            .map((dynamic e) => Effect.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class ChainPreset {
  ChainPreset({required this.name, required this.chain});

  final String name;
  final EffectChain chain;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'chain': chain.toJson(),
      };

  static ChainPreset fromJson(Map<String, dynamic> j) => ChainPreset(
        name: j['name'] as String? ?? 'بريست',
        chain: EffectChain.fromJson(j['chain'] as List<dynamic>?),
      );
}
