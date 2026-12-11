import 'package:flutter/material.dart';

import '../../../shared/widgets/studio_scaffold.dart';
import '../../../shared/models/session_models.dart';
import '../domain/karaoke_take_score.dart';

class KaraokeTakeResultPage extends StatelessWidget {
  const KaraokeTakeResultPage({
    super.key,
    required this.songTitle,
    required this.score,
    this.review,
    this.shortTake = false,
  });

  final String songTitle;
  final KaraokeTakeScore score;
  final Future<FinalizeResponse>? review;
  final bool shortTake;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final points = score.points;
    final coverage = score.coveragePercent;
    final guidance = switch (score.status) {
      KaraokeScoreStatus.noReference =>
        'Try a song or section with a pitch guide to get a score.',
      KaraokeScoreStatus.insufficientEvidence =>
        'Check your microphone, then sing through a section with a pitch guide.',
      KaraokeScoreStatus.measured when coverage! < 80 =>
        'Follow the pitch guide through more of each phrase on your next take.',
      KaraokeScoreStatus.measured =>
        'Open your coaching review to see which notes to practice next.',
    };

    final action = FilledButton.icon(
      onPressed: () => Navigator.of(context).pop(),
      iconAlignment: IconAlignment.end,
      icon: const Icon(Icons.arrow_forward_rounded),
      label: Text(shortTake ? 'Return to song' : 'View coaching review'),
    );
    final wide = MediaQuery.sizeOf(context).width >= 700;

    return StudioScaffold(
      maxContentWidth: 540,
      appBar: AppBar(title: const Text('Karaoke result')),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text(songTitle, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    colors.primaryContainer,
                    colors.surfaceContainerHigh
                  ],
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              child: points == null
                  ? Column(
                      children: [
                        Icon(Icons.mic_none_rounded,
                            color: colors.primary, size: 40),
                        const SizedBox(height: 10),
                        Text('Score unavailable',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge),
                      ],
                    )
                  : _ScoreReveal(points: points),
            ),
            if (coverage != null) ...[
              const SizedBox(height: 24),
              Text('Pitch guide coverage', style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                  'Your voice was detected in $coverage% of the pitch guide sections captured in this take.'),
            ],
            const SizedBox(height: 20),
            Text(guidance, style: theme.textTheme.bodyLarge),
            if (shortTake) ...[
              const SizedBox(height: 12),
              const Text(
                  'Sing for at least 10 seconds to save a coaching review.'),
            ],
            if (review != null) ...[
              const SizedBox(height: 16),
              Text('Coaching feedback', style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              FutureBuilder<FinalizeResponse>(
                future: review,
                builder: (context, snapshot) {
                  final feedback = snapshot.data?.feedback;
                  final message = feedback?.summary ??
                      feedback?.improvements.firstOrNull ??
                      (snapshot.hasError
                          ? 'The review could not be saved. Open coaching review to retry.'
                          : snapshot.connectionState == ConnectionState.done
                              ? 'Your take is saved. Open coaching review for more details.'
                              : 'Preparing your coaching review…');
                  return Semantics(liveRegion: true, child: Text(message));
                },
              ),
            ],
            if (wide) ...[
              const SizedBox(height: 24),
              action,
            ],
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: action,
            ),
    );
  }
}

class _ScoreReveal extends StatelessWidget {
  const _ScoreReveal({required this.points});

  final int points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final stars = switch (points) {
      >= 90 => 3,
      >= 75 => 2,
      >= 50 => 1,
      _ => 0,
    };
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'Karaoke score $points out of 100. $stars of 3 stars.',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 1200),
        builder: (context, progress, child) {
          final count =
              Curves.easeOutCubic.transform((progress / .72).clamp(0, 1));
          return Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (index) {
                  final reveal =
                      ((progress - .68 - index * .08) / .15).clamp(0.0, 1.0);
                  final earned = index < stars && reveal > 0;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Transform.scale(
                      scale: earned
                          ? .72 + .28 * Curves.easeOutBack.transform(reveal)
                          : 1,
                      child: Icon(
                        earned ? Icons.star_rounded : Icons.star_border_rounded,
                        size: index == 1 ? 44 : 34,
                        color: earned
                            ? const Color(0xffffc85a)
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${(points * count).round()}',
                  style: theme.textTheme.displayLarge?.copyWith(
                    fontSize: 76,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const Text('out of 100'),
            ],
          );
        },
      ),
    );
  }
}
