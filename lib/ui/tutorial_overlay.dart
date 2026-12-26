import 'package:flutter/material.dart';

import '../state/tutorial_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// Which part of the screen a step talks about. The app is landscape-only and
/// the rail is a fixed width, so a part is a rectangle we can work out from
/// the screen size instead of hunting for a widget's position.
enum TutorialPart { rail, transport, sequencer, moodChip, content }

class TutorialStep {
  const TutorialStep({
    required this.tab,
    required this.part,
    required this.title,
    required this.body,
  });

  final int tab;
  final TutorialPart part;
  final String title;
  final String body;
}

const List<TutorialStep> kTutorialSteps = <TutorialStep>[
  TutorialStep(
    tab: 0,
    part: TutorialPart.rail,
    title: 'ده شريط التنقل',
    body:
        'من هنا تتنقل بين الاستوديو والبادز والميكس والبلاجنز والتحليل والتصدير والأصوات. '
        'إحنا هنلف عليهم كلهم في دقيقة.',
  ),
  TutorialStep(
    tab: 0,
    part: TutorialPart.transport,
    title: 'شريط التشغيل',
    body:
        'دوس ▶ تسمع البيت. جنبه سرعة البيت (BPM) والسوينج وعدد الخطوات. '
        '«تراجع» بيرجّع أي حاجة مسحتها بالغلط، وزرار «سجّل» الأحمر بينقلك على شاشة التسجيل.',
  ),
  TutorialStep(
    tab: 0,
    part: TutorialPart.sequencer,
    title: 'السيكوينسر',
    body:
        'كل صف آلة وكل مربع خطوة. دوس على المربع يشغّل الصوت في الوقت ده، '
        'ودوس مطوّل على اسم الصف يمسح الصف كله.',
  ),
  TutorialStep(
    tab: 0,
    part: TutorialPart.moodChip,
    title: 'المزاج',
    body:
        'دوس «مزاج» تقوله إحساسك (حزين، فرحان، طاقة…) وهو يطلعلك بيت جاهز بمقام شرقي. '
        '«شكل تاني» بيديك بيت جديد بنفس المزاج.',
  ),
  TutorialStep(
    tab: 1,
    part: TutorialPart.content,
    title: 'البادز',
    body:
        '٨ بادز كبيرة تتعزف بإيد واحدة، وتحتها كيبورد الباس والليد. '
        'تحت العنوان في «مؤثرات أداء»: تايب ستوب وستاتر وريفيرس.',
  ),
  TutorialStep(
    tab: 5,
    part: TutorialPart.content,
    title: 'الميكس والماستر',
    body:
        'لكل قناة مستواها وجنبها الفوليوم وزر الكتم والسولو. '
        'الماستر على الشمال: بريسيتس جاهزة، جين، وليميتر شغال على آخر السلسلة.',
  ),
  TutorialStep(
    tab: 3,
    part: TutorialPart.content,
    title: 'البلاجنز',
    body:
        'ريفيرب وديلي وكومبريسر وإيكو وساتشوريش وغيرهم. '
        'تركّب أكتر من بلاجن على نفس القناة، وتحفظ السلسلة باسم ترجعله بعدين.',
  ),
  TutorialStep(
    tab: 4,
    part: TutorialPart.content,
    title: 'التحليل',
    body:
        'بيقرا صوت الماستر نفسه ويقولك الأرقام: الطيف، أعلى نقطة (true peak)، والليدنس. '
        'كل قرار بيظهر جنبه الرقم اللي بنى عليه.',
  ),
  TutorialStep(
    tab: 6,
    part: TutorialPart.content,
    title: 'التسجيل',
    body:
        'من هنا تسجّل صوتك فوق البييت: دوس «ابدأ التسجيل» والبييت هيشتغل معاك، '
        'وكل تيك بيتحفظ لوحده. بعد كده صحّح النغمة واسمع التيك من نفس الشاشة.',
  ),
  TutorialStep(
    tab: 7,
    part: TutorialPart.content,
    title: 'التصدير',
    body:
        'WAV جودة كاملة، أو M4A حجم صغير للمشاركة. التطبيق بيقولك حجم الملف المتوقع '
        'قبل ما تصدّر، والتسجيل اللي سجلته بيتحط في الميكس.',
  ),
  TutorialStep(
    tab: 9,
    part: TutorialPart.content,
    title: 'الأصوات',
    body:
        'مكتبة أصوات حقيقية برخصة CC0 بتنزّلها بنفسك. مفيش أي تنزيل أوتوماتيك — '
        'كل تنزيل بقرارك من هنا، والتطبيق بيتأكد من الملف بعد ما ينزل.',
  ),
];

Rect tutorialRect(TutorialPart part, Size s) {
  const double rail = 72;
  final double contentW = s.width - rail;
  switch (part) {
    case TutorialPart.rail:
      return Rect.fromLTWH(s.width - rail + 6, 6, rail - 12, s.height - 12);
    case TutorialPart.transport:
      return Rect.fromLTWH(0, 0, contentW, s.height * 0.14);
    case TutorialPart.sequencer:
      return Rect.fromLTWH(0, s.height * 0.14, contentW, s.height * 0.72);
    case TutorialPart.moodChip:
      return Rect.fromLTWH(contentW - 420, 0, 420, s.height * 0.14);
    case TutorialPart.content:
      return Rect.fromLTWH(4, 4, contentW - 8, s.height - 8);
  }
}

/// The tour itself: everything dims, the part being explained stays lit, and a
/// card says what it does. Tapping anywhere or «التالي» moves on.
class TutorialOverlay extends StatelessWidget {
  const TutorialOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final c = TutorialController.instance;
    final i = c.step.clamp(0, kTutorialSteps.length - 1);
    final step = kTutorialSteps[i];
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final size = Size(box.maxWidth, box.maxHeight);
          final hole = tutorialRect(step.part, size);
          final cardOnTop = hole.top > size.height * 0.4;
          return Stack(
            children: <Widget>[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => c.next(kTutorialSteps.length),
                  child: CustomPaint(painter: _Spotlight(hole)),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                top: cardOnTop ? 12 : null,
                bottom: cardOnTop ? null : 12,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: MPanel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Text(
                                '${i + 1}/${kTutorialSteps.length}',
                                style: MT.mono,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(step.title, style: MT.title),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(step.body, style: MT.body),
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              MChip(
                                label: i + 1 == kTutorialSteps.length
                                    ? 'تم'
                                    : 'التالي',
                                selected: true,
                                onTap: () => c.next(kTutorialSteps.length),
                              ),
                              const SizedBox(width: 8),
                              MChip(
                                label: 'تخطى',
                                selected: false,
                                onTap: c.skip,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Spotlight extends CustomPainter {
  _Spotlight(this.hole);

  final Rect hole;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(hole, const Radius.circular(18));
    final path = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addRRect(rrect),
    );
    canvas.drawPath(
      path,
      Paint()..color = Colors.black.withValues(alpha: 0.84),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = MColors.mint,
    );
  }

  @override
  bool shouldRepaint(_Spotlight old) => old.hole != hole;
}
