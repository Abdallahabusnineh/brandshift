"""Draws the article figures as SVG. Run from the repository root:
python3 docs/figures/source/build.py, then export each SVG at 2x."""
import os
from html import escape
OUT = os.path.dirname(os.path.abspath(__file__))
W = 700
INK, MUTED, LINE, BG = '#1c1a2e', '#5d5a70', '#8a86a3', '#ffffff'
# fill, stroke, text
P = {'brand': ('#ecebfc', '#5046db', '#2e2691'), 'sys': ('#eef0f3', '#8d95a3', INK),
     'native': ('#e3f3ec', '#087354', '#064d39'), 'flutter': ('#5046db', '#5046db', '#ffffff'),
     'stop': ('#fff0ea', '#e0592a', '#8a2f10'), 'plain': ('#ffffff', '#8a86a3', INK)}

class Fig:
    def __init__(s, name, h, title):
        s.name, s.h, s.b, s.title = name, h, [], title
        s.text(40, 56, title, 28, INK, 'start', 700)
    def text(s, x, y, t, size=24, fill=INK, a='middle', w=500):
        s.b.append(f'<text x="{x}" y="{y}" font-size="{size}" fill="{fill}" text-anchor="{a}" font-weight="{w}">{escape(t)}</text>')
    def box(s, x, y, w, h, lines, kind='plain', size=24):
        f, st, tx = P[kind]
        s.b.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="16" fill="{f}" stroke="{st}" stroke-width="2"/>')
        lh = size * 1.25; y0 = y + h / 2 - lh * (len(lines) - 1) / 2 + size * .35
        for i, l in enumerate(lines): s.text(x + w / 2, y0 + i * lh, l, size, tx, w=600 if i == 0 else 500)
    def path(s, d, dash=False, color=LINE):
        s.b.append(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="3" marker-end="url(#a)"' + (' stroke-dasharray="8 7"' if dash else '') + '/>')
    def save(s):
        open(f'{OUT}/{s.name}.svg', 'w').write(
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{s.h}" viewBox="0 0 {W} {s.h}" font-family="-apple-system, Helvetica, Arial, sans-serif">'
            f'<title>{escape(s.title)}</title><defs><marker id="a" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="5" markerHeight="5" orient="auto-start-reverse"><path d="M0 0 10 5 0 10Z" fill="{LINE}"/></marker></defs>'
            f'<rect width="{W}" height="{s.h}" fill="{BG}"/>' + '\n'.join(s.b) + '</svg>\n')

def ladder(name, title, rows, gap=34, bh=78):
    f = Fig(name, 90 + len(rows) * (bh + gap) - gap + 40, title); y = 90
    for i, (owner, lines, kind) in enumerate(rows):
        if i == 0 or rows[i - 1][0] != owner: f.text(40, y + bh / 2 + 8, owner, 22, MUTED, 'start', 600)
        f.box(190, y, 470, bh, lines, kind)
        if i < len(rows) - 1: f.path(f'M425 {y+bh+2}V{y+bh+gap-2}')
        y += bh + gap
    f.save()

ladder('figure-1', 'Who controls the next frame?', [
    ('Launcher', ['Home screen icon'], 'sys'),
    ('System', ['OS launch surface'], 'sys'),
    ('Native', ['Android activity window', 'or static iOS launch screen'], 'native'),
    ('Flutter', ['Splash from local rules'], 'flutter'),
    ('Flutter', ['Home screen and config sync'], 'flutter'),
    ('Flutter', ['Optional icon offer'], 'flutter')])

f = Fig('figure-2', 812, 'Choosing one campaign')
f.box(40, 90, 400, 70, ['Validated payload'], 'brand')
f.box(40, 200, 400, 84, ['Can the rules be used?', 'switched on, cache not expired'])
f.box(40, 324, 400, 144, ['Keep campaigns that match', 'known ID and market', 'current time', 'minimum app version'], 'brand')
f.box(40, 508, 400, 70, ['Any matches?'])
f.box(40, 634, 400, 144, ['Pick the winner', '1. highest priority', '2. specific market over global', '3. ID in A to Z order'], 'flutter')
f.box(520, 340, 140, 112, ['Default', 'branding'], 'stop')
for a, b in [(160, 200), (284, 324), (468, 508), (578, 634)]: f.path(f'M240 {a+2}V{b-2}')
f.path('M442 242H590V338'); f.path('M442 543H590V454')
for y in (230, 531): f.text(512, y, 'No', 22, MUTED, w=600)
f.text(262, 314, 'Yes', 22, MUTED, 'start', 600); f.text(262, 614, 'Yes', 22, MUTED, 'start', 600)
f.save()

f = Fig('figure-3', 764, 'One set of rules, two readers')
f.box(150, 90, 400, 70, ['Home screen sync'], 'brand')
f.box(150, 196, 400, 70, ['Validate before saving'], 'brand')
f.box(150, 302, 400, 70, ['Cached rules with expiry'], 'brand')
f.path('M350 162V194'); f.path('M350 268V300')
f.path('M260 374V400Q260 412 248 412H200Q188 412 188 424V452'); f.path('M440 374V400Q440 412 452 412H500Q512 412 512 424V452')
f.text(60, 440, 'Flutter', 22, MUTED, 'start', 600); f.text(640, 440, 'Android', 22, MUTED, 'end', 600)
f.box(40, 454, 296, 90, ['Dart resolves', 'the current time'], 'flutter')
f.box(364, 454, 296, 90, ['Resolve every start', 'and end boundary'], 'native')
f.box(364, 576, 296, 70, ['Save only the changes'], 'native')
f.box(364, 678, 296, 70, ['Latest step at launch'], 'native')
f.path('M512 546V574'); f.path('M512 648V676')
f.save()

f = Fig('figure-4', 948, 'Changing the icon on Android')
X = [110, 270, 430, 590]
for x, (n, k) in zip(X, [('Shopper', 'sys'), ('Flutter', 'flutter'), ('Activity', 'native'), ('Android', 'sys')]):
    f.b.append(f'<path d="M{x} 150V884" stroke="#d5d3e0" stroke-width="2"/>')
    f.box(x - 70, 90, 140, 60, [n], k, 24)
def msg(y, a, b, t, dash=False):
    d = 1 if b > a else -1
    f.path(f'M{X[a]+3*d} {y}H{X[b]-3*d}', dash)
    m = (X[a] + X[b]) / 2; w = len(t) * 11.6 + 12
    f.b.append(f'<rect x="{m-w/2}" y="{y-38}" width="{w}" height="28" fill="{BG}"/>'); f.text(m, y - 16, t, 22, INK)
def own(y, i, t):
    w = 300; f.box(X[i] - w / 2, y, w, 52, [t], 'stop', 22)
msg(206, 0, 1, 'Accepts icon'); msg(272, 1, 2, 'Request ID'); msg(338, 2, 1, 'Queued', True)
f.box(40, 368, 620, 52, ['The shopper leaves the app: onStop'], 'sys', 22)
msg(478, 2, 3, 'Switch alias'); msg(544, 3, 2, 'Read aliases', True)
own(574, 2, 'Close the old task')
f.box(40, 656, 620, 52, ['Resume or next launch'], 'sys', 22)
msg(766, 1, 2, 'Which icon?'); msg(832, 2, 1, 'Active alias', True)
f.box(X[1] - 150, 864, 300, 52, ['Verified, or offer a retry'], 'brand', 22)
f.save()

ladder('figure-5', 'From the system splash to Flutter', [
    ('System', ['Android system splash', 'theme saved on the last run'], 'sys'),
    ('Native', ['Activity window', 'cached campaign artwork'], 'native'),
    ('Flutter', ['First frame', 'same background color'], 'flutter'),
    ('Flutter', ['Flutter UI displayed'], 'flutter'),
    ('Native', ['Launch background released', 'the normal window returns'], 'native')], bh=84)

# Tables, since Medium has none.
SUM, ANN, DEF = ('Summer Sale', 'stop'), ('Anniversary', 'brand'), ('Default', 'sys')
f = Fig('table-1', 610, 'One schedule, different answers')
f.text(40, 92, 'June 2027, UTC', 22, MUTED, 'start')
C = [(150, 'Jordan', 'v3.0.0'), (324, 'Jordan', 'v2.0.0'), (498, 'UAE, Saudi', 'any version')]
for x, a, b in C: f.text(x + 81, 132, a, 22, INK, w=700); f.text(x + 81, 160, b, 22, MUTED)
for i, (d, t, *cells) in enumerate([
        ('June 1', '00:00', SUM, SUM, DEF), ('June 10', '00:00', ANN, SUM, DEF),
        ('June 12', 'noon', ANN, SUM, DEF), ('June 15', '00:00', SUM, SUM, DEF),
        ('June 21', '00:00', DEF, DEF, DEF)]):
    y = 184 + i * 80
    f.text(40, y + 28, d, 24, INK, 'start', 700); f.text(40, y + 54, t, 22, MUTED, 'start')
    for (x, _, _), (n, k) in zip(C, cells): f.box(x, y, 162, 66, [n], k, 22)
f.save()

f = Fig('table-2', 524, 'Four questions to keep apart')
for i, (q, a) in enumerate([
        (['Which campaign', 'qualifies?'], ['summer_sale']),
        (['Which rules', 'are cached?'], ['The validated', 'June schedule']),
        (['What did the', 'shopper request?'], ['A change to summer_sale', 'awaiting verification']),
        (['What does the', 'platform report?'], ['default, summer_sale', 'or unknown'])]):
    y = 90 + i * 102
    for j, l in enumerate(q): f.text(40, y + 38 + j * 30, l, 24, INK, 'start', 700)
    f.b.append(f'<rect x="300" y="{y}" width="360" height="86" rx="16" fill="{P["brand"][0]}" stroke="{P["brand"][1]}" stroke-width="2"/>')
    for j, l in enumerate(a): f.text(480, y + 51 - 15 * (len(a) - 1) + j * 30, l, 24, P['brand'][2])
f.save()
