import 'dart:typed_data';

import 'package:home_assignments/src/ui/widgets/attachment_action_button.dart';
import 'package:home_assignments/src/ui/widgets/modern_section_card.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

class AttachmentsSection extends StatelessWidget {
  const AttachmentsSection({
    super.key,
    required this.theme,
    required this.attachmentsFieldKey,
    required this.attachedFiles,
    required this.takePhoto,
    required this.pickImageFromGallery,
    required this.pickFiles,
    required this.removeAttachment,
  });

  final ThemeData theme;
  final GlobalKey<FormFieldState<List<IcuePickedFile>>> attachmentsFieldKey;
  final List<IcuePickedFile> attachedFiles;
  final Future<void> Function() takePhoto;
  final Future<void> Function() pickImageFromGallery;
  final Future<void> Function() pickFiles;
  final void Function(int) removeAttachment;

  @override
  Widget build(BuildContext context) {
    return ModernSectionCard(
      icon: Icons.attach_file_rounded,
      title: 'Attachments',
      theme: theme,
      child: FormField<List<IcuePickedFile>>(
        key: attachmentsFieldKey,
        initialValue: attachedFiles,
        validator: (files) {
          if (attachedFiles.isEmpty) {
            return 'Please upload at least one file';
          }
          return null;
        },
        builder: (fieldState) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Quick Action Picker Buttons
              Row(
                children: [
                  AttachmentActionButton(
                    icon: Icons.camera_alt_outlined,
                    label: 'Camera',
                    onTap: takePhoto,
                    theme: theme,
                  ),
                  const SizedBox(width: 8),
                  AttachmentActionButton(
                    icon: Icons.photo_library_outlined,
                    label: 'Gallery',
                    onTap: pickImageFromGallery,
                    theme: theme,
                  ),
                  const SizedBox(width: 8),
                  AttachmentActionButton(
                    icon: Icons.upload_file_outlined,
                    label: 'PDF / Files',
                    onTap: pickFiles,
                    theme: theme,
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Empty hint or Attached Files list
              if (attachedFiles.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: fieldState.hasError
                        ? const Color(0xFFFEF2F2)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: fieldState.hasError
                          ? const Color(0xFFEF4444)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        fieldState.hasError
                            ? Icons.error_outline_rounded
                            : Icons.info_outline_rounded,
                        size: 16,
                        color: fieldState.hasError
                            ? const Color(0xFFDC2626)
                            : const Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          fieldState.hasError
                              ? (fieldState.errorText ??
                                    'Please upload at least one file')
                              : 'Upload worksheets, photos, or PDF documents (Mandatory)',
                          style: TextStyle(
                            fontSize: 12,
                            color: fieldState.hasError
                                ? const Color(0xFFDC2626)
                                : const Color(0xFF64748B),
                            fontWeight: fieldState.hasError
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Attached Files (${attachedFiles.length})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: attachedFiles.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final file = attachedFiles[index];
                    final isPdf = file.isPdf;
                    final sizeKb = (file.bytes.length / 1024).toStringAsFixed(
                      1,
                    );

                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          // Thumbnail / Icon
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: isPdf
                                  ? const Color(0xFFFEE2E2)
                                  : theme.primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: !isPdf
                                ? Image.memory(
                                    Uint8List.fromList(file.bytes),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Icon(
                                      Icons.image_outlined,
                                      size: 20,
                                      color: theme.primaryColor,
                                    ),
                                  )
                                : Icon(
                                    isPdf
                                        ? Icons.picture_as_pdf_rounded
                                        : Icons.image_rounded,
                                    size: 20,
                                    color: isPdf
                                        ? const Color(0xFFDC2626)
                                        : theme.primaryColor,
                                  ),
                          ),
                          const SizedBox(width: 10),

                          // Name & Size
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  file.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1E293B),
                                  ),
                                ),
                                Text(
                                  '$sizeKb KB',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Remove Button
                          IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: Color(0xFF94A3B8),
                            ),
                            splashRadius: 18,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => removeAttachment(index),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
