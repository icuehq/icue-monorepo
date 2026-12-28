/// Debug-only make, model and price for "Fill sample", matched on the asset's
/// name so they suit the item being registered.
({String make, String model, String price}) sampleAssetFor(String name) {
  const known = {
    'laptop': (make: 'Dell', model: 'Latitude 3440', price: '48500'),
    'projector': (make: 'Epson', model: 'EB-X06', price: '32900'),
    'microscope': (make: 'Olympus', model: 'CX23', price: '27500'),
  };
  final lower = name.toLowerCase();
  for (final entry in known.entries) {
    if (lower.contains(entry.key)) return entry.value;
  }
  return (make: 'Sample make', model: 'Sample model', price: '1000');
}
