"""Local Linux development installer and optional two-owner test guide."""
import hashlib
import json
import os
from pathlib import Path
import queue
import re
import secrets
import shutil
import subprocess
import sys
import threading
import tkinter as tk
from tkinter import ttk, filedialog, messagebox, simpledialog
import zipfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT/'build'
STEAM = BUILD/'steam'
PROBE = STEAM/'gaz_probe'
CLIENT = BUILD/'client/GazOnline.swf'
HOME = Path.home()
DEFAULT = HOME/'.local/share/Steam/steamapps/common/Gazillionaire'
SDK_HASH = '8c42792e09100988e31e3dc069de2eb1bc60702a0445bb37298ba0c54067c202'
CONTEXT = STEAM/'steam_appid.txt'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def find_ffdec():
    options = [Path(os.getenv('FFDEC_JAR','/usr/share/java/ffdec/ffdec.jar')),
               HOME/'.local/opt/ffdec-24.1.1/ffdec.jar']
    if shutil.which('ffdec'):
        options.append(Path(shutil.which('ffdec')).resolve().with_name('ffdec.jar'))
    return next((p for p in options if p.is_file()), None)


def install(game, jar, notify):
    ref = json.loads((ROOT/'docs/reference/code_match_report.json').read_text())
    if digest(game/'Gazillionaire.swf') != ref['original_sha256']:
        raise ValueError('Unsupported game build. Use the Steam release listed in BUILD.md.')
    if digest(jar) != ref['jpexs_jar_sha256'] or not (jar.parent/'lib').is_dir():
        raise ValueError('Choose ffdec.jar from the complete FFDec 24.1.1 package.')
    sdk = ROOT/'sdk'
    if sdk.exists() and not all((sdk/p).exists() for p in ('bin/amxmlc','bin/adl.exe')):
        raise ValueError('Incomplete SDK folder. Extract the kit to an empty directory.')
    missing = [p for p in ('java','javac','wine','curl','unzip','bash') if not shutil.which(p)]
    if missing:
        raise ValueError('Install these prerequisites first — '+', '.join(missing))
    env = dict(os.environ, FFDEC_JAR=str(jar), TMPDIR=str(BUILD/'downloads'))
    Path(env['TMPDIR']).mkdir(exist_ok=True)
    bindir = BUILD/'installer-bin'
    bindir.mkdir(exist_ok=True)
    wrapper = bindir/'ffdec'
    wrapper.write_text('#!/bin/sh\nexec java -Xmx4g -Djava.awt.headless=true -jar "$FFDEC_JAR" "$@"\n')
    wrapper.chmod(0o700)
    env['PATH'] = str(bindir)+os.pathsep+env['PATH']
    # Do not inherit a developer's game data override into a new kit.
    env.pop('GAZ_DATA_DIR',None)
    with (BUILD/'install.log').open('w') as log:
        with subprocess.Popen([ROOT/'tools/build-online.sh',game],cwd=ROOT,env=env,
                              stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                              text=True,errors='replace') as proc:
            for line in proc.stdout:
                log.write(line)
                if line.startswith(('==>', 'Strict baseline', 'fetch ')):
                    notify(line.strip())
            if proc.wait():
                raise RuntimeError('Installation stopped. See build/install.log. The original game is unchanged.')
    notify('Verified build complete. Choose Play.')


def build_probe(archive, notify):
    if digest(archive) != SDK_HASH:
        raise ValueError('Expected the unmodified Steamworks SDK 1.65 archive.')
    notify('Building the optional 64-bit Steam helper…')
    dest = BUILD/'valve-165'
    with zipfile.ZipFile(archive) as z:
        for item in z.namelist():
            if item.startswith(('sdk/public/steam/', 'sdk/redistributable_bin/linux64/')):
                z.extract(item,dest)
    with (BUILD/'probe-install.log').open('w') as log:
        for cmd in (['cmake','-S',ROOT/'probes/steam','-B',STEAM,'-DSDK='+str(dest/'sdk')],
                    ['cmake','--build',STEAM]):
            subprocess.run(cmd,stdout=log,stderr=subprocess.STDOUT,check=True)
    if not CONTEXT.exists():
        CONTEXT.write_text('1169100\n')
    if CONTEXT.read_text().strip() != '1169100':
        raise ValueError('Unexpected Steam context. Use a fresh extraction.')
    notify('Ready for the ownership check. Start Steam and choose Status.')


def invitation(text):
    if not re.fullmatch(r'[1-9][0-9]{0,4} [a-f0-9]{48} [a-f0-9]{48}',text):
        raise ValueError('Paste a complete private guest invitation from the game.')
    port,suffix = text.split(' ',1)
    if not 1024 <= int(port) <= 65535:
        raise ValueError('Invalid invitation port.')
    return port,suffix


def tunnel_args(destination, code):
    port,_ = invitation(code)
    if not re.fullmatch(r'[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,63}@[a-zA-Z0-9][a-zA-Z0-9.-]{0,252}',destination):
        raise ValueError('Enter a trusted SSH login such as player@host.example')
    return ['ssh','-F','/dev/null','-N','-T','-o','BatchMode=yes',
            '-o','StrictHostKeyChecking=yes','-o','ExitOnForwardFailure=yes',
            '-o','ConnectTimeout=12','-o','ServerAliveInterval=15',
            '-o','PermitLocalCommand=yes','-o','LocalCommand=echo TUNNEL_READY',
            '-L',f'127.0.0.1:{port}:127.0.0.1:{port}',destination]


class Launcher:
    def __init__(self, root):
        self.root = root
        self.running = False
        self.proc = None
        self.events = queue.SimpleQueue()
        self.suffix = ''
        self.code = ''
        root.title('Gazillionaire Online   •   Private alpha')
        root.protocol('WM_DELETE_WINDOW',self.close)
        box = ttk.Frame(root,padding=18)
        box.pack(fill='both',expand=True)
        ttk.Label(box,text='Gazillionaire Online',font=('Sans',18,'bold')).pack(anchor='w')
        ttk.Label(box,text='Private alpha   •   TCP works independently of Steam').pack(anchor='w')
        def buttons(items):
            bar = ttk.Frame(box)
            bar.pack(fill='x',pady=5)
            for text,fn in items:
                ttk.Button(bar,text=text,command=fn).pack(side='left',padx=2)
        buttons([('Install or rebuild', self.setup), ('Play',self.play),
                 ('Second window',lambda:self.play(True)), ('Open guide',self.guide)])
        buttons([('Host direct',lambda:self.encrypted('host')),('Join direct',lambda:self.encrypted('join'))])
        buttons([('Private TCP tunnel',self.tunnel),('Stop tunnel or helper',self.stop)])
        ttk.Separator(box).pack(fill='x',pady=8)
        ttk.Label(box,text='Optional Steam test   •   Two licensed owners on separate networks').pack(anchor='w')
        buttons([('Set up Steam helper',self.sdk),('Status',lambda:self.steam('status')),
                 ('Copy join code',self.copy)])
        self.friends = ttk.Combobox(box, state="readonly", width=58)
        self.friends.pack(anchor="w")
        buttons([("Load Steam friends",self.load_friends),
                 ("Invite selected friend",lambda:self.direct(True)),
                 ("Wait for selected friend",lambda:self.direct(False))])
        self.nonce = ""
        self.game = tk.BooleanVar()
        ttk.Checkbutton(box,text='Carry game traffic (off for the short connectivity check)',
                        variable=self.game).pack(anchor='w')
        buttons([(title,lambda mode=mode:self.steam(mode)) for title,mode in
                 [('Host','host'),('Wait for invite','invite'),('Discover','discover'),('Join by number','join')]])
        self.log = tk.Text(box,width=80,height=13,bg='#101645',fg='#fff0b2',wrap='word',state='disabled')
        self.log.pack(fill='both',expand=True,pady=6)
        self.note('Use Host direct or Join direct for encrypted TCP. Play opens local and optional Steam modes.' if CLIENT.exists() else 'Start with Install or rebuild. Keep this folder in place.')
        self.pump()

    def note(self,msg):
        self.log.configure(state='normal')
        self.log.insert('end',msg+'\n')
        self.log.see('end')
        self.log.configure(state='disabled')

    def pump(self):
        while not self.events.empty():
            msg = self.events.get()
            if msg is None:
                self.running = False
                self.proc = None
                self.nonce = ""
                self.suffix = self.code = ''
            elif isinstance(msg, list):
                self.friends["values"] = msg
                if msg: self.friends.current(0)
                else: self.friends.set("")
                self.note("Choose your Steam friend." if msg else "No Steam friends available.")
            elif self.nonce and re.fullmatch(r"ipc=[1-9][0-9]{3,4}",msg):
                self.play(steam=(msg[4:], self.nonce))
                self.nonce = ""
            elif msg.startswith('ipc=') and self.suffix:
                self.code = msg[4:]+' '+self.suffix
                self.note('Steam connected. Choose Copy join code and paste it into Join game.')
            else:
                self.note(msg)
        self.root.after(120,self.pump)

    def task(self,fn,*args):
        if self.running:
            self.note('Finish the current setup or stop the helper first.')
            return
        self.running = True
        def work():
            try:
                fn(*args,self.events.put)
            except (OSError,ValueError,RuntimeError,subprocess.SubprocessError,zipfile.BadZipFile) as exc:
                self.events.put('Stopped — '+str(exc))
            finally:
                self.events.put(None)
        threading.Thread(target=work,daemon=True).start()

    def guide(self):
        subprocess.Popen(['xdg-open',ROOT/'docs/alpha-qa.md'])

    def setup(self):
        game = DEFAULT
        if not (game/'Gazillionaire.swf').exists():
            folder = filedialog.askdirectory(title='Choose the Steam Gazillionaire folder')
            if not folder: return
            game = Path(folder)
        jar = find_ffdec()
        if not jar or digest(jar) != json.loads((ROOT/'docs/reference/code_match_report.json').read_text())['jpexs_jar_sha256']:
            selected = filedialog.askopenfilename(title='Locate FFDec 24.1.1 — ffdec.jar')
            if not selected: return
            jar = Path(selected)
        if messagebox.askokcancel('Install locally','Close any mod windows first. Build in this folder from your purchased copy? Missing Flex and AIR SDKs will be downloaded.'):
            self.note('Preparing the local build. This can take several minutes.')
            self.task(install,game,jar)

    def play(self,second=False,steam=None):
        if not CLIENT.exists():
            self.setup()
            return
        env = dict(os.environ)
        env.pop('GAZ_DATA_DIR',None)
        with (BUILD/'launch.log').open('a') as log:
            args = ["steam", *steam] if steam else ["second" if second else "first"]
            subprocess.Popen([ROOT/'tools/play-online.sh', *args],
                             cwd=ROOT,env=env,stdout=log,stderr=subprocess.STDOUT)
        self.note('Launching AIR. Allow time for Wine setup on first launch.')

    def encrypted(self, mode):
        if not CLIENT.exists():
            self.setup()
            return
        if self.running:
            self.note('Finish the current task first.')
            return
        if mode == 'host':
            value = simpledialog.askstring('Host direct', 'Enter your public IPv4 address for internet play or LAN IPv4 for local play.\nForward TCP 27650 to this PC for internet play. Append :port to change it.')
            if value and ':' not in value:
                value = value.strip() + ':27650'
        else:
            value = simpledialog.askstring('Join direct', 'Paste the private GZ1 invitation from your host.', show='*')
        if value:
            self.note('Starting encrypted connection…')
            self.task(self.run_direct, mode, value.strip())

    def run_direct(self, mode, value, notify):
        if len(value) > 100 or not re.fullmatch(r'[A-Za-z0-9.:-]+',value):
            raise ValueError('Check your host address or GZ1 invitation.')
        env = dict(os.environ)
        env.pop('GAZ_DATA_DIR',None)
        with subprocess.Popen([sys.executable, '-u', ROOT/'tools/direct.py', mode],
                              cwd=ROOT, env=env, stdin=subprocess.PIPE,
                              stdout=subprocess.PIPE, text=True) as proc:
            self.proc = proc
            with proc.stdin:
                proc.stdin.write(value+'\n')
            for line in proc.stdout:
                notify(line.strip())
            if proc.wait() == 0:
                notify('Direct game closed.')

    def tunnel(self):
        if self.running:
            self.note('Stop the current helper first.')
            return
        dest = simpledialog.askstring('Private TCP tunnel',
            'Existing trusted SSH login (user@host). Requires a verified host and a loaded SSH key.')
        if not dest: return
        code = simpledialog.askstring('Private seat','Paste your original invitation',show='*')
        if not code: return
        try:
            args = tunnel_args(dest.strip(),code.strip())
        except ValueError as exc:
            self.note(str(exc))
            return
        self.note('Connecting. Wait for confirmation before joining.')
        self.task(self.forward,args)

    def forward(self,args,notify):
        with subprocess.Popen(args,stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT,text=True,errors='replace') as proc:
            self.proc = proc
            for line in proc.stdout:
                if line.strip() == 'TUNNEL_READY':
                    notify('Tunnel ready. Paste the original invitation into Join game.')
            rc = proc.wait()
            notify('Tunnel closed.' if rc <= 0 else
                   'Tunnel failed. Check the verified host, SSH key and port availability.')

    def sdk(self):
        if not messagebox.askokcancel('Steam development test','Only proceed with authorized Valve SDK access. Build locally and create the development context for Gazillionaire 1169100?'):
            return
        archive = filedialog.askopenfilename(title='Select steamworks_sdk_165.zip')
        if archive: self.task(build_probe,Path(archive))

    def load_friends(self):
        if not PROBE.exists():
            self.note('Choose Set up Steam helper first.')
            return
        def load(notify):
            result = subprocess.run([PROBE, "friends"], cwd=STEAM, capture_output=True,
                                    timeout=30, text=True, errors="replace")
            if result.returncode:
                raise RuntimeError("Start Steam and rebuild the helper using Set up Steam helper.")
            choices = []
            for line in result.stdout.splitlines():
                m = re.fullmatch(r"friend=([0-9]{17}) ((?:[a-f0-9]{2}){0,128})",line)
                if m:
                    name = bytes.fromhex(m[2]).decode("utf8","replace")
                    choices.append(m[1]+"   "+"".join(c for c in name if c.isprintable()))
            notify(sorted(choices,key=lambda s:s[20:].casefold()))
        self.task(load)

    def direct(self,host):
        if self.running: return
        selected = self.friends.get()
        if self.friends.current() < 0 or not CLIENT.exists():
            self.note("Install the client, load Steam friends and select one.")
            return
        peer = selected[:17]
        if host:
            try:
                copied = self.root.clipboard_get().strip()
                port,secret = invitation(copied)
            except (ValueError,tk.TclError):
                self.note("Create a lobby and click Copy for the guest seat first.")
                return
            if not messagebox.askokcancel("Invite Steam friend", "Invite "+selected+" to the copied seat?"):
                return
            try:
                if self.root.clipboard_get().strip() == copied:
                    self.root.clipboard_clear()
            except tk.TclError:
                pass
            args = ["seat-host",peer,port]
        else:
            self.nonce = secret = secrets.token_hex(24)
            args = ["seat-invite",peer]
            self.note("Keep the guest game closed until Steam connects.")
        self.task(lambda notify:self.probe(args,notify,secret))

    def steam(self,mode):
        if self.running: return
        if not PROBE.exists():
            self.note('Use Set up Steam helper first.')
            return
        args = [mode]
        if mode != 'status':
            peer = simpledialog.askstring('Steam test','Other owner’s 17-digit SteamID')
            if not peer or not re.fullmatch('[0-9]{17}',peer): return
            args.append(peer)
            if mode == 'join':
                lobby = simpledialog.askstring('Steam test','Host’s lobby number')
                if not lobby or not re.fullmatch('[0-9]{1,20}',lobby): return
                args.append(lobby)
            if self.game.get():
                text = simpledialog.askstring('Private seat','Paste the guest invitation from the host’s AIR lobby',show='*')
                if not text: return
                try:
                    port,suffix = invitation(text.strip())
                except ValueError as exc:
                    self.note(str(exc))
                    return
                args[0] = 'bridge-'+mode
                if mode == 'host': args.append(port)
                else: self.suffix = suffix
        self.task(self.probe,args)

    def probe(self,args,notify,secret=""):
        with subprocess.Popen([PROBE,*args],cwd=STEAM,stdin=subprocess.PIPE,stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT,text=True,errors='replace') as proc:
            self.proc = proc
            if secret: proc.stdin.write(secret+"\n")
            proc.stdin.close()
            for line in proc.stdout:
                notify(line.strip())
            rc = proc.wait()
            notify('Helper finished.' if rc == 0 else 'Helper stopped (code %d). See the test guide.' % rc)

    def copy(self):
        if self.code:
            self.root.clipboard_clear()
            self.root.clipboard_append(self.code)
            self.note('Private invitation copied. Keep the helper running.')
        else:
            self.note('Join a Steam game first. For direct TCP use the original invitation.')

    def stop(self):
        if self.proc and self.proc.poll() is None: self.proc.terminate()

    def close(self):
        if self.running and not self.proc:
            self.note('Please wait until setup finishes.')
            return
        self.stop()
        self.root.destroy()


if __name__ == '__main__':
    os.umask(0o077)
    BUILD.mkdir(exist_ok=True)
    root = tk.Tk()
    Launcher(root)
    root.mainloop()
