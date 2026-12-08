import 'dart:async';
import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:facility_management/src/models/cleaning_task_response.dart';
import 'package:facility_management/src/providers/facility_provider.dart';
import 'package:facility_management/src/ui/widgets/facility_dates.dart';
import 'package:facility_management/src/ui/widgets/facility_feedback.dart';
import 'package:facility_management/src/ui/widgets/fail_cleaning_task_dialog.dart';
import 'package:facility_management/src/ui/widgets/skip_cleaning_task_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

part 'package:facility_management/src/ui/widgets/task_detail/checklist_section.dart';
part 'package:facility_management/src/ui/widgets/task_detail/header_section.dart';
part 'package:facility_management/src/ui/widgets/task_detail/photo_dialogs.dart';
part 'package:facility_management/src/ui/widgets/task_detail/photos_section.dart';
part 'package:facility_management/src/ui/widgets/task_detail/status_banner.dart';
part 'package:facility_management/src/ui/widgets/task_detail/submission.dart';
part 'package:facility_management/src/ui/widgets/task_detail/timeline_section.dart';

class _ChecklistItemState {
  _ChecklistItemState({
    required this.itemId,
    required this.name,
    this.description = '',
    this.required = false,
    this.completed = false,
    this.remarks = '',
    this.status = '',
  });

  final String itemId;
  final String name;
  final String description;
  final bool required;
  bool completed;
  String remarks;
  String status;
}

class FacilityTaskDetailPage extends StatefulWidget {
  const FacilityTaskDetailPage({super.key, required this.taskId});

  final int taskId;

  @override
  State<FacilityTaskDetailPage> createState() => _FacilityTaskDetailPageState();
}

class _FacilityTaskDetailPageState extends State<FacilityTaskDetailPage> {
  /// `setState` for the sections kept in part files.
  void _update(VoidCallback change) => setState(change);

  final TextEditingController _overallRemarksController =
      TextEditingController();

  List<_ChecklistItemState> _checklist = [];
  final List<XFile> _beforePhotos = [];
  final List<XFile> _afterPhotos = [];
  Map<String, String> _remotePhotoUrls = {};
  bool _isSubmitting = false;
  bool _isDetailsExpanded = false;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _loadTaskDetails();
    });
  }

  @override
  void dispose() {
    _overallRemarksController.dispose();
    super.dispose();
  }

  Future<void> _loadTaskDetails() async {
    final prov = context.read<FacilityProvider>();
    await prov.getCleaningTaskDetails(widget.taskId);

    final task = prov.cleaningTaskDetails;
    if (task != null && mounted) {
      setState(() {
        if (task.checklistSnapshot.isNotEmpty) {
          _checklist = task.checklistSnapshot.map((s) {
            final matchingResult = task.checklistResults.firstWhere(
              (r) => r is Map && r['ItemId'] == s.itemId,
              orElse: () => null,
            );
            final statusStr = matchingResult != null && matchingResult is Map
                ? matchingResult['Status']?.toString().toLowerCase() ?? ''
                : '';
            final isDone =
                matchingResult != null &&
                matchingResult is Map &&
                (matchingResult['Completed'] == true ||
                    statusStr == 'pass' ||
                    statusStr == 'completed');
            final remarks = matchingResult != null && matchingResult is Map
                ? (matchingResult['Remarks']?.toString() ?? '')
                : '';

            return _ChecklistItemState(
              itemId: s.itemId ?? '',
              name: s.name ?? '',
              description: s.description ?? '',
              required: s.required ?? false,
              completed: isDone,
              remarks: remarks,
              status: statusStr,
            );
          }).toList();
        } else {
          _checklist = [];
        }

        final remarks =
            (task.completionRemarks != null &&
                task.completionRemarks!.isNotEmpty)
            ? task.completionRemarks!
            : (task.failureRemarks != null && task.failureRemarks!.isNotEmpty)
            ? task.failureRemarks!
            : (task.skipRemarks != null && task.skipRemarks!.isNotEmpty)
            ? task.skipRemarks!
            : '';
        if (remarks.isNotEmpty) {
          _overallRemarksController.text = remarks;
        }
      });

      // Extract and fetch remote document photos
      final docIds = <String>[];
      for (final p in task.beforePhotos) {
        if (p is Map && p['DocumentId'] != null) {
          docIds.add(p['DocumentId'].toString());
        } else if (p is String && p.isNotEmpty) {
          docIds.add(p);
        }
      }
      for (final p in task.afterPhotos) {
        if (p is Map && p['DocumentId'] != null) {
          docIds.add(p['DocumentId'].toString());
        } else if (p is String && p.isNotEmpty) {
          docIds.add(p);
        }
      }

      if (docIds.isNotEmpty) {
        unawaited(
          prov.getImagesByDocumentIds(docIds).then((urls) {
            if (mounted) {
              setState(() {
                _remotePhotoUrls = urls;
              });
            }
          }),
        );
      }
    }
  }

  Future<void> _pickPhoto({
    required bool isBefore,
    required ImageSource source,
  }) async {
    try {
      final photo = await ImagePicker().pickImage(
        source: source,
        imageQuality: 30,
      );
      if (photo != null && mounted) {
        setState(() {
          if (isBefore) {
            _beforePhotos.add(photo);
          } else {
            _afterPhotos.add(photo);
          }
        });
      }
    } catch (error, stack) {
      reportError(
        error,
        stack,
        'facility_management.facility_task_detail_page',
      );
      if (mounted) {
        IcueToast.error(context, 'Failed to capture photo.');
      }
    }
  }

  String? _formatDuration(DateTime? start, DateTime? end) {
    if (start == null || end == null) return null;
    final diff = end.difference(start);
    if (diff.isNegative) return null;

    final hours = diff.inHours;
    final minutes = diff.inMinutes % 60;
    final seconds = diff.inSeconds % 60;

    if (hours > 0) {
      return '$hours hr ${minutes > 0 ? '$minutes min' : ''}'.trim();
    } else if (minutes > 0) {
      return '$minutes min${seconds > 0 && minutes < 5 ? ' $seconds sec' : ''}';
    } else {
      return '$seconds sec';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prov = context.watch<FacilityProvider>();
    final task = prov.cleaningTaskDetails;

    if (prov.loading && task == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Task Details')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (task == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Task Details')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.assignment_late_outlined,
                size: 56,
                color: Colors.grey,
              ),
              const SizedBox(height: 12),
              const Text(
                'Task details not found',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Could not load cleaning task #${widget.taskId}',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: Size.zero),
                icon: const Icon(Icons.refresh),
                onPressed: _loadTaskDetails,
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final status = task.taskStatus;
    final isPending = status.isPending;
    final isInProgress = status.isInProgress;
    final isEditable = isInProgress; // Checkbox editing is only for inProgress

    final title = (task.scheduleName ?? '').isNotEmpty
        ? task.scheduleName
        : 'Cleaning Task #${task.id ?? widget.taskId}';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          title ?? '',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh details',
            onPressed: _loadTaskDetails,
          ),
        ],
      ),
      bottomNavigationBar: (isPending || isInProgress)
          ? _buildBottomActionBar(task, theme)
          : null,
      body: RefreshIndicator(
        onRefresh: () async => _loadTaskDetails(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Task Header & Status Card
              _buildHeaderCard(task, theme),

              const SizedBox(height: 14),

              // 2. Status-Specific Context Banner (Alert / Completed / Progress Summary)
              _buildStatusContextBanner(task, theme),

              const SizedBox(height: 14),

              // 3. Metadata & Task Information Card
              _buildTaskInfoCard(task, theme),

              const SizedBox(height: 14),

              // 4. Checklist Section
              _buildChecklistSection(task, isEditable, theme),

              const SizedBox(height: 14),

              // 5. Before Photos Section
              _buildPhotosSection(
                title: 'Before Cleaning Photos',
                icon: Icons.camera_front_outlined,
                remotePhotos: task.beforePhotos,
                localPhotos: _beforePhotos,
                isBefore: true,
                isEditable: isEditable,
                theme: theme,
              ),

              const SizedBox(height: 14),

              // 6. After Photos Section
              _buildPhotosSection(
                title: 'After Cleaning Photos',
                icon: Icons.camera_enhance_outlined,
                remotePhotos: task.afterPhotos,
                localPhotos: _afterPhotos,
                isBefore: false,
                isEditable: isEditable,
                theme: theme,
              ),

              const SizedBox(height: 14),

              // 7. Remarks Section
              _buildRemarksSection(task, isEditable, theme),

              const SizedBox(height: 14),

              // 8. Task Activity Timeline & Audit Trail
              _buildTimelineSection(task, theme),

              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimelineEvent {
  const _TimelineEvent({
    required this.title,
    required this.time,
    required this.actor,
    required this.icon,
    required this.color,
  });

  final String title;
  final String time;
  final String actor;
  final IconData icon;
  final Color color;
}
