/// أسماء الدرم في مكان واحد. صف الاستوديو والباد لازم يقروا من هنا،
/// عشان الاسم ما يختلفش بين الشاشتين.
library;

const Map<String, String> kDrumLabelsAr = <String, String>{
  'kick': 'كيك',
  'snare': 'سنير',
  'clap': 'كلاپ',
  'hat': 'هاي هات',
  'openhat': 'أوبن هات',
  'perc': 'بيركشن',
  'tom': 'توم',
  'rim': 'ريم',
};

String drumLabelAr(String id) => kDrumLabelsAr[id] ?? id;
