import 'package:inventory/src/models/inventory_masters.dart';

/// Debug-only items for "Fill sample", each under a default category and unit
/// (`master_defaults.dart`).
class SampleItem {
  const SampleItem({
    required this.name,
    required this.description,
    required this.category,
    required this.unit,
    required this.reorder,
    required this.price,
    this.tracking = Tracking.quantity,
  });

  final String name;
  final String description;
  final String category;
  final String unit;
  final int reorder;
  final int price;
  final Tracking tracking;
}

const sampleItems = [
  SampleItem(
    name: 'A4 Copier Paper (500 sheets)',
    description: '75 GSM white copier paper ream.',
    category: 'Stationery',
    unit: 'Packet',
    reorder: 20,
    price: 260,
  ),
  SampleItem(
    name: 'Blue Ball Pen',
    description: '0.7 mm ball point pen.',
    category: 'Stationery',
    unit: 'Piece',
    reorder: 100,
    price: 8,
  ),
  SampleItem(
    name: 'Whiteboard Marker Box',
    description: 'Box of assorted colour markers.',
    category: 'Classroom supplies',
    unit: 'Box',
    reorder: 10,
    price: 240,
  ),
  SampleItem(
    name: 'Student Desk',
    description: 'Single seat wooden desk.',
    category: 'Furniture',
    unit: 'Piece',
    reorder: 5,
    price: 2800,
  ),
  SampleItem(
    name: 'Dell Latitude Laptop',
    description: 'Teacher laptop, tracked per unit.',
    category: 'IT equipment',
    unit: 'Piece',
    reorder: 0,
    price: 48500,
    tracking: Tracking.asset,
  ),
  SampleItem(
    name: 'Compound Microscope',
    description: 'Lab microscope, tracked per unit.',
    category: 'Laboratory equipment',
    unit: 'Piece',
    reorder: 0,
    price: 27500,
    tracking: Tracking.asset,
  ),
  SampleItem(
    name: 'Basketball (Size 7)',
    description: 'Rubber outdoor basketball.',
    category: 'Sports equipment',
    unit: 'Piece',
    reorder: 5,
    price: 900,
  ),
  SampleItem(
    name: 'Sugar',
    description: 'Refined sugar for the school kitchen.',
    category: 'Kitchen supplies',
    unit: 'Kilogram',
    reorder: 25,
    price: 45,
  ),
  SampleItem(
    name: 'Adhesive Bandages',
    description: 'Sterile first aid bandage strips.',
    category: 'Medical supplies',
    unit: 'Box',
    reorder: 10,
    price: 120,
  ),
  SampleItem(
    name: 'School Uniform Set',
    description: 'Shirt and trousers or skirt.',
    category: 'Uniforms',
    unit: 'Set',
    reorder: 30,
    price: 850,
  ),
  SampleItem(
    name: 'Mathematics Textbook',
    description: 'Class textbook issued to students.',
    category: 'Books for distribution',
    unit: 'Piece',
    reorder: 40,
    price: 180,
  ),
  SampleItem(
    name: 'Floor Cleaner',
    description: 'Disinfectant floor cleaning liquid.',
    category: 'Cleaning materials',
    unit: 'Litre',
    reorder: 20,
    price: 70,
  ),
  SampleItem(
    name: 'Bus Wiper Blades',
    description: 'Front wiper blades for school buses.',
    category: 'Transport spare parts',
    unit: 'Pair',
    reorder: 4,
    price: 450,
  ),
  SampleItem(
    name: 'Electrical Wire 1.5 sq mm',
    description: 'Copper wire for classroom wiring.',
    category: 'Electrical supplies',
    unit: 'Metre',
    reorder: 100,
    price: 22,
  ),
  SampleItem(
    name: 'Wall Paint',
    description: 'Interior emulsion paint.',
    category: 'Maintenance materials',
    unit: 'Litre',
    reorder: 20,
    price: 320,
  ),
];

/// The first sample from [start] that is not in [items] and whose category and
/// unit both exist in one of [storeIds] (tried in order). Never substitutes
/// another category or unit, so the filled form always makes sense.
({
  int index,
  SampleItem sample,
  String storeId,
  String categoryId,
  String unit,
})?
nextSampleItem({
  required int start,
  required List<String> storeIds,
  required List<InventoryCategory> categories,
  required List<InventoryUnit> units,
  required List<InventoryItem> items,
}) {
  bool same(String a, String b) => a.trim().toLowerCase() == b.toLowerCase();
  for (var offset = 0; offset < sampleItems.length; offset++) {
    final index = (start + offset) % sampleItems.length;
    final sample = sampleItems[index];
    if (items.any((item) => same(item.name, sample.name))) continue;
    for (final storeId in storeIds) {
      final category = categories
          .where(
            (category) =>
                category.storeId == storeId &&
                category.parentId == null &&
                category.active &&
                same(category.name, sample.category),
          )
          .firstOrNull;
      final unit = units
          .where(
            (unit) => unit.storeId == storeId && same(unit.name, sample.unit),
          )
          .firstOrNull;
      if (category == null || unit == null) continue;
      return (
        index: index,
        sample: sample,
        storeId: storeId,
        categoryId: category.id,
        unit: unit.name,
      );
    }
  }
  return null;
}
