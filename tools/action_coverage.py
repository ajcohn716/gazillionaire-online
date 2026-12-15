"""Index actual Flex bindings for local review, never for runtime invocation."""
import argparse
import csv
import re
from collections import Counter
from paths import ROOT
from binding_audit import AUTH, classify

# Equivalent original operations. Multiple visual targets may call the same
# operation. Mark only the implemented dispatch paths, not sibling controls.
HANDLED = {
    'frm_DistanceChart_choose_planet': 'chart', 'frm_WinGame3_yes': 'yes',
    'frm_Planets_select_planet': 'planet', 'frm_Planets2_set_planet': 'replace',
    'frm_HowManyPlayers_setNumPlayers': 'setup', 'initializeGame': 'setup',
    'frm_Planets_continue': 'next', 'frm_Planets_randomize': 'randomize',
    'frm_Opponents_continue': 'next', 'frm_ChooseShip_choose_ship': 'ship',
    'frm_ChooseShip2_confirm_selection': 'yes', 'frm_ChooseShip3_continue': 'next',
    'frm_PlayerTurn_continue': 'next', 'frm_PlayerTurn2_continue': 'next',
    'frm_Travel4_ok': 'next', 'frm_Travel5_ok': 'next', 'frm_Tutorial_enter': 'next',
    'frm_Market_quick': 'quick', 'frm_Market_buy_sell': 'trade',
    'frm_LeavePlanet_select_planet': 'travel', 'frm_Auction_ok': 'next',
    'frm_Travel1_fast': 'auto', 'frm_Travel2_ok': 'next',
    'frm_Travel2_yes': 'yes', 'frm_Travel2_no': 'no', 'frm_Travel3_load': 'next',
    'frm_WinGame3_ok': 'next', 'frm_WinGame3_no': 'no', 'frm_Bankrupt2_continue': 'next',
    'frm_MainMenu_marketplace': 'market', 'frm_MainMenu_passengers': 'passengers',
    'frm_Passengers_pick_up': 'collect', 'frm_MainMenu_crew': 'crew', 'frm_Employee_pay': 'pay',
    'frm_MainMenu_fuel': 'fuel', 'frm_Fuel_buy': 'buy', 'frm_MainMenu_zinn': 'zinn',
    'frm_ZinnLoan_repay_max': 'repay', 'frm_ZinnLoan_exit': 'back',
    'doYesNo_yes': 'yes', 'doYesNo_no': 'no', 'doNotes': 'next', 'doAmount': 'amount',
}
DIRECT = {
    '__frm_YesNoNew_button_x_click':'cancel', '__frm_AmountNew_button_x_click':'cancel',
    '__frm_ChooseShip2_no_click':'no', '__frm_Graph_button_continue_click':'next',
    '__frm_MainMenu_leave_planet_click':'depart', '__frm_Market_button_continue_click':'back',
    '__frm_Passengers_button_continue_click':'back', '__frm_Employee_button_continue_click':'back',
    '__frm_Fuel_button_continue_click':'back', '__frm_HelpNew_button_x_click':'next',
    '__frm_Bankrupt1_button_continue_click':'next', '__frm_WinGame_button_continue_click':'next',
    '__frm_WinGame2_button_ok_click':'next',
}
PHASE = {'ChooseShip2':'Confirm','ChooseShip3':'Finance'}
RULES = {
    "Planets":"active system slot 0–6","Planets2":"replacement 0–7 from the current modal",
    "Level":"host setup only, non-tutorial levels 2–6",
    'Market':'row mapping, stock, funds, capacity, holding and quick mode',
    'Warehouse':'location, ownership, storage space and cargo',
    'Stock':'share ownership, current quote and funds',
    'Bank':'cash or savings and amount', 'Loan':'credit headroom or debt and cash',
    'ZinnLoan':'outstanding debt and cash', 'Fuel':'tank room and cash',
    'Passengers':'pickup flag, passenger count and ticket bounds',
    'Employee':'wages due and cash', 'Tax':'tax due and cash',
    'Insurance':'existing policy, quote and funds', 'Advertising':'budget and available funds',
    'LeavePlanet':'current planet, destination and debt gates',
    'Auction':'auction type, bid amount and warning confirmation',
    'Travel2':'active layout, visible choice and event stage',
    'Travel3':'pending opponent or round report', 'ChooseShip':'visible available ship',
    'AmountNew':'parent screen, selection, action and amount limits',
    'YesNoNew':'exact pending confirmation and parent phase',
    'NotesNew':'purpose, text restrictions and active company',
    'Special':'planet, previous visit, event and resource conditions',
    'Supply':'mapped commodity and planet', 'WinGame3':'winner, threshold and visible controls',
}
METHOD = re.compile(r'^      (?:public|private|internal|protected) function (\w+)\(.*?^      }',re.M | re.S)
BINDING = re.compile(r'"id":"frm_([A-Za-z0-9]+)"|"(click|mouseDown|mouseMove|mouseUp|change|keyDown|rollOver|rollOut|show|hide)":"(\w+)"')
WRITE = re.compile(r'\bg((?:\.\w+|\[[^;\n]*?\])+)\s*(?:[+*/-]?=(?!=)|\+\+|--)')


def generate(text, trace):
    catalog = (ROOT/'multiplayer/match/ControlCatalog.as').read_text()
    controls = {}
    for screen, names in re.findall(r'(\w+):"([\w ]+)"',catalog):
        ids = ['button_'+key for key in names.split()]
        if screen == 'Advertising':
            for group in ('passenger','commodity'):
                ids.append(group+'_head_button')
                ids.extend(f'{group}_{n}_button' for n in range(7))
        for index, key in enumerate(ids):
            binding = f'__frm_{screen}_{key}_click'
            if 'function '+binding+'(' not in text or 'function get '+binding[2:-6]+'(' not in text:
                raise ValueError(binding)
            controls[binding] = index
    routines = {m[1]:m[0] for m in METHOD.finditer(text)}
    calls = {name:set(re.findall(r'\b(\w+)\(',body.split('{',1)[1])) & routines.keys()
             for name,body in routines.items()}
    observed = Counter()
    for line in trace.splitlines():
        if line.startswith('step '):
            _, _, _, _, screen, action, arg, *_ = line.split()
            observed[screen,action,arg] += 1
    phase = 'Application'
    seen = set()
    for match in BINDING.finditer(text):
        if match[1]:
            phase = match[1]
            continue
        event, name = match[2], match[3]
        if name not in routines:
            raise ValueError(name)
        seen.add(name)
        own = re.match(r'__frm_([A-Za-z0-9]+)_',name)
        screen = own[1] if own else phase
        if name.startswith(('__mainCanvas','__popup')): screen = 'Application'
        closure, todo = set(), [name]
        while todo:
            current = todo.pop()
            if current not in closure:
                closure.add(current)
                todo.extend(calls[current] - closure)
        fields = set()
        draws = set()
        for fn in closure:
            for path in WRITE.findall(routines[fn]):
                fields.add(re.sub(r'\[(?:[^\[\]]|\[[^\]]*\])*\]', '[]',path).lstrip('.'))
            if 'Math.random()' in routines[fn]:
                draws.add(fn)
        action = DIRECT.get(name)
        if event == 'click' and not action:
            for callee in sorted(calls[name] & HANDLED.keys()):
                if callee in ('doAmount','doNotes','doYesNo_yes','doYesNo_no') and '_button_' not in name:
                    continue
                if callee == 'doAmount' and 'button_ok' not in name: continue
                if callee == 'initializeGame' and 'tutorial' in name: continue
                if callee == 'frm_HowManyPlayers_setNumPlayers' and '_1_click' in name: continue
                action = HANDLED[callee]
                break
        if event == 'click' and 'frm_Warehouse_take_store' in calls[name]:
            action = 'store'
        if event == 'click' and 'frm_Supply_select' in calls[name]:
            action = 'target'
        equivalent = PHASE.get(screen,screen)
        if screen == 'Travel2' and action in ('yes','no'): equivalent = 'Choice'
        count = sum(n for (p,a,_),n in observed.items() if (p,a)==(equivalent,action))
        if action in ('ship','travel','planet','replace','store','target','chart'):
            arg = re.search(r'(?:choose_ship|select_planet|set_planet|take_store|Supply_select|choose_planet)\((\d+)\)',routines[name])
            count = observed[equivalent, action, arg[1]] if arg else 0
        if action == 'trade':
            # Quick commands name a commodity, not the transient display row.
            # Only explicit select commands identify the row unambiguously.
            arg = re.search(r'buy_sell\((\d+)\)',routines[name])
            count = observed[equivalent, 'select', arg[1]] if arg else 0
            action = 'select / trade'
        if name in controls:
            hits = observed[screen, 'control', str(controls[name])]
            count += hits
            suffix = f'control {controls[name]}'
            action = f'{action} / {suffix}' if action else suffix
        status = 'mapped' if action else 'unmapped'
        if event in ('show','hide'): status = 'lifecycle'
        if event in ('rollOver','rollOut','mouseMove','mouseUp','mouseDown'): status = 'pointer'
        yield [screen, event, name, ','.join(sorted(calls[name])), RULES.get(screen,'active screen and enabled control, review branch'),
               ','.join(sorted(fields)) or 'none detected', ','.join(sorted(draws)) or 'none detected',
               'local only' if screen in ('File','SaveGame','LoadGame','Init','NewOrContinue') else 'owner only by default',
               status, action or '-', count if trace else 'not measured']
    missing = [n for n in routines if n.endswith('_click') and n not in seen]
    if missing: raise ValueError(missing)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--require-evidence',action='store_true',
                        help='require all comparison and match logs from a prepared test run')
    args = parser.parse_args()
    trace = ROOT/'build/match/host2.log'
    logs = {trace:'COMPLETE ', ROOT/'build/actions.log':'PASS finance',
            ROOT/'build/rare.log':'PASS forced crash and final goal',
            ROOT/'build/decisions.log':'PASS debt cancel, retry, yes and special visit',
            ROOT/'build/positive.log':'PASS positive choices', ROOT/'build/extend.log':'PASS extended target'}
    verified = []
    for path, marker in logs.items():
        if path.exists():
            log = path.read_text()
            if any(line.startswith(marker) for line in log.splitlines()):
                verified.append(log)
    source = (ROOT/'app/src/Gazillionaire.as').read_text()
    rows = list(generate(source, '\n'.join(verified)))
    print(classify(rows, {m[1]:m[0] for m in METHOD.finditer(source)}))
    if args.require_evidence:
        if len(verified) != len(logs):
            raise ValueError('Missing passing traces. Run the fixtures in docs/testing.md')
        original = (ROOT/'build/original-actions.steps').read_bytes()
        if original.count(b'\n') != 301 or original != (ROOT/'build/actions.steps').read_bytes():
            raise ValueError('Expected 301 matching original and online commands')
        uncovered = [r[2] for r in rows if r[11] == AUTH and r[10] == 0 and r[9] not in ('setup','auto')]
        if uncovered:
            raise ValueError('No equivalent command for '+', '.join(uncovered))
        print('PASS command evidence for all non-setup, non-automatic authoritative bindings')
    with (ROOT/'build/action-coverage.tsv').open('w') as out:
        writer = csv.writer(out,delimiter='\t')
        writer.writerow('phase event binding direct_calls validation possible_writes possible_rng visibility status intent equivalent_trace_count classification disposition'.split())
        writer.writerows(rows)
    print(Counter(row[1] for row in rows))
