"""Answers like the server of the communities, with an invitation once /tmp/invite exists."""
import json
import os
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse

COMMUNITY = {'id': 'c1', 'name': 'TNDice', 'owner_id': 'blake'}


def table():
    return {
        'id': 't1', 'community_id': 'c1', 'community': COMMUNITY, 'host_id': 'blake',
        'game_id': None, 'game_name': 'Eclipse',
        'starts_at': (datetime.now(timezone.utc) + timedelta(days=5)).isoformat(),
        'location': 'Tunis', 'notes': '', 'seats': 6, 'visibility': 'hidden',
        'is_cancelled': False,
        'players': [
            {'user_id': 'blake', 'status': 'joined', 'profile': {'username': 'blake'}},
            {'user_id': 'alex', 'status': 'invited', 'profile': {'username': 'alex'}},
        ],
    }


class Handler(BaseHTTPRequestHandler):
    def answer(self):
        self.rfile.read(int(self.headers.get('content-length') or 0))
        url = urlparse(self.path)
        name = url.path.split('/')[-1]
        answers = {
            'profiles': [{'id': 'alex', 'username': 'alex'}],
            'community_members': [{
                'shares_games': True, 'community': COMMUNITY,
                'user': {'id': 'alex', 'username': 'alex'},
            }],
            'game_tables': [table()] if os.path.exists('/tmp/invite') else [],
            'photos_size': 0,
            'community_games': [{
                'user_id': 'alex', 'game_id': '1', 'name': 'Brass', 'image_url': None,
                'min_players': 2, 'max_players': 4, 'minutes': 60, 'is_expansion': False,
                'base_game_id': None,
            }],
            'community_plays': {'is_shared': True, 'plays': [{
                'recorder_id': 'alex', 'play_id': str(index), 'game_id': '1',
                'game_name': 'Brass', 'image_url': None, 'is_coop': False, 'is_lowest': False,
                'played_at': f'2026-01-0{index + 1}T12:00:00Z', 'seconds': 60,
                'players': [
                    {'user_id': 'alex', 'username': 'alex', 'points': 2},
                    {'user_id': 'blake', 'username': 'blake', 'points': 1},
                ],
            } for index in range(3)]},
        }
        is_function = '/rpc/' in url.path
        body = json.dumps(answers.get(name, None if is_function else [])).encode()
        self.send_response(200)
        self.send_header('content-type', 'application/json; charset=utf-8')
        self.send_header('content-length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)
        with open('/tmp/requests.txt', 'a') as log:
            log.write(f'{self.command} {url.path}\n')

    do_GET = do_POST = answer

    def log_message(self, *_):
        pass


ThreadingHTTPServer(('0.0.0.0', 8000), Handler).serve_forever()
