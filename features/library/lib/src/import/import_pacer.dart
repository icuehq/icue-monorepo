/// Lets long, synchronous import work (reading a sheet, checking its rows) give the screen a frame
/// now and then, so loaders keep moving instead of the page freezing. Web has no background
/// threads, so the work is cut into slices of [budget].
class ImportPacer {
  ImportPacer({
    Future<void> Function()? pause,
    this.budget = const Duration(milliseconds: 12),
  }) : _pause = pause ?? (() => Future<void>.delayed(Duration.zero));

  final Future<void> Function() _pause;
  final Duration budget;
  final _watch = Stopwatch()..start();

  /// True once the current slice has used its [budget]; then await [pause].
  bool get isDue => _watch.elapsed >= budget;

  /// Gives the screen a frame and starts a new slice.
  Future<void> pause() async {
    await _pause();
    _watch.reset();
  }
}
