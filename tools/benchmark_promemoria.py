import argparse
import csv
import json
import re
import subprocess
import time
from pathlib import Path

PACKAGE = 'com.callmeste.planner.qa'
ACTIVITY = f'{PACKAGE}/com.callmeste.planner.MainActivity'
PREVIEW_ID = 2000000001


class Benchmark:
    def __init__(self, args):
        self.adb = [str(args.sdk / 'platform-tools' / 'adb.exe'), '-s', args.device]
        self.layout = ['android', f'--sdk={args.sdk}', 'layout', '--flat', f'--device={args.device}']
        self.timeout = args.timeout
        self.force_doze = args.force_doze
        size = re.findall(r'(\d+)x(\d+)', self.shell('wm', 'size'))[-1]
        self.width, self.height = map(int, size)

    @staticmethod
    def run(command):
        return subprocess.run(command, capture_output=True, check=True, timeout=30,
                              encoding='utf-8', errors='replace').stdout

    def shell(self, *args):
        return self.run([*self.adb, 'shell', *map(str, args)])

    def focus(self):
        return next((line for line in self.shell('dumpsys', 'window').splitlines()
                     if 'mCurrentFocus=' in line), '')

    def nodes(self):
        if f'{PACKAGE}/' not in self.focus():
            raise RuntimeError('Acta Test non è in primo piano')
        raw = next(line for line in self.run(self.layout).splitlines()
                   if line.startswith('[{'))
        return [node for window in json.loads(raw) if window['type'] == 'APPLICATION'
                for node in window.get('content', [])]

    @staticmethod
    def find(nodes, pattern):
        return next((node for node in nodes if re.search(pattern, '\n'.join(
            node.get(field, '') or '' for field in ('text', 'content-desc')
        ), re.M)), None)

    def tap(self, node):
        if not node or f'{PACKAGE}/' not in self.focus():
            raise RuntimeError('Controllo di Acta Test non visibile')
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node['bounds']))
        if x1 >= x2 or y1 >= y2:
            raise RuntimeError('Area del controllo non visibile')
        self.shell('input', 'tap', (x1 + x2) // 2, (y1 + y2) // 2)

    def swipe(self, down):
        if f'{PACKAGE}/' not in self.focus():
            raise RuntimeError('Acta Test ha perso il primo piano')
        y1, y2 = 78 * self.height // 100, 34 * self.height // 100
        if not down:
            y1, y2 = y2, y1
        self.shell('input', 'swipe', self.width // 2, y1, self.width // 2, y2, 450)

    def find_scrolling(self, pattern, down):
        for i in range(4):
            node = self.find(self.nodes(), pattern)
            if node:
                return node
            if i < 3:
                self.swipe(down)
        raise RuntimeError(f'Controllo assente: {pattern}')

    def open_health(self):
        focus = self.focus()
        if 'launcher' in focus:
            self.shell('am', 'start', '-n', ACTIVITY)
        elif f'{PACKAGE}/' not in focus:
            raise RuntimeError('Il display è bloccato o un’altra app è in uso')
        nodes = self.nodes()
        if self.find(nodes, r'^Batteria e Notifiche$') and not self.find(nodes, r'Verifica permessi'):
            return
        tab = self.find(nodes, r'^Impostazioni$')
        if tab:
            self.tap(tab)
            self.tap(self.find_scrolling(r'^Notifiche\s*$', True))
        self.tap(self.find_scrolling(r'^Batteria e Notifiche$', True))

    def mode(self, priority=None):
        switch = self.find_scrolling(r'Priorit[^\n]+ massima', True)
        enabled = 'CHECKED' in (switch.get('state') or [])
        if priority is None or enabled == priority:
            return enabled
        self.tap(switch)
        return self.mode()

    def schedule(self):
        test = self.find_scrolling(r'Invia un avviso di prova', False)
        start = int(self.shell('date', '+%s').strip()) * 1000
        self.tap(test)
        for _ in range(8):
            values = re.findall(
                rf'origWhen (\d{{13}}).*{re.escape(PACKAGE)}.*windowLength (\d+)'
                r'.*ScheduledNotificationReceiver.*flags (0x[\da-f]+)',
                self.shell('dumpsys', 'alarm'),
            )
            for when, window, flags in values:
                if start + 59000 <= int(when) <= start + 68000:
                    return int(when), int(window), flags
            time.sleep(.5)
        raise RuntimeError('Nuovo avviso non identificato in AlarmManager')

    def alarm_stats(self):
        raw = self.shell('dumpsys', 'alarm')
        if 'Alarm Stats:' not in raw:
            return None, None
        match = re.search(
            rf'^\s*\S+:{re.escape(PACKAGE)}\s+\+(\S+) running,\s+(\d+) wakeups:',
            raw.split('Alarm Stats:')[-1], re.M,
        )
        if not match:
            return 0, 0
        scales = {'h': 3600000, 'm': 60000, 's': 1000, 'ms': 1}
        running = sum(int(value) * scales[unit]
                      for value, unit in re.findall(r'(\d+)(ms|[hms])', match[1]))
        return int(match[2]), running

    def process_cpu(self):
        try:
            pids = self.shell('pidof', PACKAGE).split()
            if len(pids) != 1 or not pids[0].isdigit():
                return None
            stat = self.shell('cat', f'/proc/{pids[0]}/stat')
            fields = stat.rsplit(')', 1)[1].split()
            return pids[0], int(fields[11]) + int(fields[12])
        except (IndexError, ValueError, subprocess.SubprocessError):
            return None

    def delivered_since(self, expected):
        raw = self.shell('dumpsys', 'notification')
        for record in re.split(r'(?m)^\s+NotificationRecord\(', raw)[1:]:
            first = record.splitlines()[0]
            if f'pkg={PACKAGE} ' not in first or f' id={PREVIEW_ID} ' not in first:
                continue
            stamp = re.search(r'(?m)^\s+when=(\d{13})/', record)
            if stamp and int(stamp[1]) >= expected:
                return int(stamp[1])
        return None

    def sample(self, index, mode):
        self.open_health()
        priority = mode == 'massima'
        if self.mode(priority) != priority:
            raise RuntimeError(f'Impossibile impostare la modalità {mode}')
        expected, window, flags = self.schedule()
        self.shell('input', 'keyevent', 'KEYCODE_HOME')
        if not self.force_doze:
            return self.observe(index, mode, expected, window, flags)
        if 'mForceIdle=false' not in self.shell('dumpsys', 'deviceidle'):
            raise RuntimeError('Doze è già forzato o lo stato iniziale è sconosciuto')
        try:
            self.shell('dumpsys', 'deviceidle', 'force-idle')
            state = self.shell('dumpsys', 'deviceidle')
            if 'mForceIdle=true' not in state or not re.search(r'\bmState=IDLE\b', state):
                raise RuntimeError('Android non è entrato in Doze forzato')
            return self.observe(index, mode, expected, window, flags)
        finally:
            self.shell('dumpsys', 'deviceidle', 'unforce')

    def observe(self, index, mode, expected, window, flags):
        before_wakes, before_running = self.alarm_stats()
        before_cpu = self.process_cpu()
        battery = self.shell('dumpsys', 'battery')
        usb = 'USB powered: true' in battery
        phone_now = int(self.shell('date', '+%s').strip())
        print(f'{index} {mode} programmata {expected}, finestra {window} ms, USB {usb}',
              flush=True)
        time.sleep(max(0, expected / 1000 - phone_now))
        deadline = time.monotonic() + self.timeout
        posted = None
        while time.monotonic() < deadline:
            posted = self.delivered_since(expected)
            if posted is not None:
                break
            time.sleep(2)
        time.sleep(.7)
        after_wakes, after_running = self.alarm_stats()
        after_cpu = self.process_cpu()
        cpu_ticks = None
        if before_cpu and after_cpu and before_cpu[0] == after_cpu[0]:
            cpu_ticks = after_cpu[1] - before_cpu[1]
        return dict(prova=index, modalita=mode,
                    contesto='doze_forzato' if self.force_doze else 'home',
                    usb=usb,
                    previsto_ms=expected, pubblicato_ms=posted,
                    ritardo_ms=None if posted is None else posted - expected,
                    finestra_ms=window, flags=flags,
                    risvegli=None if before_wakes is None or after_wakes is None
                    else after_wakes-before_wakes,
                    gestione_ms=None if before_running is None or after_running is None
                    else after_running-before_running, cpu_tick=cpu_ticks)


def main():
    parser = argparse.ArgumentParser(description='Confronta gli avvisi di prova della sola Acta Test.')
    parser.add_argument('--sdk', type=Path, required=True)
    parser.add_argument('--device', required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--repeats', type=int, default=3, help='Prove per modalità')
    parser.add_argument('--timeout', type=int, default=85, help='Secondi dopo l’orario previsto')
    parser.add_argument('--force-doze', action='store_true',
                        help='Simula Doze, poi ripristina lo stato dopo ogni prova')
    args = parser.parse_args()
    if args.repeats < 1 or args.timeout < 1:
        parser.error('Ripetizioni e timeout devono essere positivi')
    tool = Benchmark(args)
    tool.open_health()
    original = tool.mode()
    modes = (['standard', 'massima', 'massima', 'standard'] * args.repeats)[:2*args.repeats]
    try:
        with args.output.open('x', encoding='utf-8', newline='') as stream:
            writer = None
            for index, mode in enumerate(modes, 1):
                row = tool.sample(index, mode)
                if writer is None:
                    writer = csv.DictWriter(stream, row.keys())
                    writer.writeheader()
                writer.writerow(row)
                stream.flush()
                print(json.dumps(row, ensure_ascii=False), flush=True)
    finally:
        try:
            tool.open_health()
            tool.mode(original)
        except (RuntimeError, subprocess.SubprocessError) as error:
            print(f'Impostazione QA da verificare: {error}', flush=True)


if __name__ == '__main__':
    main()
