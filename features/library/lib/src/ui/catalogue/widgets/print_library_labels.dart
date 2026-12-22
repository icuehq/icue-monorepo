import 'package:icue_firebase/icue_firebase.dart' show callableErrorMessage;
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_library/school_library.dart';
import 'package:school_library/src/ui/catalogue/widgets/copy_labels.dart';

/// The library whose stickers to print: the one filtered on or the only one, else the user's pick
/// (null when dismissed).
Future<SchoolLibrary?> pickLabelLibrary(BuildContext context) async {
  final libraryProvider = context.read<LibraryProvider>();
  final libraries = libraryProvider.libraries;
  if (libraries.isEmpty) {
    IcueToast.info(context, 'No libraries yet');
    return null;
  }
  final filtered = libraryProvider.bookLibraryId;
  if (filtered != null) return libraryProvider.library(filtered);
  if (libraries.length == 1) return libraries.single;
  SchoolLibrary? selected;
  return showDialog<SchoolLibrary>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (context, setDialogState) => IcueDialog(
        title: 'Print barcodes',
        icon: Icons.print_outlined,
        description: 'Choose a library. One sticker is printed for each available or issued copy in it.',
        content: RadioGroup<SchoolLibrary>(
          groupValue: selected,
          onChanged: (value) => setDialogState(() => selected = value),
          child: Column(
            children: [
              for (final schoolLibrary in libraries)
                RadioListTile<SchoolLibrary>(
                  value: schoolLibrary,
                  contentPadding: EdgeInsets.zero,
                  title: Text(schoolLibrary.name),
                  subtitle: (schoolLibrary.location ?? '').isEmpty
                      ? null
                      : Text(schoolLibrary.location!),
                ),
            ],
          ),
        ),
        secondaryAction: IcueDialogAction(
          label: 'Cancel',
          variant: IcueButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        primaryAction: IcueDialogAction(
          label: 'Print',
          icon: Icons.print_outlined,
          onPressed: selected == null
              ? null
              : () => Navigator.of(context).pop(selected),
        ),
      ),
    ),
  );
}

/// Prints a sticker for every available or issued copy in [schoolLibrary], whatever the other catalogue filters.
/// [onStep] gets what is happening while the stickers are prepared, then null when the print sheet opens.
Future<void> printLibraryLabels(
  BuildContext context,
  SchoolLibrary schoolLibrary, {
  required ValueChanged<String?> onStep,
}) async {
  onStep('Loading barcodes…');
  try {
    final labels = await context
        .read<LibraryProvider>()
        .service
        .libraryCopyLabels(schoolLibrary.id);
    if (labels.isEmpty) {
      if (context.mounted) {
        IcueToast.info(
          context,
          'No available or issued copies in ${schoolLibrary.name}',
        );
      }
      return;
    }
    final sheets = (labels.length / labelsPerSheet).ceil();
    final amount =
        '${labels.length} ${labels.length == 1 ? 'barcode' : 'barcodes'} on $sheets ${sheets == 1 ? 'page' : 'pages'}';
    onStep('Preparing $amount…');
    // Balancing pauses the work every few milliseconds so the app keeps painting; web has no isolates.
    final images = await labelTextImages(labels);
    final pdf = await copyLabelSheets(
      labels,
      images: images,
    ).save(enableEventLoopBalancing: true);
    if (!context.mounted) return;
    onStep(null);
    IcueToast.info(context, 'Printing $amount');
    await shareLabelPdf(pdf);
  } catch (error) {
    if (context.mounted) {
      IcueToast.error(context, callableErrorMessage(error));
    }
  } finally {
    onStep(null);
  }
}
