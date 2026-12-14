// One-off seed for the places collection. Not part of the app.
//
// Run it on the same emulator/phone where you are already signed in to
// ErasmusHub (the Firebase Auth session is shared by the app's package), so
// the script needs no email or password:
//
//   flutter run -t tool/seed_places.dart
//
// The signed-in user becomes the owner of the demo places, so firestore.rules
// accept the writes. Running it again is safe: existing documents are skipped.
// Lund gets no places on purpose, to show the empty state.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:erasmus_hub/firebase_options.dart';
import 'package:erasmus_hub/models/place.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

const List<Place> seedPlaces = [
  Place(
    id: 'demo-p1',
    imageUrl: 'https://picsum.photos/seed/erasmushub-p1/160/160',
    name: 'Dok Coffee',
    city: 'Delft',
    category: PlaceCategory.cafe,
    rating: 4.5,
    addedBy: 'Rümeysa Ş.',
    comment: 'Great flat white, quiet in the mornings.',
    mapsUrl: 'https://www.google.com/maps/search/?api=1&query=Dok+Coffee+Delft',
  ),
  Place(
    id: 'demo-p2',
    imageUrl: 'https://picsum.photos/seed/erasmushub-p2/160/160',
    name: 'Kantine Oost',
    city: 'Delft',
    category: PlaceCategory.food,
    rating: 3.9,
    addedBy: 'İbrahim Halil A.',
  ),
  Place(
    id: 'demo-p3',
    imageUrl: 'https://picsum.photos/seed/erasmushub-p3/160/160',
    name: 'Oude Kerk',
    city: 'Delft',
    category: PlaceCategory.sights,
    rating: 5,
    addedBy: 'Rümeysa Ş.',
    mapsUrl: 'https://www.google.com/maps/search/?api=1&query=Oude+Kerk+Delft',
  ),
  Place(
    id: 'demo-p4',
    imageUrl: 'https://picsum.photos/seed/erasmushub-p4/160/160',
    name: 'Café Kobus Kuch',
    city: 'Delft',
    category: PlaceCategory.cafe,
    rating: 4.2,
    addedBy: 'Elif K.',
  ),
  Place(
    id: 'demo-p5',
    name: 'Kofi',
    city: 'Delft',
    category: PlaceCategory.nightlife,
    rating: 3.5,
    addedBy: 'İbrahim Halil A.',
  ),
  Place(
    id: 'demo-p6',
    imageUrl: 'https://picsum.photos/seed/erasmushub-p6/160/160',
    name: 'Café Linné',
    city: 'Uppsala',
    category: PlaceCategory.cafe,
    rating: 4.5,
    addedBy: 'Mert Y.',
  ),
  Place(
    id: 'demo-p7',
    imageUrl: 'https://picsum.photos/seed/erasmushub-p7/160/160',
    name: 'Uppsala Cathedral',
    city: 'Uppsala',
    category: PlaceCategory.sights,
    rating: 4.8,
    addedBy: 'Mert Y.',
  ),
  Place(
    id: 'demo-p8',
    imageUrl: 'https://picsum.photos/seed/erasmushub-p8/160/160',
    name: 'Mercato Centrale',
    city: 'Milan',
    category: PlaceCategory.food,
    rating: 4,
    addedBy: 'Zeynep A.',
  ),
  Place(
    id: 'demo-p9',
    imageUrl: 'https://picsum.photos/seed/erasmushub-p9/160/160',
    name: 'Café Central',
    city: 'Vienna',
    category: PlaceCategory.cafe,
    rating: 4.3,
    addedBy: 'Can D.',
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
      final user = FirebaseAuth.instanceFor(app: app).currentUser;
      if (user == null) {
        _write('Not signed in. Sign in to ErasmusHub on this device first.');
        return;
      }
      final db = FirebaseFirestore.instanceFor(app: app);
      var added = 0;
      for (final place in seedPlaces) {
        final ref = db.collection('places').doc(place.id);
        final created = await db.runTransaction<bool>((tx) async {
          if ((await tx.get(ref)).exists) return false;
          tx.set(ref, {
            ...place.toMap(),
            'ownerId': user.uid,
            'createdAt': FieldValue.serverTimestamp(),
          });
          return true;
        });
        if (created) added++;
        _write('${created ? 'added  ' : 'skipped'} ${place.id}');
      }
      _write('Done: $added added, ${seedPlaces.length - added} skipped.');
    } catch (error) {
      _write('Failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Seed places')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [for (final line in _log) Text(line)],
    ),
  );
}
