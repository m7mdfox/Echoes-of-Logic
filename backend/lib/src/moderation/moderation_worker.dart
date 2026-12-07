import 'dart:async';

import '../storage/backend_stores.dart';

/// Async worker that audits enqueued posts.
class ModerationWorker {
  ModerationWorker({
    required this.queue,
    this.pollInterval = const Duration(milliseconds: 200),
  });

  final ModerationQueueStore queue;
  final Duration pollInterval;

  Timer? _timer;
  bool _running = false;

  /// Starts periodic polling.
  void start() {
    _timer?.cancel();
    _timer = Timer.periodic(pollInterval, (_) => processOnce());
  }

  /// Stops polling.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Processes all currently queued items once.
  Future<int> processOnce() async {
    if (_running) return 0;
    _running = true;
    var processed = 0;
    try {
      while (queue.length > 0) {
        final id = await queue.dequeue();
        if (id == null) break;
        // Async audit hook (no-op in memory; real impl would re-check content).
        processed++;
      }
    } finally {
      _running = false;
    }
    return processed;
  }
}
