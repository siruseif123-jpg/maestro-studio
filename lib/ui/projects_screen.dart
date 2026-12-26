import 'package:flutter/material.dart';

import '../model/pattern.dart';
import '../state/studio_controller.dart';
import 'theme.dart';
import 'widgets.dart';

class ProjectsScreen extends StatelessWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(child: SectionTitle('المشاريع')),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: () => c.newProject(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('مشروع جديد'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: c.projects.isEmpty
              ? const Center(child: Text('مفيش مشاريع', style: MT.label))
              : GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 2.6,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: c.projects.length,
                  itemBuilder: (BuildContext context, int i) {
                    final Pattern p = c.projects[i];
                    final active = p.id == c.pattern.id;
                    return GestureDetector(
                      onTap: () => c.openProject(p.id),
                      child: MPanel(
                        color: active ? MColors.accentSoft : MColors.panel,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    p.name,
                                    style: MT.title,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (active)
                                  const Icon(
                                    Icons.play_circle_fill_rounded,
                                    color: MColors.mint,
                                    size: 18,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${p.bpm.round()} BPM • ${p.bars} بار • ${p.tracks.length} تراك',
                              style: MT.label,
                            ),
                            const Spacer(),
                            Row(
                              children: <Widget>[
                                MChip(
                                  label: 'افتح',
                                  dense: true,
                                  selected: false,
                                  onTap: () => c.openProject(p.id),
                                ),
                                const SizedBox(width: 6),
                                MChip(
                                  label: 'امسح',
                                  dense: true,
                                  color: MColors.danger,
                                  selected: false,
                                  onTap: () => c.deleteProject(p.id),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
