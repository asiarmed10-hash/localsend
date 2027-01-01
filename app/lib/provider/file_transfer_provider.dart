import 'package:localsend_isolates/model/file_status.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// A provider holding the live per-file transfer state (status and progress).
/// It is implemented as [ChangeNotifier] for performance reasons:
/// a status or progress update does not need to copy the whole session state.
final fileTransferProvider = ChangeNotifierProvider((ref) => FileTransferNotifier());

class FileTransfer {
  FileStatus status;
  double progress; // 0..1

  FileTransfer(this.status) : progress = 0;

  @override
  String toString() => '($status, $progress)';
}

class FileTransferNotifier extends ChangeNotifier {
  final _sessionMap = <String, Map<String, FileTransfer>>{}; // session id -> (file id -> live transfer state)

  /// session id -> number of files per status (indexed by [FileStatus.index]).
  /// Kept in sync with [_sessionMap], so that per-file events do not need to walk all files of the session.
  final _statusCounts = <String, List<int>>{};

  void _setStatus(String sessionId, String fileId, FileStatus status) {
    final files = _sessionMap.putIfAbsent(sessionId, () => {});
    final counts = _statusCounts.putIfAbsent(sessionId, () => List.filled(FileStatus.values.length, 0));
    final file = files[fileId];
    if (file == null) {
      files[fileId] = FileTransfer(status);
    } else {
      counts[file.status.index]--;
      file.status = status;
    }
    counts[status.index]++;
  }

  void setStatus({required String sessionId, required String fileId, required FileStatus status}) {
    _setStatus(sessionId, fileId, status);
    notifyListeners();
  }

  /// Sets the status of multiple files at once, notifying listeners only once.
  void setStatuses({required String sessionId, required Map<String, FileStatus> statuses}) {
    for (final entry in statuses.entries) {
      _setStatus(sessionId, entry.key, entry.value);
    }
    notifyListeners();
  }

  void setProgress({required String sessionId, required String fileId, required double progress}) {
    if (_sessionMap[sessionId]?[fileId] == null) {
      _setStatus(sessionId, fileId, FileStatus.queue);
    }
    _sessionMap[sessionId]![fileId]!.progress = progress;
    notifyListeners();
  }

  FileStatus getStatus({required String sessionId, required String fileId}) {
    return _sessionMap[sessionId]?[fileId]?.status ?? FileStatus.queue;
  }

  Iterable<FileStatus> getStatuses(String sessionId) {
    return _sessionMap[sessionId]?.values.map((file) => file.status) ?? const [];
  }

  /// The number of files having the given [status], in O(1).
  int countStatus({required String sessionId, required FileStatus status}) {
    return _statusCounts[sessionId]?[status.index] ?? 0;
  }

  /// Same as `getStatuses(sessionId).isFinishedOrError`, but in O(1).
  /// An unknown session also counts as finished.
  bool isFinishedOrError(String sessionId) {
    return countStatus(sessionId: sessionId, status: FileStatus.queue) == 0 && countStatus(sessionId: sessionId, status: FileStatus.sending) == 0;
  }

  double getProgress({required String sessionId, required String fileId}) {
    return _sessionMap[sessionId]?[fileId]?.progress ?? 0.0;
  }

  void removeSession(String sessionId) {
    _sessionMap.remove(sessionId);
    _statusCounts.remove(sessionId);
    notifyListeners();
  }

  void removeAllSessions() {
    _sessionMap.clear();
    _statusCounts.clear();
    notifyListeners();
  }

  /// Only for debug purposes
  Map<String, Map<String, FileTransfer>> getData() {
    return _sessionMap;
  }
}
