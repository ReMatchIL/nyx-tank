#!/usr/bin/env python3
"""Pretends to be the server at home, for the check on the simulated iPhone.

usage: pretend.py <tank.json> <port>
The app asks every few seconds, and after a few answers things start to happen in the tank.
"""
import http.server, json, sys, time

base = json.load(open(sys.argv[1]))
base.pop('feed', None)
asked = 0


def tank():
    t = json.loads(json.dumps(base))
    run, asleep = t['running'], t['asleep']
    if asked > 4:  # mail crashes, the car goes to sleep, a game server wakes up
        run.pop('mail'); t['crashed'] = ['mail']
        run.pop('car'); asleep.append('car')
        asleep.remove('blocks-1'); run['blocks-1'] = 900
    if asked > 9:  # mail is back, the game server is the new whale, one moves out and one moves in
        t['crashed'] = []; run['mail'] = 81
        run['blocks-1'] = 2700
        run.pop('money'); run['photos-2'] = 210
    t['at'] = time.time()
    return t


class Door(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        global asked
        who = self.headers.get('User-Agent', '')
        if who.startswith('NyxTank/'):
            asked += 1
        body = json.dumps(tank()).encode()
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)
        print(time.strftime('%H:%M:%S'), asked, who, flush=True)

    def log_message(self, *_):
        pass


http.server.ThreadingHTTPServer(('0.0.0.0', int(sys.argv[2])), Door).serve_forever()
