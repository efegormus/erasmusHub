// One-off seed for the universities collection. Not part of the app.
//
// Run it on the same emulator/phone where you are already signed in to
// ErasmusHub (the Firebase Auth session is shared by the app's package), so
// the script needs no email or password:
//
//   flutter run -t tool/seed_universities.dart
//
// Running it again is safe: documents that already exist are skipped.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:erasmus_hub/firebase_options.dart';
import 'package:erasmus_hub/models/university.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

/// The first eight keep the IDs used by the post screens (e.g. "vienna").
const List<University> seedUniversities = [
  University(
    id: 'vienna',
    name: 'University of Vienna',
    city: 'Vienna',
    country: 'Austria',
    imageUrl: 'https://picsum.photos/seed/erasmushub-vienna/800/400',
  ),
  University(
    id: 'polimi',
    name: 'Politecnico di Milano',
    city: 'Milan',
    country: 'Italy',
    imageUrl: 'https://picsum.photos/seed/erasmushub-milan/800/400',
  ),
  University(
    id: 'tu-delft',
    name: 'TU Delft',
    city: 'Delft',
    country: 'Netherlands',
    imageUrl: 'https://picsum.photos/seed/erasmushub-delft/800/400',
  ),
  University(
    id: 'uppsala',
    name: 'Uppsala University',
    city: 'Uppsala',
    country: 'Sweden',
    imageUrl: 'https://picsum.photos/seed/erasmushub-uppsala/800/400',
  ),
  University(
    id: 'lund',
    name: 'Lund University',
    city: 'Lund',
    country: 'Sweden',
    imageUrl: 'https://picsum.photos/seed/erasmushub-lund/800/400',
  ),
  University(
    id: 'ku-leuven',
    name: 'KU Leuven',
    city: 'Leuven',
    country: 'Belgium',
    imageUrl: 'https://picsum.photos/seed/erasmushub-leuven/800/400',
  ),
  University(
    id: 'tum',
    name: 'Technical University of Munich',
    city: 'Munich',
    country: 'Germany',
    imageUrl: 'https://picsum.photos/seed/erasmushub-munich/800/400',
  ),
  University(
    id: 'barcelona',
    name: 'University of Barcelona',
    city: 'Barcelona',
    country: 'Spain',
    imageUrl: 'https://picsum.photos/seed/erasmushub-barcelona/800/400',
  ),
  University(
    id: 'charles-university',
    name: 'Charles University',
    city: 'Prague',
    country: 'Czechia',
  ),
  University(
    id: 'university-of-copenhagen',
    name: 'University of Copenhagen',
    city: 'Copenhagen',
    country: 'Denmark',
  ),
  University(
    id: 'university-of-helsinki',
    name: 'University of Helsinki',
    city: 'Helsinki',
    country: 'Finland',
  ),
  University(
    id: 'sorbonne-university',
    name: 'Sorbonne University',
    city: 'Paris',
    country: 'France',
  ),
  University(
    id: 'trinity-college-dublin',
    name: 'Trinity College Dublin',
    city: 'Dublin',
    country: 'Ireland',
  ),
  University(
    id: 'university-of-lisbon',
    name: 'University of Lisbon',
    city: 'Lisbon',
    country: 'Portugal',
  ),
  University(
    id: 'eth-zurich',
    name: 'ETH Zurich',
    city: 'Zurich',
    country: 'Switzerland',
  ),
  University(
    id: 'technical-university-of-berlin',
    name: 'Technical University of Berlin',
    city: 'Berlin',
    country: 'Germany',
  ),
];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: _SeedScreen()));
}

class _SeedScreen extends StatefulWidget {
  const _SeedScreen();

  @override
  State<_SeedScreen> createState() => _SeedScreenState();
}

class _SeedScreenState extends State<_SeedScreen> {
  final _log = <String>[];

  @override
  void initState() {
    super.initState();
    _run();
  }

  void _write(String line) {
    debugPrint('[seed] $line');
    if (mounted) setState(() => _log.add(line));
  }

  Future<void> _run() async {
    try {
      final app = await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      final auth = FirebaseAuth.instanceFor(app: app);
      if (auth.currentUser == null) {
        _write('Not signed in. Sign in to ErasmusHub on this device first.');
        return;
      }
      final db = FirebaseFirestore.instanceFor(app: app);
      var added = 0;
      for (final university in seedUniversities) {
        final ref = db.collection('universities').doc(university.id);
        final created = await db.runTransaction<bool>((tx) async {
          if ((await tx.get(ref)).exists) return false;
          tx.set(ref, university.toMap());
          return true;
        });
        if (created) added++;
        _write('${created ? 'added  ' : 'skipped'} ${university.id}');
      }
      _write('Done: $added added, ${seedUniversities.length - added} skipped.');
    } catch (error) {
      _write('Failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Seed universities')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [for (final line in _log) Text(line)],
    ),
  );
}
