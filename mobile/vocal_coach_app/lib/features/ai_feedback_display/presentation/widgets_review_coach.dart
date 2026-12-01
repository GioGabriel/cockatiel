import 'package:flutter/material.dart';

import '../../../shared/models/session_models.dart';
import '../../../shared/widgets/voice_studio.dart';

/// Answers common questions from the saved review for this take.
class ReviewCoach extends StatefulWidget {
  const ReviewCoach({super.key, required this.feedback});

  final CoachingFeedback feedback;

  @override
  State<ReviewCoach> createState() => _ReviewCoachState();
}

class _ReviewCoachState extends State<ReviewCoach> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final feedback = widget.feedback;
    final detailed = feedback.detailedImprovements.firstOrNull;
    final summary = feedback.summary?.trim();
    final answers = [
      if (summary != null && summary.isNotEmpty)
        (question: 'What did you notice?', answer: summary),
      if (detailed != null)
        (question: 'What should I try?', answer: detailed.action)
      else if (feedback.improvements.isNotEmpty)
        (question: 'What should I try?', answer: feedback.improvements.first),
      if (detailed != null)
        (question: 'Why this adjustment?', answer: detailed.whyItMatters),
    ];
    if (answers.isEmpty) return const SizedBox.shrink();
    final selected = _selected.clamp(0, answers.length - 1);
    return StudioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ask your coach',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (index, item) in answers.indexed)
                ChoiceChip(
                  label: Text(item.question),
                  selected: index == selected,
                  onSelected: (_) => setState(() => _selected = index),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(liveRegion: true, child: Text(answers[selected].answer)),
        ],
      ),
    );
  }
}
