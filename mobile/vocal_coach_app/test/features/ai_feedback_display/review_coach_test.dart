import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocal_coach_app/features/ai_feedback_display/presentation/widgets_review_coach.dart';
import 'package:vocal_coach_app/shared/models/session_models.dart';

void main() {
  testWidgets('questions show the saved answers for the current take',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ReviewCoach(
          feedback: CoachingFeedback(
            sessionId: 'take',
            overallScore: 70,
            strengths: [],
            improvements: ['Hold the target a little longer.'],
            nextExercises: [],
            modelUsed: 'google-ai-studio:test',
            summary: 'Several target notes ended early.',
          ),
        ),
      ),
    ));
    expect(find.text('Several target notes ended early.'), findsOneWidget);
    await tester.tap(find.text('What should I try?'));
    await tester.pumpAndSettle();
    expect(find.text('Hold the target a little longer.'), findsOneWidget);
    expect(find.text('Several target notes ended early.'), findsNothing);
  });
}
