import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:collection/collection.dart';
import 'package:file_picker/file_picker.dart';
import 'package:home_assignments/src/providers/home_assignment_provider.dart';
import 'package:home_assignments/src/ui/widgets/attachments_section.dart';
import 'package:home_assignments/src/ui/widgets/class_selection_option.dart';
import 'package:home_assignments/src/ui/widgets/class_subject_section.dart';
import 'package:home_assignments/src/ui/widgets/modern_section_card.dart';
import 'package:home_assignments/src/ui/widgets/submit_homework_bar.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class CreateHomeAssignmentPage extends StatefulWidget {
  const CreateHomeAssignmentPage({
    super.key,
    this.initialClassId,
    this.initialSection,
  });

  final int? initialClassId;
  final String? initialSection;

  @override
  State<CreateHomeAssignmentPage> createState() =>
      _CreateHomeAssignmentPageState();
}

class _CreateHomeAssignmentPageState extends State<CreateHomeAssignmentPage> {
  final _formKey = GlobalKey<FormState>();
  final _attachmentsFieldKey =
      GlobalKey<FormFieldState<List<IcuePickedFile>>>();
  final _workController = TextEditingController();
  final _subjectCustomController = TextEditingController();

  int? _selectedClassId;
  String? _selectedStandard;
  String? _selectedSection;
  int? _selectedSubjectId;
  String? _selectedSubjectName;
  DateTime _submissionDate = DateTime.now().add(const Duration(days: 1));

  final List<IcuePickedFile> _attachedFiles = [];
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _initClassesAndDefaults();
  }

  @override
  void dispose() {
    _workController.dispose();
    _subjectCustomController.dispose();
    super.dispose();
  }

  void _initClassesAndDefaults() {
    final availableClasses = _getAvailableClasses();
    if (availableClasses.isNotEmpty) {
      if (widget.initialClassId != null) {
        final matched = availableClasses.firstWhereOrNull(
          (c) => c.classId == widget.initialClassId,
        );
        if (matched != null) {
          _selectedClassId = matched.classId;
          _selectedStandard = matched.standard;
          if (widget.initialSection != null &&
              matched.sections.contains(widget.initialSection)) {
            _selectedSection = widget.initialSection;
          } else if (matched.sections.isNotEmpty) {
            _selectedSection = matched.sections.first;
          }
        }
      }

      if (_selectedClassId == null) {
        final first = availableClasses.first;
        _selectedClassId = first.classId;
        _selectedStandard = first.standard;
        if (first.sections.isNotEmpty) {
          _selectedSection = first.sections.first;
        }
      }
    }

    _updateSubjectsForCurrentSelection();
  }

  List<ClassSelectionOption> _getAvailableClasses() {
    final user = context.read<AuthProvider>().user;
    final authProvider = context.read<AuthProvider>();

    final Map<int, ClassSelectionOption> map = {};

    // 1. Check user.classes
    if (user?.classes is List && (user!.classes as List).isNotEmpty) {
      for (final c in user.classes as List) {
        if (c is UserClass && c.classId != 0) {
          if (!map.containsKey(c.classId)) {
            map[c.classId] = ClassSelectionOption(
              classId: c.classId,
              standard: c.standard,
              sections: List<String>.from(c.sections),
              subjectInfo: List<SubjectInfo>.from(c.subjectInfo),
            );
          } else {
            final existing = map[c.classId]!;
            for (final sec in c.sections) {
              if (!existing.sections.contains(sec)) {
                existing.sections.add(sec);
              }
            }
          }
        }
      }
    }

    // 2. Check authProvider.assignedEntityClasses
    if (map.isEmpty && authProvider.assignedEntityClasses.isNotEmpty) {
      for (final c in authProvider.assignedEntityClasses) {
        if (c.classId != 0) {
          map[c.classId] = ClassSelectionOption(
            classId: c.classId,
            standard: c.standard,
            sections: List<String>.from(c.sections),
          );
        }
      }
    }

    return map.values.toList();
  }

  List<Subject> _getAvailableSubjects() {
    if (_selectedClassId == null) return [];
    final classes = _getAvailableClasses();
    final selected = classes.firstWhereOrNull(
      (c) => c.classId == _selectedClassId,
    );
    if (selected == null || selected.subjectInfo == null) return [];

    final subjectsMap = <int, Subject>{};
    for (final info in selected.subjectInfo!) {
      if (_selectedSection == null || info.section == _selectedSection) {
        for (final s in info.subjects) {
          subjectsMap[s.subjectId] = s;
        }
      }
    }

    return subjectsMap.values.toList();
  }

  void _updateSubjectsForCurrentSelection() {
    final subjects = _getAvailableSubjects();
    if (subjects.isNotEmpty) {
      if (_selectedSubjectId == null ||
          !subjects.any((s) => s.subjectId == _selectedSubjectId)) {
        _selectedSubjectId = subjects.first.subjectId;
        _selectedSubjectName = subjects.first.subject;
      }
    } else {
      _selectedSubjectId = null;
      _selectedSubjectName = null;
    }
  }

  Future<void> _pickFiles() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
      );
      final picked = [
        for (final f in result)
          IcuePickedFile(name: f.name, bytes: await f.readAsBytes()),
      ];

      if (picked.isNotEmpty && mounted) {
        setState(() {
          for (final f in picked) {
            final alreadyExists = _attachedFiles.any((e) => e.name == f.name);
            if (!alreadyExists) {
              _attachedFiles.add(f);
            }
          }
        });
        _attachmentsFieldKey.currentState?.didChange(_attachedFiles);
        _attachmentsFieldKey.currentState?.validate();
      }
    } catch (e, stack) {
      reportError(e, stack, 'CreateHomeAssignmentPage: picking files');
    }
  }

  Future<void> _pickImageFromGallery() async {
    try {
      final photo = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
      );
      if (photo != null) {
        final bytes = await photo.readAsBytes();
        final platformFile = IcuePickedFile(name: photo.name, bytes: bytes);
        setState(() {
          final alreadyExists = _attachedFiles.any((e) => e.name == photo.name);
          if (!alreadyExists) {
            _attachedFiles.add(platformFile);
          }
        });
        _attachmentsFieldKey.currentState?.didChange(_attachedFiles);
        _attachmentsFieldKey.currentState?.validate();
      }
    } catch (e, stack) {
      reportError(e, stack, 'CreateHomeAssignmentPage: picking gallery image');
    }
  }

  Future<void> _takePhoto() async {
    try {
      final photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 75,
      );
      if (photo != null) {
        final bytes = await photo.readAsBytes();
        final platformFile = IcuePickedFile(name: photo.name, bytes: bytes);
        setState(() {
          _attachedFiles.add(platformFile);
        });
        _attachmentsFieldKey.currentState?.didChange(_attachedFiles);
        _attachmentsFieldKey.currentState?.validate();
      }
    } catch (e, stack) {
      reportError(e, stack, 'CreateHomeAssignmentPage: taking photo');
    }
  }

  void _removeAttachment(int index) {
    setState(() => _attachedFiles.removeAt(index));
    _attachmentsFieldKey.currentState?.didChange(_attachedFiles);
    _attachmentsFieldKey.currentState?.validate();
  }

  Future<void> _selectSubmissionDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _submissionDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _submissionDate = picked);
    }
  }

  Future<void> _submitHomework() async {
    final formValid = _formKey.currentState!.validate();
    if (!formValid) {
      if (_attachedFiles.isEmpty) {
        IcueToast.error(context, 'Please upload at least one file');
      }
      return;
    }

    if (_selectedClassId == null || _selectedSection == null) {
      IcueToast.error(context, 'Please select Class and Section');
      return;
    }

    final subjects = _getAvailableSubjects();
    int subjectId = _selectedSubjectId ?? 1;
    String subjectName = _selectedSubjectName ?? '';

    if (subjects.isEmpty) {
      subjectName = _subjectCustomController.text.trim();
      if (subjectName.isEmpty) {
        IcueToast.error(context, 'Please specify Subject');
        return;
      }
      subjectId = 1;
    }

    if (_attachedFiles.isEmpty) {
      IcueToast.error(context, 'Please upload at least one file');
      return;
    }

    final provider = context.read<HomeAssignmentProvider>();
    final success = await provider.createHomeWork(
      context: context,
      classId: _selectedClassId!,
      section: _selectedSection!,
      standard: _selectedStandard ?? '',
      subjectId: subjectId,
      subject: subjectName,
      submissionDate: _submissionDate,
      work: _workController.text.trim(),
      files: _attachedFiles,
    );

    if (success && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final availableClasses = _getAvailableClasses();
    final selectedClassObj = availableClasses.firstWhereOrNull(
      (c) => c.classId == _selectedClassId,
    );
    final availableSections = selectedClassObj?.sections ?? [];
    final availableSubjects = _getAvailableSubjects();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(title: const Text('Create Home Assignment')),
      bottomNavigationBar: SubmitHomeworkBar(
        theme: theme,
        submitHomework: _submitHomework,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Card 1: Target & Schedule
              ClassSubjectSection(
                theme: theme,
                selectedClassId: _selectedClassId,
                buildInputDecoration: _buildInputDecoration,
                availableClasses: availableClasses,
                selectedSection: _selectedSection,
                availableSections: availableSections,
                availableSubjects: availableSubjects,
                selectedSubjectId: _selectedSubjectId,
                subjectCustomController: _subjectCustomController,
                selectSubmissionDate: _selectSubmissionDate,
                submissionDate: _submissionDate,
                onClassChanged: (val) {
                  if (val != null && val != _selectedClassId) {
                    setState(() {
                      _selectedClassId = val;
                      final match = availableClasses.firstWhereOrNull(
                        (c) => c.classId == val,
                      );
                      _selectedStandard = match?.standard;
                      _selectedSection = match?.sections.firstOrNull;
                      _updateSubjectsForCurrentSelection();
                    });
                  }
                },
                onSectionChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _selectedSection = val;
                      _updateSubjectsForCurrentSelection();
                    });
                  }
                },
                onSubjectChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _selectedSubjectId = val;
                      final match = availableSubjects.firstWhereOrNull(
                        (s) => s.subjectId == val,
                      );
                      _selectedSubjectName = match?.subject;
                    });
                  }
                },
              ),

              const SizedBox(height: 16),

              // Card 2: Homework Content
              ModernSectionCard(
                icon: Icons.edit_note_rounded,
                title: 'Homework Content',
                theme: theme,
                child: TextFormField(
                  controller: _workController,
                  minLines: 3,
                  maxLines: 6,
                  decoration: InputDecoration(
                    hintText: 'Write assignment instructions, textbook page numbers, exercise questions, or reference material...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF94A3B8),
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: theme.primaryColor,
                        width: 1.5,
                      ),
                    ),
                    contentPadding: const EdgeInsets.all(14),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Please enter homework instructions';
                    }
                    return null;
                  },
                ),
              ),

              const SizedBox(height: 16),

              // Card 3: Attachments
              AttachmentsSection(
                theme: theme,
                attachmentsFieldKey: _attachmentsFieldKey,
                attachedFiles: _attachedFiles,
                takePhoto: _takePhoto,
                pickImageFromGallery: _pickImageFromGallery,
                pickFiles: _pickFiles,
                removeAttachment: _removeAttachment,
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _buildInputDecoration({
    required String labelText,
    required IconData prefixIcon,
    required ThemeData theme,
  }) {
    return InputDecoration(
      labelText: labelText,
      labelStyle: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
      prefixIcon: Icon(prefixIcon, size: 18, color: theme.primaryColor),
      prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: theme.primaryColor, width: 1.5),
      ),
    );
  }
}
