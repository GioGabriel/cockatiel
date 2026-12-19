import 'package:vocal_coach_app/shared/widgets/empty_state_view.dart';
import 'package:vocal_coach_app/shared/widgets/studio_scaffold.dart';
import 'package:flutter/material.dart';

import '../../../app/theme/app_theme_tokens.dart';
import '../../../core/network/api_client.dart';
import '../../../core/state/app_state.dart';
import '../../../shared/models/session_models.dart';
import '../../../shared/utils/vocal_utils.dart';
import 'feedback_page.dart';

class AnalysisQueuePage extends StatelessWidget {
  const AnalysisQueuePage({
    super.key,
    required this.appState,
    required this.apiClient,
  });

  final AppState appState;
  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return StudioScaffold(
      appBar: AppBar(
        title: const Text('Feedback Processing'),
        actions: [
          IconButton(
            onPressed: appState.refreshAIJobs,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh saved reviews',
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: appState,
        builder: (_, __) {
          final jobs = appState.aiJobs;
          if (jobs.isEmpty) {
            return const EmptyStateView(
                illustrationSize: 112,
                headline: 'All caught up.',
                body:
                    'Finish a practice session to see your coaching review here.');
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: jobs.length,
            itemBuilder: (_, index) {
              final job = jobs[index];
              return _QueueJobCard(
                job: job,
                apiClient: apiClient,
              );
            },
          );
        },
      ),
    );
  }
}

class _QueueJobCard extends StatelessWidget {
  const _QueueJobCard({required this.job, required this.apiClient});

  final AIJob job;
  final ApiClient apiClient;

  String _statusLabel() {
    switch (job.state) {
      case 'queued':
        return 'Queued';
      case 'processing':
        return 'Processing';
      case 'completed':
        return 'Completed';
      case 'failed':
        return 'Failed';
      default:
        return job.state;
    }
  }

  Future<void> _openFeedback(BuildContext context) async {
    try {
      final session = await apiClient.fetchSession(sessionId: job.sessionId);
      CoachingFeedback? feedback = session.feedbackForDisplay;
      if (feedback == null && session.status == 'completed') {
        feedback = await apiClient.fetchFeedback(sessionId: job.sessionId);
      }
      if (!context.mounted || feedback == null) {
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => FeedbackPage(
            apiClient: apiClient,
            result: FinalizeResponse(
              sessionId: job.sessionId,
              status: 'completed',
              feedback: feedback,
            ),
          ),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Feedback is not available yet. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (job.state) {
      'completed' => theme.appTokens.success,
      'failed' => theme.colorScheme.error,
      'processing' => theme.colorScheme.primary,
      _ => theme.colorScheme.secondary,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  formatSnakeCaseTitle(job.exerciseType),
                  style: theme.textTheme.titleMedium,
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _statusLabel(),
                    style: TextStyle(color: color, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(job.state == 'completed'
                ? 'Your coaching review is ready.'
                : 'Your take is saved. We’re preparing your review.'),
            if (job.lastError != null && job.lastError!.isNotEmpty)
              Text(
                'The review could not finish. Your take is still saved.',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            const SizedBox(height: 8),
            if (job.state == 'completed')
              FilledButton.tonal(
                onPressed: () => _openFeedback(context),
                child: const Text('Open Feedback'),
              ),
          ],
        ),
      ),
    );
  }
}
