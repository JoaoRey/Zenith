import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;

void main() async {
  final cwd = Directory.current;
  Directory rootDir = cwd;
  final assetsDir = Directory(p.join(cwd.path, 'assets'));
  final toolDir = Directory(p.join(cwd.path, 'tool'));
  if (!await assetsDir.exists() && await Directory(p.join(cwd.path, '..', 'assets')).exists()) {
    rootDir = Directory(p.join(cwd.path, '..'));
  } else if (!await toolDir.exists() && await Directory(p.join(cwd.path, '..', 'tool')).exists()) {
    rootDir = Directory(p.join(cwd.path, '..'));
  }

  final csvFile = File(p.join(rootDir.path, 'tool', 'hyg_v42.csv'));
  if (!await csvFile.exists()) {
    print('Error: Could not find hyg_v42.csv');
    return;
  }
  
  final lines = await csvFile.readAsLines();
  
  final headers = lines.first.replaceAll('"', '').split(',');
  final idIndex = headers.indexOf('id');
  final properIndex = headers.indexOf('proper'); 
  final hipIndex = headers.indexOf('hip'); 
  final hdIndex = headers.indexOf('hd');   

  final Map<int, String> hipToSlug = {};

  for (var i = 1; i < lines.length; i++) {
    final row = lines[i].replaceAll('"', '').split(',');
    
    // Skip Sun and stars without HIP IDs
    if (row[idIndex] == '0' || row[hipIndex].isEmpty) continue; 

    String displayName = '';
    if (row[properIndex].isNotEmpty) {
      displayName = row[properIndex];
    } else if (row[hipIndex].isNotEmpty) {
      displayName = 'HIP ${row[hipIndex]}';
    } else if (row[hdIndex].isNotEmpty) {
      displayName = 'HD ${row[hdIndex]}';
    } else {
      displayName = 'Star ${row[idIndex]}';
    }

    final slug = displayName.toLowerCase().replaceAll(' ', '-');
    hipToSlug[int.parse(row[hipIndex])] = slug; 
  }

  print('Loading western_sky_culture.json...');
  final cultureFile = File(p.join(rootDir.path, 'tool', 'western_sky_culture.json'));
  if (!await cultureFile.exists()) {
    print('Error: Could not find western_sky_culture.json in the tool folder!');
    return;
  }

  final cultureData = jsonDecode(await cultureFile.readAsString());
  
  // This map will store both the lines and the image data
  final Map<String, dynamic> constellationData = {};

  final constellations = cultureData['constellations'] as List;
  for (var con in constellations) {
    final abbr = con['iau'] as String; // e.g., "Aql", "And"
    final paths = con['lines'] as List; 
    final imageNode = con['image']; // This might be null for some constellations

    // -- Process the Stick-Figure Lines --
    final List<List<String>> pairs = [];
    for (var path in paths) {
      
      final hipNodes = <int>[];
      for (var element in (path as List)) {
        final parsedInt = int.tryParse(element.toString());
        if (parsedInt != null) {
          hipNodes.add(parsedInt);
        }
      }

      for (int i = 0; i < hipNodes.length - 1; i++) {
        final slug1 = hipToSlug[hipNodes[i]];
        final slug2 = hipToSlug[hipNodes[i + 1]];

        // Ensure both stars exist in app's catalog
        if (slug1 != null && slug2 != null) {
          pairs.add([slug1, slug2]);
        }
      }
    }

    // -- Process the Mythical Image Anchors --
    Map<String, dynamic>? processedImage;
    if (imageNode != null) {
      final anchors = imageNode['anchors'] as List;
      final processedAnchors = [];
      
      for (var anchor in anchors) {
        final anchorHip = int.tryParse(anchor['hip'].toString());
        
        if (anchorHip != null) {
          final slug = hipToSlug[anchorHip];
          
          if (slug != null) {
            processedAnchors.add({
              'pos': anchor['pos'], // The exact pixel [X, Y] on the image
              'slug': slug          // The exact star ID in your app
            });
          }
        }
      }
      
      // We need at least 2 anchors to calculate rotation and scale in Flutter
      if (processedAnchors.length >= 2) {
        processedImage = {
          'file': imageNode['file'], // e.g., "illustrations/aquila.webp"
          'size': imageNode['size'],
          'anchors': processedAnchors
        };
      }
    }

    // Only add to the final output if we actually mapped some lines or an image
    if (pairs.isNotEmpty || processedImage != null) {
      constellationData[abbr] = {
        'lines': pairs,
        'image': processedImage
      };
    }
  }

  final outputFile = File(p.join(rootDir.path, 'assets', 'constellation_data.json'));
  await outputFile.writeAsString(jsonEncode(constellationData));
  print('Success! Exported rich data for ${constellationData.length} constellations.');
}