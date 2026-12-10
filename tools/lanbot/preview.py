"""What the LAN bot sees: its side's four lanes scrolling down to a strum line at its song clock, and what it hits (green) and misses (red).
lanbot.py's Preview button opens it; it only reads the bot, every 16 ms."""
import bisect

W, H, STRUM_Y, LANE_W = 420, 720, 640, 80
LEFT = (W - 4 * LANE_W) // 2
COLORS = ['#c24b99', '#00ffff', '#12fa05', '#f9393f']  # FNF's purple, cyan, green, red
ARROWS = '←↓↑→'
PX_PER_MS = 0.45  # at 1x
FLASH_MS = 200
BEHIND_MS = 5000  # shortcut: a hold that started more than 5 s ago isn't drawn; widen it if a chart has longer holds
FONT = ('Consolas', 10)


def open_preview(root, bot, now):
    import tkinter as tk  # here, as lanbot.window does: --auto runs without tkinter
    win = tk.Toplevel(root)
    win.title(f'What {bot.name} sees')
    win.resizable(False, False)
    canvas = tk.Canvas(win, width=W, height=H, bg='#12121a', highlightthickness=0)
    canvas.pack()

    def loop():
        try:
            draw(canvas, bot, now)
            canvas.after(16, loop)
        except tk.TclError:  # the window was closed
            pass
    loop()
    return win


def draw(canvas, bot, now):
    canvas.delete('all')
    try:
        draw_song(canvas, bot, now)
    except Exception as e:  # never stop the loop over a bad frame
        canvas.create_text(10, H - 10, anchor='sw', text=f'preview error: {e!r}', fill='#ff6060', font=FONT, width=W - 20)


def draw_song(canvas, bot, now):
    if not hasattr(bot, 'chart'):
        canvas.create_text(W // 2, H // 2, text='No song yet', fill='#cccccc', font=FONT)
        return
    t = bot.clock()
    lines = [bot.song, f'phase {bot.phase}' + ('  PAUSED' if bot.paused else ''), f'bot time  {t / 1000:9.3f} s']
    if bot.host_pos is not None:
        at, pos = bot.host_pos
        game = pos + (now() - at) * 1000 * bot.speed
        lines.append(f'game time {game / 1000:9.3f} s  drift {game - t:+.0f} ms')
    lines.append(f'score {bot.score}  misses {bot.misses}  accuracy {bot.accuracy()}%')
    canvas.create_text(10, 8, anchor='nw', text='\n'.join(lines), fill='#e0e0e0', font=FONT)
    if not bot.chart:
        canvas.create_text(W // 2, H // 2, text='chart not found: start the bot with --game <your MegaMix folder>',
                           fill='#ffb060', font=FONT, width=W - 40, justify='center')
        return

    side = 'dad' if bot.opponent else 'bf'
    times, lanes, holds = bot.chart['notes'][side], bot.chart['lanes'][side], bot.chart['holds'][side]
    judged = {i: hit for i, hit, _ in bot.judged}
    px = PX_PER_MS * bot.speed

    def y(ms):
        return STRUM_Y - (ms - t) * px

    # the strum line, flashed by the last judgement in each lane
    flash = [None] * 4
    for i, hit, rating in reversed(bot.judged):
        if i >= len(times) or times[i] < t - FLASH_MS:
            break
        if flash[lanes[i]] is None:
            flash[lanes[i]] = '#30ff60' if hit else '#ff3030'
    for lane in range(4):
        x = LEFT + lane * LANE_W + LANE_W // 2
        canvas.create_oval(x - 28, STRUM_Y - 28, x + 28, STRUM_Y + 28, outline=COLORS[lane], width=3, fill=flash[lane] or '')
        canvas.create_text(x, STRUM_Y, text=ARROWS[lane], fill='#ffffff' if flash[lane] else '#888888', font=('Segoe UI', 20, 'bold'))
    if bot.judged:
        i, hit, rating = bot.judged[-1]
        if i < len(times) and times[i] >= t - 2 * FLASH_MS:
            canvas.create_text(W // 2, STRUM_Y - 90, text=rating.upper(), fill='#30ff60' if hit else '#ff3030', font=('Segoe UI', 22, 'bold'))

    # notes, from the bottom of the screen to the top
    lo, hi = bisect.bisect_left(times, t - BEHIND_MS), bisect.bisect_right(times, t + STRUM_Y / px)
    for i in range(lo, hi):
        hit, lane, note, hold = judged.get(i), lanes[i], times[i], holds[i]
        x = LEFT + lane * LANE_W + LANE_W // 2
        if hold > 0 and note + hold >= t:
            top, bottom = y(note + hold), y(max(note, t) if hit else note)
            canvas.create_rectangle(x - 8, top, x + 8, bottom, fill=COLORS[lane] if hit is not False else '#552222', outline='')
        if hit or (hit is None and note < t - 300) or y(note) > H + 30:
            continue  # hit notes go; missed ones scroll past in red
        colour = '#802020' if hit is False else COLORS[lane]
        canvas.create_oval(x - 26, y(note) - 26, x + 26, y(note) + 26, fill=colour, outline='#ffffff' if hit is None else '#ff3030')
        canvas.create_text(x, y(note), text=ARROWS[lane], fill='#ffffff', font=('Segoe UI', 18, 'bold'))
