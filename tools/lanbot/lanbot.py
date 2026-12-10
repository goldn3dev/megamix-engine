#!/usr/bin/env python3
"""MegaMix LAN bot: a stand-in second player for testing LAN multiplayer alone on one PC.
It speaks the protocol of source/backend/Lan.hx (TCP lines of tab-separated fields; UDP lobby announcements)
and plays no song: it keeps a song clock and makes up hits and misses. See README.md."""
import argparse, json, os, queue, random, re, socket, threading, time

PORT, FIND_PORT, TAG = 7766, 7767, 'MEGAMIXLAN1'  # as Lan.hx
SPEEDS = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2]  # as LobbyState.hx
WIN_BY = ['score', 'accuracy', 'misses']
PAUSE_HOLD, NOTES_PER_SEC = 2, 2.5
HERE = os.path.dirname(os.path.abspath(__file__))


def song_path(name):  # Paths.formatToSongPath
    name = re.sub(r'[~&\\;:<>#]', '-', name.replace(' ', '-'))
    return re.sub(r'[.,\'"%?!]', '', name).lower()


def num(text):  # Std.parseFloat, near enough
    try:
        return float(text)
    except (TypeError, ValueError):
        return 0.0


def find_bpm(game, folder, song, diff):
    """The chart's BPM, for the countdown's length (5 beats): the host's song clock must match the joiner's within 80 ms."""
    if not game:
        return None
    s, d = song_path(song), song_path(diff)
    dirs = [os.path.join(game, 'mods', folder, 'data', s)] if folder else [os.path.join(game, 'assets', 'shared', 'data', s)]
    files = [os.path.join(x, f) for x in dirs for f in (f'{s}-{d}.json', f'{s}.json')]
    if folder:
        files.append(os.path.join(game, 'mods', folder, 'songs', s, 'meta.json'))  # a Codename mod
    for f in files:
        try:
            with open(f, encoding='utf-8') as h:
                data = json.load(h)
            chart = data['song'] if isinstance(data.get('song'), dict) else data
            if chart.get('bpm'):
                return float(chart['bpm'])
        except (OSError, ValueError, AttributeError):
            continue
    return None


def stat_value(stats, win_by):  # Lan.iWon
    score, misses, accuracy = stats
    return accuracy if win_by == 'accuracy' else -misses if win_by == 'misses' else score


class Bot:
    def __init__(self, name, game, auto=False, log=print):
        self.name, self.game, self.auto, self.log = name, game, auto, log
        try:
            with open(os.path.join(game or '', 'version.txt'), encoding='utf-8') as h:
                self.version = h.read().strip().lstrip('v') or 'development'
        except OSError:
            self.version = 'development'
        self.icon = '|icon-dad'
        self.settings = {'speed': 1, 'winBy': 'score'}
        self.miss_rate = 0.03
        self.known = ['/Bopeebo/Hard']  # folder/Song/Difficulty: songs the game can start; the human's picks join it
        self.inbox = queue.Queue()
        self.sock = self.server = None
        self.announcer = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.hosting = self.connected = False
        self.gen = 0
        self.status = self.result = ''
        self.songs_played = 0
        self.quit = False
        self.clear()

    # ___ connection ___

    def clear(self):
        self.connected = False
        self.rival_name, self.rival_icon, self.rival_doing, self.rival_stats = '', '|face', '', None
        self.opponent, self.doing, self.rtt, self.last_ping, self.last_announce = False, '', 0.0, 0.0, 0.0
        self.phase = 'lobby'  # lobby, loading, waiting, playing, done
        self.paused = False
        self.wheel_at = None
        self.auto_step, self.auto_time = 0, 0.0

    def host(self):
        self.disconnect()
        try:
            s = socket.socket()
            s.bind(('127.0.0.1', PORT))  # one PC: no firewall prompt, and the game connects to where the announcement came from
            s.listen(1)
        except OSError as e:
            self.status = f'Could not open a lobby on port {PORT} ({e}). Is a game hosting one?'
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
                    c = socket.create_connection((ip, PORT), timeout=2)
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
        sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        g = self.gen

        def read():
            try:
                for line in sock.makefile('r', encoding='utf-8', errors='replace', newline='\n'):
                    self.inbox.put((g, 'msg', line.rstrip('\r\n').split('\t'), sock))
            except (OSError, ValueError):
                pass
            self.inbox.put((g, 'lost', sock))
        threading.Thread(target=read, daemon=True).start()
        self.log('Connected; waiting for hello')  # my hello answers theirs, with their version, so neither game shows a version warning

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
        line = '\t'.join(str(p).replace('\t', ' ').replace('\n', ' ') for p in parts) + '\n'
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

    def pick_song(self, spec):
        parts = spec.strip().split('/')
        if len(parts) < 3 or not self.connected:
            self.status = 'A song is folder/Song/Difficulty, e.g. /Bopeebo/Hard (the folder is empty for the base game)'
            return
        folder, song, diff = parts[0], '/'.join(parts[1:-1]), parts[-1]
        self.send('song', folder, song, diff)
        self.new_song(folder, song, diff)

    def spin_wheel(self):
        if not self.connected or self.phase != 'lobby':
            return
        pick = random.randrange(len(self.known))
        names = [s.split('/')[1] for s in self.known]
        self.send('wheel', pick, json.dumps(names), f"{self.name}'s songs")
        self.wheel_at, self.wheel_song = time.time() + 5.6, self.known[pick]  # their wheel spins 4 s and shows the pick 1.5 s
        self.log(f'Spun the wheel: {self.wheel_song}')

    # ___ a song ___

    def new_song(self, folder, song, diff):
        spec = f'{folder}/{song}/{diff}'
        if spec in self.known:
            self.known.remove(spec)
        self.known.insert(0, spec)
        self.song = spec
        self.phase, self.load_at = 'loading', time.time() + 1  # as if it took a second to load
        self.sent_ready = self.rival_ready = False
        self.paused = self.want_resume = self.rival_wants_resume = self.rival_pausing = False
        self.pausing_since = self.resume_at = self.pause_pos = self.rival_pause_pos = None
        self.notes, self.hit_value, self.score, self.misses = 0, 0.0, 0, 0
        self.rival_stats, self.last_s, self.last_stats, self.last_pos = None, None, 0.0, 0.0
        self.bpm = find_bpm(self.game, folder, song, diff)
        self.set_clock(0, False)
        self.set_doing('loading')
        self.log(f'Song: {spec} (bpm {self.bpm or "unknown"})')

    def clock(self):
        """Song time in ms, as the game's Conductor.songPosition"""
        if self.clock_running:
            return self.pos_ms + (time.time() - self.pos_at) * 1000 * self.settings['speed']
        return self.pos_ms

    def set_clock(self, ms, running):
        self.pos_ms, self.pos_at, self.clock_running = ms, time.time(), running

    def maybe_start(self):
        if self.phase != 'waiting' or not self.rival_ready:
            return
        self.phase, self.started_at = 'playing', time.time()
        # the countdown is 5 beats from -5 beats to 0; who readied last started both, half a round trip apart
        lag = self.rtt / 2 * 1000 * self.settings['speed'] * (1 if self.ready_first == 'me' else -1)
        self.set_clock(-5 * 60000 / (self.bpm or 150) + lag, True)
        self.set_doing('playing')
        self.log('Started together')

    def accuracy(self):
        return int(self.hit_value / self.notes * 10000) / 100 if self.notes else 0

    def play_notes(self):
        """Made-up notes at a steady rate in song time: hits (mostly sicks) and a miss now and then"""
        due = int(max(0, self.clock()) / 1000 * NOTES_PER_SEC)
        while self.notes < due:
            self.notes += 1
            if random.random() < self.miss_rate:
                self.misses += 1
                self.score -= 10
            elif self.miss_rate == 0 or random.random() < 0.9:
                self.score += 350
                self.hit_value += 1
            else:
                self.score += 200
                self.hit_value += 0.67

    def start_pause(self):
        """As holding the pause key: the other game shows it for 2 s, then both pause"""
        if self.phase == 'playing' and not self.paused and self.pausing_since is None:
            self.pausing_since = time.time()
            self.send('pausing', 1)

    def do_pause(self):
        self.pausing_since = None
        self.pause_pos = self.clock()
        self.set_clock(self.pause_pos, False)
        self.paused, self.paused_at, self.want_resume, self.resume_at = True, time.time(), False, None
        self.send('pause', f'{self.pause_pos:.3f}')
        self.set_doing('paused')
        self.log(f'Paused at {self.pause_pos:.0f} ms')

    def ready_to_resume(self):
        if not self.paused or self.want_resume:
            return
        self.want_resume = True
        self.send('resume')
        self.check_resume()

    def check_resume(self):
        if not self.paused or not self.want_resume or self.resume_at is not None:
            return
        if not self.connected or self.rival_doing in ('dead', 'done', 'menus', 'loading', ''):
            self.resume_at = time.time() + 3
        elif self.rival_wants_resume and self.hosting:  # the host says when, so both count down together
            self.send('go3')
            self.resume_at = time.time() + 3

    def resumed(self):
        pos = min(p for p in (self.pause_pos, self.rival_pause_pos) if p is not None)  # both go on from the earlier spot
        self.paused = self.want_resume = self.rival_wants_resume = False
        self.resume_at = self.pause_pos = self.rival_pause_pos = None
        self.set_clock(pos, True)
        self.set_doing('playing')
        self.log(f'Resumed at {pos:.0f} ms')

    def finish(self):
        self.set_clock(self.clock(), False)
        self.phase = 'done'
        self.songs_played += 1
        self.set_doing('done')
        me = (self.score, self.misses, self.accuracy())
        line = f'LAST SONG (by {self.settings["winBy"]}): {self.name} {me[0]} / {me[1]} miss / {me[2]}%'
        if self.rival_stats:
            r = self.rival_stats
            mine, theirs = stat_value(me, self.settings['winBy']), stat_value(r, self.settings['winBy'])
            line += f', {self.rival_name} {r[0]} / {r[1]} miss / {r[2]}% - ' + ('a tie' if mine == theirs else f'{self.name} won' if mine > theirs else f'{self.rival_name} won')
        self.result = line
        self.log('Results: ' + line)

    def leave_song(self):
        if self.phase in ('loading', 'waiting'):
            self.send('quit')
        self.phase = 'lobby'
        self.set_doing('menus')

    def abort(self, why):
        self.status = why
        self.phase = 'lobby'
        self.set_doing('menus')
        self.log(why)

    # ___ messages ___

    def message(self, m):
        k, a = m[0], m[1:] + [''] * 4
        if k not in ('ping', 'pong', 'pos', 's'):
            self.log('<- ' + ' '.join(m)[:200])
        if k == 'hello':
            first = not self.rival_name
            self.rival_name, self.rival_icon = a[0], a[2] or '|face'
            self.version = a[1] or self.version
            self.opponent = not self.hosting
            if first:
                self.send('hello', self.name, self.version, self.icon)
                self.set_doing('menus')
            if self.hosting:
                self.send('settings', json.dumps(self.settings))
            self.status = f'Playing with {self.rival_name}'
            self.auto_step, self.auto_time = 1, time.time()
        elif k == 'song':
            self.new_song(a[0], a[1], a[2])
        elif k == 'missing':
            self.abort(f'{self.rival_name} does not have {a[0]}')
        elif k == 'cant':
            self.abort(f'{self.rival_name} could not load {a[0]}')
        elif k == 'quit':
            if self.phase in ('loading', 'waiting'):
                self.abort(f'{self.rival_name} left before the song started')
        elif k == 'doing':
            self.rival_doing = a[0]
            if a[0] != 'playing':
                self.rival_pausing = False
            if self.phase == 'playing' and a[0] in ('done', 'menus'):  # the song ended for them, or they left it
                self.finish()
            elif self.phase == 'done' and a[0] == 'menus':
                self.phase = 'lobby'
                self.set_doing('menus')
            if self.phase == 'playing':
                self.check_resume()
        elif k == 'ping':
            self.send('pong', a[0])
        elif k == 'pong':
            r = time.time() - num(a[0])
            if 0 <= r < 5:
                self.rtt = r if self.rtt == 0 else self.rtt * 0.7 + r * 0.3
        elif k == 'pos':  # I'm the joiner: the host's clock is the song's
            if not self.hosting and self.phase == 'playing' and not self.paused:
                target = num(a[0]) + self.rtt / 2 * 1000 * self.settings['speed']
                if abs(target - self.clock()) > 80:
                    self.set_clock(target, True)
        elif k == 'pausing':
            self.rival_pausing = a[0] == '1'
        elif k == 'pause':
            self.rival_pause_pos = num(a[0])
            self.rival_pausing = self.rival_wants_resume = False
            if self.phase == 'playing' and not self.paused:
                self.do_pause()
        elif k == 'resume':
            self.rival_wants_resume = True
            self.check_resume()
        elif k == 'go3':
            if self.paused and self.resume_at is None:
                self.resume_at = time.time() + 3 - self.rtt / 2
        elif k == 'ready':
            self.rival_ready = True
            self.maybe_start()
        elif k == 'library':  # every song they have: I "have" the same ones, so their Freeplay keeps them all
            try:
                songs = json.loads(a[0]).get('songs') or []
            except (ValueError, AttributeError):
                songs = []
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
                self.settings = json.loads(a[0])
            except ValueError:
                pass
        elif k == 'side':
            self.opponent = a[0] == 'opponent'
        elif k == 's':
            self.rival_stats = (int(num(a[0])), int(num(a[1])), num(a[2]))
        elif k == 'bye':
            self.lost()

    # ___ each frame ___

    def tick(self):
        now = time.time()
        while not self.inbox.empty():
            g, kind, *rest = self.inbox.get()
            if g != self.gen:
                if isinstance(rest[-1], socket.socket) and rest[-1] is not self.sock:
                    rest[-1].close()
                continue
            if kind == 'accepted':
                if self.connected:
                    rest[0].close()  # 1v1
                else:
                    self.start(rest[0])
            elif kind == 'connected':
                self.start(rest[0])
            elif kind == 'lost' and rest[0] is self.sock:
                self.lost()
            elif kind == 'msg' and rest[1] is self.sock:
                self.message(rest[0])

        if self.hosting and not self.connected and now - self.last_announce > 1.5:
            self.last_announce = now
            try:
                self.announcer.sendto('\t'.join([TAG, self.name, self.version]).encode('utf-8'), ('127.0.0.1', FIND_PORT))
            except OSError:
                pass
        if not self.connected:
            return
        if now - self.last_ping > 2:
            self.last_ping = now
            self.send('ping', f'{now:.4f}')
        if self.wheel_at and now >= self.wheel_at:
            self.wheel_at = None
            self.pick_song(self.wheel_song)

        if self.phase == 'loading' and now >= self.load_at:
            self.phase, self.sent_ready = 'waiting', True
            self.ready_first = 'them' if self.rival_ready else 'me'
            self.send('ready')
            self.set_doing('waiting')
            self.maybe_start()
        if self.phase == 'playing':
            if self.pausing_since is not None and now - self.pausing_since >= PAUSE_HOLD:
                self.do_pause()
            if self.paused:
                self.check_resume()
                if self.auto and not self.want_resume and now - self.paused_at > 1.5:
                    self.ready_to_resume()
                if self.resume_at is not None and now >= self.resume_at:
                    self.resumed()
            else:
                self.play_notes()
                if self.hosting and self.bpm and self.clock() >= 0 and now - self.last_pos > 0.5:  # no BPM, no sure countdown: no pos, rather than jumps
                    self.last_pos = now
                    self.send('pos', f'{self.clock():.3f}')
            if now - self.last_stats > 0.25:
                self.last_stats = now
                s = (self.score, self.misses, self.accuracy())
                if s != self.last_s:
                    self.last_s = s
                    self.send('s', *s)
        if self.auto:
            self.autoplay(now)

    def autoplay(self, now):
        """--auto, for tests: as host, sets the rules, spins the wheel, pauses a second into the song; always readies to resume"""
        if not self.hosting:
            return
        if self.auto_step == 1 and now - self.auto_time > 1:
            self.auto_step = 2
            self.set_settings(1.25, 'accuracy')
        elif self.auto_step == 2 and now - self.auto_time > 3:
            self.auto_step = 3
            self.spin_wheel()
        elif self.auto_step == 3 and self.phase == 'playing' and now - self.started_at > 1:
            self.auto_step = 4
            self.start_pause()


def window(bot):
    import tkinter as tk
    from tkinter import ttk
    root = tk.Tk()
    root.title(f'MegaMix LAN bot: {bot.name}')
    root.resizable(False, False)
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

    status = label(root, foreground='#a06000')
    lobby = frame('Lobby')
    players = label(lobby, font=('Segoe UI', 10))
    row, (swap,) = buttons(lobby, ('Swap sides', bot.swap_sides))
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
    win_box = ttk.Combobox(row, textvariable=win_by, values=WIN_BY, width=9, state='readonly')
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
        players.config(text=me + '\n' + them)
        rules.config(text='Rules (yours to set)' if bot.hosting else 'Rules (the host sets them)')
        speed.set(f'{bot.settings["speed"]}x'.replace('.0x', 'x'))
        win_by.set(bot.settings['winBy'])
        for w in (speed_box, win_box):
            w.config(state='readonly' if bot.hosting else 'disabled')
        song_box.config(values=bot.known)
        in_lobby = bot.connected and bot.phase == 'lobby'
        for w in (swap, pick, wheel):
            w.state(['!disabled'] if in_lobby else ['disabled'])
        playing = bot.phase == 'playing'
        pause.state(['!disabled'] if playing and not bot.paused and bot.pausing_since is None else ['disabled'])
        resume.state(['!disabled'] if playing and bot.paused and not bot.want_resume else ['disabled'])
        leave_song.state(['!disabled'] if bot.phase in ('loading', 'waiting', 'playing') else ['disabled'])
        kick.state(['!disabled'] if bot.connected else ['disabled'])
        if bot.phase == 'lobby':
            info = 'Not in a song'
        else:
            r = bot.rival_stats
            info = f'{bot.song}   {bot.phase}   song time {bot.clock() / 1000:.1f} s' + ('   pos: sent' if bot.hosting and bot.bpm else '   pos: not sent (BPM unknown: --game)' if bot.hosting else '')
            info += f'\nBOT   {bot.score}  {bot.misses} miss  {bot.accuracy()}%'
            info += f'\n{(bot.rival_name or "RIVAL").upper()[:8]:<6}' + (f'{r[0]}  {r[1]} miss  {r[2]}%' if r else '-')
            if bot.pausing_since is not None:
                info += f'\nHolding pause: {time.time() - bot.pausing_since:.1f} / {PAUSE_HOLD}'
            if bot.rival_pausing:
                info += f'\n{bot.rival_name} is pausing...'
            if bot.paused:
                if bot.resume_at is not None:
                    info += f'\nPAUSED. Resuming in {max(0, bot.resume_at - time.time()):.1f}'
                else:
                    info += '\nPAUSED. ' + ('Waiting for them' if bot.want_resume else 'Press Ready to resume') + (f' ({bot.rival_name} is ready)' if bot.rival_wants_resume else '')
        song_info.config(text=info)
        result.config(text=bot.result)
        root.after(50, refresh)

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
                   help='the game folder: its charts give the BPM the host needs for song positions, its version.txt the version')
    p.add_argument('--miss', type=float, default=3, help='percent of notes the bot misses (0 = perfect)')
    p.add_argument('--auto', action='store_true', help='no window: hosts, sets rules, spins the wheel, pauses once, readies to resume, quits after a song')
    p.add_argument('--seconds', type=float, default=180, help='with --auto: give up after this long')
    args = p.parse_args()

    def log(text):
        print(time.strftime('%H:%M:%S ') + text, flush=True)
    bot = Bot(args.name, args.game if os.path.isdir(args.game) else None, args.auto, log)
    bot.miss_rate = max(0, args.miss) / 100
    bot.join(args.join) if args.join else bot.host()
    if not args.auto:
        return window(bot)
    end = time.time() + args.seconds
    while not bot.quit and time.time() < end:
        bot.tick()
        time.sleep(0.02)
    log(f'Done: {bot.songs_played} song(s); last result: {bot.result or "-"}')
    bot.disconnect()


if __name__ == '__main__':
    main()
