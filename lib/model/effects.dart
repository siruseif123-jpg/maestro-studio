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
  flanger,
  harmonizer,
  doubler,
  glitch,
  grossBeat,
}

class ParamSpec {
  const ParamSpec(
    this.key,
    this.labelAr,
    this.min,
    this.max,
    this.def, {
    this.unit = '',
  });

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
      params: <ParamSpec>[ParamSpec('amount', 'الشدة', 0, 1, 0.3)],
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
    EffectMeta(
      type: EffectType.flanger,
      labelAr: 'فلانجر',
      labelEn: 'Flanger',
      icon: 'flanger',
      params: <ParamSpec>[
        ParamSpec('rate', 'السرعة', 0.1, 8, 0.8, unit: 'Hz'),
        ParamSpec('depth', 'العمق', 1, 20, 6, unit: 'ms'),
        ParamSpec('wet', 'الخلط', 0, 1, 0.5),
      ],
    ),
    EffectMeta(
      type: EffectType.harmonizer,
      labelAr: 'هارمونايزر',
      labelEn: 'Harmonizer',
      icon: 'harm',
      params: <ParamSpec>[
        ParamSpec('shift', 'المسافة', -12, 12, 7, unit: 'نغمة'),
        ParamSpec('wet', 'الخلط', 0, 1, 0.35),
      ],
    ),
    EffectMeta(
      type: EffectType.doubler,
      labelAr: 'دوبلر',
      labelEn: 'Doubler',
      icon: 'double',
      params: <ParamSpec>[
        ParamSpec('time', 'التأخير', 5, 40, 14, unit: 'ms'),
        ParamSpec('detune', 'الشرود', 0, 50, 12, unit: 'سنت'),
        ParamSpec('wet', 'الخلط', 0, 1, 0.45),
      ],
    ),
    EffectMeta(
      type: EffectType.glitch,
      labelAr: 'جليتش',
      labelEn: 'Glitch',
      icon: 'glitch',
      params: <ParamSpec>[
        ParamSpec('rate', 'التقطيع', 8, 40, 16, unit: 'Hz'),
        ParamSpec('bits', 'البتات', 1, 16, 6),
        ParamSpec('wet', 'الخلط', 0, 1, 0.8),
      ],
    ),
    EffectMeta(
      type: EffectType.grossBeat,
      labelAr: 'جروس بيت',
      labelEn: 'Gross Beat',
      icon: 'gross',
      params: <ParamSpec>[
        ParamSpec('gate', 'الجيت', 1, 30, 8, unit: 'Hz'),
        ParamSpec('bits', 'البتات', 4, 16, 12),
        ParamSpec('wet', 'الخلط', 0, 1, 0.7),
      ],
    ),
  ];

  static EffectMeta byType(EffectType t) =>
      all.firstWhere((EffectMeta m) => m.type == t);
}

class Effect {
  Effect({required this.type, Map<String, double>? params, this.enabled = true})
    : params =
          params ??
          <String, double>{
            for (final ParamSpec p in EffectMeta.byType(type).params)
              p.key: p.def,
          };

  final EffectType type;
  bool enabled;
  final Map<String, double> params;

  double param(String key) {
    final spec = EffectMeta.byType(type).params
        .firstWhere((ParamSpec p) => p.key == key);
    return (params[key] ?? spec.def).clamp(spec.min, spec.max);
  }

  void set(String key, double v) {
    final spec = EffectMeta.byType(type).params
        .firstWhere((ParamSpec p) => p.key == key);
    params[key] = v.clamp(spec.min, spec.max);
  }

  Effect copy() => Effect(
    type: type,
    enabled: enabled,
    params: Map<String, double>.from(params),
  );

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

/// dB to linear gain (the parametric EQ wants a linear band gain).
double dbToGain(double db) => math.pow(10, db / 20).toDouble();

/// Ready-made settings for each plugin, so a user can start from something
/// that already sounds right instead of a flat default.
class EffectPresets {
  static const Map<String, Map<String, double>> _eq =
      <String, Map<String, double>>{
        'دافي': <String, double>{'low': 3, 'mid': -1, 'high': 1},
        'هواء': <String, double>{'low': -1, 'mid': 1, 'high': 4},
        'تليفون': <String, double>{'low': -10, 'mid': 6, 'high': -9},
        'نضيف': <String, double>{'low': 1, 'mid': -2, 'high': 2},
      };

  static const Map<String, Map<String, double>> _compressor =
      <String, Map<String, double>>{
        'غنا': <String, double>{
          'threshold': -18,
          'ratio': 3.5,
          'attack': 8,
          'release': 140,
        },
        'درمز': <String, double>{
          'threshold': -14,
          'ratio': 4,
          'attack': 2,
          'release': 80,
        },
        'باس': <String, double>{
          'threshold': -16,
          'ratio': 5,
          'attack': 6,
          'release': 120,
        },
      };

  static const Map<String, Map<String, double>> _saturation =
      <String, Map<String, double>>{
        'دفا': <String, double>{'amount': 0.25},
        'خشن': <String, double>{'amount': 0.6},
        'راديو': <String, double>{'amount': 0.85},
      };

  static const Map<String, Map<String, double>> _reverb =
      <String, Map<String, double>>{
        'أوضة': <String, double>{'room': 0.35, 'damp': 0.6, 'wet': 0.18},
        'قاعة': <String, double>{'room': 0.8, 'damp': 0.4, 'wet': 0.3},
        'بلاطة': <String, double>{'room': 0.6, 'damp': 0.2, 'wet': 0.35},
      };

  static const Map<String, Map<String, double>> _delay =
      <String, Map<String, double>>{
        'سلاپ': <String, double>{'time': 0.09, 'feedback': 0.15, 'wet': 0.22},
        'ربع': <String, double>{'time': 0.3, 'feedback': 0.4, 'wet': 0.3},
        'دب': <String, double>{'time': 0.45, 'feedback': 0.7, 'wet': 0.35},
      };

  static const Map<String, Map<String, double>> _filter =
      <String, Map<String, double>>{
        'لوباس': <String, double>{'mode': 0, 'freq': 900, 'res': 2},
        'هايباس': <String, double>{'mode': 1, 'freq': 400, 'res': 1.5},
        'وسط': <String, double>{'mode': 2, 'freq': 1600, 'res': 3},
      };

  static const Map<String, Map<String, double>> _chorus =
      <String, Map<String, double>>{
        'واسع': <String, double>{'rate': 0.35, 'depth': 0.02, 'wet': 0.45},
        'خفيف': <String, double>{'rate': 0.9, 'depth': 0.008, 'wet': 0.25},
      };

  static const Map<String, Map<String, double>> _bitcrush =
      <String, Map<String, double>>{
        'تليفون': <String, double>{'rate': 6000, 'bits': 8},
        'مكسّر': <String, double>{'rate': 3000, 'bits': 4},
      };

  static const Map<String, Map<String, double>> _limiter =
      <String, Map<String, double>>{
        'آمن': <String, double>{'threshold': -3, 'ceiling': -1, 'release': 80},
        'عالي': <String, double>{
          'threshold': -8,
          'ceiling': -0.5,
          'release': 60,
        },
      };

  static const Map<String, Map<String, double>> _flanger =
      <String, Map<String, double>>{
        'خفيف': <String, double>{'rate': 0.4, 'depth': 4, 'wet': 0.3},
        'واسع': <String, double>{'rate': 1.6, 'depth': 9, 'wet': 0.55},
      };

  static const Map<String, Map<String, double>> _harmonizer =
      <String, Map<String, double>>{
        'خامسة': <String, double>{'shift': 7, 'wet': 0.35},
        'أوكتاف': <String, double>{'shift': 12, 'wet': 0.3},
        'تحت': <String, double>{'shift': -12, 'wet': 0.25},
      };

  static const Map<String, Map<String, double>> _doubler =
      <String, Map<String, double>>{
        'قريب': <String, double>{'time': 9, 'detune': 8, 'wet': 0.35},
        'واسع': <String, double>{'time': 22, 'detune': 18, 'wet': 0.5},
      };

  static const Map<String, Map<String, double>> _glitch =
      <String, Map<String, double>>{
        'تقطيع': <String, double>{'rate': 16, 'bits': 8, 'wet': 0.8},
        'مكسّر': <String, double>{'rate': 28, 'bits': 4, 'wet': 0.9},
      };

  static const Map<String, Map<String, double>> _grossBeat =
      <String, Map<String, double>>{
        'نص': <String, double>{'gate': 6, 'bits': 14, 'wet': 0.7},
        'سريع': <String, double>{'gate': 14, 'bits': 10, 'wet': 0.8},
      };

  static Map<String, Map<String, double>> forType(EffectType type) {
    switch (type) {
      case EffectType.eq:
        return _eq;
      case EffectType.compressor:
        return _compressor;
      case EffectType.saturation:
        return _saturation;
      case EffectType.reverb:
        return _reverb;
      case EffectType.delay:
        return _delay;
      case EffectType.filter:
        return _filter;
      case EffectType.chorus:
        return _chorus;
      case EffectType.bitcrush:
        return _bitcrush;
      case EffectType.limiter:
        return _limiter;
      case EffectType.flanger:
        return _flanger;
      case EffectType.harmonizer:
        return _harmonizer;
      case EffectType.doubler:
        return _doubler;
      case EffectType.glitch:
        return _glitch;
      case EffectType.grossBeat:
        return _grossBeat;
    }
  }
}
