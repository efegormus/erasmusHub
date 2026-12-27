#!/usr/bin/env python3
"""Exercise the real deployed-to-emulator rules, with no third-party packages.

Run via Firebase emulators:exec, never against a production project.
"""
import json
import os
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen


def emulator_host(variable):
    host = os.environ.get(variable, '')
    if not host.startswith(('127.0.0.1:', 'localhost:', '[::1]:')):
        raise SystemExit(f'{variable} must point to a local Firebase emulator.')
    return host


FIRESTORE = emulator_host('FIRESTORE_EMULATOR_HOST')
AUTH = emulator_host('FIREBASE_AUTH_EMULATOR_HOST')
PROJECT = os.environ.get('GCLOUD_PROJECT', '')
if not PROJECT.startswith('demo-'):
    raise SystemExit('Use a demo- project so these tests cannot touch cloud data.')
BASE = f'http://{FIRESTORE}/v1/projects/{PROJECT}/databases/(default)/documents'


def request(method, url, body=None, token=None):
    headers = {'Content-Type': 'application/json'}
    if token:
        headers['Authorization'] = f'Bearer {token}'
    data = None if body is None else json.dumps(body).encode()
    try:
        with urlopen(Request(url, data=data, headers=headers, method=method),
                     timeout=20) as response:
            return response.status, json.load(response)
    except HTTPError as error:
        return error.code, json.load(error)


def document(value):
    return {'fields': {'name': {'stringValue': value}}}


class OwnerRulesTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.accounts = []
        for label in ('alice', 'bob'):
            status, user = request(
                'POST', f'http://{AUTH}/identitytoolkit.googleapis.com/v1/'
                'accounts:signUp?key=fake-emulator-key',
                {'email': f'{label}@example.test',
                 'password': 'EmulatorOnly123!', 'returnSecureToken': True},
            )
            if status != 200:
                raise AssertionError(f'Emulator account setup failed: {status}')
            cls.accounts.append((user['localId'], user['idToken']))

    def assert_status(self, expected, method, path, token=None, body=None):
        status, result = request(method, f'{BASE}/{path}', body, token)
        self.assertEqual(status, expected,
                         f'{method} {path}: {result.get("error", {}).get("message", "")}')
        return result

    def test_01_unverified_owners_can_create_read_update_list_and_delete(self):
        # Fresh sign-up users are deliberately NOT email verified.
        for uid, token in self.accounts:
            with self.subTest(uid=uid):
                profile = f'users/{uid}'
                experience = f'{profile}/experiences/erasmus'
                for path in (profile, experience):
                    self.assert_status(200, 'PATCH', path, token, document('initial'))
                    self.assert_status(200, 'GET', path, token)
                    self.assert_status(200, 'PATCH', path, token, document('updated'))
                    result = self.assert_status(200, 'GET', path, token)
                    self.assertEqual(result['fields']['name']['stringValue'], 'updated')
                self.assert_status(200, 'GET', f'{profile}/experiences', token)
                # Deleting is explicitly part of the requested read/write rule.
                self.assert_status(200, 'DELETE', experience, token)
                self.assert_status(200, 'DELETE', profile, token)
                # Keep documents for cross-account/anonymous checks.
                for path in (profile, experience):
                    self.assert_status(200, 'PATCH', path, token, document('existing'))

    def test_02_members_can_read_but_not_write_other_profiles_and_experiences(self):
        alice, alice_token = self.accounts[0]
        bob, bob_token = self.accounts[1]
        for owner, attacker in ((alice, bob_token), (bob, alice_token), (alice, None)):
            for path in (f'users/{owner}', f'users/{owner}/experiences/erasmus'):
                for method in ('GET', 'PATCH', 'DELETE'):
                    with self.subTest(owner=owner, method=method, anonymous=attacker is None):
                        readable = attacker and method == 'GET'
                        self.assert_status(200 if readable else 403, method, path, attacker,
                                           document('intrusion') if method == 'PATCH' else None)
            self.assert_status(200 if attacker else 403, 'GET', f'users/{owner}/experiences', attacker)
            self.assert_status(403, 'PATCH', f'users/{owner}/experiences/new',
                               attacker, document('intrusion'))
        # A signed-in user cannot create another user's profile either.
        self.assert_status(403, 'PATCH', 'users/unowned-uid', alice_token, document('fake'))
        self.assert_status(403, 'PATCH', 'users/unowned-uid', None, document('fake'))

    def test_02_signed_in_matches_can_query_all_experiences(self):
        query = {'structuredQuery': {'from': [
            {'collectionId': 'experiences', 'allDescendants': True}
        ]}}
        for uid, token in self.accounts:
            status, results = request('POST', BASE + ':runQuery', query, token)
            self.assertEqual(status, 200)
            paths = {row['document']['name'] for row in results if 'document' in row}
            for owner, _ in self.accounts:
                self.assertTrue(any(p.endswith(f'/users/{owner}/experiences/erasmus')
                                    for p in paths))
        status, _ = request('POST', BASE + ':runQuery', query)
        self.assertEqual(status, 403)

    def test_03_only_members_can_list_profiles(self):
        uid, token = self.accounts[0]
        for caller in (token, None):
            # places is open to signed-in users now (see test_09), so an
            # unknown collection checks the closed default instead.
            self.assert_status(200 if caller else 403, 'GET', 'users', caller)
            for collection in ('reports', 'unknown'):
                self.assert_status(403, 'GET', collection, caller)
            for path in ('unknown/doc1',
                         f'users/{uid}/private/secret',
                         f'users/{uid}/experiences/erasmus/notes/note1'):
                for method in ('GET', 'PATCH', 'DELETE'):
                    with self.subTest(path=path, method=method, anonymous=caller is None):
                        self.assert_status(403, method, path, caller,
                                           document('closed') if method == 'PATCH' else None)

    def test_04_mixed_owner_batch_is_denied_atomically(self):
        alice, token = self.accounts[0]
        bob, _ = self.accounts[1]
        status, _ = request('POST', f'{BASE}:commit', {
            'writes': [
                {'update': {'name': f'projects/{PROJECT}/databases/(default)/documents/users/{uid}',
                            **document('batch-intrusion')}}
                for uid in (alice, bob)
            ],
        }, token)
        self.assertEqual(status, 403)
        profile = self.assert_status(200, 'GET', f'users/{alice}', token)
        self.assertEqual(profile['fields']['name']['stringValue'], 'existing')

    @staticmethod
    def fields(**values):
        return {'fields': {key: ({'stringValue': value} if isinstance(value, str)
                                else {'booleanValue': value} if isinstance(value, bool)
                                else {'integerValue': str(value)})
                           for key, value in values.items()}}

    def test_05_universities_validate_create_and_are_immutable(self):
        _, alice = self.accounts[0]
        _, bob = self.accounts[1]
        valid = dict(approved=False, createdBy=self.accounts[0][0],
                     name='TU Delft', name_lower='tu delft', city='Delft', country='Netherlands')
        path = 'universities/tu-delft'
        self.assert_status(403, 'PATCH', path, None, self.fields(**valid))
        self.assert_status(200, 'PATCH', path, alice, self.fields(**valid))
        for token in (alice, bob):
            self.assert_status(200, 'GET', path, token)
            self.assert_status(200, 'GET', 'universities', token)
            self.assert_status(403, 'PATCH', path, token, self.fields(**valid))
            self.assert_status(403, 'DELETE', path, token)
        # University names are public: sign-up lists them before an account exists.
        for target in (path, 'universities'):
            self.assert_status(200, 'GET', target)
        self.assert_status(200, 'PATCH', 'universities/with-image', alice,
                           self.fields(**valid, imageUrl='https://example.test/image.png'))
        invalid = [dict(valid, approved=True), dict(valid, createdBy=self.accounts[1][0]),
                   dict(valid, name='T', name_lower='t'), dict(valid, name=42),
                   dict(valid, name_lower='WRONG'), dict(valid, city=42),
                   dict(valid, country=42), dict(valid, admin='yes'),
                   dict(valid, city=''), dict(valid, country=''),
                   dict(valid, name='a' * 101, name_lower='a' * 101),
                   dict(valid, imageUrl=42)]
        for key in ('approved', 'createdBy', 'name', 'name_lower', 'city', 'country'):
            invalid.append({k: v for k, v in valid.items() if k != key})
        for index, values in enumerate(invalid):
            with self.subTest(values=values):
                self.assert_status(403, 'PATCH', f'universities/invalid-{index}',
                                   alice, self.fields(**values))

    def test_06_posts_require_own_author_and_only_owner_can_delete(self):
        uid, alice = self.accounts[0]
        _, bob = self.accounts[1]
        path = 'posts/ownership'
        values = dict(authorId=uid, title='Experience', universityId='delft', createdAt=1)
        own = self.fields(**values)
        for token in (bob, None):
            self.assert_status(403, 'PATCH', path, token, own)
        for index, invalid in enumerate((self.fields(title='Missing author'), self.fields(authorId=123))):
            self.assert_status(403, 'PATCH', f'posts/invalid-{index}', alice, invalid)
        self.assert_status(200, 'PATCH', path, alice, own)
        for token in (alice, bob):
            self.assert_status(200, 'GET', path, token)
            self.assert_status(200, 'GET', 'posts', token)
        edited = dict(values, title='Edited', showInMatches=True)
        for token in (None, bob):
            self.assert_status(403, 'PATCH', path, token, self.fields(**edited))
        self.assert_status(200, 'PATCH', path, alice, self.fields(**edited))
        for field in ('authorId', 'universityId', 'createdAt'):
            for change in (dict(edited, **{field: 'changed'}),
                           {k: v for k, v in edited.items() if k != field}):
                self.assert_status(403, 'PATCH', path, alice, self.fields(**change))
        self.assert_status(403, 'PATCH', path, alice, self.fields(**edited, commentCount=1))
        self.assert_status(403, 'GET', path)
        self.assert_status(403, 'GET', 'posts')
        self.assert_status(403, 'DELETE', path, bob)
        self.assert_status(403, 'DELETE', path)
        self.assert_status(200, 'DELETE', path, alice)

    def test_07_comments_and_atomic_post_deletion(self):
        alice_uid, alice = self.accounts[0]
        bob_uid, bob = self.accounts[1]
        post = 'posts/commented'
        comment = f'{post}/comments/bob-comment'
        self.assert_status(200, 'PATCH', post, alice, self.fields(authorId=alice_uid))
        own_comment = self.fields(authorId=bob_uid, text='Thanks')
        for token in (alice, None):
            self.assert_status(403, 'PATCH', comment, token, own_comment)
        self.assert_status(403, 'PATCH', f'{post}/comments/missing-author', bob,
                           self.fields(text='Missing author'))
        self.assert_status(403, 'PATCH', 'posts/missing/comments/orphan', bob, own_comment)
        self.assert_status(200, 'PATCH', comment, bob, own_comment)
        for token in (alice, bob):
            self.assert_status(200, 'GET', comment, token)
            self.assert_status(200, 'GET', f'{post}/comments', token)
            self.assert_status(403, 'PATCH', comment, token, own_comment)
        self.assert_status(403, 'DELETE', comment, alice)
        self.assert_status(403, 'DELETE', comment)
        self.assert_status(200, 'DELETE', comment, bob)
        self.assert_status(404, 'GET', comment, alice)
        self.assert_status(200, 'PATCH', comment, bob, own_comment)
        self.assert_status(403, 'GET', comment)
        self.assert_status(403, 'GET', f'{post}/comments')
        # A non-owner cannot delete the parent + comments, either.
        writes = [{'delete': f'projects/{PROJECT}/databases/(default)/documents/{path}'}
                  for path in (comment, post)]
        for token, expected in ((bob, 403), (None, 403), (alice, 200)):
            status, _ = request('POST', f'{BASE}:commit', {'writes': writes}, token)
            self.assertEqual(status, expected)
        self.assert_status(404, 'GET', post, alice)
        self.assert_status(404, 'GET', comment, alice)

    def test_08_reports_are_create_only_and_cannot_impersonate(self):
        uid, alice = self.accounts[0]
        _, bob = self.accounts[1]
        for i, (comment, code) in enumerate([('x' * 500, 200), ('x' * 501, 403), (42, 403)]):
            self.assert_status(code, 'PATCH', f'reports/note{i}', alice,
                               self.fields(reporterId=uid, comment=comment))
        path = 'reports/report1'
        body = self.fields(reporterId=uid, postId='post1', reason='spam')
        self.assert_status(403, 'PATCH', path, None, body)
        self.assert_status(403, 'PATCH', path, bob, body)
        self.assert_status(403, 'PATCH', 'reports/missing-author', alice, self.fields(reason='spam'))
        self.assert_status(200, 'PATCH', path, alice, body)
        for token in (alice, bob, None):
            for target in (path, 'reports'):
                self.assert_status(403, 'GET', target, token)
            self.assert_status(403, 'PATCH', path, token, body)
            self.assert_status(403, 'DELETE', path, token)
        for path in ('reports/report1/private/data', 'posts/commented/private/data',
                     'universities/tu-delft/private/data'):
            self.assert_status(403, 'PATCH', path, alice, self.fields(reporterId=uid, authorId=uid))

    # Places and reviews are written in batches, like the app's batch and
    # transactions, because every review write must move the place's
    # ratingCount and ratingTotal by exactly that review.
    @staticmethod
    def doc_name(path):
        return f'projects/{PROJECT}/databases/(default)/documents/{path}'

    @classmethod
    def write(cls, path, stamps=(), mask=None, **values):
        """One update write. stamps get the server time; mask keeps the
        other fields of an existing document, like DocumentReference.update."""
        item = {'update': {'name': cls.doc_name(path), **cls.fields(**values)}}
        if mask is not None:
            item['updateMask'] = {'fieldPaths': list(mask) + list(values)}
        if stamps:
            item['updateTransforms'] = [
                {'fieldPath': f, 'setToServerValue': 'REQUEST_TIME'} for f in stamps]
        return item

    @classmethod
    def delete(cls, path):
        return {'delete': cls.doc_name(path)}

    def commit(self, expected, token, *writes):
        status, result = request('POST', f'{BASE}:commit',
                                 {'writes': list(writes)}, token)
        self.assertEqual(status, expected,
                         result.get('error', {}).get('message', '') if isinstance(result, dict) else '')

    def review(self, place, uid, rating, comment='', name='Student'):
        return self.write(f'{place}/reviews/{uid}', stamps=('createdAt', 'updatedAt'),
                          authorId=uid, author=name, rating=rating, comment=comment)

    def new_place(self, path, uid, token, rating=4, expected=200, **extra):
        place = dict(name='Dok Coffee', city='Delft', category='cafe',
                     addedBy='Alice', ownerId=uid, comment='Nice',
                     ratingCount=1, ratingTotal=rating, **extra)
        self.commit(expected, token,
                    self.write(path, stamps=('createdAt',), **place),
                    self.review(path, uid, rating, 'Nice', 'Alice'))
        return place

    def place_fields(self, path, token):
        result = self.assert_status(200, 'GET', path, token)
        return {k: next(iter(v.values())) for k, v in result['fields'].items()}

    def test_09_places_require_own_owner_and_only_owner_can_delete(self):
        alice_uid, alice = self.accounts[0]
        bob_uid, bob = self.accounts[1]
        path = 'places/place1'
        # A place cannot be created without its creator's review any more.
        self.assert_status(403, 'PATCH', path, alice, self.fields(
            name='Dok Coffee', city='Delft', category='cafe', addedBy='Alice',
            ownerId=alice_uid, ratingCount=1, ratingTotal=4))
        self.new_place(path, alice_uid, None, expected=403)
        self.new_place(path, alice_uid, bob, expected=403)
        self.new_place('places/bad-extra', alice_uid, alice, expected=403, extra='x')
        # The rating in the place must match the review.
        place = dict(name='Dok Coffee', city='Delft', category='cafe',
                     addedBy='Alice', ownerId=alice_uid, ratingCount=1, ratingTotal=5)
        self.commit(403, alice, self.write('places/bad-total', **place),
                    self.review('places/bad-total', alice_uid, 4))
        self.commit(403, alice, self.write('places/bad-count', **dict(place, ratingCount=2, ratingTotal=8)),
                    self.review('places/bad-count', alice_uid, 4))
        self.commit(403, alice,
                    self.write('places/bad-category', **dict(place, ratingTotal=4, category='museum')),
                    self.review('places/bad-category', alice_uid, 4))
        # New places get no single 'rating' and no photo.
        self.new_place('places/photo', alice_uid, alice, expected=403,
                       imageUrl='https://example.com/a.jpg')
        self.commit(403, alice,
                    self.write('places/legacy', **dict(place, ratingTotal=4, rating=4)),
                    self.review('places/legacy', alice_uid, 4))
        self.new_place(path, alice_uid, alice)
        for token in (alice, bob):
            self.assert_status(200, 'GET', path, token)
            self.assert_status(200, 'GET', 'places', token)
            self.assert_status(200, 'GET', f'{path}/reviews', token)
        self.assert_status(403, 'GET', path, None)
        self.assert_status(403, 'GET', f'{path}/reviews', None)
        self.assert_status(403, 'DELETE', path, bob)
        # Deleting the place takes its reviews with it in one batch.
        self.commit(403, bob, self.delete(f'{path}/reviews/{alice_uid}'),
                    self.delete(path))
        self.commit(200, alice, self.delete(f'{path}/reviews/{alice_uid}'),
                    self.delete(path))
        self.assert_status(404, 'GET', f'{path}/reviews/{alice_uid}', alice)

    def test_10_place_owner_can_edit_and_links_are_checked(self):
        alice_uid, alice = self.accounts[0]
        bob_uid, bob = self.accounts[1]
        path = 'places/place2'
        maps = 'https://maps.app.goo.gl/abc123'
        self.new_place(path, alice_uid, alice, mapsUrl=maps)
        edit = lambda **v: self.write(path, mask=(), **v)
        self.commit(200, alice, edit(name='Dok Coffee Bar', city='Delft', category='cafe'))
        self.commit(200, alice, edit(mapsUrl='https://www.google.com/maps/place/Delft'))
        self.commit(403, bob, edit(name='Taken over'))
        self.commit(403, None, edit(name='Anonymous'))
        self.commit(403, alice, edit(ownerId=bob_uid))
        # Ratings change only through reviews, even for the owner.
        self.commit(403, alice, edit(ratingTotal=5))
        self.commit(403, alice, edit(rating=5))
        for bad in ('http://maps.app.goo.gl/x', 'https://evil.com/maps',
                    'https://google.com.evil.com/maps'):
            with self.subTest(mapsUrl=bad):
                self.commit(403, alice, edit(mapsUrl=bad))
                self.new_place('places/bad-maps', alice_uid, alice,
                               expected=403, mapsUrl=bad)
        self.commit(403, alice, edit(imageUrl='http://example.com/a.jpg'))
        self.commit(403, alice, edit(extra='x'))
        self.assertEqual(self.place_fields(path, alice)['name'], 'Dok Coffee Bar')

    def test_11_anyone_reviews_once_and_the_average_follows(self):
        alice_uid, alice = self.accounts[0]
        bob_uid, bob = self.accounts[1]
        path = 'places/place3'
        self.new_place(path, alice_uid, alice, rating=5)
        mine = f'{path}/reviews/{bob_uid}'
        counts = lambda c, t: self.write(path, mask=(), ratingCount=c, ratingTotal=t)

        # Bob did not add the place but can review it, with the place's
        # numbers moving by exactly his rating.
        self.commit(403, bob, self.review(path, bob_uid, 3))
        self.commit(403, bob, self.review(path, bob_uid, 3), counts(2, 9))
        self.commit(403, bob, self.review(path, bob_uid, 3), counts(3, 8))
        # Ratings are whole numbers from 1 to 5.
        for bad in (0, 6):
            self.commit(403, bob, self.review(path, bob_uid, bad), counts(2, 5 + bad))
        status, _ = request('POST', f'{BASE}:commit', {'writes': [
            {'update': {'name': self.doc_name(mine), 'fields': {
                'rating': {'doubleValue': 3.5}, 'comment': {'stringValue': ''},
                'authorId': {'stringValue': bob_uid}, 'author': {'stringValue': 'Bob'}}},
             'updateTransforms': [{'fieldPath': f, 'setToServerValue': 'REQUEST_TIME'}
                                  for f in ('createdAt', 'updatedAt')]},
            {'update': {'name': self.doc_name(path), 'fields': {
                'ratingCount': {'integerValue': '2'}, 'ratingTotal': {'doubleValue': 8.5}}},
             'updateMask': {'fieldPaths': ['ratingCount', 'ratingTotal']}}]}, bob)
        self.assertEqual(status, 403)
        # Nobody writes a review in someone else's name.
        self.commit(403, alice, self.review(path, bob_uid, 3), counts(2, 8))
        # Comments stay short; no other fields, a string author, and the
        # author ID and document ID are the reviewer's own UID.
        self.commit(403, bob, self.review(path, bob_uid, 3, 'x' * 501), counts(2, 8))
        wrong = self.review(path, bob_uid, 3)
        for change in ({'extra': {'stringValue': 'x'}}, {'author': {'integerValue': '42'}},
                       {'authorId': {'stringValue': alice_uid}},
                       {'rating': {'stringValue': '3'}}, {'comment': {'integerValue': '1'}}):
            with self.subTest(change=change):
                bad = {**wrong, 'update': {**wrong['update'],
                       'fields': {**wrong['update']['fields'], **change}}}
                self.commit(403, bob, bad, counts(2, 8))
        self.commit(403, bob, self.review(path, 'other', 3), counts(2, 8))
        self.commit(403, bob, self.review('places/missing', bob_uid, 3))
        self.commit(200, bob, self.review(path, bob_uid, 3, 'Nice view', 'Bob'), counts(2, 8))
        self.assertEqual(self.place_fields(path, bob)['ratingTotal'], '8')

        # Only one review each: a second create is an update and must keep
        # the count.
        update = lambda rating: self.write(mine, mask=(), stamps=('updatedAt',),
                                           rating=rating, comment='Changed', author='Bob')
        self.commit(403, bob, update(4), counts(3, 9))
        self.commit(200, bob, update(4), counts(2, 9))
        # A non-owner changes only the rating fields of the place, and
        # cannot touch the creator's comment.
        self.commit(403, bob, update(4), self.write(path, mask=(), comment='Mine now'))
        self.commit(403, bob, update(4), self.write(path, mask=(), name='Renamed'))
        # Alice cannot edit or delete Bob's review.
        self.commit(403, alice, self.delete(mine), counts(1, 5))
        # The owner's comment mirrors her own review.
        own = f'{path}/reviews/{alice_uid}'
        self.commit(200, alice,
                    self.write(own, mask=(), stamps=('updatedAt',), rating=5,
                               comment='Updated', author='Alice'),
                    self.write(path, mask=(), comment='Updated'))
        # Bob removes his review and the numbers go back.
        self.commit(403, bob, self.delete(mine))
        self.commit(403, bob, self.delete(mine), counts(1, 4))
        self.commit(200, bob, self.delete(mine), counts(1, 5))
        fields = self.place_fields(path, alice)
        self.assertEqual((fields['ratingCount'], fields['ratingTotal']), ('1', '5'))

    def test_12_old_places_without_counts_can_be_reviewed(self):
        alice_uid, alice = self.accounts[0]
        bob_uid, bob = self.accounts[1]
        path = 'places/legacy-place'
        # Places saved before reviews have only 'rating'. The emulator lets
        # the test write one directly through a demo-only admin header.
        status, _ = request('PATCH', f'{BASE}/{path}', self.fields(
            name='Old', city='Delft', category='cafe', addedBy='Alice',
            ownerId=alice_uid, rating=4), 'owner')
        self.assertEqual(status, 200)
        self.commit(200, bob, self.review(path, bob_uid, 2),
                    self.write(path, mask=(), ratingCount=1, ratingTotal=2))
        self.commit(200, alice, self.write(path, mask=(), name='Old Café'))
        # Only the owner's first review may remove the old 'rating', and
        # nobody may set or change it.
        def counts(count, total, *extra):
            fields = {'ratingCount': {'integerValue': str(count)},
                      'ratingTotal': {'integerValue': str(total)}}
            if 'comment' in extra:
                fields['comment'] = {'stringValue': 'Saved'}
            return {'update': {'name': self.doc_name(path), 'fields': fields},
                    'updateMask': {'fieldPaths': list(fields) + ['rating']}}
        self.commit(403, alice, self.write(path, mask=(), rating=5))
        bob_edit = self.write(f'{path}/reviews/{bob_uid}', mask=(),
                              stamps=('updatedAt',), rating=2, comment='',
                              author='Bob')
        self.commit(403, bob, bob_edit, counts(1, 2))
        self.commit(200, alice, self.review(path, alice_uid, 5, 'Saved', 'Alice'),
                    counts(2, 7, 'comment'))
        fields = self.place_fields(path, alice)
        self.assertNotIn('rating', fields)
        self.assertEqual((fields['ratingCount'], fields['ratingTotal']), ('2', '7'))


if __name__ == '__main__':
    unittest.main(verbosity=2)
