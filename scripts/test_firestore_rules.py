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


def university(name, name_lower=None, **extra):
    fields = {
        'name': name,
        'name_lower': name.lower() if name_lower is None else name_lower,
        'city': 'Delft',
        'country': 'Netherlands',
        **extra,
    }
    return {'fields': {key: {'stringValue': value}
                       for key, value in fields.items()}}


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

    def test_02_other_users_and_unauthenticated_clients_are_denied(self):
        alice, alice_token = self.accounts[0]
        bob, bob_token = self.accounts[1]
        for owner, attacker in ((alice, bob_token), (bob, alice_token), (alice, None)):
            for path in (f'users/{owner}', f'users/{owner}/experiences/erasmus'):
                for method in ('GET', 'PATCH', 'DELETE'):
                    with self.subTest(owner=owner, method=method, anonymous=attacker is None):
                        self.assert_status(403, method, path, attacker,
                                           document('intrusion') if method == 'PATCH' else None)
            self.assert_status(403, 'GET', f'users/{owner}/experiences', attacker)
            self.assert_status(403, 'PATCH', f'users/{owner}/experiences/new',
                               attacker, document('intrusion'))
        # A signed-in user cannot create another user's profile either.
        self.assert_status(403, 'PATCH', 'users/unowned-uid', alice_token, document('fake'))
        self.assert_status(403, 'PATCH', 'users/unowned-uid', None, document('fake'))

    def test_03_global_user_listing_and_other_collections_stay_closed(self):
        uid, token = self.accounts[0]
        for caller in (token, None):
            for collection in ('users', 'posts', 'places'):
                self.assert_status(403, 'GET', collection, caller)
            for path in ('posts/post1', 'places/place1',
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

    def test_05_signed_in_users_read_and_add_universities_only(self):
        _, token = self.accounts[0]
        _, other_token = self.accounts[1]
        self.assert_status(403, 'GET', 'universities', None)
        self.assert_status(403, 'PATCH', 'universities/anon', None,
                           university('Anon University'))
        self.assert_status(200, 'PATCH', 'universities/tu-delft', token,
                           university('TU Delft'))
        self.assert_status(200, 'GET', 'universities', token)
        self.assert_status(200, 'GET', 'universities/tu-delft', other_token)
        # An existing university can be neither overwritten nor deleted.
        for caller in (token, other_token):
            self.assert_status(403, 'PATCH', 'universities/tu-delft', caller,
                               university('TU Delft', city='Elsewhere'))
            self.assert_status(403, 'DELETE', 'universities/tu-delft', caller)
        invalid = {
            'wrong name_lower': university('KU Leuven', name_lower='other'),
            'unknown field': university('KU Leuven', rating='5'),
            'too short': university('K'),
            'missing fields': document('KU Leuven'),
        }
        for label, body in invalid.items():
            with self.subTest(label=label):
                self.assert_status(403, 'PATCH', 'universities/ku-leuven',
                                   token, body)


if __name__ == '__main__':
    unittest.main(verbosity=2)
