import 'package:flutter/material.dart';

import '../state/tutorial_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// Licence registry. Every sound in Maestro is synthesized inside the app from
/// pure Dart DSP, so no third-party sample licence applies to the audio.
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  static const List<List<String>> _packages = <List<String>>[
    <String>[
      'flutter_soloud',
      'MIT',
      'https://pub.dev/packages/flutter_soloud',
    ],
    <String>['SoLoud engine', 'zlib/libpng', 'https://soloud-audio.com'],
    <String>[
      'path_provider',
      'BSD-3-Clause',
      'https://pub.dev/packages/path_provider',
    ],
    <String>['Flutter', 'BSD-3-Clause', 'https://flutter.dev'],
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(child: SectionTitle('عن التطبيق والتراخيص')),
                  MChip(
                    label: 'شوف الشرح تاني',
                    selected: false,
                    onTap: TutorialController.instance.restart,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  children: const <Widget>[
                    MPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('الأصوات', style: MT.title),
                          SizedBox(height: 6),
                          Text(
                            'كل الأصوات (الكيك، السنير، الهاي هات، الباس، الليد) بتتولد جوه التطبيق بكود DSP مكتوب من الصفر وقت التشغيل. '
                            'مفيش أي عينة صوت متحملة من مكتبة خارجية، فمفيش ترخيص عينات بيقيد الاستخدام التجاري أو إعادة التوزيع، '
                            'وحجم التطبيق صغير جداً.',
                            style: MT.body,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'لو أضفنا مكتبات CC0 بعدين، كل عينة هتتسجل هنا وفي LICENSES.md بالسورس والرابط والترخيص.',
                            style: MT.label,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 8),
                    MPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('جودة الصوت', style: MT.title),
                          SizedBox(height: 6),
                          Text(
                            'كل صوت بيتولد مرة واحدة، بيتشال منه الـDC، بيتعملّه fade قصير عشان مفيش كليك، '
                            'وبيتظبط على peak آمن. التشغيل كله عبر محرك native بوقت جدولة مطلق، '
                            'والليميتر على الماستر بيمنع القص.',
                            style: MT.body,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 300,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SectionTitle('سجل التراخيص'),
              const SizedBox(height: 6),
              Expanded(
                child: ListView.separated(
                  itemCount: _packages.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (BuildContext context, int i) {
                    final p = _packages[i];
                    return MPanel(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(p[0], style: const TextStyle(fontSize: 13)),
                          Text(p[1], style: MT.label),
                          Text(
                            p[2],
                            style: const TextStyle(
                              fontSize: 10,
                              color: MColors.muted,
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
      ],
    );
  }
}
