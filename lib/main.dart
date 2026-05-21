// import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_core/firebase_core.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';

import 'presentation/auth_gate.dart';
import 'presentation/providers/settings_provider.dart';

void main() async {
    WidgetsFlutterBinding.ensureInitialized();
    await dotenv.load(fileName: '.env');
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

    if (kDebugMode) {
        // Uncomment the lines below to switch back to local emulators.
        
        // final host = kIsWeb || !Platform.isAndroid ? 'localhost' : '10.0.2.2';
        // FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
        // await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    }

    final prefs = await SharedPreferences.getInstance();

    runApp(
        ProviderScope(
            overrides: [
                sharedPreferencesProvider.overrideWithValue(prefs),
            ],
            child: const MyApp(),
        ),
    );
}

class MyApp extends StatelessWidget {
    const MyApp({super.key});

    @override
    Widget build(BuildContext context) {
        return MaterialApp(
        title: 'Zenith',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                seedColor: Colors.deepPurple,
                brightness: Brightness.dark,
            ),
            useMaterial3: true,
            fontFamily: GoogleFonts.inter().fontFamily,
        ),
            home: const AuthGate(),
        );
    }
}