import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

const Map<String, String> greekAlphabet = {
  'Alp': 'Alpha', 'Bet': 'Beta', 'Gam': 'Gamma', 'Del': 'Delta',
  'Eps': 'Epsilon', 'Zet': 'Zeta', 'Eta': 'Eta', 'The': 'Theta',
  'Iot': 'Iota', 'Kap': 'Kappa', 'Lam': 'Lambda', 'Mu': 'Mu',
  'Nu': 'Nu', 'Xi': 'Xi', 'Omi': 'Omicron', 'Pi': 'Pi',
  'Rho': 'Rho', 'Sig': 'Sigma', 'Tau': 'Tau', 'Ups': 'Upsilon',
  'Phi': 'Phi', 'Chi': 'Chi', 'Psi': 'Psi', 'Ome': 'Omega'
};

const Map<String, String> constellationMap = {
  'and': 'Andromeda', 'ant': 'Antlia', 'aps': 'Apus', 'aqr': 'Aquarius', 'aql': 'Aquila',
  'ara': 'Ara', 'ari': 'Aries', 'aur': 'Auriga', 'boo': 'Boötes', 'cae': 'Caelum',
  'cam': 'Camelopardalis', 'cnc': 'Cancer', 'cvn': 'Canes Venatici', 'cma': 'Canis Major',
  'cmi': 'Canis Minor', 'cap': 'Capricornus', 'car': 'Carina', 'cas': 'Cassiopeia',
  'cen': 'Centaurus', 'cep': 'Cepheus', 'cet': 'Cetus', 'cha': 'Chamaeleon',
  'cir': 'Circinus', 'col': 'Columba', 'com': 'Coma Berenices', 'cra': 'Corona Australis',
  'crb': 'Corona Borealis', 'crv': 'Corvus', 'crt': 'Crater', 'cru': 'Crux',
  'cyg': 'Cygnus', 'del': 'Delphinus', 'dor': 'Dorado', 'dra': 'Draco', 'equ': 'Equuleus',
  'eri': 'Eridanus', 'for': 'Fornax', 'gem': 'Gemini', 'gru': 'Grus', 'her': 'Hercules',
  'hor': 'Horologium', 'hya': 'Hydra', 'hyi': 'Hydrus', 'ind': 'Indus', 'lac': 'Lacerta',
  'leo': 'Leo', 'lmi': 'Leo Minor', 'lep': 'Lepus', 'lib': 'Libra', 'lup': 'Lupus',
  'lyn': 'Lynx', 'lyr': 'Lyra', 'men': 'Mensa', 'mic': 'Microscopium', 'mon': 'Monoceros',
  'mus': 'Musca', 'nor': 'Norma', 'oct': 'Octans', 'oph': 'Ophiuchus', 'ori': 'Orion',
  'pav': 'Pavo', 'peg': 'Pegasus', 'per': 'Perseus', 'phe': 'Phoenix', 'pic': 'Pictor',
  'psc': 'Pisces', 'psa': 'Piscis Austrinus', 'pup': 'Puppis', 'pyx': 'Pyxis',
  'ret': 'Reticulum', 'sge': 'Sagitta', 'sgr': 'Sagittarius', 'sco': 'Scorpius',
  'scl': 'Sculptor', 'sct': 'Scutum', 'ser': 'Serpens', 'sex': 'Sextans', 'tau': 'Taurus',
  'tel': 'Telescopium', 'tri': 'Triangulum', 'tra': 'Triangulum Australe', 'tuc': 'Tucana',
  'uma': 'Ursa Major', 'umi': 'Ursa Minor', 'vel': 'Vela', 'vir': 'Virgo', 'vol': 'Volans',
  'vul': 'Vulpecula'
};

const Map<String, String> constellationGenitiveMap = {
  'and': 'Andromedae', 'ant': 'Antliae', 'aps': 'Apodis', 'aqr': 'Aquarii', 'aql': 'Aquilae',
  'ara': 'Arae', 'ari': 'Arietis', 'aur': 'Aurigae', 'boo': 'Boötis', 'cae': 'Caeli',
  'cam': 'Camelopardalis', 'cnc': 'Cancri', 'cvn': 'Canum Venaticorum', 'cma': 'Canis Majoris',
  'cmi': 'Canis Minoris', 'cap': 'Capricorni', 'car': 'Carinae', 'cas': 'Cassiopeiae',
  'cen': 'Centauri', 'cep': 'Cephei', 'cet': 'Ceti', 'cha': 'Chamaeleontis',
  'cir': 'Circini', 'col': 'Columbae', 'com': 'Comae Berenices', 'cra': 'Coronae Australis',
  'crb': 'Coronae Borealis', 'crv': 'Corvi', 'crt': 'Crateris', 'cru': 'Crucis',
  'cyg': 'Cygni', 'del': 'Delphini', 'dor': 'Doradus', 'dra': 'Draconis', 'equ': 'Equulei',
  'eri': 'Eridani', 'for': 'Fornacis', 'gem': 'Geminorum', 'gru': 'Gruis', 'her': 'Herculis',
  'hor': 'Horologii', 'hya': 'Hydrae', 'hyi': 'Hydri', 'ind': 'Indi', 'lac': 'Lacertae',
  'leo': 'Leonis', 'lmi': 'Leonis Minoris', 'lep': 'Leporis', 'lib': 'Librae', 'lup': 'Lupi',
  'lyn': 'Lyncis', 'lyr': 'Lyrae', 'men': 'Mensae', 'mic': 'Microscopii', 'mon': 'Monocerotis',
  'mus': 'Muscae', 'nor': 'Normae', 'oct': 'Octantis', 'oph': 'Ophiuchi', 'ori': 'Orionis',
  'pav': 'Pavonis', 'peg': 'Pegasi', 'per': 'Persei', 'phe': 'Phoenicis', 'pic': 'Pictoris',
  'psc': 'Piscium', 'psa': 'Piscis Austrini', 'pup': 'Puppis', 'pyx': 'Pyxidis',
  'ret': 'Reticuli', 'sge': 'Sagittae', 'sgr': 'Sagittarii', 'sco': 'Scorpii',
  'scl': 'Sculptoris', 'sct': 'Scuti', 'ser': 'Serpentis', 'sex': 'Sextantis', 'tau': 'Tauri',
  'tel': 'Telescopii', 'tri': 'Trianguli', 'tra': 'Trianguli Australis', 'tuc': 'Tucanae',
  'uma': 'Ursae Majoris', 'umi': 'Ursae Minoris', 'vel': 'Velorum', 'vir': 'Virginis', 'vol': 'Volantis',
  'vul': 'Vulpeculae'
};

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

  final inputFile = File(p.join(rootDir.path, 'tool', 'hyg_v42.csv'));
  final outputFile = File(p.join(rootDir.path, 'assets', 'stars.json'));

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
  final bayerIndex = headers.indexOf('bayer');
  final flamIndex = headers.indexOf('flam');

  // Data for descriptions
  final distIndex = headers.indexOf('dist');
  final spectIndex = headers.indexOf('spect');
  final conIndex = headers.indexOf('con');
  final ciIndex = headers.indexOf('ci');

  for (var i = 1; i < lines.length; i++) {
    // Remove double quotes from the data rows
    final row = lines[i].replaceAll('"', '').split(',');
    
    // Safety check in case of a malformed empty line at the bottom of the CSV
    if (row.length <= magIndex) continue;

    // Skip empty magnitude data
    if (row[magIndex].isEmpty) continue;
    final mag = double.parse(row[magIndex]);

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

    double lightyears = 0.0;
    if (row[distIndex].isNotEmpty) {
        lightyears = double.parse(row[distIndex]) * 3.26156;
    }

    final rawCon = row[conIndex].toLowerCase();
    final fullConstellationName = constellationMap[rawCon] ?? 'Unknown';
    final fullConstellationGenitive = constellationGenitiveMap[rawCon] ?? fullConstellationName;

    final bayer = row[bayerIndex];
    final flam = row[flamIndex];
    String? designation;
    if (bayer.isNotEmpty) {
      final greek = greekAlphabet[bayer] ?? bayer;
      designation = '$greek $fullConstellationGenitive';
    } else if (flam.isNotEmpty) {
      designation = '$flam $fullConstellationGenitive';
    }

    outputCatalog.add({
      "id": slug,
      "designation": designation,
      "name": displayName,
      "type": "star",
      "rightAscension": double.parse(raDegrees.toStringAsFixed(3)),
      "declination": double.parse(double.parse(row[decIndex]).toStringAsFixed(3)),
      "magnitude": mag,
      "distanceLy": double.parse(lightyears.toStringAsFixed(1)),
      "spectralType": row[spectIndex],
      "constellation": fullConstellationName,
      "colorIndex": row[ciIndex].isNotEmpty ? double.parse(row[ciIndex]) : 0.0
    });
  }

  // Generate Constellation CelestialObjects
  final conFile = File(p.join(rootDir.path, 'assets', 'constellation_data.json'));
  if (await conFile.exists()) {
    final conData = jsonDecode(await conFile.readAsString()) as Map<String, dynamic>;
    
    // Create a fast lookup for stars
    final starMap = { for (var star in outputCatalog) star['id'] as String: star };

    for (final entry in conData.entries) {
      final conId = entry.key; // e.g. "Ori"
      final data = entry.value;
      
      final lines = data['lines'] as List?;
      if (lines != null && lines.isNotEmpty) {
        double sumRa = 0.0;
        double sumDec = 0.0;
        int count = 0;
        
        final Set<String> uniqueStars = {};
        for (final line in lines) {
          uniqueStars.add(line[0].toString());
          uniqueStars.add(line[1].toString());
        }

        for (final slug in uniqueStars) {
          final star = starMap[slug];
          if (star != null) {
            sumRa += star['rightAscension'] as double;
            sumDec += star['declination'] as double;
            count++;
          }
        }
        
        if (count > 0) {
          final avgRa = sumRa / count;
          final avgDec = sumDec / count;
          final conName = constellationMap[conId.toLowerCase()] ?? conId;
          
          outputCatalog.add({
            "id": conId,
            "name": conName,
            "type": "constellation",
            "rightAscension": double.parse(avgRa.toStringAsFixed(3)),
            "declination": double.parse(avgDec.toStringAsFixed(3)),
            "magnitude": 0.0,
            "distanceLy": 0.0,
            "spectralType": "Constellation",
            "constellation": conName,
            "colorIndex": 0.0
          });
        }
      }
    }
  }

  await outputFile.writeAsString(jsonEncode(outputCatalog));
  print('Successfully exported ${outputCatalog.length} objects (including constellations) to ${outputFile.path}!');
}