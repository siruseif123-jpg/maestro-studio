import 'dart:math' as math;
import 'dart:typed_data';

import 'dsp.dart';

/// The drum/percussion sound ids used by every kit.
const List<String> drumSoundIds = <String>[
  'kick',
  'snare',
  'clap',
  'hat',
  'openhat',
  'perc',
  'tom',
  'rim',
];

/// Melodic voices (one sample set per MIDI note).
const List<String> melodicVoiceIds = <String>['bass', 'lead'];

/// A drum sound's recipe. Everything is synthesized in Dart, so the app ships
/// with zero third-party samples: no sample licence can ever be violated, and
/// the download stays tiny.
class DrumRecipe {
  final String id;
  final double startHz;
  final double endHz;
  final double pitchDecay;
  final double decay;
  final double noise;
  final double click;
  final double drive;
  final double highPassHz;
  final double bandHz;
  final int bursts;
  final int seed;

  const DrumRecipe({
    required this.id,
    this.startHz = 0,
    this.endHz = 0,
    this.pitchDecay = 0.05,
    this.decay = 0.3,
    this.noise = 0,
    this.click = 0,
    this.drive = 1,
    this.highPassHz = 0,
    this.bandHz = 0,
    this.bursts = 1,
    this.seed = 1,
  });
}

class KitSpec {
  final String id;
  final String labelAr;
  final String labelEn;
  final Map<String, DrumRecipe> drums;
  final double bassDrive;
  final double bassDecay;
  final double leadBright;

  const KitSpec({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.drums,
    this.bassDrive = 1.4,
    this.bassDecay = 0.55,
    this.leadBright = 2600,
  });
}

class KitLibrary {
  static const KitSpec trap808 = KitSpec(
    id: 'trap808',
    labelAr: 'تراب ٨٠٨',
    labelEn: 'Trap 808',
    bassDrive: 2.1,
    bassDecay: 0.85,
    leadBright: 3200,
    drums: {
      'kick': DrumRecipe(
        id: 'kick',
        startHz: 150,
        endHz: 42,
        pitchDecay: 0.035,
        decay: 0.42,
        click: 0.35,
        drive: 1.9,
        seed: 11,
      ),
      'snare': DrumRecipe(
        id: 'snare',
        startHz: 210,
        endHz: 190,
        decay: 0.16,
        noise: 0.85,
        highPassHz: 1100,
        drive: 1.4,
        seed: 12,
      ),
      'clap': DrumRecipe(
        id: 'clap',
        bandHz: 1500,
        decay: 0.14,
        noise: 1.0,
        bursts: 4,
        seed: 13,
      ),
      'hat': DrumRecipe(
        id: 'hat',
        decay: 0.055,
        noise: 1.0,
        highPassHz: 7200,
        seed: 14,
      ),
      'openhat': DrumRecipe(
        id: 'openhat',
        decay: 0.3,
        noise: 1.0,
        highPassHz: 6500,
        seed: 15,
      ),
      'perc': DrumRecipe(
        id: 'perc',
        bandHz: 2600,
        decay: 0.11,
        noise: 1.0,
        seed: 16,
      ),
      'tom': DrumRecipe(
        id: 'tom',
        startHz: 220,
        endHz: 120,
        pitchDecay: 0.06,
        decay: 0.24,
        seed: 17,
      ),
      'rim': DrumRecipe(
        id: 'rim',
        startHz: 900,
        endHz: 820,
        decay: 0.05,
        click: 0.5,
        seed: 18,
      ),
    },
  );

  static const KitSpec boombap = KitSpec(
    id: 'boombap',
    labelAr: 'بوم باب',
    labelEn: 'Boom Bap',
    bassDrive: 1.25,
    bassDecay: 0.45,
    leadBright: 1800,
    drums: {
      'kick': DrumRecipe(
        id: 'kick',
        startHz: 110,
        endHz: 48,
        pitchDecay: 0.05,
        decay: 0.32,
        click: 0.2,
        drive: 1.5,
        seed: 21,
      ),
      'snare': DrumRecipe(
        id: 'snare',
        startHz: 190,
        endHz: 170,
        decay: 0.2,
        noise: 0.7,
        highPassHz: 900,
        drive: 1.2,
        seed: 22,
      ),
      'clap': DrumRecipe(
        id: 'clap',
        bandHz: 1200,
        decay: 0.12,
        noise: 1.0,
        bursts: 3,
        seed: 23,
      ),
      'hat': DrumRecipe(
        id: 'hat',
        decay: 0.07,
        noise: 1.0,
        highPassHz: 5800,
        seed: 24,
      ),
      'openhat': DrumRecipe(
        id: 'openhat',
        decay: 0.36,
        noise: 1.0,
        highPassHz: 5200,
        seed: 25,
      ),
      'perc': DrumRecipe(
        id: 'perc',
        bandHz: 1900,
        decay: 0.14,
        noise: 1.0,
        seed: 26,
      ),
      'tom': DrumRecipe(
        id: 'tom',
        startHz: 190,
        endHz: 95,
        pitchDecay: 0.07,
        decay: 0.3,
        seed: 27,
      ),
      'rim': DrumRecipe(
        id: 'rim',
        startHz: 760,
        endHz: 700,
        decay: 0.06,
        click: 0.4,
        seed: 28,
      ),
    },
  );

  static const KitSpec electro = KitSpec(
    id: 'electro',
    labelAr: 'إلكترو',
    labelEn: 'Electro',
    bassDrive: 1.7,
    bassDecay: 0.6,
    leadBright: 4200,
    drums: {
      'kick': DrumRecipe(
        id: 'kick',
        startHz: 180,
        endHz: 52,
        pitchDecay: 0.025,
        decay: 0.3,
        click: 0.5,
        drive: 2.2,
        seed: 31,
      ),
      'snare': DrumRecipe(
        id: 'snare',
        startHz: 240,
        endHz: 210,
        decay: 0.14,
        noise: 0.9,
        highPassHz: 1400,
        drive: 1.6,
        seed: 32,
      ),
      'clap': DrumRecipe(
        id: 'clap',
        bandHz: 1900,
        decay: 0.16,
        noise: 1.0,
        bursts: 5,
        seed: 33,
      ),
      'hat': DrumRecipe(
        id: 'hat',
        decay: 0.045,
        noise: 1.0,
        highPassHz: 8200,
        seed: 34,
      ),
      'openhat': DrumRecipe(
        id: 'openhat',
        decay: 0.26,
        noise: 1.0,
        highPassHz: 7400,
        seed: 35,
      ),
      'perc': DrumRecipe(
        id: 'perc',
        bandHz: 3200,
        decay: 0.09,
        noise: 1.0,
        seed: 36,
      ),
      'tom': DrumRecipe(
        id: 'tom',
        startHz: 300,
        endHz: 150,
        pitchDecay: 0.05,
        decay: 0.2,
        seed: 37,
      ),
      'rim': DrumRecipe(
        id: 'rim',
        startHz: 1200,
        endHz: 1000,
        decay: 0.04,
        click: 0.6,
        seed: 38,
      ),
    },
  );

  static const KitSpec sha3bi = KitSpec(
    id: 'sha3bi',
    labelAr: 'شعبي',
    labelEn: 'Sha3bi',
    bassDrive: 1.35,
    bassDecay: 0.5,
    leadBright: 2400,
    drums: {
      'kick': DrumRecipe(
        id: 'kick',
        startHz: 120,
        endHz: 62,
        pitchDecay: 0.045,
        decay: 0.26,
        click: 0.25,
        drive: 1.4,
        seed: 41,
      ),
      'snare': DrumRecipe(
        id: 'snare',
        startHz: 320,
        endHz: 280,
        decay: 0.1,
        noise: 0.5,
        bandHz: 2400,
        seed: 42,
      ),
      'clap': DrumRecipe(
        id: 'clap',
        bandHz: 2100,
        decay: 0.1,
        noise: 1.0,
        bursts: 4,
        seed: 43,
      ),
      'hat': DrumRecipe(
        id: 'hat',
        decay: 0.05,
        noise: 1.0,
        highPassHz: 6500,
        seed: 44,
      ),
      'openhat': DrumRecipe(
        id: 'openhat',
        decay: 0.22,
        noise: 1.0,
        highPassHz: 6000,
        seed: 45,
      ),
      'perc': DrumRecipe(
        id: 'perc',
        bandHz: 3000,
        decay: 0.08,
        noise: 1.0,
        seed: 46,
      ),
      'tom': DrumRecipe(
        id: 'tom',
        startHz: 260,
        endHz: 130,
        pitchDecay: 0.04,
        decay: 0.18,
        seed: 47,
      ),
      'rim': DrumRecipe(
        id: 'rim',
        startHz: 1500,
        endHz: 1300,
        decay: 0.035,
        click: 0.5,
        seed: 48,
      ),
    },
  );

  static const List<KitSpec> all = <KitSpec>[trap808, boombap, electro, sha3bi];

  /// Labels for kits that come from a downloaded sample pack: they have no
  /// synthesized recipe, only a name and files.
  static final Map<String, String> extraLabels = <String, String>{};

  /// The Arabic label for any kit id, pack kits included.
  static String labelFor(String id) => extraLabels[id] ?? byId(id).labelAr;

  static KitSpec byId(String id) {
    for (final k in all) {
      if (k.id == id) return k;
    }
    return trap808;
  }
}

/// Renders one drum sound of one kit into a mono buffer.
Float32List renderDrum(DrumRecipe r, int sampleRate) {
  final length = math.max(r.decay * 3.2, 0.12);
  final buf = makeBuffer(sampleRate, length);
  final noise = Noise(r.seed);

  if (r.noise > 0) {
    final n = Float32List(buf.length);
    for (var i = 0; i < n.length; i++) {
      n[i] = noise.next();
    }
    if (r.bursts > 1) {
      // Clap: several short bursts of the same noise, then a short tail.
      final spacing = (sampleRate * 0.011).round();
      final burstLen = (sampleRate * 0.012).round();
      for (var i = 0; i < n.length; i++) {
        final t = i;
        var gain = 0.0;
        for (var b = 0; b < r.bursts; b++) {
          final start = b * spacing;
          final local = t - start;
          if (local >= 0 && local < burstLen) {
            gain = math.max(gain, 1.0 - local / burstLen);
          }
        }
        final tailStart = (r.bursts - 1) * spacing;
        if (t >= tailStart) {
          final tail = (t - tailStart) / sampleRate;
          gain = math.max(gain, 0.75 * math.exp(-tail / (r.decay * 0.5)));
        }
        n[i] *= gain;
      }
    }
    if (r.bandHz > 0) {
      bandPass(n, sampleRate, r.bandHz, 1.2);
    }
    if (r.highPassHz > 0) {
      highPass(n, sampleRate, r.highPassHz, 0.9);
    }
    for (var i = 0; i < buf.length; i++) {
      buf[i] += n[i] * r.noise;
    }
  }

  if (r.startHz > 0) {
    final tone = Float32List(buf.length);
    var phase = 0.0;
    final pitchK = r.pitchDecay <= 0
        ? 1000.0
        : 1.0 / (r.pitchDecay * sampleRate);
    for (var i = 0; i < tone.length; i++) {
      final hz = r.endHz + (r.startHz - r.endHz) * math.exp(-i * pitchK);
      phase += 2 * math.pi * hz / sampleRate;
      tone[i] = math.sin(phase);
    }
    expEnvelope(tone, sampleRate, r.decay, attackMs: 0.4);
    final toneGain = r.noise > 0 ? 0.85 : 1.0;
    for (var i = 0; i < buf.length; i++) {
      buf[i] += tone[i] * toneGain;
    }
  }

  if (r.click > 0) {
    final clickLen = math.min((sampleRate * 0.006).round(), buf.length);
    final click = Float32List(clickLen);
    final n = Noise(r.seed + 99);
    for (var i = 0; i < clickLen; i++) {
      final env = math.exp(-i / (sampleRate * 0.0015));
      click[i] = n.next() * env;
    }
    highPass(click, sampleRate, 2500, 0.8);
    for (var i = 0; i < clickLen; i++) {
      buf[i] += click[i] * r.click * 0.9;
    }
  }

  if (r.drive > 1) {
    softClip(buf, r.drive);
  }
  return finishSample(buf, sampleRate, 0.92);
}

/// One-shot 808-style bass note at [hz].
Float32List renderBass(
  double hz,
  int sampleRate, {
  double decay = 0.6,
  double drive = 1.6,
}) {
  final buf = makeBuffer(sampleRate, decay * 1.4);
  var phase = 0.0;
  final glideK = 1.0 / (0.035 * sampleRate);
  for (var i = 0; i < buf.length; i++) {
    final f = hz * (1 + 0.6 * math.exp(-i * glideK));
    phase += 2 * math.pi * f / sampleRate;
    buf[i] = math.sin(phase) + 0.12 * math.sin(phase * 2);
  }
  expEnvelope(buf, sampleRate, decay, attackMs: 3);
  softClip(buf, drive);
  return finishSample(buf, sampleRate, 0.9);
}

/// Plucked lead: two detuned saws through a falling low-pass.
Float32List renderLead(
  double hz,
  int sampleRate, {
  double decay = 0.4,
  double brightness = 2600,
}) {
  final buf = makeBuffer(sampleRate, decay * 1.5);
  var p1 = 0.0;
  var p2 = 0.0;
  final detune = math.pow(2, 6 / 1200).toDouble();
  for (var i = 0; i < buf.length; i++) {
    p1 += 2 * math.pi * hz / sampleRate;
    p2 += 2 * math.pi * hz * detune / sampleRate;
    final s1 = _saw(p1);
    final s2 = _saw(p2);
    buf[i] = 0.5 * (s1 + s2);
  }
  // Falling brightness: a low-pass whose cutoff drops with time.
  final filter = Biquad();
  var cutoff = brightness;
  final k = 1.0 / (0.08 * sampleRate);
  for (var i = 0; i < buf.length; i++) {
    if (i % 32 == 0) {
      cutoff = 400 + (brightness - 400) * math.exp(-i * k);
      filter.lowPass(sampleRate.toDouble(), cutoff, 1.1);
    }
    buf[i] = filter.process(buf[i]);
  }
  expEnvelope(buf, sampleRate, decay, attackMs: 4);
  return finishSample(buf, sampleRate, 0.85);
}

double _saw(double phase) {
  final t = (phase / (2 * math.pi)) % 1.0;
  return 2 * t - 1;
}

double midiToHz(int midi) => 440.0 * math.pow(2, (midi - 69) / 12.0).toDouble();

/// The whole drum set of a kit as raw float samples (the audio engine turns
/// these into WAV bytes; the offline renderer mixes them directly).
Map<String, Float32List> renderDrumSet(String kitId, int sampleRate) {
  final spec = KitLibrary.byId(kitId);
  final out = <String, Float32List>{};
  for (final id in drumSoundIds) {
    final recipe = spec.drums[id];
    if (recipe == null) continue;
    out[id] = renderDrum(recipe, sampleRate);
  }
  return out;
}

/// One melodic voice rendered for every MIDI note in [kMidiLow]..[kMidiHigh].
Map<int, Float32List> renderVoiceSet(
  String kitId,
  String voice,
  int sampleRate, {
  int low = 24,
  int high = 48,
}) {
  final spec = KitLibrary.byId(kitId);
  final out = <int, Float32List>{};
  for (var midi = low; midi <= high; midi++) {
    final hz = midiToHz(midi);
    out[midi] = voice == 'bass'
        ? renderBass(
            hz,
            sampleRate,
            decay: spec.bassDecay,
            drive: spec.bassDrive,
          )
        : renderLead(hz, sampleRate, brightness: spec.leadBright);
  }
  return out;
}
