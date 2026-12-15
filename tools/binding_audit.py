"""Classify the pinned Steam UI. Fail when a new operation lacks a disposition."""
from collections import Counter
import re

AUTH = 'Authoritative gameplay mutation'
INFO = 'Read-only gameplay information'
LOCAL = 'Client-local presentation or navigation'
OFFLINE = 'Offline-exclusive functionality'
DUP = 'Duplicate operation'
DEAD = 'Dead or unreachable code'
CATEGORIES = (AUTH, INFO, LOCAL, OFFLINE, DUP, DEAD)


def classify(rows, routines):
    clicks = [r for r in rows if r[1] == 'click']
    if len(clicks) != 519 or len(set(r[2] for r in clicks)) != 519:
        raise ValueError('Review changed click bindings')
    # Compare the complete body within a single screen. Ignore sound cleanup,
    # not constant arguments (e.g. the different commodity and planet indices).
    keys = {}
    for phase, _, name, *_ in clicks:
        body = routines[name].split('{',1)[1]
        keys[name] = phase, re.sub(r'\s+|this\.|stopSound\(\);','',body)
    canonical = {}
    for r in sorted(clicks, key=lambda row:(row[8] != 'mapped', 'control ' not in row[9])):
        canonical.setdefault(keys[r[2]], r[2])
    counts = Counter()
    for row in rows:
        phase,event,name = row[:3]
        if event != 'click':
            if event in ('show','hide'):
                detail = 'Original ViewStack continuation on authority'
            elif event == 'keyDown':
                detail = 'Enter repeats confirmation. Suppressed on embedded host'
            elif event == 'change':
                detail = 'Local language or popup visibility'
            else:
                detail = 'Pointer feedback and dialog positioning'
            row.extend(['Non-click',detail])
            continue
        _, body = keys[name]
        primary = canonical[keys[name]]
        if name == '__frm_Planets_txt_continue_click':
            primary = '__frm_Planets_button_continue_click'
        if name != primary:
            category, detail = DUP, primary
        elif phase in ('SaveGame','LoadGame','Init','NewOrContinue','LavaMind','AboutGaz','Tutorial') or (
            phase == 'File' and row[8] != 'mapped') or (
            phase in ('Level','HowManyPlayers') and row[8] != 'mapped'):
            category, detail = OFFLINE, 'Original single-player setup, tutorial, preferences or save shell'
        elif 'alpha=' in body or 'extra_label.visible' in body:
            category, detail = LOCAL, 'Reveal static description only'
        elif '_help(' in body:
            category, detail = INFO, 'Context help only, no command needed'
        elif row[8] != 'mapped':
            raise ValueError('Unclassified click '+name)
        elif phase.startswith('HelpNew') or phase in ('File','DistanceChart','History','Time','Weather','News','Money','ShipInfo') or (
            phase in ('Market','Warehouse','Supply') and '_view_' in name) or (
            name == '__frm_Warehouse_button_other_click') or (
            phase == 'Graph' and 'continue' not in name) or (
            phase == 'Stock' and 'show_' in name) or (
            phase == 'LeavePlanet' and 'planet_' not in name):
            category, detail = INFO, 'Server-owned panel or return path. No client simulation'
        else:
            category, detail = AUTH, 'Host-only setup' if row[9]=='setup' else 'Host validates and runs original handler or continuation'
        counts[category] += 1
        row.extend([category, detail])
    return {k:counts[k] for k in CATEGORIES}
