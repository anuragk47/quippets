"""System bars drawn in points, over the app captures.

Measured from: iPhone 17 Pro simulator captures (ci/ios-shots), the iPhone Duo
simulator (ci/duo-shots) and Apple's HIG for Duo and iPad, a Pixel on Android
16, and the Android emulator captures (gesture handle).
"""
import base64, math

W = '#fff'
REPO = '/home/claude/quippets/'


def text(x, y, t, size, weight=600, anchor='middle', font='Inter', fill=W, extra=''):
    return f'<text x="{x}" y="{y}" font-family="{font}" font-size="{size}" font-weight="{weight}" text-anchor="{anchor}" fill="{fill}" {extra}>{t}</text>'


def ios_wifi(cx, bottom, w):
    """The iOS fan: two arcs and a wedge, cut at 45 degrees."""
    R = w / 2 / math.sin(math.radians(44))
    def band(r0, r1):
        a = math.radians(44)
        p = lambda r, s: f'{cx + s * r * math.sin(a):.2f} {bottom - r * math.cos(a):.2f}'
        if r0 == 0:
            return f'M{cx} {bottom}L{p(r1, -1)}A{r1} {r1} 0 0 1 {p(r1, 1)}Z'
        return f'M{p(r0, -1)}L{p(r1, -1)}A{r1:.2f} {r1:.2f} 0 0 1 {p(r1, 1)}L{p(r0, 1)}A{r0:.2f} {r0:.2f} 0 0 0 {p(r0, -1)}Z'
    return f'<path fill="{W}" stroke="{W}" stroke-width=".5" stroke-linejoin="round" d="{band(0, R * .29)}{band(R * .43, R * .63)}{band(R * .78, R * .985)}"/>'


def ios_cell(x, bottom, w, h):
    b = w * .165
    g = (w - 4 * b) / 3
    return ''.join(f'<rect x="{x + i * (b + g):.2f}" y="{bottom - h * k:.2f}" width="{b:.2f}" height="{h * k:.2f}" rx="{b * .32:.2f}" fill="{W}"/>' for i, k in enumerate((.36, .56, .78, 1)))


def ios_battery(x, cy, w, h):
    body = w - 2.4
    return (f'<rect x="{x + .5}" y="{cy - h / 2 + .5}" width="{body - 1}" height="{h - 1}" rx="{h * .32}" fill="none" stroke="{W}" stroke-opacity=".4"/>'
            f'<rect x="{x + 2}" y="{cy - h / 2 + 2}" width="{body - 4}" height="{h - 4}" rx="{h * .2}" fill="{W}"/>'
            f'<path d="M{x + body + 1} {cy - 2.1}v4.2c.9-.35 1.4-1.2 1.4-2.1s-.5-1.75-1.4-2.1z" fill="{W}" opacity=".45"/>')


def iphone(w, h):
    """9:41, Dynamic Island, signal, Wi-Fi, battery; home indicator."""
    isl = 125.4
    left = (w - isl) / 2
    tc = left * .526  # the time's middle
    rc = w - left * .539  # the icons' middle
    x0 = rc - 39.2
    ind = round(w * .355)
    return (f'<rect x="{left}" y="14" width="{isl}" height="36.7" rx="18.35" fill="#000"/>'
            + text(tc, 39, '9:41', 17, 600, extra='letter-spacing="-.3"')
            + ios_cell(x0, 38.8, 19.3, 12.3) + ios_wifi(x0 + 35.2, 38.7, 17) + ios_battery(x0 + 51, 32.5, 27.4, 13)
            + f'<rect x="{(w - ind) / 2}" y="{h - 13}" width="{ind}" height="5" rx="2.5" fill="{W}"/>')


def duo_mark(cx, cy):
    """Battery ring, Wi-Fi in the middle, four signal dots underneath."""
    r = 18.4
    a = math.radians(35)
    x, y = r * math.cos(a), r * math.sin(a)
    out = f'<path d="M{cx - x:.2f} {cy + y:.2f}A{r} {r} 0 1 1 {cx + x:.2f} {cy + y:.2f}" fill="none" stroke="{W}" stroke-width="2.6" stroke-linecap="round"/>'
    for deg in (60.5, 80, 100, 119.5):
        d = math.radians(deg)
        out += f'<circle cx="{cx + 19.2 * math.cos(d):.2f}" cy="{cy + 19.2 * math.sin(d):.2f}" r="1.95" fill="{W}"/>'
    def arc(rr):
        t = math.radians(47)
        return f'M{cx - rr * math.sin(t):.2f} {cy + 5.2 - rr * math.cos(t):.2f}A{rr} {rr} 0 0 1 {cx + rr * math.sin(t):.2f} {cy + 5.2 - rr * math.cos(t):.2f}'
    out += f'<path d="{arc(10.2)}{arc(5.9)}" fill="none" stroke="{W}" stroke-width="2.3" stroke-linecap="round"/><circle cx="{cx}" cy="{cy + 4.7}" r="1.9" fill="{W}"/>'
    return out


def duo_outer(w, h):
    cx = w - 48
    return f'<circle cx="{cx}" cy="48" r="18.7" fill="#000"/>' + text(cx, 97.2, '9:41', 15, 600, extra='letter-spacing="-.2"') + duo_mark(cx, 129.7)


def duo_inner(w, h):
    cx = w - 48.4
    return text(cx, 56.3, '9:41', 15, 600, extra='letter-spacing="-.2"') + duo_mark(cx, 87)


def ipad(w, h):
    y = 22.8
    r = w - 28
    ind = 320
    return (text(27.6, y, '9:41', 14, 500, 'start') + text(73, y, 'Tue Apr 1', 14, 500, 'start')
            + ios_battery(r - 27.4, 17.9, 27.4, 13) + text(r - 32, y, '100%', 14, 500, 'end')
            + ios_wifi(r - 83.5, 23.4, 15.5) + ios_cell(r - 114.5, 23.2, 18.5, 11.4)
            + f'<rect x="{(w - ind) / 2}" y="{h - 13}" width="{ind}" height="5" rx="2.5" fill="{W}"/>')


def android_icons(right, cy):
    """Android 16: five signal bars, Wi-Fi, a battery lying down."""
    out = f'<rect x="{right - 25}" y="{cy - 6.25}" width="23" height="12.5" rx="4" fill="{W}"/><rect x="{right - 1.3}" y="{cy - 2.7}" width="1.4" height="5.4" rx=".7" fill="{W}"/>'
    x = right - 44
    out += (f'<g fill="none" stroke="{W}" stroke-width="2.4" stroke-linecap="round" transform="translate({x} {cy - 5.8})"><path d="M1.2 4C4.6.7 9.9.7 13.3 4"/><path d="M4 7.3c2-1.7 4.5-1.7 6.5 0"/></g>'
            f'<circle cx="{x + 7.25}" cy="{cy + 4.7}" r="1.45" fill="{W}"/>')
    for i, k in enumerate((3.6, 5.8, 7.9, 10, 12)):
        out += f'<rect x="{right - 69.5 + i * 4.3:.2f}" y="{cy + 6 - k}" width="2.5" height="{k}" rx="1.25" fill="{W}"/>'
    return out


def android(w, h):
    return (text(27, 27.6, '9:30', 14.5, 500, 'start', 'Google Sans, Outfit, Roboto') + android_icons(w - 27, 22.5)
            + f'<circle cx="{w / 2}" cy="23" r="11" fill="#000"/>'
            + f'<rect x="{w / 2 - 54}" y="{h - 14}" width="108" height="4" rx="2" fill="{W}"/>')


def tablet(w, h):
    return (text(24, 21, '9:30', 14, 500, 'start', 'Google Sans, Outfit, Roboto') + android_icons(w - 24, 16)
            + f'<rect x="{w / 2 - 110}" y="{h - 14}" width="220" height="4" rx="2" fill="{W}"/>')


CAPTION, SHELF = 32, 48


def chromebook(w, h):
    """h is the whole screen: the window's caption bar above the app and the
    shelf below it."""
    icon = base64.b64encode(open(REPO + 'docs/readme/icon.png', 'rb').read()).decode()
    y = h - SHELF
    c = CAPTION / 2
    st = f'fill="none" stroke="{W}" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"'
    wifi = f'<g transform="translate({w - 122} {y + 17})"><path d="M7.5 13 0 3.9a11.8 11.8 0 0 1 15 0z" fill="{W}"/></g>'
    batt = f'<path d="M{w - 96} {y + 18.5}h2.2v-1.7h3.6v1.7h2.2v12.7h-8z" fill="{W}"/>'
    return (f'<rect width="{w}" height="{CAPTION}" fill="#1D1836"/>'
            f'<path d="M23 {c}H12.5M17 {c - 4.5}L12.5 {c}l4.5 4.5" {st}/>'
            f'<path d="M{w - 85.5} {c + 4}h11" {st}/>'
            f'<path d="M{w - 53} {c - 2.5}h7.5v7.5h-7.5zM{w - 50.5} {c - 2.5}v-2.5h7.5v7.5h-2.5" {st}/>'
            f'<path d="M{w - 20.5} {c - 4.5}l9 9m0-9l-9 9" {st}/>'
            f'<rect y="{y}" width="{w}" height="{SHELF}" fill="#26232F"/>'
            f'<circle cx="28" cy="{y + 24}" r="18" fill="{W}" fill-opacity=".1"/><circle cx="28" cy="{y + 24}" r="6" fill="none" stroke="{W}" stroke-width="2"/>'
            f'<clipPath id="ci"><circle cx="{w / 2}" cy="{y + 22}" r="16"/></clipPath><image href="data:image/png;base64,{icon}" x="{w / 2 - 16}" y="{y + 6}" width="32" height="32" clip-path="url(#ci)"/>'
            f'<rect x="{w / 2 - 6}" y="{y + 42.5}" width="12" height="2.5" rx="1.25" fill="{W}"/>'
            f'<rect x="{w - 134}" y="{y + 6}" width="126" height="36" rx="18" fill="{W}" fill-opacity=".1"/>'
            f'<rect x="{w - 196}" y="{y + 6}" width="58" height="36" rx="18" fill="{W}" fill-opacity=".1"/>'
            + text(w - 167, y + 28.7, 'Apr 1', 13, 500, font='Roboto') + wifi + batt + text(w - 46, y + 28.7, '9:41', 13, 500, font='Roboto'))


BARS = {'iphone-large': iphone, 'iphone-medium': iphone, 'duo-outer': duo_outer, 'duo-inner': duo_inner, 'ipad': ipad,
        'android': android, 'tablet-7': tablet, 'tablet-10': tablet, 'fold-square': tablet, 'fold-wide': tablet, 'fold-outer': android, 'chromebook': chromebook, 'xr': lambda w, h: ''}


def overlay(cap, w, h):
    return f'<svg viewBox="0 0 {w} {h}" style="position:absolute;inset:0;width:100%;height:100%;display:block">{BARS[cap](w, h)}</svg>'
