import 'package:vocal_coach_app/shared/models/session_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocal_coach_app/core/scoring/vocal_metric_scorer.dart';
import 'package:vocal_coach_app/features/karaoke_practice/presentation/karaoke_take_result_page.dart';
import 'package:vocal_coach_app/features/karaoke_practice/domain/karaoke_take_score.dart';

void main() {
  test('instrumental frames do not count against the take', () {
    final score = KaraokeTakeScore.fromEvidence(
      sampleCount: 400,
      measuredTargetFrames: 100,
      targetWindowFrames: 100,
      coverageAdjustedPitch: 25,
    );
    expect(score.points, 100);
    expect(score.coveragePercent, 100);
  });

  test('missed target frames reduce the score', () {
    final score = KaraokeTakeScore.fromEvidence(
      sampleCount: 400,
      measuredTargetFrames: 50,
      targetWindowFrames: 100,
      coverageAdjustedPitch: 10,
    );
    expect(score.points, 40);
    expect(score.coveragePercent, 50);
  });

  test('missing reference and insufficient voice have distinct outcomes', () {
    expect(
      KaraokeTakeScore.fromEvidence(
        sampleCount: 400,
        measuredTargetFrames: 0,
        targetWindowFrames: 0,
        coverageAdjustedPitch: 0,
      ).status,
      KaraokeScoreStatus.noReference,
    );
    final sparse = KaraokeTakeScore.fromEvidence(
      sampleCount: 400,
      measuredTargetFrames: 5,
      targetWindowFrames: 100,
      coverageAdjustedPitch: 1,
    );
    expect(sparse.points, isNull);
    expect(sparse.status, KaraokeScoreStatus.insufficientEvidence);
  });

  test('real metric frames drive the karaoke score', () {
    final accumulator = VocalMetricAccumulator();
    for (var i = 0; i < 100; i++) {
      accumulator.addFrame(VocalMetricFrame(
        timestampMs: i * 32,
        targetId: i < 50 ? null : 'phrase',
        targetFrequencyHz: i < 50 ? null : 440,
        frequencyHz: i >= 75 ? 440 : null,
        loudnessDb: -20,
        voiced: i >= 75,
        confidence: 1,
      ));
    }
    final metrics = accumulator.build();
    final score = KaraokeTakeScore.fromMetrics(metrics);
    expect(score.points, 50);
    expect(score.coveragePercent, 50);
  });

  testWidgets('result is readable on a narrow screen with enlarged text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: Builder(builder: (context) {
        return Scaffold(
            body: TextButton(
          onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(
            builder: (_) => KaraokeTakeResultPage(
              songTitle: 'Open the Eyes of My Heart',
              score: KaraokeTakeScore.fromEvidence(
                sampleCount: 100,
                measuredTargetFrames: 50,
                targetWindowFrames: 50,
                coverageAdjustedPitch: 45,
              ),
            ),
          )),
          child: const Text('Finish'),
        ));
      }),
    ));
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('90'), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(3));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('View coaching review'));
    await tester.pumpAndSettle();
    expect(find.byType(KaraokeTakeResultPage), findsNothing);
  });

  testWidgets('coaching feedback appears without opening another screen',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: KaraokeTakeResultPage(
      songTitle: 'One Way',
      score: KaraokeTakeScore.fromEvidence(
        sampleCount: 100,
        measuredTargetFrames: 80,
        targetWindowFrames: 100,
        coverageAdjustedPitch: 70,
      ),
      review: Future.value(FinalizeResponse(
        sessionId: 'test',
        status: 'completed',
        feedback: CoachingFeedback(
          sessionId: 'test',
          overallScore: 70,
          strengths: [],
          improvements: [],
          nextExercises: [],
          modelUsed: 'test',
          summary: 'Hold the last note a little longer.',
        ),
      )),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Hold the last note a little longer.'), findsOneWidget);
  });

  testWidgets('reduced motion shows the final rating immediately',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: KaraokeTakeResultPage(
        songTitle: 'One Way',
        score: KaraokeTakeScore.fromEvidence(
          sampleCount: 100,
          measuredTargetFrames: 80,
          targetWindowFrames: 100,
          coverageAdjustedPitch: 80,
        ),
      ),
    ));
    expect(find.text('80'), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(2));
    expect(find.byIcon(Icons.star_border_rounded), findsOneWidget);
  });

  testWidgets('unscored takes have no stars or numeric score', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: KaraokeTakeResultPage(
        songTitle: 'One Way',
        score: KaraokeTakeScore.fromEvidence(
          sampleCount: 100,
          measuredTargetFrames: 0,
          targetWindowFrames: 0,
          coverageAdjustedPitch: 0,
        ),
      ),
    ));
    expect(find.text('Score unavailable'), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    expect(find.byIcon(Icons.star_border_rounded), findsNothing);
  });

  test('invalid evidence cannot produce a numeric score', () {
    for (final pitch in [double.nan, double.infinity, -1.0, 101.0]) {
      expect(
        KaraokeTakeScore.fromEvidence(
          sampleCount: 100,
          measuredTargetFrames: 100,
          targetWindowFrames: 100,
          coverageAdjustedPitch: pitch,
        ).points,
        isNull,
      );
    }
  });
}
