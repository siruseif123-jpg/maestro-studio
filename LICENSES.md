# License registry

## Audio content
Maestro ships **no third-party audio samples**. Every drum, bass and lead sound is
synthesized at runtime by the app's own DSP code (`lib/audio/kit_synth.dart`,
`lib/audio/dsp.dart`). There is therefore no sample licence that restricts
commercial use, redistribution, or shipping the sounds inside an application.

### Sample packs (downloaded in the app, never bundled in the APK)

| Pack | Author | Licence | Source | Imported |
| --- | --- | --- | --- | --- |
| Stargate CC0 Drums (`stargate_cc0_drums`) | Stargate DAW community (Fugue State Audio + Freesound contributors) | CC0 1.0 Universal | https://github.com/stargatedaw/stargate-sample-pack | 2026-12-26 |
| VCSL Oriental & World Percussion (`vcsl_world`) | Versilian Studios Community Sample Library contributors | CC0 1.0 Universal | https://github.com/sgossner/VCSL | 2026-12-26 |
| VCSL Real Instruments (`vcsl_keys`) | Versilian Studios Community Sample Library contributors | CC0 1.0 Universal | https://github.com/sgossner/VCSL | 2026-12-26 |

The VCSL packs are published under CC0 1.0 as well: the repository's `LICENSE`
file is the CC0 1.0 legal text. The darbuka (doum, tek, slap), frame drum,
conga, bongos, cajon, cabasa and agogo samples are the strokes VCSL recorded for
its community library. Nothing in it restricts commercial use or
redistribution, so the sounds may ship inside an application.

`vcsl_keys` holds recorded instrument notes (the FM Piano set at one note per
octave). Each file is downloaded on demand, checked against its sha256, then
cut to 1.5 seconds with a short fade and mixed to mono before the engine loads
it, so the phone holds about 700 KB instead of 7 MB of sustain. The trim is a
gain envelope only: no sample is resynthesized or replaced.

The Stargate pack is published under CC0 1.0 (public domain dedication):
https://creativecommons.org/publicdomain/zero/1.0/ . Its repository `LICENSE`
file is the CC0 1.0 legal text, and the pack README states the samples may be
used "for any purpose, without restriction". That covers commercial use,
redistribution and shipping the sounds inside an application.

Every file is listed in `assets/packs/registry.json` and in the app's own
licence registry with its original path inside the source repository and its
sha256. The app refuses to use a downloaded file whose sha256 does not match,
so what plays is exactly the file the registry describes.

Because the files are downloaded on demand (2.0 MB for the two kits) instead of
being bundled, the APK stays small; the licence and the hash of every file are
still shipped inside the app.

## Software
| Component | Licence | Link |
| --- | --- | --- |
| flutter_soloud | MIT | https://pub.dev/packages/flutter_soloud |
| SoLoud audio engine | zlib/libpng | https://soloud-audio.com |
| path_provider | BSD-3-Clause | https://pub.dev/packages/path_provider |
| crypto | BSD-3-Clause | https://pub.dev/packages/crypto |
| Flutter | BSD-3-Clause | https://flutter.dev |
| Cairo font | SIL Open Font License 1.1 | https://github.com/google/fonts/tree/main/ofl/cairo |
