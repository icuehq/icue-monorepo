part of 'package:facility_management/src/ui/basic_facility_task_detail_page.dart';

extension _DataPanel on _BasicFacilityTaskDetailPageState {
  /// Natural-Height Bottom Panel: Zero awkward blank space
  Widget _buildBottomDataPanel() {
    final startTime = _activeFacilityTask?.scheduledStartTime;
    final cleanerName = _activeFacilityTask?.assignedUser;
    final count = _selectedPhotos.length;
    final limit = _maxPhotos;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Row 1: Facility Title + Status Badge + Photo Counter
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_displayFacilityPath.isNotEmpty) ...[
                          Row(
                            children: [
                              Icon(
                                Icons.apartment_rounded,
                                size: 14,
                                color: Colors.grey.shade600,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  _displayFacilityPath,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade600,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                        ],
                        Text(
                          _facilityName ?? 'Cleaning Task',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          startTime != null
                              ? 'Shift: $startTime • ${cleanerName ?? 'Cleaner'}'
                              : 'Assigned: ${cleanerName ?? 'Cleaner'}',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Status Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color:
                          _activeFacilityTask?.taskStatus ==
                              FacilityTaskStatus.completed
                          ? const Color(0xFFDCFCE7)
                          : _activeFacilityTask?.taskStatus ==
                                FacilityTaskStatus.pending
                          ? const Color(0xFFFEF3C7)
                          : const Color(0xFFDBEAFE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _activeFacilityTask?.taskStatus ==
                              FacilityTaskStatus.completed
                          ? 'Completed'
                          : _activeFacilityTask?.taskStatus ==
                                FacilityTaskStatus.pending
                          ? 'Pending'
                          : 'In Progress',
                      style: TextStyle(
                        color:
                            _activeFacilityTask?.taskStatus ==
                                FacilityTaskStatus.completed
                            ? const Color(0xFF16A34A)
                            : _activeFacilityTask?.taskStatus ==
                                  FacilityTaskStatus.pending
                            ? const Color(0xFFD97706)
                            : const Color(0xFF1D4ED8),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Photo Count Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: count > 0
                          ? const Color(0xFFDCFCE7)
                          : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$count/$limit',
                      style: TextStyle(
                        color: count > 0
                            ? const Color(0xFF16A34A)
                            : Colors.grey.shade700,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),

              // Multi-task selector if more than 1 task available
              if (_availableTasks.length > 1) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 32,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: _availableTasks.map((t) {
                      final isSelected = t.id == _activeFacilityTask?.id;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            t.scheduleName ?? 'Task #${t.id}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          selected: isSelected,
                          onSelected: (_) => _selectTask(t),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Big Full-Width Submit Button
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: count > 0
                        ? const Color(0xFF16A34A)
                        : Colors.grey.shade400,
                    elevation: count > 0 ? 3 : 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.check_circle_rounded, size: 24),
                  label: Text(
                    _isSubmitting
                        ? 'Submitting...'
                        : (count > 0
                              ? 'Submit Cleaning ($count Photos)'
                              : 'Take Photo to Submit'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.3,
                    ),
                  ),
                  onPressed: _isSubmitting ? null : _submitCleaning,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
