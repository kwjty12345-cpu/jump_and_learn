import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/warmup_provider.dart';
import 'countdown_banner.dart';
import 'flashcard_deck.dart';
import '../../multiplayer/presentation/warmup_sync_overlay.dart';

class WarmupScreen extends ConsumerStatefulWidget {
  final String topicId;
  final void Function(int warmupTimeMs) onComplete;
  final VoidCallback onQuit;

  /// 多人模式的房间码；为 null 时是单人模式。
  final String? roomCode;

  const WarmupScreen({
    super.key,
    required this.topicId,
    required this.onComplete,
    required this.onQuit,
    this.roomCode,
  });

  @override
  ConsumerState<WarmupScreen> createState() => _WarmupScreenState();
}

class _WarmupScreenState extends ConsumerState<WarmupScreen> {
  static const int _initialSeconds = 180;

  int remainingSeconds = _initialSeconds;
  Timer? timer;
  final Stopwatch stopwatch = Stopwatch();
  bool isPaused = false;
  int flashcardResetKey = 0;

  /// 多人模式下，本机热身结束后锁定的热身用时（毫秒）。
  int? _lockedMultiplayerWarmupMs;

  void startTimer() {
    timer?.cancel();
    timer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (!isPaused && remainingSeconds > 0) {
          setState(() {
            remainingSeconds--;
          });
        } else if (remainingSeconds <= 0) {
          showTimeUpDialog();
        }
      },
    );
  }

  @override
  void initState() {
    super.initState();
    stopwatch.start();
    startTimer();
  }

  @override
  void dispose() {
    timer?.cancel();
    stopwatch.stop();
    super.dispose();
  }

  String get formattedTime {
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String get studyTime {
    final totalSeconds = stopwatch.elapsedMilliseconds ~/ 1000;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  void _finishAndStartGame() {
    timer?.cancel();
    stopwatch.stop();
    final elapsedMs = stopwatch.elapsedMilliseconds;
    if (widget.roomCode != null) {
      // 多人模式：先锁定用时，显示同步遮罩，等所有玩家就绪后再进入游戏
      setState(() => _lockedMultiplayerWarmupMs = elapsedMs);
    } else {
      widget.onComplete(elapsedMs);
    }
  }

  void showTimeUpDialog() {
    stopwatch.stop();
    timer?.cancel();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text("Time's Up!"),
          content: const Text(
            'Study Time Used: 03:00\n\n'
            'The 3-minute warm-up session has ended.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _finishAndStartGame();
              },
              child: const Text('Start Game'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                setState(() {
                  remainingSeconds = _initialSeconds;
                  isPaused = false;
                  flashcardResetKey++;
                });
                stopwatch
                  ..reset()
                  ..start();
                startTimer();
              },
              child: const Text('Study Again'),
            ),
          ],
        );
      },
    );
  }

  void showWarmupCompleteDialog() {
    stopwatch.stop();
    setState(() {
      isPaused = true;
    });

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Warm-Up Complete'),
          content: Text(
            'Study Time Used: $studyTime\n'
            'Time Remaining: $formattedTime\n\n'
            'You finished early!',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _finishAndStartGame();
              },
              child: const Text('Start Game'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                stopwatch.start();
                setState(() {
                  isPaused = false;
                });
              },
              child: const Text('Not Yet'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                timer?.cancel();
                widget.onQuit();
              },
              child: const Text('Quit'),
            ),
          ],
        );
      },
    );
  }

  Widget buildStudySection({
  required String notesText,
  required Widget flashcardDeck,
  required bool isMobile,
}) {
  final notesSection = Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        '📚 Summary Notes',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      const SizedBox(height: 12),
      Container(
        height: isMobile ? 250 : 350,
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF242424),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF424242),
          ),
        ),
        child: SingleChildScrollView(
          child: Text(
            notesText,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              height: 1.6,
            ),
          ),
        ),
      ),
    ],
  );

  final flashcardSection = Column(
    children: [
      const Text(
        '🧠 Flashcards',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      const SizedBox(height: 12),
      flashcardDeck,
    ],
  );

  if (isMobile) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      notesSection,
      const SizedBox(height: 24),
      flashcardSection,
    ],
  );
}

  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 2,
        child: notesSection,
      ),
      const SizedBox(width: 24),
      Expanded(
        flex: 3,
        child: flashcardSection,
      ),
    ],
  );
}

@override
Widget build(BuildContext context) {
  final topicAsync = ref.watch(warmupTopicProvider(widget.topicId));
  final topic = topicAsync.value;

  final notesText =
      (topic != null && topic.summaryMarkdown.isNotEmpty)
          ? topic.summaryMarkdown
          : 'No summary notes available for this topic yet.';

  return Stack(
    fit: StackFit.expand,
    children: [
      Scaffold(
        backgroundColor: const Color(0xFF121212),
        appBar: AppBar(
          backgroundColor: const Color(0xFF121212),
          foregroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: widget.onQuit,
          ),
          title: Text(
            topic?.title.isNotEmpty == true
                ? topic!.title
                : 'Warm-Up Phase',
          ),
        ),
        body: topicAsync.isLoading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 1200,
                      ),
                      child: Column(
                        children: [
                          CountdownBanner(
                            time: formattedTime,
                          ),

                          Text(
                            'Time Remaining',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white70,
                            ),
                          ),

                          const SizedBox(height: 8),

                          SizedBox(
                            width: 300,
                            child: LinearProgressIndicator(
                              value:
                                  remainingSeconds / _initialSeconds,
                            ),
                          ),

                          const SizedBox(height: 24),

                          LayoutBuilder(
                            builder: (context, constraints) {
                              final isMobile = constraints.maxWidth < 700;

                              return buildStudySection(
                                notesText: notesText,
                                isMobile: isMobile,
                                flashcardDeck: FlashcardDeck(
                                  key: ValueKey(flashcardResetKey),
                                  flashcards: topic?.flashcards ?? const [],
                                ),
                              );
                            },
                          ),

                          const SizedBox(height: 24),

                          SizedBox(
                            width: 250,
                            child: ElevatedButton(
                              style:
                                  ElevatedButton.styleFrom(
                                backgroundColor:
                                    Colors.red.shade700,
                                foregroundColor:
                                    Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                              ),
                              onPressed:
                                  showWarmupCompleteDialog,
                              child: const Text(
                                "I'm Ready",
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),

      if (widget.roomCode != null &&
          _lockedMultiplayerWarmupMs != null)
        WarmupSyncOverlay(
          roomCode: widget.roomCode!,
          myWarmupTimeMs:
              _lockedMultiplayerWarmupMs!,
          onStartGameplay: () => widget.onComplete(
            _lockedMultiplayerWarmupMs!,
          ),
        ),
    ],
  );
}

}