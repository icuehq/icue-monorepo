part of 'package:facility_management/src/ui/basic_facility_task_detail_page.dart';

extension _CameraSection on _BasicFacilityTaskDetailPageState {
  /// Camera Viewport with Top Navigation Overlay & Bottom Shutter Controls
  Widget _buildCameraViewport() {
    final theme = Theme.of(context);
    final limit = _maxPhotos;
    final canTakeMore = _selectedPhotos.length < limit;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Camera Live Feed or Placeholder
        if (_cameraController != null && _cameraController!.value.isInitialized)
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(24),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = _cameraController!.value.previewSize;
                return SizedBox.expand(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: size != null ? size.height : constraints.maxWidth,
                      height: size != null ? size.width : constraints.maxHeight,
                      child: CameraPreview(_cameraController!),
                    ),
                  ),
                );
              },
            ),
          )
        else
          Container(
            decoration: const BoxDecoration(
              color: Color(0xFF1E293B),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.camera_alt_outlined,
                    color: Colors.white54,
                    size: 56,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Camera Viewfinder',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _capturePhoto,
                    icon: const Icon(Icons.photo_camera),
                    label: const Text('Capture Photo'),
                  ),
                ],
              ),
            ),
          ),

        // Shutter flash visual feedback
        if (_showShutterFlash)
          Positioned.fill(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
              child: Container(color: Colors.white.withValues(alpha: 0.8)),
            ),
          ),

        // TOP NAVIGATION & LOCATION HEADER OVERLAY (Fixed directly under status bar)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  // Back Button
                  GlassCircleButton(
                    icon: Icons.arrow_back,
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/');
                      }
                    },
                  ),

                  // Location Tag Pill
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.white24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.location_on,
                            color: Color(0xFF4ADE80),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _facilityName ?? 'Cleaning Area',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                if (_displayFacilityPath.isNotEmpty) ...[
                                  const SizedBox(height: 1),
                                  Text(
                                    _displayFacilityPath,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Flash Torch Toggle
                  GlassCircleButton(
                    icon: _isTorchOn ? Icons.flash_on : Icons.flash_off,
                    color: _isTorchOn ? Colors.amber : Colors.white,
                    onPressed: _toggleTorch,
                  ),
                ],
              ),
            ),
          ),
        ),

        // BOTTOM SHUTTER & PHOTO SLOTS OVERLAY
        Positioned(
          left: 0,
          right: 0,
          bottom: 16,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Photo Slots / Fill-the-boxes preview strip
              _buildPhotoSlotsStrip(limit),
              const SizedBox(height: 16),

              // Big Native Shutter Button & Counter
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: canTakeMore && !_isTakingPhoto
                        ? _capturePhoto
                        : null,
                    child: Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: canTakeMore
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.35),
                          width: 4.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: _isTakingPhoto ? 54 : 64,
                          height: _isTakingPhoto ? 54 : 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: canTakeMore
                                ? theme.colorScheme.primary
                                : Colors.grey.shade600,
                          ),
                          child: _isTakingPhoto
                              ? const Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  ),
                                )
                              : const Icon(
                                  Icons.camera_alt,
                                  color: Colors.white,
                                  size: 32,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Visual photo slots: Cleaners immediately see how many photos are taken vs remaining
  Widget _buildPhotoSlotsStrip(int limit) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(limit, (index) {
          final isCaptured = index < _selectedPhotos.length;
          final isNextSlot = index == _selectedPhotos.length;

          if (isCaptured) {
            final file = _selectedPhotos[index];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  GestureDetector(
                    onTap: () => _previewLocalImage(file),
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white, width: 2),
                        image: DecorationImage(
                          image: kIsWeb
                              ? NetworkImage(file.path)
                              : ResizeImage(
                                  FileImage(File(file.path)),
                                  width: 120,
                                  height: 120,
                                ) as ImageProvider,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -5,
                    right: -5,
                    child: GestureDetector(
                      onTap: () => _removePhoto(index),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          // Empty slot placeholder
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isNextSlot ? const Color(0xFF4ADE80) : Colors.white24,
                  width: isNextSlot ? 1.8 : 1.2,
                ),
              ),
              child: Center(
                child: Icon(
                  Icons.camera_alt_outlined,
                  color: isNextSlot ? const Color(0xFF4ADE80) : Colors.white38,
                  size: 20,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  void _previewLocalImage(XFile file) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              constraints: const BoxConstraints(maxHeight: 520, maxWidth: 520),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    color: Colors.black87,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Photo Preview',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: InteractiveViewer(
                      child: kIsWeb
                          ? Image.network(file.path, fit: BoxFit.contain)
                          : Image.file(File(file.path), fit: BoxFit.contain),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
