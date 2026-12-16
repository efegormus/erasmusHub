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

    def test_02_members_can_only_read_other_profiles(self):
        alice, alice_token = self.accounts[0]
        bob, bob_token = self.accounts[1]
        for owner, attacker in ((alice, bob_token), (bob, alice_token), (alice, None)):
            for path in (f'users/{owner}', f'users/{owner}/experiences/erasmus'):
                for method in ('GET', 'PATCH', 'DELETE'):
                    with self.subTest(owner=owner, method=method, anonymous=attacker is None):
                        readable = attacker and method == 'GET' and path == f'users/{owner}'
                        self.assert_status(200 if readable else 403, method, path, attacker,
                                           document('intrusion') if method == 'PATCH' else None)
            self.assert_status(403, 'GET', f'users/{owner}/experiences', attacker)
            self.assert_status(403, 'PATCH', f'users/{owner}/experiences/new',
                               attacker, document('intrusion'))
        # A signed-in user cannot create another user's profile either.
        self.assert_status(403, 'PATCH', 'users/unowned-uid', alice_token, document('fake'))
        self.assert_status(403, 'PATCH', 'users/unowned-uid', None, document('fake'))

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
        for target in (path, 'universities'):
            self.assert_status(403, 'GET', target)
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
            self.assert_status(403, 'DELETE', comment, token)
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

    def test_09_places_require_own_owner_and_only_owner_can_delete(self):
        alice_uid, alice = self.accounts[0]
        bob_uid, bob = self.accounts[1]
        valid = dict(name='Dok Coffee', city='Delft', category='cafe',
                     rating=4, addedBy='Alice', ownerId=alice_uid)
        path = 'places/place1'
        self.assert_status(403, 'PATCH', path, None, self.fields(**valid))
        self.assert_status(403, 'PATCH', path, bob, self.fields(**valid))
        self.assert_status(403, 'PATCH', 'places/bad-category', alice,
                           self.fields(**{**valid, 'category': 'museum'}))
        self.assert_status(403, 'PATCH', 'places/bad-rating', alice,
                           self.fields(**{**valid, 'rating': 9}))
        self.assert_status(200, 'PATCH', path, alice, self.fields(**valid))
        for token in (alice, bob):
            self.assert_status(200, 'GET', path, token)
            self.assert_status(200, 'GET', 'places', token)
        self.assert_status(403, 'GET', path, None)
        self.assert_status(403, 'DELETE', path, bob)
        self.assert_status(200, 'DELETE', path, alice)

    def test_10_place_owner_can_edit_and_links_are_checked(self):
        alice_uid, alice = self.accounts[0]
        bob_uid, bob = self.accounts[1]
        valid = dict(name='Dok Coffee', city='Delft', category='cafe',
                     rating=4, addedBy='Alice', ownerId=alice_uid)
        path = 'places/place2'
        maps = 'https://maps.app.goo.gl/abc123'
        self.assert_status(200, 'PATCH', path, alice,
                           self.fields(**valid, mapsUrl=maps,
                                       imageUrl='https://example.com/a.jpg'))
        edited = dict(valid, name='Dok Coffee Bar', rating=5)
        self.assert_status(200, 'PATCH', path, alice, self.fields(**edited))
        self.assert_status(200, 'PATCH', path, alice, self.fields(
            **edited, mapsUrl='https://www.google.com/maps/place/Delft'))
        self.assert_status(403, 'PATCH', path, bob, self.fields(**edited))
        self.assert_status(403, 'PATCH', path, None, self.fields(**edited))
        self.assert_status(403, 'PATCH', path, alice,
                           self.fields(**dict(edited, ownerId=bob_uid)))
        for bad in ('http://maps.app.goo.gl/x', 'https://evil.com/maps',
                    'https://google.com.evil.com/maps'):
            with self.subTest(mapsUrl=bad):
                self.assert_status(403, 'PATCH', path, alice,
                                   self.fields(**edited, mapsUrl=bad))
                self.assert_status(403, 'PATCH', 'places/bad-maps', alice,
                                   self.fields(**valid, mapsUrl=bad))
        self.assert_status(403, 'PATCH', path, alice,
                           self.fields(**edited, imageUrl='http://example.com/a.jpg'))
        self.assert_status(403, 'PATCH', path, alice,
                           self.fields(**edited, extra='x'))


    def test_11_place_reviews_and_atomic_cleanup(self):
        owner, alice = self.accounts[0]
        uid, bob = self.accounts[1]
        place = 'places/reviewed'
        path = f'{place}/reviews/{uid}'
        self.assert_status(200, 'PATCH', place, alice,
                           self.fields(name='Cafe', city='Delft', category='cafe',
                                       rating=4, ownerId=owner))

        def review(day=1, **changes):
            body = self.fields(**dict(dict(authorId=uid, author='Bob', rating=0,
                                           comment='ok'), **changes))
            body['fields']['createdAt'] = {'timestampValue': f'2026-01-0{day}T00:00:00Z'}
            return body

        self.assert_status(403, 'PATCH', f'places/missing/reviews/{uid}', bob, review())
        self.assert_status(403, 'PATCH', f'{place}/reviews/other', bob, review())
        for token in (alice, None):
            self.assert_status(403, 'PATCH', path, token, review())
        invalid = [review(authorId=owner), review(rating=-1), review(rating=6),
                   review(rating='5'), review(comment='x' * 501), review(comment=1),
                   review(extra='unexpected'), review(author=42)]
        for body in invalid:
            self.assert_status(403, 'PATCH', path, bob, body)
        self.assert_status(200, 'PATCH', path, bob, review())
        self.assert_status(403, 'GET', path)
        self.assert_status(200, 'GET', path, alice)
        self.assert_status(200, 'GET', f'{place}/reviews', alice)
        self.assert_status(403, 'PATCH', path, alice, review(authorId=owner))
        for body in invalid + [review(day=2)]:
            self.assert_status(403, 'PATCH', path, bob, body)
        self.assert_status(200, 'PATCH', path, bob, review(rating=5, comment='x' * 500))
        self.assert_status(403, 'DELETE', path, alice)
        self.assert_status(403, 'DELETE', path)
        self.assert_status(200, 'DELETE', path, bob)
        self.assert_status(200, 'PATCH', path, bob, review())
        writes = [{'delete': f'projects/{PROJECT}/databases/(default)/documents/{target}'}
                  for target in (path, place)]
        for token, expected in ((bob, 403), (alice, 200)):
            status, _ = request('POST', f'{BASE}:commit', {'writes': writes}, token)
            self.assertEqual(status, expected)
        self.assert_status(404, 'GET', path, bob)


if __name__ == '__main__':
    unittest.main(verbosity=2)
