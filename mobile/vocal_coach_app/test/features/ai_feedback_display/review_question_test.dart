import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocal_coach_app/features/ai_feedback_display/presentation/review_question.dart';

void main() {
  testWidgets('submits a trimmed free-form question and shows its answer',
      (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ReviewQuestion(
      ask: (question) async {
        expect(question, 'Why did my pitch drift?');
        return 'Try sustaining the target note.';
      },
    ))));
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    await tester.enterText(find.byType(TextField), ' Why did my pitch drift? ');
    await tester.pump();
    await tester.tap(find.text('Ask Gemini'));
    await tester.pumpAndSettle();
    expect(find.text('Try sustaining the target note.'), findsOneWidget);
  });
}
