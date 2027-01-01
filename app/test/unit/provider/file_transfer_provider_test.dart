import 'package:localsend_app/provider/file_transfer_provider.dart';
import 'package:localsend_isolates/model/file_status.dart';
import 'package:test/test.dart';

void main() {
  test('Should keep the status counters in sync', () {
    final notifier = FileTransferNotifier();
    notifier.setStatuses(
      sessionId: 's',
      statuses: {'a': FileStatus.queue, 'b': FileStatus.queue, 'c': FileStatus.skipped},
    );
    _expectInSync(notifier, 's');
    expect(notifier.isFinishedOrError('s'), false);

    notifier.setStatus(sessionId: 's', fileId: 'a', status: FileStatus.sending);
    notifier.setProgress(sessionId: 's', fileId: 'a', progress: 0.5);
    notifier.setStatus(sessionId: 's', fileId: 'a', status: FileStatus.finished);
    _expectInSync(notifier, 's');
    expect(notifier.isFinishedOrError('s'), false);

    notifier.setStatus(sessionId: 's', fileId: 'b', status: FileStatus.failed);
    _expectInSync(notifier, 's');
    expect(notifier.isFinishedOrError('s'), true);

    // retry of a failed file
    notifier.setStatus(sessionId: 's', fileId: 'b', status: FileStatus.sending);
    _expectInSync(notifier, 's');
    expect(notifier.isFinishedOrError('s'), false);
  });

  test('Should count a file that is only known by its progress', () {
    final notifier = FileTransferNotifier();
    notifier.setProgress(sessionId: 's', fileId: 'a', progress: 0.5);
    _expectInSync(notifier, 's');
    expect(notifier.getProgress(sessionId: 's', fileId: 'a'), 0.5);
  });

  test('Should treat an unknown or removed session as finished', () {
    final notifier = FileTransferNotifier();
    expect(notifier.isFinishedOrError('s'), true);
    notifier.setStatus(sessionId: 's', fileId: 'a', status: FileStatus.queue);
    expect(notifier.isFinishedOrError('s'), false);
    notifier.removeSession('s');
    expect(notifier.isFinishedOrError('s'), true);
    _expectInSync(notifier, 's');
  });
}

void _expectInSync(FileTransferNotifier notifier, String sessionId) {
  final statuses = notifier.getStatuses(sessionId).toList();
  for (final status in FileStatus.values) {
    expect(
      notifier.countStatus(sessionId: sessionId, status: status),
      statuses.where((s) => s == status).length,
      reason: '$status',
    );
  }
  expect(notifier.isFinishedOrError(sessionId), statuses.isFinishedOrError);
}
