import 'package:material_ui/material_ui.dart';

/// A full-screen loader: dims the whole app (side navigation included), blocks taps and Back,
/// and shows a spinner with what is happening.
///
/// Declarative: wrap a page and pass [message]; the loader shows while it is not null and its
/// text follows it, so a page can name each step.
///
/// ```dart
/// IcueLoadingOverlay(
///   message: _busy, // 'Reading file…', then 'Checking rows…', then null
///   child: Scaffold(...),
/// )
/// ```
class IcueLoadingOverlay extends StatefulWidget {
  const IcueLoadingOverlay({
    required this.child,
    this.message,
    this.detail,
    super.key,
  });

  final Widget child;

  /// What is happening; the loader shows while this is not null.
  final String? message;

  /// A smaller line under [message], such as "Please keep this page open."
  final String? detail;

  @override
  State<IcueLoadingOverlay> createState() => _IcueLoadingOverlayState();
}

class _IcueLoadingOverlayState extends State<IcueLoadingOverlay> {
  OverlayEntry? _entry;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void didUpdateWidget(IcueLoadingOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Overlay changes must wait for the frame being built.
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  /// Shows, updates or removes the overlay entry to match the widget.
  void _sync() {
    if (!mounted) return;
    final showing = widget.message != null;
    if (!showing) {
      _entry?.remove();
      _entry = null;
      return;
    }
    if (_entry == null) {
      _entry = OverlayEntry(builder: _buildBarrier);
      Overlay.of(context, rootOverlay: true).insert(_entry!);
    } else {
      _entry!.markNeedsBuild();
    }
  }

  Widget _buildBarrier(BuildContext context) =>
      _IcueLoadingBarrier(message: widget.message ?? '', detail: widget.detail);

  @override
  void dispose() {
    _entry?.remove();
    _entry = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      PopScope(canPop: widget.message == null, child: widget.child);
}

class _IcueLoadingBarrier extends StatelessWidget {
  const _IcueLoadingBarrier({required this.message, this.detail});

  final String message;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Stack(
      children: [
        ModalBarrier(
          dismissible: false,
          color: Colors.black.withValues(alpha: 0.45),
        ),
        Center(
          child: Semantics(
            liveRegion: true,
            label: message,
            child: Material(
              color: scheme.surface,
              elevation: 8,
              borderRadius: BorderRadius.circular(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 260, maxWidth: 360),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 44,
                        height: 44,
                        child: CircularProgressIndicator(strokeWidth: 3.5),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        message,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (detail case final detail?) ...[
                        const SizedBox(height: 6),
                        Text(
                          detail,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
