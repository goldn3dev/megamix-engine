"""Tests of the LAN bot, and so of the protocol it shares with the game: py -3 -m unittest test_lanbot (or tools/lantest/run.sh)"""
import json, os, struct, tempfile, time, unittest
import lanbot


def ogg_page(granule, payload):
    return b'OggS' + bytes([0, 0]) + struct.pack('<q', granule) + b'\0' * 12 + payload


class Charts(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.game = self.tmp.name

    def tearDown(self):
        self.tmp.cleanup()

    def write(self, path, data):
        path = os.path.join(self.game, *path.split('/'))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'wb' if isinstance(data, bytes) else 'w') as h:
            h.write(data if isinstance(data, bytes) else json.dumps(data))

    def test_psych_chart(self):
        sections = [{'mustHitSection': True, 'sectionNotes': [[100, 0, 50], [200, 5, 0]]},
                    {'mustHitSection': False, 'sectionNotes': [[300, 1, 0], [400, 6, 0], [450, 9, 0], [50, 7, 'x']]}]
        self.write('mods/m/data/my-song/my-song-hard.json', {'song': {'bpm': 150, 'notes': sections}})
        # an Ogg Vorbis header (44100 Hz) and a last page 2.5 s in
        self.write('mods/m/songs/my-song/Inst.ogg', ogg_page(0, b'\x01vorbis' + b'\0' * 4 + b'\x02' + struct.pack('<I', 44100)) + ogg_page(110250, b''))
        chart = lanbot.load_chart(self.game, 'm', 'My Song', 'Hard')
        self.assertEqual(chart['bpm'], 150)
        self.assertEqual(chart['notes']['bf'], [50, 100, 400])  # the player's lanes swap with mustHitSection
        self.assertEqual(chart['lanes']['bf'], [3, 0, 2])  # sorted with the times
        self.assertEqual(chart['holds']['bf'], [0, 50, 0])
        self.assertEqual(chart['lanes']['dad'], [1, 1])
        self.assertEqual(chart['notes']['dad'], [200, 300])
        self.assertAlmostEqual(chart['end'], 2500)
        self.assertFalse(chart['codename'])

    def test_codename_chart(self):
        self.write('mods/m/songs/Chrome/meta.json', {'bpm': 160})
        self.write('mods/m/songs/Chrome/charts/hard.json', {'strumLines': [
            {'type': 0, 'notes': [{'time': 50, 'id': 2, 'sLen': 80}, {'time': 10, 'id': 5}]}, {'type': 1, 'notes': [{'time': 30}]}, {'type': 2, 'notes': [{'time': 5}]}]})
        chart = lanbot.load_chart(self.game, 'm', 'Chrome', 'Hard')
        self.assertEqual((chart['bpm'], chart['notes'], chart['codename']), (160, {'dad': [10, 50], 'bf': [30]}, True))
        self.assertEqual(chart['end'], 1550)  # no audio: after the last note
        self.assertEqual((chart['lanes']['dad'], chart['holds']['dad'], chart['lanes']['bf']), ([1, 2], [0, 80], [0]))

    def test_judged_and_preview(self):
        bot = lanbot.Bot('T', None)
        bot.new_song('', 'Test', 'Hard', 1)
        bot.chart = lanbot.finish_chart(100, {'bf': [(100.0, 0, 0.0), (200.0, 3, 300.0), (900.0, 1, 0.0)], 'dad': []}, [], False)
        bot.miss_rate = 0.5
        bot.set_clock(250, False)
        bot.play_notes()
        self.assertEqual([i for i, _, _ in bot.judged], [0, 1])
        self.assertEqual(sum(not hit for _, hit, _ in bot.judged), bot.misses)
        bot.announcer.close()
        try:
            import tkinter as tk
            root = tk.Tk()
        except Exception:
            self.skipTest('no Tk')
        try:
            root.withdraw()
            canvas = tk.Canvas(root)
            import preview
            preview.draw(canvas, bot, lanbot.now)
            texts = ' '.join(canvas.itemcget(i, 'text') for i in canvas.find_all() if canvas.type(i) == 'text')
            self.assertIn('bot time', texts)
            self.assertNotIn('preview error', texts)
            bot.chart = None
            preview.draw(canvas, bot, lanbot.now)
            self.assertIn('chart not found', ' '.join(canvas.itemcget(i, 'text') for i in canvas.find_all() if canvas.type(i) == 'text'))
        finally:
            root.destroy()

    def test_missing(self):
        self.assertIsNone(lanbot.load_chart(self.game, 'm', 'Nope', 'Hard'))


class Protocol(unittest.TestCase):
    def test_valid(self):
        self.assertTrue(lanbot.valid(['pos', '3', '1.5', '-20']))
        self.assertFalse(lanbot.valid(['pos', '3', 'nan', '1']))
        self.assertFalse(lanbot.valid(['s', '1', '2.5', '0', '0']))
        self.assertFalse(lanbot.valid(['nope']))

    def test_clock(self):
        c = lanbot.Clock()
        for there, back in [(0.004, 0.0006), (0.001, 0.001), (0.0005, 0.003)]:
            t0 = 10
            t1 = t0 + there + 500
            c.add(t0, t1, t1 + 0.016, t1 + 0.016 - 500 + back)
        self.assertAlmostEqual(c.offset, 500, delta=0.0002)
        self.assertFalse(c.add(0, 3, 3, 4))  # a stall


class Match(unittest.TestCase):
    """Two bots, host and guest, play the same song to its end: they start together, the guest follows the host, both get both finals"""

    def test_match(self):
        with tempfile.TemporaryDirectory() as game:
            os.makedirs(os.path.join(game, 'assets/shared/data/test'))
            notes = [[i * 100, i % 8, 0] for i in range(30)]
            with open(os.path.join(game, 'assets/shared/data/test/test-hard.json'), 'w') as h:
                json.dump({'song': {'bpm': 600, 'notes': [{'mustHitSection': True, 'sectionNotes': notes}]}}, h)
            logs = []
            host = lanbot.Bot('H', game, log=lambda t: logs.append('H ' + t), port=17866, find_port=17867)
            guest = lanbot.Bot('G', game, log=lambda t: logs.append('G ' + t), port=17866, find_port=17867)
            host.load_time, guest.load_time = 0.2, 0.9  # the guest loads slower
            host.settings['speed'] = 1.5
            host.host()
            guest.join()
            starts = {}
            end = time.time() + 15
            picked = False
            while time.time() < end and not (host.result and guest.result):
                for b in (host, guest):
                    b.tick()
                    if b.phase == 'playing' and b not in starts:
                        starts[b] = b.go_at
                if host.connected and guest.rival_name and not picked and time.time() > end - 13:
                    self.assertFalse(guest.pick_song('/Test/Hard'), 'the guest has no pick')
                    picked = host.pick_song('/Test/Hard')
                time.sleep(0.003)
            speeds = (host.speed, guest.speed)
            host.disconnect()
            guest.disconnect()
            self.assertTrue(host.result and guest.result, '\n'.join(logs[-20:]))
            # on one PC both clocks are the same: the moments they started at should be too
            self.assertLess(abs(starts[host] - starts[guest]), 0.005)
            self.assertEqual(speeds, (1.5, 1.5))
            self.assertEqual(host.my_final, guest.rival_final)
            self.assertEqual(guest.my_final, host.rival_final)
            self.assertNotIn('not their final', host.result + guest.result)
            self.assertLess(max(map(abs, guest.drifts)), 30, 'the guest stays with the host')


if __name__ == '__main__':
    unittest.main()
