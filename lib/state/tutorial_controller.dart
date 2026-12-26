import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Whether the guided tour has been seen. Kept in a tiny file next to the
/// projects, so it survives restarts and can be reset from «عن التطبيق».
class TutorialController extends ChangeNotifier {
  TutorialController._();

  static final TutorialController instance = TutorialController._();

  bool active = false;
  int step = 0;
  bool seen = false;

  Future<File> _file() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/maestro');
    if (!d.existsSync()) d.createSync(recursive: true);
    return File('${d.path}/tutorial_seen.txt');
  }

  Future<void> load() async {
    try {
      seen = (await _file()).existsSync();
    } catch (_) {
      seen = false;
    }
    notifyListeners();
  }

  Future<void> _markSeen() async {
    seen = true;
    try {
      await (await _file()).writeAsString('1');
    } catch (_) {
      // Worst case the tour shows again next launch.
    }
  }

  void start() {
    active = true;
    step = 0;
    notifyListeners();
  }

  void next(int total) {
    if (step + 1 >= total) {
      finish();
      return;
    }
    step++;
    notifyListeners();
  }

  void finish() {
    active = false;
    _markSeen();
    notifyListeners();
  }

  void skip() {
    active = false;
    _markSeen();
    notifyListeners();
  }

  /// «شوف الشرح تاني» — shows it from the first step, seen flag or not.
  void restart() {
    active = true;
    step = 0;
    notifyListeners();
  }
}
