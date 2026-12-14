import 'package:just_audio/just_audio.dart';
import '../../../core/audio/reference_pattern_wav.dart';
import '../domain/comfortable_start.dart';
import 'package:vocal_coach_app/shared/widgets/studio_scaffold.dart';
// ignore_for_file: unused_field, unused_element, unused_local_variable

import 'package:flutter/material.dart';
import 'package:record/record.dart';

import '../../../core/audio/live_audio_analyzer.dart';
import '../../../core/network/api_client.dart';
import '../../../core/state/app_state.dart';
import '../../../shared/animations/page_transitions.dart';
import '../../../shared/models/training_models.dart';
import '../../../shared/utils/vocal_utils.dart';
import '../../../shared/widgets/scrollable_action_layout.dart';
import '../domain/vocal_coach_catalog.dart';
import 'training_session_page.dart';
import 'warmup_note_explorer_page.dart';

class ExerciseBriefingPage extends StatefulWidget {
  const ExerciseBriefingPage({
    super.key,
    required this.categoryTitle,
    required this.exercise,
    required this.apiClient,
    required this.appState,
    this.progress,
    this.recommendation,
  });

  final String categoryTitle;
  final VocalExercise exercise;
  final ApiClient apiClient;
  final AppState appState;
  final TrainingExerciseProgress? progress;
  final TrainingRecommendation? recommendation;

  @override
  State<ExerciseBriefingPage> createState() => _ExerciseBriefingPageState();
}

class _ExerciseBriefingPageState extends State<ExerciseBriefingPage> {
  static const _keyOptions = [
    'C',
    'C#',
    'D',
    'D#',
    'E',
    'F',
    'F#',
    'G',
    'G#',
    'A',
    'A#',
    'B',
  ];

  static const _vocalRanges = comfortableStarts;
  AudioPlayer? _demoPlayer;
  bool _playingDemo = false;

  late String _selectedDifficulty;
  String _selectedKey = 'C';
  int _selectedOctave = 3;
  String _selectedRange = 'Tenor';
  String _selectedPace = 'standard';
  String _selectedPhraseMode = 'full';
  bool _isStarting = false;
  bool _isLoadingPreview = true;
  String? _error;
  String? _previewNotice;
  TrainingExercise? _catalogExercise;

  LiveAudioAnalyzer? _audioAnalyzer;
  double _currentAmplitude = 0.0;
  bool _isMicTesting = false;

  @override
  void initState() {
    super.initState();
    _selectedDifficulty = widget.exercise.difficulty.toLowerCase();

    final prefs = widget.appState.currentUser?.vocalPreferences;
    if (prefs != null) {
      final rangeStr = prefs.vocalRange.name.toLowerCase();
      for (final key in _vocalRanges.keys) {
        if (rangeStr == key.toLowerCase().replaceAll('-', '')) {
          _selectedRange = key;
          _selectedKey = _vocalRanges[key]!.key;
          _selectedOctave = _vocalRanges[key]!.octave;
          break;
        }
      }
    }

    _loadExercisePreview();
  }

  @override
  void dispose() {
    _audioAnalyzer?.dispose();
    _demoPlayer?.dispose();
    super.dispose();
  }

  Future<void> _toggleMicTest() async {
    if (_isMicTesting) {
      await _audioAnalyzer?.stop();
      if (mounted) {
        setState(() {
          _isMicTesting = false;
          _currentAmplitude = 0.0;
        });
      }
    } else {
      _audioAnalyzer ??= LiveAudioAnalyzer();
      await _audioAnalyzer!.start();
      _audioAnalyzer!.frames.listen((frame) {
        if (mounted && _isMicTesting) {
          setState(() {
            _currentAmplitude = ((frame.loudnessDb + 60) / 60).clamp(0.0, 1.0);
          });
        }
      });
      if (mounted) {
        setState(() {
          _isMicTesting = true;
        });
      }
    }
  }

  bool get _requiresMicrophone =>
      _catalogExercise?.requiresMicrophone ??
      widget.exercise.requiresMicrophone;

  bool get _isBreathingExercise =>
      (_catalogExercise?.exerciseMode ?? widget.exercise.exerciseMode) ==
      'breathing_timer';

  String get _sessionNoun => _isBreathingExercise ? 'cycle' : 'take';

  int get _selectedDurationSec =>
      durationByDifficulty[_selectedDifficulty] ??
      durationByDifficulty['beginner']!;

  String get _exerciseName => _catalogExercise?.name ?? widget.exercise.name;

  String get _exerciseObjective =>
      _catalogExercise?.objective ?? widget.exercise.objective;

  String get _exerciseDescription =>
      _catalogExercise?.description ?? widget.exercise.description;

  String get _whatYouDo =>
      _catalogExercise?.whatYouDo ?? widget.exercise.whatYouDo;

  String get _aiFocus => _catalogExercise?.aiFocus ?? widget.exercise.aiFocus;

  List<String> get _trainingBasis {
    final items =
        _catalogExercise?.trainingBasis ?? widget.exercise.trainingBasis;
    if (items.isNotEmpty) {
      return items;
    }
    return _isBreathingExercise
        ? const [
            'Paced inhale and exhale phases rehearse repeatable breath timing.',
          ]
        : const [
            'Short guided target notes isolate pitch, timing, and steadiness so you can repeat the skill safely.',
          ];
  }

  List<String> get _measurementPlan {
    final items =
        _catalogExercise?.measurementPlan ?? widget.exercise.measurementPlan;
    if (items.isNotEmpty) {
      return items;
    }
    return _isBreathingExercise
        ? const [
            'Timer phase completion and interruptions; optional microphone loudness evidence.',
          ]
        : const [
            'Pitch error in cents, target coverage, onset timing, and pitch stability.',
          ];
  }

  List<String> get _measurementLimits {
    final items = _catalogExercise?.measurementLimits ??
        widget.exercise.measurementLimits;
    if (items.isNotEmpty) {
      return items;
    }
    return _isBreathingExercise
        ? const [
            'A phone microphone cannot directly measure airflow or respiratory movement.',
          ]
        : const [
            'Microphone analysis is an acoustic proxy, not a clinical voice assessment.',
          ];
  }

  List<String> get _focusMetrics =>
      _catalogExercise?.focusMetrics.map(_displayMetricLabel).toList() ??
      widget.exercise.focusMetrics;

  List<String> get _instructions =>
      _catalogExercise?.instructions.isNotEmpty == true
          ? _catalogExercise!.instructions
          : widget.exercise.instructions;

  TrainingPatternTemplate? get _selectedPattern {
    final exercise = _catalogExercise;
    if (exercise == null || exercise.patternsByDifficulty.isEmpty) {
      return null;
    }
    return exercise.patternsByDifficulty[_selectedDifficulty] ??
        exercise.patternsByDifficulty[exercise.defaultDifficulty] ??
        exercise.patternsByDifficulty.values.first;
  }

  String get _shortPhraseLabel {
    final labels = _selectedPattern?.stages
        .take(3)
        .map((stage) => stage.targetLabel)
        .toList();
    if (labels == null || labels.isEmpty) {
      return 'Short phrase';
    }
    return 'Short · ${labels.join('–')}';
  }

  List<double> get _demoNotes => (_selectedPattern?.stages ?? [])
      .map((stage) => frequencyHzForPitchLabel(stage.targetLabel,
          key: _selectedKey, octave: _selectedOctave))
      .whereType<double>()
      .where((hz) => hz.isFinite && hz > 0)
      .take(16)
      .toList();

  Future<void> _playDemo() async {
    final notes = _demoNotes;
    if (_playingDemo || notes.isEmpty) return;
    setState(() => _playingDemo = true);
    try {
      final player = _demoPlayer ??= AudioPlayer();
      await player.setAudioSource(AudioSource.uri(Uri.dataFromBytes(
        referencePatternWav(notes),
        mimeType: 'audio/wav',
      )));
      await player.play();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not play the sample. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _playingDemo = false);
    }
  }

  Future<void> _loadExercisePreview() async {
    setState(() {
      _isLoadingPreview = true;
      _previewNotice = null;
    });

    try {
      final catalog = await widget.apiClient.fetchTrainingCatalog();
      TrainingExercise? matchedExercise;

      for (final category in catalog.categories) {
        for (final exercise in category.exercises) {
          if (exercise.exerciseId == widget.exercise.id) {
            matchedExercise = exercise;
            break;
          }
        }
        if (matchedExercise != null) {
          break;
        }
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _catalogExercise = matchedExercise;
        _isLoadingPreview = false;
        if (matchedExercise == null) {
          _previewNotice =
              'Showing the local drill summary while the detailed guided pattern is unavailable.';
        }
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoadingPreview = false;
        _previewNotice =
            'Showing the local drill summary while the detailed guided pattern is unavailable.';
      });
    }
  }

  String _difficultyLabel(String value) {
    if (value.isEmpty) {
      return value;
    }
    return value[0].toUpperCase() + value.substring(1).toLowerCase();
  }

  String _displayMetricLabel(String value) {
    final normalized = value.replaceAll('_', ' ').trim().toLowerCase();
    if (_isBreathingExercise) {
      switch (normalized) {
        case 'phase completion rate':
        case 'phase completion':
          return 'Phase completion';
        case 'pace adherence':
        case 'timing accuracy':
          return 'Pace adherence';
        case 'cycle consistency':
          return 'Cycle consistency';
        case 'completion rate':
          return 'Completion rate';
        case 'interruptions':
        case 'interruption count':
          return 'Interruptions';
        case 'pitch stability':
          return 'Breath steadiness';
        case 'note transition smoothness':
          return 'Phase transitions';
      }
    }
    return _difficultyLabel(normalized);
  }

  Future<void> _beginSession() async {
    if (_isStarting) return;

    if (_requiresMicrophone) {
      await _demoPlayer?.stop();
      final record = AudioRecorder();
      if (!await record.hasPermission()) {
        if (!mounted) return;
        setState(() {
          _error = 'Microphone permission is required to start the session.';
        });
        return;
      }

      if (!mounted) return;
      final warmupSelection =
          await Navigator.of(context).push<WarmupNoteSelection>(
        slideUpRoute(
          builder: (_) => WarmupNoteExplorerPage(
            tonicKey: _selectedKey,
            octave: _selectedOctave,
          ),
        ),
      );
      if (!mounted || warmupSelection == null) return;
    }

    setState(() {
      _isStarting = true;
      _error = null;
    });

    try {
      final session = await widget.apiClient.createSession(
        mode: 'training',
        exerciseType: widget.exercise.id,
        trainingConfig: {
          'difficulty': _selectedDifficulty,
          'key': _selectedKey,
          'octave': _selectedOctave,
          'pace': _selectedPace,
          'phrase_mode': _selectedPhraseMode,
          if (_selectedPattern != null)
            'target_pattern': _selectedPattern!.patternId,
        },
      );

      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        slideUpRoute(
          builder: (_) => TrainingSessionPage(
            apiClient: widget.apiClient,
            appState: widget.appState,
            mode:
                _catalogExercise?.exerciseMode ?? widget.exercise.exerciseMode,
            exerciseType: widget.exercise.id,
            sessionId: session.sessionId,
            initialKey: _selectedKey,
            initialOctave: _selectedOctave,
            defaultDifficulty: _selectedDifficulty,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to start session. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isStarting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return StudioScaffold(
      maxContentWidth: 800,
      appBar: AppBar(title: Text(_exerciseName)),
      body: ScrollableActionLayout(
        content: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.categoryTitle.toUpperCase(),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Hero(
                  tag: 'exercise_title_${widget.exercise.id}',
                  child: Material(
                    color: Colors.transparent,
                    child: Text(
                      _exerciseName,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _exerciseObjective,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (_demoNotes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _playingDemo || _isStarting ? null : _playDemo,
                    icon: const Icon(Icons.volume_up_outlined),
                    label:
                        Text(_playingDemo ? 'Listening…' : 'Listen to sample'),
                  ),
                  const Text(
                      'Listen to the notes first, then sing the same pattern.'),
                ],
                if (_selectedPattern != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color:
                            theme.colorScheme.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Why these notes?',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _selectedPattern!.teachingNote,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text('What you\'ll do', style: theme.textTheme.titleSmall),
                const SizedBox(height: 6),
                Text(
                  _whatYouDo,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Text('What the feedback means',
                    style: theme.textTheme.titleSmall),
                const SizedBox(height: 6),
                Text(
                  'Pitch accuracy compares your detected note with the target in cents. '
                  'Timing measures when your voice enters the target window. '
                  'Breath steadiness uses continuity and loudness as microphone proxies; '
                  'the phone cannot directly measure airflow. Detailed evidence appears after the session.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                if (_trainingBasis.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('Why this drill exists',
                      style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  for (final item in _trainingBasis)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        '• $item',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ),
                ],
                if (_measurementPlan.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('What we measure', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  for (final item in _measurementPlan)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        '• $item',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ),
                ],
                if (_measurementLimits.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('Important limits', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  for (final item in _measurementLimits)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        '• $item',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 14),
                Text('Your session flow', style: theme.textTheme.titleSmall),
                const SizedBox(height: 6),
                Text(
                  'Prepare → understand the goal → practice with live guidance → review your result → see what to practice next.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                if (_focusMetrics.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final metric in _focusMetrics)
                        Chip(
                          label: Text(metric),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                ],
                if (_instructions.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('Step by step', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  for (var index = 0; index < _instructions.length; index++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '${index + 1}. ${_instructions[index]}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 24),
                Text('Difficulty', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in const [
                      ('beginner', 'Beginner', '20s'),
                      ('intermediate', 'Intermediate', '30s'),
                      ('advanced', 'Advanced', '45s'),
                    ])
                      ChoiceChip(
                        label: Text('${option.$2} · ${option.$3}'),
                        selected: _selectedDifficulty == option.$1,
                        onSelected: _isStarting || _playingDemo
                            ? null
                            : (selected) {
                                if (selected) {
                                  setState(() {
                                    _selectedDifficulty = option.$1;
                                    if (_selectedDifficulty != 'beginner') {
                                      _selectedPhraseMode = 'full';
                                    }
                                  });
                                }
                              },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Practice blocks are intentionally short so you can repeat them without vocal fatigue. Karaoke songs remain full length.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 14),
                Text('Guidance pace', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Standard'),
                      selected: _selectedPace == 'standard',
                      onSelected: _isStarting || _playingDemo
                          ? null
                          : (selected) {
                              if (selected) {
                                setState(() => _selectedPace = 'standard');
                              }
                            },
                    ),
                    ChoiceChip(
                      label: const Text('Slower · more breath room'),
                      selected: _selectedPace == 'slow',
                      onSelected: _isStarting || _playingDemo
                          ? null
                          : (selected) {
                              if (selected) {
                                setState(() => _selectedPace = 'slow');
                              }
                            },
                    ),
                  ],
                ),
                Text(
                  'Slower adds time to each guided window and rest; it does not change the scoring thresholds.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
                if (_requiresMicrophone &&
                    _selectedDifficulty == 'beginner') ...[
                  const SizedBox(height: 14),
                  Text('Phrase length', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Full five-note foundation'),
                        selected: _selectedPhraseMode == 'full',
                        onSelected: _isStarting || _playingDemo
                            ? null
                            : (selected) {
                                if (selected) {
                                  setState(() => _selectedPhraseMode = 'full');
                                }
                              },
                      ),
                      ChoiceChip(
                        label: Text(_shortPhraseLabel),
                        selected: _selectedPhraseMode == 'short',
                        onSelected: _isStarting || _playingDemo
                            ? null
                            : (selected) {
                                if (selected) {
                                  setState(() => _selectedPhraseMode = 'short');
                                }
                              },
                      ),
                    ],
                  ),
                  Text(
                    'Use the short phrase when you need to reset your breath between repetitions. It follows the first guided targets and is not a complete scale.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
                if (_requiresMicrophone) ...[
                  const SizedBox(height: 24),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('Starting note: $_selectedKey$_selectedOctave'),
                      IconButton(
                        tooltip: 'Lower by one octave',
                        onPressed:
                            _isStarting || _playingDemo || _selectedOctave <= 2
                                ? null
                                : () => setState(() => _selectedOctave--),
                        icon: const Icon(Icons.keyboard_arrow_down_rounded),
                      ),
                      IconButton(
                        tooltip: 'Raise by one octave',
                        onPressed:
                            _isStarting || _playingDemo || _selectedOctave >= 5
                                ? null
                                : () => setState(() => _selectedOctave++),
                        icon: const Icon(Icons.keyboard_arrow_up_rounded),
                      ),
                    ],
                  ),
                  Text('Vocal Range', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _vocalRanges.keys.map((range) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: ChoiceChip(
                            label: Text(range),
                            selected: _selectedRange == range,
                            onSelected: _isStarting || _playingDemo
                                ? null
                                : (selected) {
                                    if (selected) {
                                      setState(() {
                                        _selectedRange = range;
                                        _selectedKey = _vocalRanges[range]!.key;
                                        _selectedOctave =
                                            _vocalRanges[range]!.octave;
                                      });
                                    }
                                  },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                if (widget.recommendation != null) ...[
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer
                          .withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.auto_awesome,
                            size: 20, color: theme.colorScheme.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.recommendation!.reason,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        error: _error == null
            ? null
            : Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.error),
                textAlign: TextAlign.center,
              ),
        action: FilledButton.icon(
          onPressed: _isStarting ? null : _beginSession,
          icon: _isStarting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.play_arrow_rounded),
          label: Text(
            _isStarting
                ? 'Starting...'
                : _requiresMicrophone
                    ? 'Warm up & start'
                    : 'Start Session',
            style: const TextStyle(fontSize: 16),
          ),
        ),
      ),
    );
  }
}
