#!/usr/bin/env python3
"""MegaMix LAN bot: a stand-in second player for testing LAN multiplayer alone on one PC.
It speaks the protocol of source/backend/Lan.hx and LanProto.hx (TCP lines of tab-separated fields; UDP lobby announcements),
plays no audio, and plays the song's real chart on a song clock: its side's notes, hit or missed, at their times, to the song's end.
See README.md. test_lanbot.py tests it (and so the protocol) against a second bot."""
import argparse, json, os, queue, random, re, socket, struct, subprocess, threading, time

PORT, FIND_PORT, TAG = 7766, 7767, 'MEGAMIXLAN3'  # as Lan.hx and LanProto.hx
SPEEDS = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2]  # as LobbyState.hx
WIN_BY = ['score', 'accuracy', 'misses', 'competitive']
BUSY = ('loading', 'waiting', 'playing', 'paused', 'dead', 'done')  # LanProto.BUSY: the other player is still in a song
PAUSE_HOLD, RESUME_IN = 2, 3  # seconds, as Lan.hx
START_LEAD, LOAD_TIMEOUT, FINAL_TIMEOUT = 0.4, 90, 20
COUNTDOWN_BEATS = 5
SEEK_DRIFT, STILL_DRIFT = 200, 8  # ms
HERE = os.path.dirname(os.path.abspath(__file__))
now = time.perf_counter  # a clock that doesn't jump, as the game's Timer.stamp()

# each message's fields after its name (LanProto.SHAPES): s text, i whole number, n number
SHAPES = {'hello': 'sss', 'bye': '', 'ping': 'n', 'pong': 'nnn', 'library': 's', 'icon': 's', 'settings': 's', 'side': 's', 'ask': 'ss',
          'doing': 's', 'pick': '', 'wheel': 'iss', 'song': 'isssn', 'missing': 'is', 'cant': 'is', 'quit': 'i', 'ready': 'i',
          'go': 'in', 'pos': 'inn', 's': 'iiin', 'final': 'iiin', 'pausing': 'ii', 'pause': 'in', 'resume': 'i', 'go3': 'inn', 'desync': 'i',
          'note': 'iini', 'skip': 'i', 'ring': 'iin', 'getmod': 'si',
          'roster': 'si', 'from': 'is'}  # a lobby of more than two: the bot only follows the host's own messages (a game host also tells it its side)


def valid(m):
    """LanProto.valid: a known message with every field it needs"""
    shape = SHAPES.get(m[0]) if m else None
    if shape is None or len(m) < len(shape) + 1:
        return False
    for kind, field in zip(shape, m[1:]):
        if kind == 'i' and not re.fullmatch(r'-?\d+', field.strip()):
            return False
        if kind == 'n':
            try:
                f = float(field)
            except ValueError:
                return False
            if f != f or f in (float('inf'), float('-inf')):
                return False
    return True


def song_path(name):  # Paths.formatToSongPath
    name = re.sub(r'[~&\\;:<>#]', '-', name.replace(' ', '-'))
    return re.sub(r'[.,\'"%?!]', '', name).lower()


def stat_value(stats, win_by):  # LanProto.value
    score, misses, accuracy = stats
    return accuracy if win_by == 'accuracy' else -misses if win_by == 'misses' else score


def points(a, b, win_by):  # how many of the stats the rule goes by that a beats b in
    return sum(stat_value(a, w) > stat_value(b, w) for w in (WIN_BY[:3] if win_by == 'competitive' else [win_by]))


class Clock:
    """LanClock: the other PC's clock from pings' four times; the shortest round trip of the last 12 says the offset"""

    def __init__(self):
        self.samples, self.offset, self.rtt = [], 0.0, 0.0

    @property
    def known(self):
        return bool(self.samples)

    def add(self, t0, t1, t2, t3):
        trip = (t3 - t0) - (t2 - t1)
        if not 0 <= trip <= 0.5 or t3 - t0 > 5:
            return False
        self.samples = (self.samples + [(((t1 - t0) + (t2 - t3)) / 2, trip)])[-12:]
        self.offset, self.rtt = min(self.samples, key=lambda s: s[1])
        return True

    def to_local(self, theirs):
        return theirs - self.offset


def ogg_length_ms(path):
    """An Ogg Vorbis file's length, from its last page's granule position and its sample rate"""
    try:
        with open(path, 'rb') as h:
            head = h.read(4096)
            h.seek(0, 2)
            h.seek(max(0, h.tell() - 65536))
            tail = h.read()
        i = head.find(b'\x01vorbis')
        last = tail.rfind(b'OggS')
        if i < 0 or last < 0:
            return None
        rate = struct.unpack_from('<I', head, i + 12)[0]
        granule = struct.unpack_from('<q', tail, last + 6)[0]
        return granule / rate * 1000 if rate > 0 and granule > 0 else None
    except (OSError, struct.error):
        return None


def load_chart(game, folder, song, diff):
    """The song's chart as the bot plays it: {bpm, notes: {'bf': [ms], 'dad': [ms]}, lanes and holds (ms) index for index with notes, end (ms), codename}, or None if it isn't found"""
    if not game:
        return None
    s, d = song_path(song), song_path(diff)
    root = os.path.join(game, 'mods', folder) if folder else os.path.join(game, 'assets')
    # a Codename song: songs/<song>/charts/<difficulty>.json, its BPM in meta.json, its audio in song/; its folder can differ from its name (broadcast-1 is SILENT KNIGHT)
    named = []
    if folder and os.path.isdir(os.path.join(root, 'songs')):
        for f in sorted(os.listdir(os.path.join(root, 'songs'))):
            try:
                with open(os.path.join(root, 'songs', f, 'meta.json'), encoding='utf-8') as h:
                    meta = json.load(h)
                if song in (meta.get('name'), meta.get('displayName')):
                    named.append(f)
            except (OSError, ValueError, AttributeError):
                pass
    for name in dict.fromkeys([song, s] + named):
        base = os.path.join(root, 'songs', name)
        chart_file = os.path.join(base, 'charts', f'{d}.json')
        if folder and os.path.isfile(chart_file):
            try:
                with open(chart_file, encoding='utf-8') as h:
                    data = json.load(h)
                with open(os.path.join(base, 'meta.json'), encoding='utf-8') as h:
                    bpm = float(json.load(h).get('bpm') or 100)
            except (OSError, ValueError):
                return None
            notes = {'bf': [], 'dad': []}
            for line in data.get('strumLines') or []:
                side = {0: 'dad', 1: 'bf'}.get(line.get('type'))
                if side:
                    notes[side] += [(float(n['time']), int(n.get('id') or 0) % 4, float(n.get('sLen') or 0))
                                    for n in line.get('notes') or [] if 'time' in n]
            audio = [os.path.join(base, 'song', f'Inst-{d}.ogg'), os.path.join(base, 'song', 'Inst.ogg')]
            return finish_chart(bpm, notes, audio, True)
    # a Psych song: data/<song>/<song>-<difficulty>.json (<song>.json for Normal), its audio in songs/<song>/
    data_dir = os.path.join(root, 'data', s) if folder else os.path.join(game, 'assets', 'shared', 'data', s)
    for f in (f'{s}-{d}.json', f'{s}.json'):
        try:
            with open(os.path.join(data_dir, f), encoding='utf-8') as h:
                data = json.load(h)
        except (OSError, ValueError):
            continue
        chart = data['song'] if isinstance(data.get('song'), dict) else data
        v1 = str(chart.get('format', '')).startswith('psych_v1')  # its first four lanes are always the player's
        notes = {'bf': [], 'dad': []}
        for section in chart.get('notes') or []:
            for n in section.get('sectionNotes') or []:
                try:
                    t, lane = float(n[0]), int(n[1])
                except (TypeError, ValueError, IndexError):
                    continue
                if not 0 <= lane < 8:
                    continue
                player = lane < 4 if v1 or section.get('mustHitSection') else lane >= 4
                hold = float(n[2]) if len(n) > 2 and isinstance(n[2], (int, float)) else 0.0
                notes['bf' if player else 'dad'].append((t, lane % 4, hold))
        audio = [os.path.join(root, 'songs', s, f'Inst-{d}.ogg'), os.path.join(root, 'songs', s, 'Inst.ogg')]
        return finish_chart(float(chart.get('bpm') or 100), notes, audio, False)
    return None


def finish_chart(bpm, notes, audio, codename):
    """notes: {side: [(ms, lane 0-3, hold ms)]}, split into the chart's notes, lanes and holds, sorted by time, index for index"""
    chart = {'bpm': bpm, 'codename': codename, 'notes': {}, 'lanes': {}, 'holds': {}}
    for side, ns in notes.items():
        ns.sort()
        chart['notes'][side], chart['lanes'][side], chart['holds'][side] = [[n[i] for n in ns] for i in range(3)]
    end = next((length for length in map(ogg_length_ms, [a for a in audio if os.path.isfile(a)]) if length), None)
    if end is None:  # no audio: a little after the last note
        end = max([0.0] + chart['notes']['bf'] + chart['notes']['dad']) + 1500
    chart['end'] = end
    return chart


class Bot:
    auto_pick = None  # --pick
    def __init__(self, name, game, auto=False, log=print, port=PORT, find_port=FIND_PORT):
        self.name, self.game, self.auto, self.log = name, game, auto, log
        self.port, self.find_port = port, find_port
        try:
            with open(os.path.join(game or '', 'version.txt'), encoding='utf-8') as h:
                self.version = h.read().strip().lstrip('v') or 'development'
        except OSError:
            self.version = 'development'
        self.icon = '|icon-dad'
        self.settings = {'speed': 1, 'winBy': 'competitive'}
        self.miss_rate = 0.03
        self.load_time = 1.0  # seconds it pretends to take to load a song
        self.known = ['/Bopeebo/Hard']  # folder/Song/Difficulty: songs the game can start; the human's picks join it
        self.inbox = queue.Queue()
        self.sock = self.server = None
        self.announcer = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.hosting = self.connected = False
        self.gen = 0
        self.status = self.result = ''
        self.songs_played = 0
        self.quit = False
        self.judged = []
        self.drifts = []  # as the joiner: how far its clock was from the host's, ms, each time it checked
        self.clear()

    # ___ connection ___

    def clear(self):
        self.connected = False
        self.rival_name, self.rival_icon, self.rival_doing, self.rival_stats = '', '|face', '', None
        self.rival_is_bot = False
        self.opponent, self.doing, self.last_ping, self.last_announce = False, '', 0.0, 0.0
        self.getmod_steps = []
        self.my_final = self.rival_final = self.finished_at = None  # no song yet (--getmod's first is never loaded)
        self.rival_stats = None
        self.clock_sync = Clock()
        self.seq, self.guest_picks, self.speed = 0, False, 1.0
        self.phase = 'lobby'  # lobby, loading, waiting, playing, done
        self.paused = False
        self.wheel_at = None
        self.auto_step, self.auto_time = 0, 0.0

    def host(self):
        self.disconnect()
        try:
            s = socket.socket()
            s.bind(('127.0.0.1', self.port))  # one PC: no firewall prompt, and the game connects to where the announcement came from
            s.listen(1)
        except OSError as e:
            self.status = f'Could not open a lobby on port {self.port} ({e}). Is a game hosting one?'
            self.log(self.status)
            return
        self.server, self.hosting = s, True
        g = self.gen

        def accept():
            while True:
                try:
                    c, _ = s.accept()
                except OSError:
                    return
                self.inbox.put((g, 'accepted', c))
        threading.Thread(target=accept, daemon=True).start()
        self.status = f'Lobby open as "{self.name}". In the game: Multiplayer > Join Lobby'
        self.log(self.status)

    def join(self, ip='127.0.0.1'):
        self.disconnect()
        self.hosting = False
        g = self.gen
        self.status = f'Looking for a lobby at {ip}. In the game: Multiplayer > Create Lobby'
        self.log(self.status)

        def connect():
            while g == self.gen:
                try:
                    c = socket.create_connection((ip, self.port), timeout=2)
                    c.settimeout(None)
                    self.inbox.put((g, 'connected', c))
                    return
                except OSError:
                    time.sleep(1)
        threading.Thread(target=connect, daemon=True).start()

    def disconnect(self):
        """Says bye and closes everything: the lobby too"""
        if self.connected:
            self.send('bye')
        self.gen += 1
        for s in (self.sock, self.server):
            if s:
                try:
                    s.close()
                except OSError:
                    pass
        self.sock = self.server = None
        self.hosting = False
        self.clear()

    def kick(self):
        """Leaves the match; a hosted lobby stays open for the next one"""
        if self.connected:
            self.send('bye')
            self.lost('You left')

    def start(self, sock):
        self.sock, self.connected = sock, True
        self.seq, self.guest_picks, self.clock_sync, self.last_ping = 0, False, Clock(), 0.0
        sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        g = self.gen

        def read():  # each line's arrival is timed here, as the game's reading thread does, for the pings
            try:
                for line in sock.makefile('r', encoding='utf-8', errors='replace', newline='\n'):
                    self.inbox.put((g, 'msg', line.rstrip('\r\n').split('\t'), sock, now()))
            except (OSError, ValueError):
                pass
            self.inbox.put((g, 'lost', sock))
        threading.Thread(target=read, daemon=True).start()
        self.said_hello = False
        if not self.hosting:  # a hosting bot answers the guest's hello with its version, so the game shows no version warning
            self.say_hello()
        self.log('Connected; waiting for hello')

    def say_hello(self):
        if not self.said_hello:
            self.said_hello = True
            self.send('hello', self.name, self.version, self.icon, 'bot', TAG)  # 'bot': the game keeps the song's time, even as the guest; TAG: the protocol

    def lost(self, why=None):
        if self.sock:
            try:
                self.sock.close()
            except OSError:
                pass
        self.sock = None
        who = self.rival_name or 'The other player'
        self.clear()
        self.status = why or (f'{who} left.' + (' The lobby is still open' if self.hosting else ''))
        self.log(self.status)
        if self.auto and self.songs_played:
            self.quit = True

    def send(self, *parts):
        if not self.sock:
            return
        line = '\t'.join(str(p).replace('\t', ' ').replace('\r', ' ').replace('\n', ' ') for p in parts) + '\n'
        try:
            self.sock.sendall(line.encode('utf-8'))
        except OSError:
            self.lost()

    def set_doing(self, what):
        if what != self.doing:
            self.doing = what
            self.send('doing', what)

    # ___ lobby buttons ___

    def swap_sides(self):
        if not self.hosting:
            self.send('ask', 'swap', 'yes')  # the host decides
            return
        self.opponent = not self.opponent
        self.send('side', 'bf' if self.opponent else 'opponent')  # theirs

    def set_icon(self, spec):
        self.icon = spec if '|' in spec else '|' + spec
        self.send('icon', self.icon)

    def set_settings(self, speed=None, win_by=None):
        if not self.hosting:
            return
        if speed is not None:
            self.settings['speed'] = speed
        if win_by is not None:
            self.settings['winBy'] = win_by
        self.send('settings', json.dumps(self.settings))

    def can_pick(self):
        """LanProto.mayPick: the host, unless it handed the pick over; the guest only with it; not while the other is in a song"""
        return self.connected and self.phase in ('lobby', 'done') and (not self.guest_picks if self.hosting else self.guest_picks) \
            and self.rival_doing not in BUSY

    def pass_pick(self):
        if self.hosting and self.connected and not self.guest_picks:
            self.guest_picks = True
            self.send('pick')
            self.log(f'{self.rival_name} picks the next song')

    def pick_song(self, spec):
        parts = spec.strip().split('|' if '|' in spec else '/')  # | for a mod folder with / in it (Vs Sonic/packs/...)
        if len(parts) < 3 or not self.connected:
            self.status = 'A song is folder/Song/Difficulty, e.g. /Bopeebo/Hard (the folder is empty for the base game)'
            return False
        if not self.can_pick():
            self.status = 'Not yours to pick now'
            return False
        folder, song, diff = parts[0], ('|' if '|' in spec else '/').join(parts[1:-1]), parts[-1]
        chart = load_chart(self.game, folder, song, diff)
        self.seq += 1
        if not self.hosting:
            self.guest_picks = False
        speed = 1 if chart and chart['codename'] else self.settings['speed']  # Codename songs play at 1x
        self.send('song', self.seq, folder, song, diff, speed)
        self.new_song(folder, song, diff, speed)
        return True

    def spin_wheel(self):
        if not self.can_pick():
            return
        pick = random.randrange(len(self.known))
        names = [s.split('/')[1] for s in self.known]
        self.send('wheel', pick, json.dumps(names), f"{self.name}'s songs")
        self.wheel_at, self.wheel_song = now() + 5.6, self.known[pick]  # their wheel spins 4 s and shows the pick 1.5 s
        self.log(f'Spun the wheel: {self.wheel_song}')

    # ___ a song ___

    def new_song(self, folder, song, diff, speed):
        spec = f'{folder}/{song}/{diff}'
        if spec in self.known:
            self.known.remove(spec)
        self.known.insert(0, spec)
        self.song, self.speed = spec, speed
        self.phase, self.load_at = 'loading', now() + self.load_time
        self.sent_ready = self.rival_ready = False
        self.go_at = self.both_ready_at = self.host_pos = None
        self.wait_since = now()
        self.paused = self.want_resume = self.rival_wants_resume = self.rival_pausing = False
        self.pausing_since = self.resume_at = self.resume_pos = self.pause_pos = self.rival_pause_pos = None
        self.next_note, self.hit_value, self.score, self.misses = 0, 0.0, 0, 0
        self.judged = []  # (note index, hit, rating) as play_notes judges them, for the preview
        self.my_final = self.rival_final = self.finished_at = None
        self.rival_stats, self.last_s, self.last_stats, self.last_pos = None, None, 0.0, 0.0
        self.result = ''
        self.chart = load_chart(self.game, folder, song, diff)
        self.bpm = self.chart['bpm'] if self.chart else 100
        self.set_clock(0, False)
        self.set_doing('loading')
        self.log(f'Song {self.seq}: {spec} at {speed}x ' + (f"(bpm {self.bpm}, {len(self.my_notes())} notes, ends at {self.chart['end'] / 1000:.1f} s)" if self.chart else '(chart not found: --game)'))

    def my_notes(self):
        return self.chart['notes']['dad' if self.opponent else 'bf'] if self.chart else []

    def clock(self):
        """Song time in ms, as the game's (Codename: without the player's offset)"""
        if self.clock_running:
            return self.pos_ms + (now() - self.pos_at) * 1000 * self.speed
        return self.pos_ms

    def set_clock(self, ms, running, at=None):
        self.pos_ms, self.pos_at, self.clock_running = ms, now() if at is None else at, running

    def accuracy(self):
        notes = self.next_note
        return int(self.hit_value / notes * 10000) / 100 if notes else 0

    def rank(self):  # ResultsState.rankFor (it gets no bads or shits)
        a = self.hit_value / self.next_note if self.next_note else 0
        return 'PERFECT' if self.misses == 0 else 'EXCELLENT' if a >= 0.9 else 'GREAT' if a >= 0.8 else 'GOOD' if a >= 0.6 else 'SHIT'

    def play_notes(self):
        """Its side's notes as the song clock passes them: hits (mostly sicks), and a miss now and then"""
        notes, t = self.my_notes(), self.clock()
        if not self.chart:  # no chart: made-up notes, 2.5 a second
            notes = [i * 400.0 for i in range(int(max(0, t) / 400) + 1)]
        while self.next_note < len(notes) and notes[self.next_note] <= t:
            self.next_note += 1
            hit = random.random() >= self.miss_rate
            if self.chart:  # the game shows each as it's played
                i = self.next_note - 1
                self.send('note', self.seq, int(hit), f'{notes[i]:.2f}', self.chart['lanes']['dad' if self.opponent else 'bf'][i])
            if not hit:
                self.misses += 1
                self.score -= 10
                self.judged.append((self.next_note - 1, False, 'miss'))
            elif self.miss_rate == 0 or random.random() < 0.9:
                self.score += 350
                self.hit_value += 1
                self.judged.append((self.next_note - 1, True, 'sick'))
            else:
                self.score += 200
                self.hit_value += 0.67
                self.judged.append((self.next_note - 1, True, 'good'))

    def start_pause(self):
        """As holding the pause key: the other game shows it for 2 s, then both pause"""
        if self.phase == 'playing' and not self.paused and self.pausing_since is None:
            self.pausing_since = now()
            self.send('pausing', self.seq, 1)

    def do_pause(self):
        self.pausing_since = None
        self.pause_pos = self.clock()
        self.set_clock(self.pause_pos, False)
        self.paused, self.paused_at, self.want_resume, self.resume_at, self.resume_pos = True, now(), False, None, None
        self.host_pos = None
        self.send('pause', self.seq, f'{self.pause_pos:.3f}')
        self.set_doing('paused')
        self.log(f'Paused at {self.pause_pos:.0f} ms')

    def ready_to_resume(self):
        if not self.paused or self.want_resume:
            return
        self.want_resume = True
        self.send('resume', self.seq)
        self.check_resume()

    def check_resume(self):
        if not self.paused or not self.want_resume or self.resume_at is not None:
            return
        if not self.connected or self.rival_doing in ('dead', 'done', 'menus', 'loading', ''):
            self.resume_at, self.resume_pos = now() + RESUME_IN, self.pause_pos
        elif self.rival_wants_resume and self.hosting:  # the host says when and where, so both go on together from the earlier spot
            self.resume_pos = min(p for p in (self.pause_pos, self.rival_pause_pos) if p is not None)
            self.resume_at = now() + RESUME_IN
            self.send('go3', self.seq, f'{self.resume_at:.6f}', f'{self.resume_pos:.3f}')

    def resumed(self):
        pos = self.resume_pos if self.resume_pos is not None else self.pause_pos
        pos += max(0.0, now() - self.resume_at) * 1000 * self.speed
        self.paused = self.want_resume = self.rival_wants_resume = False
        self.resume_at = self.pause_pos = self.rival_pause_pos = self.resume_pos = self.host_pos = None
        self.set_clock(pos, True)
        self.last_pos = 0.0
        self.set_doing('playing')
        self.log(f'Resumed at {pos:.0f} ms')

    def finish(self):
        """The song's end: how it went, for both results"""
        self.set_clock(self.clock(), False)
        self.phase, self.finished_at = 'done', now()
        self.songs_played += 1
        self.my_final = (self.score, self.misses, self.accuracy())
        self.send('final', self.seq, *self.my_final, self.rank())
        self.set_doing('done')
        if self.drifts:
            d = sorted(abs(x) for x in self.drifts)
            self.log(f'Drift from the host: median {d[len(d) // 2]:.1f} ms, 95% under {d[int(len(d) * 0.95)]:.1f} ms, most {d[-1]:.1f} ms ({len(d)} checks)')
        self.log(f'Finished: {self.score} / {self.misses} miss / {self.accuracy()}%; waiting for theirs')

    def results(self):
        """Both final results (or what's known of theirs, once they're gone or it took too long): who won"""
        me = self.my_final
        line = f'LAST SONG (by {self.settings["winBy"]}): {self.name} {me[0]} / {me[1]} miss / {me[2]}%'
        r = self.rival_final or self.rival_stats
        if r:
            mine, theirs = points(me, r, self.settings['winBy']), points(r, me, self.settings['winBy'])
            line += f', {self.rival_name} {r[0]} / {r[1]} miss / {r[2]}%' + ('' if self.rival_final else ' (not their final)') + ' - ' + \
                ('a tie' if mine == theirs else f'{self.name} won' if mine > theirs else f'{self.rival_name} won') + (f' {mine}-{theirs}' if self.settings['winBy'] == 'competitive' else '')
        self.result = line
        self.log('Results: ' + line)

    def leave_song(self):
        if self.phase in ('loading', 'waiting', 'playing'):
            self.send('quit', self.seq)
        self.phase = 'lobby'
        self.set_doing('menus')

    def abort(self, why):
        self.status = why
        self.phase = 'lobby'
        self.set_doing('menus')
        self.log(why)

    # ___ messages ___

    def message(self, m, arrived):
        if not valid(m):
            self.log('dropped a malformed message: ' + ' '.join(m)[:80])
            return
        k, a = m[0], m[1:]
        if k not in ('ping', 'pong', 'pos', 's'):
            self.log('<- ' + ' '.join(m)[:200])
        # LanProto.current: a song's messages only for this song; a song, a wheel or the pick only from who picks
        if k == 'song' and not (int(a[0]) > self.seq and (not self.hosting or self.guest_picks)):
            return
        if k == 'pick' and self.hosting or k == 'wheel' and self.hosting != self.guest_picks:
            return
        if SHAPES[k][:1] == 'i' and k not in ('song', 'wheel') and int(a[0]) != self.seq:
            return
        num = float
        if k == 'hello':
            first = not self.rival_name
            self.rival_name, self.rival_icon = a[0], a[2] or '|face'
            self.rival_is_bot = len(a) > 3 and a[3] == 'bot'
            if not self.said_hello:
                self.version = a[1] or self.version
            self.opponent = not self.hosting
            self.say_hello()
            if first:
                self.set_doing('menus')
            if self.hosting:
                self.send('settings', json.dumps(self.settings))
            self.status = f'Playing with {self.rival_name}'
            self.auto_step, self.auto_time = 1, now()
        elif k == 'ping':
            self.send('pong', a[0], f'{arrived:.6f}', f'{now():.6f}')
        elif k == 'pong':
            self.clock_sync.add(num(a[0]), num(a[1]), num(a[2]), arrived)
        elif k == 'pick':
            self.guest_picks = True
            self.status = f'{self.rival_name} lets you pick the next song'
            self.auto_time = now()
        elif k == 'song' and getattr(self, 'fake_getmod', False):  # --getmod: as a game without the song's mod, which downloads it and says so
            self.fake_getmod = False
            self.seq = int(a[0])
            self.send('missing', self.seq, a[2])
            t = now()
            self.getmod_steps = [(t + 0.5, 'asking', 0), (t + 1.5, 'downloading', 50), (t + 3, 'done', 100)]
            self.log(f'Pretends not to have {a[1]}: says missing, downloads, done')
        elif k == 'song':
            self.guest_picks = False
            self.seq = int(a[0])
            if self.phase in ('loading', 'waiting', 'playing'):
                self.log('Left the song for theirs')
            self.new_song(a[1], a[2], a[3], max(0.25, min(4, num(a[4]))))
        elif k == 'missing':
            self.abort(f'{self.rival_name} does not have {a[1]}')
        elif k == 'cant':
            self.abort(f'{self.rival_name} could not load {a[1]}')
        elif k == 'quit':
            if self.phase in ('loading', 'waiting', 'playing'):
                self.abort(f'{self.rival_name} left the song')
        elif k == 'ready':
            self.rival_ready = True
        elif k == 'go':
            if not self.hosting:
                self.go_at = self.clock_sync.to_local(num(a[1])) if self.clock_sync.known else now() + START_LEAD
        elif k == 'pos':  # I'm the joiner: the host's clock is the song's
            if not self.leads() and self.clock_sync.known:  # the game's song is the clock, whoever hosts: it runs the intros and cutscenes the bot can't
                self.host_pos = (self.clock_sync.to_local(num(a[1])), num(a[2]))
        elif k == 's':
            if not self.rival_final:
                self.rival_stats = (int(a[1]), int(a[2]), num(a[3]))
        elif k == 'final':
            self.rival_final = self.rival_stats = (int(a[1]), int(a[2]), num(a[3]))
        elif k == 'doing':
            self.rival_doing = a[0]
            if a[0] != 'playing':
                self.rival_pausing = False
            if self.phase == 'done' and a[0] == 'menus' and self.result:
                self.phase = 'lobby'
                self.set_doing('menus')
            if self.phase == 'playing':
                self.check_resume()
        elif k == 'pausing':
            self.rival_pausing = a[1] == '1'
        elif k == 'pause':
            self.rival_pause_pos = num(a[1])
            self.rival_pausing = False
            if self.phase == 'playing' and not self.paused:
                self.rival_wants_resume = False
                self.do_pause()
        elif k == 'resume':
            self.rival_wants_resume = True
            self.check_resume()
        elif k == 'go3':
            if self.paused and self.resume_at is None:
                self.resume_at = self.clock_sync.to_local(num(a[1])) if self.clock_sync.known else now() + RESUME_IN
                self.resume_pos = num(a[2])
        elif k == 'library':  # every song they have: I "have" the same ones, so their Freeplay keeps them all
            try:
                songs = json.loads(a[0]).get('songs') or []
            except (ValueError, AttributeError):
                songs = []
            self.log(f'Their song list: {len(songs)} songs')
            self.send('library', json.dumps({'favorites': [], 'songs': songs}))
        elif k == 'wheel':
            try:
                self.status = f'{self.rival_name} spun the wheel: {json.loads(a[1])[int(a[0])]}'
            except (ValueError, IndexError, TypeError):
                pass
        elif k == 'icon':
            self.rival_icon = a[0]
        elif k == 'settings':
            try:
                s = json.loads(a[0])
                if 0.25 <= float(s['speed']) <= 4 and s['winBy'] in WIN_BY:
                    self.settings = {'speed': float(s['speed']), 'winBy': s['winBy']}
            except (ValueError, KeyError, TypeError):
                pass
        elif k == 'ask':
            if self.hosting and a[1] == 'yes':
                self.swap_sides() if a[0] == 'swap' else self.pass_pick()
        elif k == 'side':
            self.opponent = a[0] == 'opponent'
        elif k == 'bye':
            self.lost()

    # ___ each frame ___

    def tick(self):
        t = now()
        while not self.inbox.empty():
            g, kind, *rest = self.inbox.get()
            if g != self.gen:
                if isinstance(rest[0], socket.socket) and rest[0] is not self.sock:
                    rest[0].close()
                continue
            if kind == 'accepted':
                if self.connected or self.phase in ('loading', 'waiting', 'playing'):
                    rest[0].close()  # 1v1, and not into a song that's on
                else:
                    self.start(rest[0])
            elif kind == 'connected':
                self.start(rest[0])
            elif kind == 'lost' and rest[0] is self.sock:
                self.lost()
            elif kind == 'msg' and rest[1] is self.sock:
                self.message(rest[0], rest[2])

        if self.hosting and not self.connected and now() - self.last_announce > 1.5:
            self.last_announce = now()
            try:
                self.announcer.sendto('\t'.join([TAG, self.name, self.version]).encode('utf-8'), ('127.0.0.1', self.find_port))
            except OSError:
                pass
        if not self.connected:
            return
        if t - self.last_ping > 0.5:
            self.last_ping = now()
            self.send('ping', f'{self.last_ping:.6f}')
        while self.getmod_steps and t >= self.getmod_steps[0][0]:
            _, what, pct = self.getmod_steps.pop(0)
            self.set_doing('downloading' if what != 'done' else 'menus')
            self.send('getmod', what, pct)
        if self.wheel_at and t >= self.wheel_at:
            self.wheel_at = None
            self.pick_song(self.wheel_song)

        if self.phase == 'loading' and t >= self.load_at:
            self.phase = 'waiting'
            self.set_doing('waiting')
        if self.phase == 'waiting':
            self.wait_to_start(t)
        if self.phase == 'playing':
            if self.pausing_since is not None and t - self.pausing_since >= PAUSE_HOLD:
                self.do_pause()
            if self.paused:
                self.check_resume()
                if self.auto and not self.want_resume and t - self.paused_at > 1.5:
                    self.ready_to_resume()
                if self.resume_at is not None and now() >= self.resume_at:
                    self.resumed()
            else:
                self.follow_host()
                self.play_notes()
                if self.leads() and self.chart and now() - self.last_pos > 0.25:  # only against another bot: a game keeps the time
                    self.last_pos = now()
                    self.send('pos', self.seq, f'{self.last_pos:.6f}', f'{self.clock():.3f}')
                if self.chart and self.clock() >= self.chart['end']:
                    self.finish()
            if self.phase == 'playing' and t - self.last_stats > 0.25:
                self.last_stats = t
                s = (self.score, self.misses, self.accuracy())
                if s != self.last_s:
                    self.last_s = s
                    self.send('s', self.seq, *s)
        if self.phase == 'done' and not self.result:
            if self.rival_final or self.rival_doing not in ('waiting', 'playing', 'paused') or t - self.finished_at > FINAL_TIMEOUT:
                self.results()
        if self.auto:
            self.autoplay(t)

    def wait_to_start(self, t):
        """Loaded: ready, the host's go (when, on its clock), then the countdown at that moment"""
        if not self.sent_ready:
            self.sent_ready = True
            self.send('ready', self.seq)
        if self.rival_ready and self.both_ready_at is None:
            self.both_ready_at = t
        if self.hosting and self.both_ready_at is not None and self.go_at is None:
            self.go_at = now() + START_LEAD + self.clock_sync.rtt
            self.send('go', self.seq, f'{self.go_at:.6f}')
        if self.go_at is not None and now() >= self.go_at:
            self.phase = 'playing'
            self.started_at = self.go_at
            # the countdown is 5 beats; held until the game's song tells where it is (a mod's intro can come first)
            self.set_clock(-COUNTDOWN_BEATS * 60000 / self.bpm, self.leads(), at=self.go_at)
            self.set_doing('playing')
            self.log(f'Started together (late by {(now() - self.go_at) * 1000:.1f} ms)')
        elif not self.rival_ready and t - self.wait_since > LOAD_TIMEOUT:
            self.send('quit', self.seq)
            self.abort(f'{self.rival_name} took too long to load the song')

    def leads(self):
        """Whether this bot keeps the song's time: never against a game, as the host against another bot"""
        return self.hosting and self.rival_is_bot

    def follow_host(self):
        """The game's song position, sent with the time on its clock, says where mine should be now"""
        if not self.host_pos:
            if not self.clock_running and self.go_at is not None and now() - self.go_at > 2:  # a game before 0.0.70-b5 sends none as the guest: from go, as then
                self.set_clock(-COUNTDOWN_BEATS * 60000 / self.bpm, True, at=self.go_at)
            return
        at, pos = self.host_pos
        drift = pos + (now() - at) * 1000 * self.speed - self.clock()
        if now() - at < 0.3:  # a fresh one: what the game's sync would see
            self.drifts.append(drift)
        if abs(drift) > STILL_DRIFT or not self.clock_running:  # no audio to keep smooth: just its clock; the first one starts it
            self.set_clock(self.clock() + drift, True)

    def autoplay(self, t):
        """--auto, for tests: as host, sets the rules, spins the wheel, pauses a second into the song; always readies to resume;
        as guest, picks a song if handed the pick"""
        if not self.hosting:
            if self.guest_picks and self.can_pick() and t - self.auto_time > 1:
                self.pick_song(self.known[0])
            return
        if self.auto_step == 1 and t - self.auto_time > 1:
            self.auto_step = 2
            self.set_settings(1.25, 'accuracy')
        elif self.auto_step == 2 and t - self.auto_time > 3:
            self.auto_step = 3
            self.pick_song(self.auto_pick) if self.auto_pick else self.spin_wheel()
        elif self.auto_step == 3 and self.phase == 'playing' and t - self.started_at > 1:
            self.auto_step = 4
            self.start_pause()


def pin_windows(pid):
    """Keeps a program's windows on top of the others, without giving them the keyboard (Windows only)"""
    if os.name != 'nt':
        return
    import ctypes
    from ctypes import wintypes as w
    user32 = ctypes.windll.user32
    user32.SetWindowPos.argtypes = [w.HWND, w.HWND, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, w.UINT]

    @ctypes.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)
    def each(window, _):
        owner = w.DWORD()
        user32.GetWindowThreadProcessId(w.HWND(window), ctypes.byref(owner))
        if owner.value == pid and user32.IsWindowVisible(w.HWND(window)) and not user32.GetWindowLongW(w.HWND(window), -20) & 8:  # not yet topmost
            user32.SetWindowPos(window, -1, 0, 0, 0, 0, 0x4013)  # no resize, move or focus; doesn't wait for a game that's loading
        return True
    user32.EnumWindows(each, 0)


def window(bot):
    import tkinter as tk
    from tkinter import ttk
    root = tk.Tk()
    root.title(f'MegaMix LAN bot: {bot.name}')
    root.resizable(False, False)
    root.attributes('-topmost', True)  # over the player's game
    pad = {'padx': 6, 'pady': 3}

    def frame(title):
        f = ttk.LabelFrame(root, text=title)
        f.pack(fill='x', **pad)
        return f

    def label(parent, **kw):
        l = ttk.Label(parent, justify='left', wraplength=460, **kw)
        l.pack(anchor='w', **pad)
        return l

    def buttons(parent, *specs):
        row = ttk.Frame(parent)
        row.pack(anchor='w', **pad)
        out = []
        for text, fn in specs:
            b = ttk.Button(row, text=text, command=fn)
            b.pack(side='left', padx=3)
            out.append(b)
        return row, out

    def pin(game):
        if game.poll() is None:
            pin_windows(game.pid)
            root.after(1000, pin, game)  # its window isn't open yet, and fullscreen undoes it

    def watch():
        """A second copy of the game takes this bot's place: BotPlayer.hx"""
        exe = os.path.join(bot.game or '', 'MegaMixEngine.exe')
        if not os.path.isfile(exe):
            bot.status = 'There is no MegaMixEngine.exe in the game folder: start the bot with --game "<game folder>"'
            return
        with open(exe, 'rb') as h:
            if b'MEGAMIX_BOT' not in h.read():  # it would start as an ordinary game, and save over the player's
                bot.status = 'This game is too old to be the bot: update it first'
                return
        role = '1' if bot.hosting else 'join'
        bot.disconnect()  # frees the port
        game = subprocess.Popen([exe], cwd=bot.game, env={
            **os.environ, 'MEGAMIX_BOT': role, 'MEGAMIX_BOT_MISS': str(bot.miss_rate * 100), 'MEGAMIX_LAN_NAME': bot.name,
            'MEGAMIX_LAN_LOOPBACK': '1', 'MEGAMIX_LAN_PORT': str(bot.port), 'ALSOFT_DRIVERS': 'null',  # no sound
            'SDL_WINDOW_ACTIVATE_WHEN_SHOWN': '0', 'SDL_WINDOW_ACTIVATE_WHEN_RAISED': '0'})  # doesn't take the keyboard from the player's game
        pin(game)
        bot.status = ('The bot plays in its own game window now. In yours: Multiplayer > Join Lobby' if role == '1' else
                      'The bot plays in its own game window now, and joins your lobby') + '. Close that window, then Host or Join here, to have this bot back'

    status = label(root, foreground='#a06000')
    lobby = frame('Lobby')
    players = label(lobby, font=('Segoe UI', 10))
    row, (swap, give) = buttons(lobby, ('Swap sides', bot.swap_sides), ('Let them pick next', bot.pass_pick))
    icon = tk.StringVar(value=bot.icon)
    ttk.Label(row, text='   Icon (mod|icon):').pack(side='left')
    ttk.Entry(row, textvariable=icon, width=16).pack(side='left', padx=3)
    ttk.Button(row, text='Set', command=lambda: bot.set_icon(icon.get())).pack(side='left')

    rules = frame('Rules (the host sets them)')
    row = ttk.Frame(rules)
    row.pack(anchor='w', **pad)
    speed, win_by = tk.StringVar(), tk.StringVar()
    ttk.Label(row, text='Song speed').pack(side='left')
    speed_box = ttk.Combobox(row, textvariable=speed, values=[f'{s}x' for s in SPEEDS], width=6, state='readonly')
    speed_box.pack(side='left', padx=4)
    speed_box.bind('<<ComboboxSelected>>', lambda e: bot.set_settings(speed=SPEEDS[speed_box.current()]))
    ttk.Label(row, text='   Winner by').pack(side='left')
    win_box = ttk.Combobox(row, textvariable=win_by, values=WIN_BY, width=12, state='readonly')
    win_box.pack(side='left', padx=4)
    win_box.bind('<<ComboboxSelected>>', lambda e: bot.set_settings(win_by=win_by.get()))

    songs = frame('Next song (folder/Song/Difficulty; the folder is the mod, empty for the base game)')
    row = ttk.Frame(songs)
    row.pack(anchor='w', **pad)
    song = tk.StringVar(value=bot.known[0])
    song_box = ttk.Combobox(row, textvariable=song, width=36)
    song_box.pack(side='left', padx=3)
    pick = ttk.Button(row, text='Pick song', command=lambda: bot.pick_song(song.get()))
    pick.pack(side='left', padx=3)
    wheel = ttk.Button(row, text='Spin the wheel', command=bot.spin_wheel)
    wheel.pack(side='left', padx=3)

    play = frame('In the song')
    row = ttk.Frame(play)
    row.pack(anchor='w', **pad)
    ttk.Label(row, text='Bot misses').pack(side='left')
    miss = tk.Scale(row, from_=0, to=30, orient='horizontal', length=200, label=None, showvalue=True,
                    command=lambda v: setattr(bot, 'miss_rate', int(v) / 100))
    miss.set(int(bot.miss_rate * 100))
    miss.pack(side='left', padx=4)
    ttk.Label(row, text='% of notes (0 = perfect)').pack(side='left')
    song_info = label(play, font=('Consolas', 10))
    _, (pause, resume, leave_song) = buttons(play, ('Pause (holds 2 s)', bot.start_pause), ('Ready to resume', bot.ready_to_resume), ('Leave the song', bot.leave_song))
    buttons(play, ('Watch as the real game', watch))
    result = label(root)
    _, (kick, host, join) = buttons(root, ('Leave / kick', bot.kick), ('Host a lobby', bot.host), ('Join a lobby on this PC', bot.join))

    def side(opp):
        return 'the opponent' if opp else 'BF'

    def refresh():
        bot.tick()
        status.config(text=bot.status)
        me = f'{bot.name} (bot)   icon {bot.icon}' + (f'   plays {side(bot.opponent)}' if bot.connected else '') + ('   HOST' if bot.hosting else '')
        them = 'Waiting for a player...'
        if bot.connected:
            them = f'{bot.rival_name or "..."}   icon {bot.rival_icon}   plays {side(not bot.opponent)}' + ('' if bot.hosting else '   HOST') + f'\n    doing: {bot.rival_doing or "-"}'
            them += '\n    ' + ('The bot picks the next song' if bot.can_pick() else f'Picks: {"the guest" if bot.guest_picks else "the host"}')
        players.config(text=me + '\n' + them)
        rules.config(text='Rules (yours to set)' if bot.hosting else 'Rules (the host sets them)')
        speed.set(f'{bot.settings["speed"]}x'.replace('.0x', 'x'))
        win_by.set(bot.settings['winBy'])
        for w in (speed_box, win_box):
            w.config(state='readonly' if bot.hosting else 'disabled')
        song_box.config(values=bot.known)
        for w in (pick, wheel):
            w.state(['!disabled'] if bot.can_pick() else ['disabled'])
        swap.state(['!disabled'] if bot.connected and bot.phase in ('lobby', 'done') else ['disabled'])
        give.state(['!disabled'] if bot.hosting and bot.connected and not bot.guest_picks else ['disabled'])
        playing = bot.phase == 'playing'
        pause.state(['!disabled'] if playing and not bot.paused and bot.pausing_since is None else ['disabled'])
        resume.state(['!disabled'] if playing and bot.paused and not bot.want_resume else ['disabled'])
        leave_song.state(['!disabled'] if bot.phase in ('loading', 'waiting', 'playing') else ['disabled'])
        kick.state(['!disabled'] if bot.connected else ['disabled'])
        if bot.phase == 'lobby':
            info = 'Not in a song'
        else:
            r = bot.rival_stats
            end = f" of {bot.chart['end'] / 1000:.0f}" if bot.chart else ' (chart not found: --game)'
            info = f'{bot.song}   {bot.phase}   song time {bot.clock() / 1000:.1f}{end} s at {bot.speed}x'
            info += f'\nBOT   {bot.score}  {bot.misses} miss  {bot.accuracy()}%'
            info += f'\n{(bot.rival_name or "RIVAL").upper()[:8]:<6}' + (f'{r[0]}  {r[1]} miss  {r[2]}%' if r else '-')
            if bot.drifts and not bot.hosting:
                info += f'\nDrift from the host: {bot.drifts[-1]:.1f} ms'
            if bot.pausing_since is not None:
                info += f'\nHolding pause: {now() - bot.pausing_since:.1f} / {PAUSE_HOLD}'
            if bot.rival_pausing:
                info += f'\n{bot.rival_name} is pausing...'
            if bot.paused:
                if bot.resume_at is not None:
                    info += f'\nPAUSED. Resuming in {max(0, bot.resume_at - now()):.1f}'
                else:
                    info += '\nPAUSED. ' + ('Waiting for them' if bot.want_resume else 'Press Ready to resume') + (f' ({bot.rival_name} is ready)' if bot.rival_wants_resume else '')
        song_info.config(text=info)
        result.config(text=bot.result)
        root.after(10, refresh)  # a frame's worth: its clock and pings stay close to the game's

    def close():
        bot.disconnect()
        root.destroy()
    root.protocol('WM_DELETE_WINDOW', close)
    refresh()
    root.mainloop()


def main():
    p = argparse.ArgumentParser(description='A bot player for MegaMix LAN play, on one PC')
    p.add_argument('--name', default='Bot')
    p.add_argument('--join', nargs='?', const='127.0.0.1', metavar='IP', help='join a lobby the game hosts, instead of hosting one')
    p.add_argument('--game', default=os.path.normpath(os.path.join(HERE, '..', '..', 'export', 'release', 'windows', 'bin')),
                   help='the game folder: its charts and audio give the notes, BPM and length of each song, its version.txt the version')
    p.add_argument('--miss', type=float, default=3, help='percent of notes the bot misses (0 = perfect)')
    p.add_argument('--auto', action='store_true', help='no window: hosts, sets rules, spins the wheel, pauses once, readies to resume, quits after a song')
    p.add_argument('--port', type=int, default=PORT, help='the match port (lobby announcements use the next one); a test game takes it from MEGAMIX_LAN_PORT')
    p.add_argument('--seconds', type=float, default=180, help='with --auto: give up after this long')
    p.add_argument('--getmod', action='store_true', help='tests: answer the first song picked as a game without its mod that downloads it')
    p.add_argument('--pick', metavar='MOD/SONG/DIFFICULTY', help='with --auto: pick this song instead of spinning the wheel')
    args = p.parse_args()

    def log(text):
        print(time.strftime('%H:%M:%S ') + text, flush=True)
    bot = Bot(args.name, args.game if os.path.isdir(args.game) else None, args.auto, log, args.port, args.port + 1)
    bot.miss_rate = max(0, args.miss) / 100
    bot.auto_pick = args.pick
    bot.fake_getmod = args.getmod
    bot.join(args.join) if args.join else bot.host()
    if not args.auto:
        return window(bot)
    end = time.time() + args.seconds
    while not bot.quit and time.time() < end:
        bot.tick()
        time.sleep(0.002)
    log(f'Done: {bot.songs_played} song(s); last result: {bot.result or "-"}')
    bot.disconnect()


if __name__ == '__main__':
    main()
