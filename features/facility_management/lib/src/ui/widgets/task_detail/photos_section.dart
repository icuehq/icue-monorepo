part of 'package:facility_management/src/ui/facility_task_detail_page.dart';

extension _PhotosSection on _FacilityTaskDetailPageState {
  // ---------------------------------------------------------
  // 5 & 6. Photos Section (Before & After)
  // ---------------------------------------------------------
  Widget _buildPhotosSection({
    required String title,
    required IconData icon,
    required List<dynamic> remotePhotos,
    required List<XFile> localPhotos,
    required bool isBefore,
    required bool isEditable,
    required ThemeData theme,
  }) {
    final totalPhotos = remotePhotos.length + localPhotos.length;

    return Material(
      color: theme.colorScheme.surface,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.04),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary, size: 22),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: totalPhotos > 0
                        ? theme.colorScheme.primary.withValues(alpha: 0.1)
                        : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$totalPhotos',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: totalPhotos > 0
                          ? theme.colorScheme.primary
                          : Colors.grey.shade700,
                    ),
                  ),
                ),
                const Spacer(),
                if (isEditable)
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.add_a_photo_outlined, size: 15),
                    label: const Text('Add', style: TextStyle(fontSize: 12)),
                    onPressed: () => _showPhotoSourceSheet(isBefore: isBefore),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (totalPhotos == 0)
              if (isEditable)
                InkWell(
                  onTap: () => _showPhotoSourceSheet(isBefore: isBefore),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 32,
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.6,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tap to capture / attach photo',
                          style: TextStyle(
                            color: theme.colorScheme.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Center(
                    child: Text(
                      'No photos attached for this section',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                )
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  // Remote photos from API
                  ...remotePhotos.map((photo) {
                    final docId = photo is Map
                        ? photo['DocumentId']?.toString()
                        : photo.toString();
                    final imageUrl = docId != null
                        ? _remotePhotoUrls[docId]
                        : null;

                    return InkWell(
                      onTap: imageUrl != null && imageUrl.isNotEmpty
                          ? () => _previewNetworkImage(
                              url: imageUrl,
                              title: title,
                            )
                          : null,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 95,
                        height: 95,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: imageUrl != null && imageUrl.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: imageUrl,
                                fit: BoxFit.cover,
                                placeholder: (_, _) => const Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                                errorWidget: (_, _, _) => const Center(
                                  child: Icon(
                                    Icons.broken_image,
                                    color: Colors.grey,
                                    size: 24,
                                  ),
                                ),
                              )
                            : const Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                      ),
                    );
                  }),

                  // Local newly captured photos
                  ...localPhotos.map((file) {
                    return Stack(
                      children: [
                        InkWell(
                          onTap: () =>
                              _previewLocalImage(file: file, title: title),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 95,
                            height: 95,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: kIsWeb
                                ? Image.network(file.path, fit: BoxFit.cover)
                                : Image.file(
                                    File(file.path),
                                    fit: BoxFit.cover,
                                  ),
                          ),
                        ),
                        if (isEditable)
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () {
                                _update(() {
                                  localPhotos.remove(file);
                                });
                              },
                              child: Container(
                                decoration: const BoxDecoration(
                                  color: Colors.black87,
                                  shape: BoxShape.circle,
                                ),
                                padding: const EdgeInsets.all(4),
                                child: const Icon(
                                  Icons.close,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  }),
                ],
              ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // 7. Remarks Section
  // ---------------------------------------------------------
  Widget _buildRemarksSection(
    CleaningTask task,
    bool isEditable,
    ThemeData theme,
  ) {
    return Material(
      color: theme.colorScheme.surface,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.04),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.notes_rounded, size: 22),
                SizedBox(width: 8),
                Text(
                  'Task Remarks / Notes',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (isEditable)
              TextFormField(
                controller: _overallRemarksController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Enter any general remarks or cleaning notes...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: theme.colorScheme.surface,
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Text(
                  _overallRemarksController.text.trim().isNotEmpty
                      ? _overallRemarksController.text.trim()
                      : 'No remarks recorded for this task.',
                  style: TextStyle(
                    fontSize: 13,
                    color: _overallRemarksController.text.trim().isNotEmpty
                        ? Colors.black87
                        : Colors.grey.shade600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
