import 'package:vocal_coach_app/shared/widgets/entry_identity.dart';
import 'package:vocal_coach_app/shared/widgets/studio_scaffold.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vocal_coach_app/shared/animations/metric_animator.dart';
import 'package:vocal_coach_app/shared/animations/page_transitions.dart';
import 'package:vocal_coach_app/shared/widgets/shimmer_skeleton.dart';

import '../../../app/shell/main_shell_page.dart';
import '../../../core/network/api_client.dart';
import '../../../core/state/app_state.dart';
import '../../../shared/models/analytics_models.dart';
import '../../../shared/models/training_models.dart';
import '../../../shared/animations/micro_interaction.dart';
import '../../ai_feedback_display/presentation/analysis_queue_page.dart';
import '../../analytics_dashboard/presentation/analytics_dashboard_page.dart';
import '../../history/presentation/practice_history_page.dart';
import '../../vocal_training/presentation/practice_plan_page.dart';
import '../../vocal_training/domain/vocal_coach_catalog.dart';
import '../../vocal_training/presentation/exercise_briefing_page.dart';
import '../../../shared/widgets/voice_studio.dart';

class HomeDashboardPage extends StatefulWidget {
  const HomeDashboardPage({
    super.key,
    required this.appState,
    required this.apiClient,
  });

  final AppState appState;
  final ApiClient apiClient;

  @override
  State<HomeDashboardPage> createState() => _HomeDashboardPageState();
}

class _HomeDashboardPageState extends State<HomeDashboardPage> with RouteAware {
  AnalyticsDashboard? _dashboard;
  TrainingRecommendations? _recommendations;
  bool _loadingDashboard = true;
  bool _loadingRecommendations = true;
  String? _dashboardError;
  Timer? _refreshTimer;
  bool _refreshInFlight = false;

  @override
  void initState() {
    super.initState();
    _loadData();
    // Keep the dashboard reasonably fresh without repeatedly scanning session
    // history while the user is idle. Pull-to-refresh remains available.
    _refreshTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (mounted) _loadDataSilently();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  /// Silent refresh — doesn't show loading spinners
  Future<void> _loadDataSilently() async {
    if (_refreshInFlight) return;
    _refreshInFlight = true;
    try {
      try {
        final result = await widget.apiClient.fetchAnalyticsDashboard();
        if (!mounted) return;
        setState(() {
          _dashboard = result;
          _dashboardError = null;
        });
      } catch (_) {
        // Keep the last known dashboard visible during a background outage.
      }
      try {
        final result = await widget.apiClient.fetchTrainingRecommendations();
        if (!mounted) return;
        setState(() => _recommendations = result);
      } catch (_) {
        // Keep the last known recommendations visible during a background outage.
      }
    } finally {
      _refreshInFlight = false;
    }
  }

  Future<void> _loadData() async {
    if (_refreshInFlight) return;
    _refreshInFlight = true;
    try {
      await Future.wait([
        _fetchDashboard(),
        _fetchRecommendations(),
      ]);
    } finally {
      _refreshInFlight = false;
    }
  }

  Future<void> _fetchDashboard() async {
    try {
      final result = await widget.apiClient.fetchAnalyticsDashboard();
      if (!mounted) return;
      setState(() {
        _dashboard = result;
        _dashboardError = null;
        _loadingDashboard = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _dashboardError = _dashboardErrorMessage(error);
        _loadingDashboard = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _dashboardError =
            'We could not load your progress right now. Please try again shortly.';
        _loadingDashboard = false;
      });
    }
  }

  Future<void> _fetchRecommendations() async {
    try {
      final result = await widget.apiClient.fetchTrainingRecommendations();
      if (!mounted) return;
      setState(() {
        _recommendations = result;
        _loadingRecommendations = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingRecommendations = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.appState.currentUser;
    final theme = Theme.of(context);

    return StudioScaffold(
      appBar: AppBar(
        title: const EntryWordmark(),
        actions: [
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                slideForwardRoute(
                  builder: (_) => PracticeHistoryPage(
                    appState: widget.appState,
                    apiClient: widget.apiClient,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.history_rounded),
            tooltip: 'Practice History',
          ),
          // Feedback queue badge
          AnimatedBuilder(
            animation: widget.appState,
            builder: (_, __) {
              final pending = widget.appState.pendingAIJobsCount;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        slideForwardRoute(
                          builder: (_) => AnalysisQueuePage(
                            appState: widget.appState,
                            apiClient: widget.apiClient,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.auto_awesome_rounded),
                    tooltip: 'Feedback processing',
                  ),
                  if (pending > 0)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$pending',
                          style: TextStyle(
                            color: theme.colorScheme.onPrimary,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
      body: VoiceStageBackground(
          child: RefreshIndicator(
        onRefresh: () async {
          setState(() {
            _loadingDashboard = true;
            _loadingRecommendations = true;
            _dashboardError = null;
          });
          await _loadData();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            // Welcome greeting
            _buildWelcomeSection(user, theme),
            const SizedBox(height: 16),

            if (widget.appState.accountDataNotice != null) ...[
              _buildAccountDataNotice(theme),
              const SizedBox(height: 16),
            ],

            _buildPracticeActions(theme),
            const SizedBox(height: 20),

            // Recent Activity Shortcut
            _buildRecentActivityShortcut(theme),
            const SizedBox(height: 24),

            // Progress summary
            _buildProgressSection(theme),
            const SizedBox(height: 24),

            // Recommendations
            _buildRecommendations(theme),
          ],
        ),
      )),
    );
  }

  Widget _buildWelcomeSection(
    dynamic user,
    ThemeData theme,
  ) {
    final name = user?.name ?? 'Singer';
    final greeting = _getGreeting();

    return StudioHeading(
        eyebrow: '$greeting, $name',
        title: 'What will you\nsing today?',
        description: 'One small practice. A little more confidence.');
  }

  Widget _buildPracticeActions(ThemeData theme) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
          button: true,
          label: 'Open guided vocal training',
          child: Material(
              color: theme.colorScheme.primary,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                  onTap: () => TabSwitchNotification(1).dispatch(context),
                  child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Row(children: [
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text('YOUR DAILY PRACTICE',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onPrimary,
                                      letterSpacing: 1.5)),
                              const SizedBox(height: 14),
                              Text('Step into your\nvoice studio',
                                  style: theme.textTheme.headlineMedium
                                      ?.copyWith(
                                          color: theme.colorScheme.onPrimary,
                                          height: 1.08,
                                          letterSpacing: -.8)),
                              const SizedBox(height: 14),
                              Text('Warm up. Find a note. Make it yours.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.onPrimary)),
                            ])),
                        const SizedBox(width: 12),
                        Icon(Icons.graphic_eq_rounded,
                            size: 48, color: theme.colorScheme.onPrimary),
                      ]))))),
      const SizedBox(height: 16),
      StudioCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Column(children: [
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.album_outlined,
                    color: theme.colorScheme.secondary),
                title: const Text('Sing a song'),
                subtitle: const Text('Backing tracks and lyrics, at your pace'),
                trailing: const Icon(Icons.arrow_outward_rounded, size: 20),
                onTap: () => TabSwitchNotification(2).dispatch(context)),
            const Divider(height: 1),
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.calendar_today_outlined,
                    color: theme.colorScheme.secondary),
                title: const Text('Your practice rhythm'),
                subtitle: const Text('A simple plan for a stronger habit'),
                trailing: const Icon(Icons.arrow_outward_rounded, size: 20),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => PracticePlanPage(
                          onTrain: () {
                            Navigator.of(context).pop();
                            TabSwitchNotification(1).dispatch(context);
                          },
                          onSong: () {
                            Navigator.of(context).pop();
                            TabSwitchNotification(2).dispatch(context);
                          },
                        )))),
          ])),
    ]);
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _buildRecentActivityShortcut(ThemeData theme) {
    return Pressable(
      onTap: () {
        Navigator.of(context).push(
          slideForwardRoute(
            builder: (_) => PracticeHistoryPage(
              appState: widget.appState,
              apiClient: widget.apiClient,
            ),
          ),
        );
      },
      child: Card(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.history_rounded,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Activity Summary',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Review practice scores and coaching feedback',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccountDataNotice(ThemeData theme) {
    return Card(
      color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.cloud_sync_rounded,
              color: theme.colorScheme.onSecondaryContainer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Account data is still syncing',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.appState.accountDataNotice!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () async {
                      await widget.appState.retryAccountData();
                      if (mounted) {
                        await _loadData();
                      }
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.onSecondaryContainer,
                      padding: EdgeInsets.zero,
                    ),
                    child: const Text('Retry account data'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressSection(ThemeData theme) {
    if (_loadingDashboard) {
      return ShimmerSkeleton(
        child: SkeletonShapes.dashboardCard(theme: theme),
      );
    }

    final dashboard = _dashboard;
    if (dashboard == null) {
      if (_dashboardError != null) {
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Icon(
                  Icons.cloud_off_rounded,
                  size: 40,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 16),
                Text(
                  'Progress temporarily unavailable',
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  _dashboardError!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.tonalIcon(
                  onPressed: () {
                    setState(() {
                      _loadingDashboard = true;
                      _dashboardError = null;
                    });
                    _fetchDashboard();
                  },
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Try again'),
                ),
              ],
            ),
          ),
        );
      }

      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(
                Icons.music_note_outlined,
                size: 40,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 16),
              Text(
                'Start your first session',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Your vocal journey starts here. Complete a session to unlock your analytics.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your Progress', style: theme.textTheme.titleMedium),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    value: dashboard.totalCompletedSessions.toDouble(),
                    label: 'Sessions',
                    icon: Icons.headphones_rounded,
                    theme: theme,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatTile(
                    value: dashboard.streakDays.toDouble(),
                    label: 'Day Streak',
                    icon: Icons.local_fire_department_rounded,
                    theme: theme,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatTile(
                    value: dashboard.avgScore7d,
                    label: 'Avg Score',
                    icon: Icons.star_rounded,
                    theme: theme,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Let the navigation actions wrap on compact displays.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      slideForwardRoute(
                        builder: (_) => PracticeHistoryPage(
                          appState: widget.appState,
                          apiClient: widget.apiClient,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.history_rounded, size: 18),
                  label: const Text('Practice History'),
                ),
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      slideForwardRoute(
                        builder: (_) => AnalyticsDashboardPage(
                          apiClient: widget.apiClient,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.trending_up_rounded, size: 18),
                  label: const Text('View Analytics'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _dashboardErrorMessage(ApiException error) {
    switch (error.code) {
      case 'STORAGE_QUOTA_EXCEEDED':
        return 'Your account is signed in, but the progress service is temporarily busy. Your saved sessions are safe.';
      case 'NETWORK_ERROR':
      case 'NETWORK_TIMEOUT':
        return 'Check your connection, then try again. Your saved sessions are safe.';
      default:
        return 'We could not load your progress right now. Please try again shortly.';
    }
  }

  void _switchToTab(int index) {
    // Find the nearest NavigationBar ancestor and switch tabs.
    // The MainShellPage uses IndexedStack, so we need to communicate
    // the desired tab. Use a simple approach: pop to root and let user tap.
    // For a seamless experience, we'll use a callback if available.
    final scaffoldState = Scaffold.maybeOf(context);
    if (scaffoldState != null) {
      // Navigate via notification pattern
      TabSwitchNotification(index).dispatch(context);
    }
  }

  bool _openingRecommendation = false;

  Future<void> _openRecommendation(
      TrainingRecommendation recommendation) async {
    if (_openingRecommendation) return;
    _openingRecommendation = true;
    try {
      final catalog = await widget.apiClient.fetchTrainingCatalog();
      if (!mounted) return;
      for (final category in catalog.categories) {
        if (category.categoryId != recommendation.categoryId) continue;
        for (final exercise in category.exercises) {
          if (exercise.exerciseId != recommendation.exerciseId) continue;
          await Navigator.of(context).push(slideUpRoute(
            builder: (_) => ExerciseBriefingPage(
              categoryTitle: category.title,
              exercise: VocalExercise.fromTrainingExercise(exercise),
              apiClient: widget.apiClient,
              appState: widget.appState,
              recommendation: recommendation,
            ),
          ));
          return;
        }
      }
      _switchToTab(1);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not open this exercise. Try again.')),
      );
    } finally {
      _openingRecommendation = false;
    }
  }

  bool _buildingPlan = false;
  Map<String, dynamic>? _coachPlan;
  String? _coachPlanError;

  Future<void> _generateCoachPlan() async {
    setState(() {
      _buildingPlan = true;
      _coachPlanError = null;
    });
    try {
      final plan = await widget.apiClient.generatePracticePlan();
      if (mounted) setState(() => _coachPlan = plan);
    } catch (error) {
      if (mounted) {
        setState(() => _coachPlanError = error is ApiException
            ? error.message
            : 'Could not build your plan. Try again.');
      }
    } finally {
      if (mounted) setState(() => _buildingPlan = false);
    }
  }

  Widget _buildRecommendations(ThemeData theme) {
    if (_loadingRecommendations) {
      return const SizedBox.shrink();
    }

    final recs = _recommendations;
    if (recs == null || recs.items.isEmpty) {
      return const SizedBox.shrink();
    }

    final displayItems = recs.items.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Recommended for You', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _buildingPlan ? null : _generateCoachPlan,
          icon: const Icon(Icons.auto_awesome_outlined),
          label: Text(_buildingPlan
              ? 'Building your plan…'
              : 'Build a plan from recent takes'),
        ),
        if (_coachPlanError != null)
          Semantics(liveRegion: true, child: Text(_coachPlanError!)),
        if (_coachPlan case final plan?)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(plan['focus'] as String,
                      style: theme.textTheme.titleMedium),
                  for (final step in (plan['steps'] as List).whereType<Map>())
                    for (final exercise in (plan['exercises'] as List)
                        .whereType<Map>()
                        .where((item) =>
                            item['exercise_id'] == step['exercise_id']))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(exercise['exercise_name'] as String),
                        subtitle: Text(step['instruction'] as String),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openRecommendation(TrainingRecommendation(
                          exerciseId: exercise['exercise_id'] as String,
                          exerciseName: exercise['exercise_name'] as String,
                          categoryId: exercise['category_id'] as String,
                          reason: step['instruction'] as String,
                          priority: 0,
                        )),
                      ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        ...displayItems.map(
          (rec) => Card(
            margin: const EdgeInsets.only(bottom: 16),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openRecommendation(rec),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.lightbulb_outline_rounded,
                        color: theme.colorScheme.onSecondaryContainer,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rec.exerciseName,
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            rec.reason,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.value,
    required this.label,
    required this.icon,
    required this.theme,
  });

  final double value;
  final String label;
  final IconData icon;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 22),
          const SizedBox(height: 8),
          CountUpText(
            value: value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
