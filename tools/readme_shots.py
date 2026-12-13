"""Takes the README screenshots from a local web build.

    flutter build web --release --base-href /
    python3 tools/readme_shots.py build/web docs/readme/raw
"""
import functools
import http.server
import json
import os
import sys
import threading

from playwright.sync_api import sync_playwright

SITE, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)

handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=SITE)
server = http.server.ThreadingHTTPServer(('127.0.0.1', 8765), handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
URL = 'http://127.0.0.1:8765/'


def seeded(pets, last):
    state = {
        'adopted': pets, 'lastPet': last, 'pickedPets': True, 'sawGetApp': True,
        'sound': False, 'haptics': False, 'boops': {last: 128},
    }
    # shared_preferences stores JSON-encoded values; one more dumps makes it a JS string literal
    value = json.dumps(json.dumps(json.dumps(state)))
    return f"localStorage.setItem('flutter.quippets.v1', {value});"


def semantics(page):
    page.evaluate("""() => { const p = document.querySelector('flt-semantics-placeholder');
        if (p) p.click(); }""")
    page.wait_for_timeout(800)


def tap_label(page, label):
    el = page.locator(f'flt-semantics[aria-label="{label}"], [role="button"][aria-label*="{label}"]').first
    box = el.bounding_box()
    page.mouse.click(box['x'] + box['width'] / 2, box['y'] + box['height'] / 2)


def stage_center(page):
    # The pet stage is the big area between header and nav; aim a bit above the middle.
    vw, vh = page.viewport_size['width'], page.viewport_size['height']
    return vw / 2, vh * 0.42


with sync_playwright() as p:
    browser = p.chromium.launch(args=['--use-gl=swiftshader', '--enable-unsafe-swiftshader'])
    phone = dict(viewport={'width': 390, 'height': 844}, device_scale_factor=3, is_mobile=True, has_touch=True)

    # 1. Pick your pets (fresh start)
    ctx = browser.new_context(**phone)
    page = ctx.new_page()
    page.goto(URL)
    page.wait_for_timeout(9000)
    page.screenshot(path=f'{OUT}/pick.png')
    semantics(page)
    # Pick three pets if their buttons are labelled
    for name in ['Cat', 'Frog', 'Penguin']:
        try:
            tap_label(page, name)
            page.wait_for_timeout(900)
        except Exception as e:  # noqa: BLE001
            print('pick', name, e)
    page.screenshot(path=f'{OUT}/pick-selected.png')
    ctx.close()

    # 2. A pet page with a line, a few frames after a boop
    for pet, others in [('cat', ['frog', 'penguin']), ('frog', ['cat', 'penguin']), ('penguin', ['cat', 'frog'])]:
        ctx = browser.new_context(**phone)
        ctx.add_init_script(seeded([pet] + others, pet))
        page = ctx.new_page()
        page.goto(URL)
        page.wait_for_timeout(9000)
        page.screenshot(path=f'{OUT}/pet-{pet}-idle.png')
        x, y = stage_center(page)
        page.mouse.click(x, y)
        for ms in (250, 700, 1500):
            page.wait_for_timeout(ms if ms == 250 else ms - 250)
            page.screenshot(path=f'{OUT}/pet-{pet}-{ms}.png')
        # Hold to pet: hearts
        page.wait_for_timeout(2500)
        page.mouse.move(x, y)
        page.mouse.down()
        page.wait_for_timeout(1400)
        page.screenshot(path=f'{OUT}/pet-{pet}-hold.png')
        page.mouse.up()
        page.wait_for_timeout(900)
        page.screenshot(path=f'{OUT}/pet-{pet}-hold-after.png')

        if pet == 'cat':
            semantics(page)
            try:
                tap_label(page, 'All pets')
                page.wait_for_timeout(2000)
                page.screenshot(path=f'{OUT}/all.png')
            except Exception as e:  # noqa: BLE001
                print('all pets', e)
        ctx.close()


    browser.close()
server.shutdown()
print('\n'.join(sorted(os.listdir(OUT))))
