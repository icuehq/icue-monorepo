import 'package:flutter/services.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_library/school_library.dart';
import 'package:school_library/src/ui/catalogue/widgets/last_copy_number.dart';

/// The code fields of `LibraryWrites.addCopies` for what [NewCopiesSection] collected: the scanned
/// barcodes, else the accession numbers when every copy has one (they become the barcodes), else none
/// (the system issues them).
Map<String, Object?> newCopyCodes({
  required bool generate,
  required List<String> barcodes,
  required List<String> accessionNumbers,
}) {
  final accessions = [for (final code in accessionNumbers) code.trim()];
  return {
    if (!generate)
      'barcodes': [for (final code in barcodes) code.trim()]
    else if (accessions.isNotEmpty &&
        accessions.every((code) => code.isNotEmpty))
      'barcodes': accessions,
    if (accessions.any((code) => code.isNotEmpty))
      'accessionNumbers': accessions,
  };
}

/// Fields for new copies of a title: how many, in which library, and their barcodes and accession numbers.
class NewCopiesSection extends StatefulWidget {
  const NewCopiesSection({
    required this.copies,
    required this.barcodes,
    required this.accessionNumbers,
    this.fieldError,
    required this.libraries,
    this.showLibrary = true,
    required this.libraryId,
    required this.onLibraryChanged,
    required this.generate,
    required this.onGenerateChanged,
    this.allowNone = true,
    super.key,
  });

  final TextEditingController copies;

  /// One controller per copy, grown and shrunk here; the owner disposes them.
  final List<TextEditingController> barcodes;

  /// Optional, one controller per copy like [barcodes].
  final List<TextEditingController> accessionNumbers;
  final List<SchoolLibrary> libraries;

  /// A save failure about one input (`copies`, `barcode-N`, `accession-N`), marked on that field.
  final ({String field, String message})? fieldError;

  /// False when the form already asks for the library elsewhere.
  final bool showLibrary;
  final String? libraryId;
  final ValueChanged<String?> onLibraryChanged;

  /// One number per copy (automatic or typed); off, the barcode differs from the accession number.
  final bool generate;
  final ValueChanged<bool> onGenerateChanged;

  /// Whether 0 copies is valid (a new title may have none yet).
  final bool allowNone;

  @override
  State<NewCopiesSection> createState() => _NewCopiesSectionState();
}

class _NewCopiesSectionState extends State<NewCopiesSection> {
  /// Barcodes already found in the library, so they show as invalid right after the scan.
  final _taken = <String>{};

  /// With one number per copy: typed or scanned here, else the system gives it.
  bool _typing = false;

  _Numbering get _numbering => !widget.generate
      ? _Numbering.separate
      : _typing
      ? _Numbering.typed
      : _Numbering.automatic;

  void _choose(_Numbering numbering) {
    // Hidden fields must not be saved.
    if (numbering == _Numbering.automatic) {
      for (final controller in [
        ...widget.barcodes,
        ...widget.accessionNumbers,
      ]) {
        controller.clear();
      }
    }
    setState(() => _typing = numbering == _Numbering.typed);
    widget.onGenerateChanged(numbering != _Numbering.separate);
  }

  Future<void> _checkTaken(String value) async {
    final code = value.trim();
    if (code.isEmpty || _taken.contains(code)) return;
    final copy = await context.read<LibraryProvider>().service.findCopy(code);
    if (copy != null && mounted) setState(() => _taken.add(code));
  }

  @override
  void initState() {
    super.initState();
    widget.copies.addListener(_sync);
    _sync();
  }

  @override
  void dispose() {
    widget.copies.removeListener(_sync);
    super.dispose();
  }

  void _sync() {
    final count = (int.tryParse(widget.copies.text.trim()) ?? 0).clamp(0, 100);
    if (count == widget.barcodes.length) return;
    final removed = <TextEditingController>[];
    for (final controllers in [widget.barcodes, widget.accessionNumbers]) {
      while (controllers.length > count) {
        removed.add(controllers.removeLast());
      }
      while (controllers.length < count) {
        controllers.add(TextEditingController());
      }
    }
    // Fields still use the removed controllers until the next frame builds.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final controller in removed) {
        controller.dispose();
      }
      if (mounted) setState(() {});
    });
  }

  String? _errorOf(String field) =>
      widget.fieldError?.field == field ? widget.fieldError!.message : null;

  String? _unique(String? value, int index) {
    final code = value?.trim().toLowerCase() ?? '';
    if (code.isEmpty) return 'Scan or enter the barcode';
    if (RegExp(r'^lb\d{6,}$').hasMatch(code)) {
      return 'LB barcodes are issued by the system';
    }
    if (_taken.contains(value!.trim())) return 'This barcode already exists';
    final repeated = [
      for (final (other, controller) in widget.barcodes.indexed)
        if (other != index && controller.text.trim().toLowerCase() == code)
          other,
    ];
    return repeated.isEmpty ? null : 'Same as copy ${repeated.first + 1}';
  }

  /// Required when it is the copy's only number; beside a separate barcode it is optional. No two
  /// copies share one.
  String? _accessionError(String? value, int index) {
    final code = value?.trim() ?? '';
    if (code.isEmpty) {
      return widget.generate ? 'Scan or enter the number' : null;
    }
    if (code.length > 64) {
      return 'Use up to 64 characters';
    }
    if (widget.generate &&
        RegExp(r'^lb\d{6,}$', caseSensitive: false).hasMatch(code)) {
      return 'LB numbers are issued by the system';
    }
    if (widget.generate && _taken.contains(code)) {
      return 'This number is already a barcode';
    }
    final repeated = [
      for (final (other, controller) in widget.accessionNumbers.indexed)
        if (other != index &&
            controller.text.trim().toLowerCase() == code.toLowerCase())
          other,
    ];
    return repeated.isEmpty ? null : 'Same as copy ${repeated.first + 1}';
  }

  Widget _barcodeField(int index) {
    final controller = widget.barcodes[index];
    return IcueTextField(
      key: ObjectKey(controller),
      controller: controller,
      textInputAction: TextInputAction.next,
      validator: (value) => _unique(value, index),
      errorText: _errorOf('barcode-$index'),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      onFieldSubmitted: _checkTaken,
      label: 'Copy ${index + 1} barcode *',
      icon: Icons.qr_code_scanner_rounded,
    );
  }

  Widget _accessionField(int index) {
    final controller = widget.accessionNumbers[index];
    final single = widget.generate;
    return IcueTextField(
      key: ObjectKey(controller),
      controller: controller,
      label: single
          ? 'Copy ${index + 1} number *'
          : 'Copy ${index + 1} accession number',
      icon: single ? Icons.qr_code_scanner_rounded : null,
      hintText: single ? 'Scan or type' : 'Optional',
      textInputAction: index < widget.barcodes.length - 1
          ? TextInputAction.next
          : TextInputAction.done,
      onFieldSubmitted: single ? _checkTaken : null,
      validator: (value) => _accessionError(value, index),
      errorText:
          _errorOf('accession-$index') ??
          (single ? _errorOf('barcode-$index') : null),
    );
  }

  Widget _row(BuildContext context, List<Widget> fields) => context.isWide
      ? Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, field) in fields.indexed) ...[
              if (index > 0) const SizedBox(width: 14),
              Expanded(child: field),
            ],
          ],
        )
      : Column(
          children: [
            for (final (index, field) in fields.indexed) ...[
              if (index > 0) const SizedBox(height: 14),
              field,
            ],
          ],
        );

  @override
  Widget build(BuildContext context) {
    final copies = widget.copies;
    final libraries = widget.libraries;
    return IcueFormSectionCard(
      title: 'Copies',
      icon: Icons.copy_rounded,
      children: [
        _row(context, [
          IcueTextField(
            controller: copies,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (value) {
              final number = int.tryParse(value?.trim() ?? '');
              final minimum = widget.allowNone ? 0 : 1;
              return number == null || number < minimum || number > 100
                  ? 'Enter $minimum to 100 copies'
                  : null;
            },
            label: 'Number of copies *',
            errorText: _errorOf('copies'),
            hintText: 'e.g. 1',
            icon: Icons.copy_rounded,
            helperText: widget.allowNone ? '0 adds the title only' : null,
          ),
          // With a single library it is preselected by the form and needs no choice.
          if (widget.showLibrary && libraries.length != 1)
            IcueDropdown<String>(
              value: widget.libraryId,
              items: [
                for (final library in libraries)
                  DropdownMenuItem(
                    value: library.id,
                    child: Text(library.name),
                  ),
              ],
              onChanged: widget.onLibraryChanged,
              validator: (value) =>
                  value == null && (int.tryParse(copies.text.trim()) ?? 0) > 0
                  ? 'Select a library'
                  : null,
              icon: Icons.local_library_outlined,
              label: 'Library',
              helperText: libraries.isEmpty ? 'No active library found' : null,
            ),
        ]),
        if (widget.barcodes.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final numbering in _Numbering.values)
                ChoiceChip(
                  label: Text(numbering.label),
                  selected: numbering == _numbering,
                  onSelected: (_) => _choose(numbering),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_numbering == _Numbering.automatic)
            LastCopyNumber(newCopies: widget.barcodes.length),
          // Own focus group: otherwise "next" follows screen position and jumps
          // to the neighbouring column (e.g. Pages) on wide layouts.
          if (_numbering != _Numbering.automatic)
            FocusTraversalGroup(
              policy: ReadingOrderTraversalPolicy(),
              child: Column(
                children: [
                  for (var index = 0; index < widget.barcodes.length; index++)
                    Padding(
                      padding: EdgeInsets.only(top: index == 0 ? 0 : 14),
                      // A copy's barcode and accession number sit side by side.
                      child: _row(context, [
                        if (!widget.generate) _barcodeField(index),
                        _accessionField(index),
                      ]),
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

enum _Numbering {
  automatic('Number automatically'),
  typed('Scan or type the number'),
  separate('Barcode differs from accession no.');

  const _Numbering(this.label);

  final String label;
}
