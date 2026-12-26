import 'package:flutter/foundation.dart';

/// طلب تنقّل من أي شاشة للشل. زرار «سجّل» في الاستوديو بيستخدمه عشان يوصل
/// لتاب التسجيل من غير ما المستخدم يدوّر في شريط التنقل.
final ValueNotifier<int> kTabRequest = ValueNotifier<int>(-1);

void goToTab(int index) => kTabRequest.value = index;
