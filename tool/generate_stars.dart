import 'dart:convert';
import 'dart:io';

void main() async {
  final inputFile = File('hyg_v42.csv'); 
  final outputFile = File('stars.json');

  final lines = await inputFile.readAsLines();
  final List<Map<String, dynamic>> outputCatalog = [];

  // Remove all double quotes from the headers before splitting
  final headers = lines.first.replaceAll('"', '').split(',');
  final idIndex = headers.indexOf('id');
  final properIndex = headers.indexOf('proper'); 
  final hipIndex = headers.indexOf('hip');
  final hdIndex = headers.indexOf('hd');
  final raIndex = headers.indexOf('ra'); 
  final decIndex = headers.indexOf('dec');
  final magIndex = headers.indexOf('mag');

  for (var i = 1; i < lines.length; i++) {
    // Remove double quotes from the data rows
    final row = lines[i].replaceAll('"', '').split(',');
    
    // Safety check in case of a malformed empty line at the bottom of the CSV
    if (row.length <= magIndex) continue;

    // Skip empty magnitude data
    if (row[magIndex].isEmpty) continue;
    final mag = double.parse(row[magIndex]);

    // Only keep stars visible to the naked eye (Magnitude < 6.0)
    if (mag > 6.0) continue;

    // Skip the sun
    if (row[idIndex] == '0') continue;

    // Naming cascade
    final properName = row[properIndex];
    final hipName = row[hipIndex];
    final hdName = row[hdIndex];
    final idFallback = row[idIndex];

    String displayName = '';
    if (properName.isNotEmpty) {
      displayName = properName;
    } else if (hipName.isNotEmpty) {
      displayName = 'HIP $hipName';
    } else if (hdName.isNotEmpty) {
      displayName = 'HD $hdName';
    } else {
      displayName = 'Star $idFallback';
    }

    final slug = displayName.toLowerCase().replaceAll(' ', '-');

    // Convert HYG's RA (Hours) to app's RA (Degrees)
    final raHours = double.parse(row[raIndex]);
    final raDegrees = raHours * 15.0; 

    outputCatalog.add({
      "id": slug,
      "name": displayName,
      "type": "star",
      "rightAscension": double.parse(raDegrees.toStringAsFixed(3)),
      "declination": double.parse(double.parse(row[decIndex]).toStringAsFixed(3)),
      "magnitude": mag
    });
  }

  await outputFile.writeAsString(jsonEncode(outputCatalog));
  print('Successfully exported ${outputCatalog.length} stars to stars.json!');
}