// Unofficial Windows playtest. Build with tools/package_windows.py.
using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Reflection;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Win32;

partial class Setup : Form {
    const string Game = "Gazillionaire.swf";
#if STEAM_TEST
    const string Version = "0.1.0-alpha.1-steam.4";
    // Launcher-only update. The verified game kit and save locations are unchanged.
    const string InstallVersion = "0.1.0-alpha.1-steam.3";
    const int Extra = 144;
#else
    const string Version = "0.1.0-alpha.1-direct.1";
    const string InstallVersion = Version;
    const int Extra = 126;
#endif
    static readonly string Home = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "GazOnline");
    static readonly string Root = Path.Combine(Home, InstallVersion);
    static readonly string Client = Path.Combine(Root, "build", "windows");
    static readonly string Log = Path.Combine(Home, "setup.log");
    static readonly string Marker = Path.Combine(Root, "verified");
    static readonly string[,] Packages = {
        {"python", "https://www.python.org/ftp/python/3.14.3/python-3.14.3-embed-amd64.zip", "ad4961a479dedbeb7c7d113253f8db1b1935586b73c27488712beec4f2c894e6", "python"},
        {"jdk", "https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.18%2B8/OpenJDK17U-jdk_x64_windows_hotspot_17.0.18_8.zip", "c24e6215fa75f861d2a900ceec67c620cd2eb6dfb81541087d5981293b16f0e5", ""},
        {"ffdec", "https://github.com/jindrapetrik/jpexs-decompiler/releases/download/version24.1.1/ffdec_24.1.1.zip", "dfa3a36575fd62bccc19750707a2f9d3a01bfc183763a061f07cb4f8cf1e38ed", "ffdec"},
        {"flex", "https://archive.apache.org/dist/flex/4.16.1/binaries/apache-flex-sdk-4.16.1-bin.zip", "757aa19299c8a9c8af0901c1ae35f97fa94b7af0b0a9abc2bab04fe61d756e8b", "sdk"},
        {"air", "https://airdownload.adobe.com/air/win/download/32.0/AdobeAIRSDK.zip", "1b9f9b65af8de3895f5bd55470f6df4bc8f3d104c8344ceb9497fd895559a7c1", "sdk"}
    };

    static string Hash(string file) {
        using (var sha = SHA256.Create())
        using (var input = File.OpenRead(file))
            return BitConverter.ToString(sha.ComputeHash(input)).Replace("-", "").ToLowerInvariant();
    }

    // Only embedded source or an exact pinned package reaches extraction.
    static void Extract(Stream stream, string folder) {
        string prefix = Path.GetFullPath(folder) + Path.DirectorySeparatorChar;
        using (var zip = new ZipArchive(stream, ZipArchiveMode.Read)) {
            foreach (var entry in zip.Entries) {
                if (entry.Name.Length == 0) continue;
                string path = Path.GetFullPath(Path.Combine(folder, entry.FullName));
                if (!path.StartsWith(prefix, StringComparison.OrdinalIgnoreCase))
                    throw new InvalidDataException("Unexpected archive path.");
                Directory.CreateDirectory(Path.GetDirectoryName(path));
                entry.ExtractToFile(path, true);
            }
        }
    }

    internal static void Prepare(string cache, string folder, Action<string> report) {
        Directory.CreateDirectory(cache);
        ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
        for (int i = 0; i < Packages.GetLength(0); i++) {
            string name = Packages[i,0], file = Path.Combine(cache, name + ".zip");
            string label = (i+1) + "/5   " + name.ToUpperInvariant();
            report("Checking " + label);
            if (!File.Exists(file) || Hash(file) != Packages[i,2]) {
                report("Downloading " + label);
                var req = (HttpWebRequest)WebRequest.Create(Packages[i,1]);
                req.UserAgent = "GazOnlineSetup/" + Version;
                req.Timeout = 60000;
                req.ReadWriteTimeout = 60000;
                using (var response = req.GetResponse())
                using (var input = response.GetResponseStream())
                using (var output = File.Create(file)) {
                    byte[] buffer = new byte[131072];
                    int count;
                    long last = 0;
                    while ((count = input.Read(buffer, 0, buffer.Length)) > 0) {
                        output.Write(buffer, 0, count);
                        if (output.Length > 500L * 1024 * 1024) throw new InvalidDataException("Download too large.");
                        if (output.Length - last >= 2097152) {
                            last = output.Length;
                            report("Downloading " + label + "    " + (last >> 20) + " MB");
                        }
                    }
                }
                if (Hash(file) != Packages[i,2]) throw new InvalidDataException(name + " checksum failed.");
            }
            report("Extracting " + label);
            using (var input = File.OpenRead(file))
                Extract(input, Path.Combine(folder, Packages[i,3]));
        }
        File.AppendAllText(Path.Combine(folder, "python", "python314._pth"), "\r\n../tools\r\n");
        using (var input = Assembly.GetExecutingAssembly().GetManifestResourceStream("kit"))
            Extract(input, folder);
    }

    static string Detect() {
        string steam = Registry.GetValue(@"HKEY_CURRENT_USER\Software\Valve\Steam", "SteamPath", null) as string;
        if (String.IsNullOrEmpty(steam)) steam = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86), "Steam");
        string apps = Path.Combine(steam, "steamapps");
        string library = Path.Combine(apps, "libraryfolders.vdf");
        string game = Path.Combine(apps, "common", "Gazillionaire");
        if (File.Exists(Path.Combine(game, Game))) return game;
        if (File.Exists(library) && new FileInfo(library).Length < 1048576)
            foreach (Match m in Regex.Matches(File.ReadAllText(library), "\"path\"\\s+\"([^\"]+)\"")) {
                string path = m.Groups[1].Value.Replace(@"\\", @"\");
                if (!Regex.IsMatch(path, @"^[A-Za-z]:[\\/]")) continue;
                game = Path.Combine(path, "steamapps", "common", "Gazillionaire");
                if (File.Exists(Path.Combine(game, Game))) return game;
            }
        return "";
    }

    readonly TextBox location = new TextBox { ReadOnly = true };
    readonly TextBox login = new TextBox { MaxLength = 318 };
    readonly TextBox port = new TextBox { MaxLength = 5 };
    readonly Label status = new Label();
    readonly ProgressBar progress = new ProgressBar();
    readonly Button install = new Button(), browse = new Button(), play = new Button(),
                    second = new Button(), connect = new Button();
    bool busy;
    Process tunnel;
    string stage = "Waiting", failure = "None";

    void Place(Control control, int x, int y, int width, int height, string text) {
        control.SetBounds(x, y, width, height);
        control.Text = text;
        Controls.Add(control);
    }

    Setup() {
        Text = "Gazillionaire Online  |  Unofficial playtest";
        Font = new Font("Segoe UI", 10);
        ClientSize = new Size(614, 492 + Extra);
        AutoScaleDimensions = new SizeF(96, 96);
        AutoScaleMode = AutoScaleMode.Dpi;
        StartPosition = FormStartPosition.CenterScreen;
        FormBorderStyle = FormBorderStyle.FixedSingle;
        MaximizeBox = false;
        var title = new Label { Font = new Font("Segoe UI", 17, FontStyle.Bold), ForeColor = Color.MidnightBlue };
        Place(title, 22, 16, 565, 42, "Gazillionaire Online    /    " + Version);
        Place(new Label(), 24, 65, 565, 48, "Close the Steam game first. Setup reads your copy and downloads Python, Java, FFDec, Flex and AIR (~700 MB). Allow 4 GB free in your profile.");
        Place(location, 24, 119, 454, 30, "");
        try { location.Text = Detect(); } catch (Exception) { location.Clear(); }
        Place(browse, 486, 116, 104, 32, "Browse...");
        browse.Click += delegate {
            using (var dialog = new OpenFileDialog { Title = "Select Gazillionaire.swf in your Steam game folder", Filter = "Steam game|Gazillionaire.swf" })
                if (dialog.ShowDialog() == DialogResult.OK) location.Text = Path.GetDirectoryName(dialog.FileName);
        };
        Place(install, 24, 164, 164, 40, "Install and verify");
        install.Click += async delegate { await Install(); };
        Place(play, 200, 164, 136, 40, "Play");
        Place(second, 348, 164, 242, 40, "Second local window");
        play.Click += delegate { Launch("app.xml"); };
        second.Click += delegate { Launch("second.xml"); };
        Place(progress, 24, 224, 566, 9, "");
        Place(status, 24, 244, 566, 54, "");
#if STEAM_TEST
        AddSteam();
#else
        AddDirect();
#endif
        Place(new Label(), 24, 303 + Extra, 566, 48, "Optional private SSH tunnel  •  Requires a trusted key and login.\nEnter user@host and only the first number of the invitation.");
        Place(login, 24, 357 + Extra, 286, 30, "");
        Place(port, 320, 357 + Extra, 74, 30, "");
        Place(connect, 405, 353 + Extra, 185, 34, "Connect tunnel");
        connect.Click += delegate { ToggleTunnel(); };
        var report = new Button();
        Place(report, 24, 418 + Extra, 176, 36, "Save setup report");
        report.Click += delegate {
            using (var save = new SaveFileDialog { FileName = "GazOnline-report.txt", Filter = "Text|*.txt" })
                if (save.ShowDialog() == DialogResult.OK) {
                    try { File.WriteAllLines(save.FileName, new[] { Version, Environment.OSVersion.ToString(), stage, failure }); }
                    catch (Exception e) { MessageBox.Show(e.Message); }
                }
        };
        var files = new Button();
        Place(files, 212, 418 + Extra, 165, 36, "Open local files");
        files.Click += delegate {
            try { Directory.CreateDirectory(Home); Process.Start(new ProcessStartInfo(Home) { UseShellExecute = true }); }
            catch (Exception e) { MessageBox.Show(e.Message); }
        };
        Place(new Label(), 24, 464 + Extra, 570, 26, "Keep setup.log private. Reopen this program to play again.");
        FormClosing += delegate(object sender, FormClosingEventArgs e) {
            if (busy) { e.Cancel = true; status.Text = "Setup is running. Please wait for verification."; }
            else {
                StopTunnel();
#if STEAM_TEST
                closing = true;
                retry.Dispose();
                StopSteam();
#else
                if (direct != null) {
                    e.Cancel = true;
                    status.Text = "Close the direct game first to stop the encrypted connection.";
                }
#endif
            }
        };
        RefreshState();
        status.Text = play.Enabled ? "Verified client installed. Choose a play mode." :
            location.Text.Length == 0 ? "Browse to Gazillionaire.swf in your Steam installation." : "Steam copy found. Choose Install and verify.";
    }

#if !STEAM_TEST
    readonly TextBox address = new TextBox { MaxLength = 21 };
    readonly TextBox invitation = new TextBox { MaxLength = 100, UseSystemPasswordChar = true };
    readonly Button hostDirect = new Button(), joinDirect = new Button();
    Process direct;

    void AddDirect() {
        Place(new Label(), 24, 300, 566, 26, "Encrypted TCP  •  Host with your public IPv4:port or paste a GZ1 invite.");
        Place(address, 24, 333, 366, 30, "");
        Place(hostDirect, 405, 329, 185, 34, "Host direct");
        Place(invitation, 24, 376, 366, 30, "");
        Place(joinDirect, 405, 372, 185, 34, "Join direct");
        hostDirect.Click += delegate { Direct(true); };
        joinDirect.Click += delegate { Direct(false); };
    }

    async void Direct(bool host) {
        if (direct != null || !Installed() || busy) return;
        string input = (host ? address : invitation).Text.Trim();
        if (host && !input.Contains(":")) input += ":27650";
        if (host && !Regex.IsMatch(input, @"\A[0-9.]{7,15}:[0-9]{4,5}\z")) {
            status.Text = "Enter your public IPv4 address. Forward TCP 27650 to this PC or specify another port.";
            return;
        }
        if (!host && !Regex.IsMatch(input, @"\AGZ1-[0-9.]{7,15}:[0-9]{4,5}-[0-9a-f]{64}\z")) {
            status.Text = "Paste the entire GZ1 invitation in the box beside Join direct.";
            return;
        }
        var start = new ProcessStartInfo(Path.Combine(Root, "python/python.exe"),
            "-X utf8 -u tools/direct.py " + (host ? "host" : "join")) {
            WorkingDirectory = Root, CreateNoWindow = true, UseShellExecute = false,
            RedirectStandardInput = true, RedirectStandardOutput = true
        };
        using (var proc = new Process { StartInfo = start }) {
            direct = proc;
            RefreshState();
            status.Text = host ? "Starting encrypted host..." : "Connecting to host...";
            try {
                proc.Start();
                proc.StandardInput.WriteLine(input);
                proc.StandardInput.Close();
                string line;
                bool output = false;
                while ((line = await proc.StandardOutput.ReadLineAsync()) != null) {
                    output = true;
                    status.Text = line;
                }
                proc.WaitForExit();
                if (!output) status.Text = "Direct helper failed. Check the verified installation.";
                else if (proc.ExitCode == 0) status.Text = "Direct game closed.";
            } catch (Exception e) { status.Text = e.Message; }
            finally { direct = null; if (!IsDisposed) RefreshState(); }
        }
    }
#endif

    bool Installed() {
        return File.Exists(Marker) && File.Exists(Path.Combine(Client, "GazOnline.swf"))
            && File.Exists(Path.Combine(Client, "Online.swf")) && File.Exists(Path.Combine(Root, "sdk/bin/adl.exe"));
    }

    void RefreshState() {
        bool ready = Installed();
        install.Enabled = browse.Enabled = !busy && !ready;
        connect.Enabled = play.Enabled = second.Enabled = !busy && ready;
        progress.Style = busy ? ProgressBarStyle.Marquee : ProgressBarStyle.Blocks;
        progress.Value = ready ? 100 : 0;
#if STEAM_TEST
        SteamState();
#else
        hostDirect.Enabled = joinDirect.Enabled = play.Enabled = !busy && ready && direct == null;
#endif
    }

    void Report(string text) {
        BeginInvoke(new Action(delegate { stage = status.Text = text; }));
    }

    internal static void Build(string folder, string game, string log, Action<string> report) {
        var start = new ProcessStartInfo(Path.Combine(folder, "python/python.exe"),
            "-X utf8 -u tools/windows_build.py \"" + game + "\"") {
            WorkingDirectory = folder, UseShellExecute = false, CreateNoWindow = true,
            RedirectStandardOutput = true, RedirectStandardError = true
        };
        foreach (string variable in new[] { "GAZ_DATA_DIR", "_JAVA_OPTIONS", "JDK_JAVA_OPTIONS", "CLASSPATH" })
            start.EnvironmentVariables.Remove(variable);
        using (var writer = TextWriter.Synchronized(new StreamWriter(log)))
        using (var child = new Process { StartInfo = start }) {
            child.OutputDataReceived += delegate(object sender, DataReceivedEventArgs line) {
                if (line.Data == null) return;
                writer.WriteLine(line.Data);
                if (line.Data.StartsWith("STEP ")) report(line.Data.Substring(5));
            };
            child.ErrorDataReceived += delegate(object sender, DataReceivedEventArgs line) {
                if (line.Data != null) writer.WriteLine(line.Data);
            };
            child.Start();
            child.BeginOutputReadLine();
            child.BeginErrorReadLine();
            child.WaitForExit();
            if (child.ExitCode != 0) throw new InvalidOperationException("Build failed. Check the local setup.log.");
        }
    }

    async Task Install() {
        string game = location.Text;
        if (game.Length == 0 || !File.Exists(Path.Combine(game, Game))) {
            status.Text = "Select Gazillionaire.swf using Browse."; return;
        }
        busy = true;
        failure = "None";
        RefreshState();
        try {
            await Task.Run(delegate {
                Directory.CreateDirectory(Home);
                using (File.Open(Path.Combine(Home, "install.lock"), FileMode.OpenOrCreate, FileAccess.Write, FileShare.None)) {
                    Report("Checking Steam game version");
                    if (Hash(Path.Combine(game, Game)) != "94e809c2776feea14d740258147344dad40aca07df5ff4fe0f08e08b17c08d27")
                        throw new InvalidDataException("Unrecognized Steam game version. Check your game files.");
                    if (Directory.Exists(Root)) throw new IOException("Existing installation preserved. Check local files.");
                    string folder = Path.Combine(Home, "work-" + Guid.NewGuid().ToString("N").Substring(0, 8));
                    Directory.CreateDirectory(folder);
                    try {
                        Prepare(Path.Combine(Home, "cache"), folder, Report);
                        Build(folder, game, Log, Report);
                        File.WriteAllText(Path.Combine(folder, "verified"), InstallVersion);
                        Directory.Move(folder, Root);
                    } finally {
                        if (Directory.Exists(folder)) {
                            try { Directory.Delete(folder, true); } catch (IOException) { }
                        }
                    }
                }
            });
            stage = status.Text = "Verified. Choose Play. Keep this program open when using a tunnel.";
        } catch (Exception e) {
            failure = e.GetType().Name + " " + e.HResult;
            status.Text = stage + " failed. " + e.Message;
        } finally { busy = false; RefreshState(); }
#if STEAM_TEST
        if (play.Enabled) EnableInvites();
#endif
    }

    void Launch(string xml) {
        try {
#if STEAM_TEST
            if (xml == "app.xml") {
                if (idleListener) StopSteam();
                if (automatic || (steam == null && File.Exists(Path.Combine(SteamDir, "steam_appid.txt")) && Provision())) {
                    TrackGame(Process.Start(new ProcessStartInfo(Path.Combine(Root, "python/python.exe"), "-X utf8 tools/lobby_host.py")
                        { UseShellExecute = false, WorkingDirectory = Root, CreateNoWindow = true }));
                    return;
                }
            }
#endif
            var child = Process.Start(new ProcessStartInfo(Path.Combine(Root, "sdk/bin/adl.exe"), "-profile extendedDesktop " + xml)
                { UseShellExecute = false, WorkingDirectory = Client });
#if STEAM_TEST
            if (xml != "second.xml") TrackGame(child);
            else child.Dispose();
#else
            child.Dispose();
#endif
        } catch (Exception e) {
#if STEAM_TEST
            if (automatic) {
                StopSteam();
                retry.Start();
            }
#endif
            status.Text = e.Message;
        }
    }

    internal static bool Valid(string user, string number) {
        return Regex.IsMatch(user, @"\A[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,63}@[a-zA-Z0-9][a-zA-Z0-9.-]{0,252}\z")
            && ValidPort(number);
    }

    internal static bool ValidPort(string number) {
        return Regex.IsMatch(number, @"\A[1-9][0-9]{3,4}\z") && int.Parse(number) >= 1024 && int.Parse(number) <= 65535;
    }

    void StopTunnel() {
        var old = tunnel;
        tunnel = null;
        if (old != null) {
            try { if (!old.HasExited) old.Kill(); } catch (InvalidOperationException) { }
            old.Dispose();
        }
        connect.Text = "Connect tunnel";
    }

    void ToggleTunnel() {
        if (tunnel != null) { StopTunnel(); status.Text = "Tunnel closed."; return; }
        string p = port.Text, user = login.Text;
        if (!Valid(user, p)) { status.Text = "Check user@host and port (1024 to 65535)."; return; }
        string ssh = Path.Combine(Environment.SystemDirectory, "OpenSSH", "ssh.exe");
        if (!File.Exists(ssh)) { status.Text = "Windows OpenSSH Client is required for this option."; return; }
        var start = new ProcessStartInfo(ssh, "-F none -N -T -o BatchMode=yes -o StrictHostKeyChecking=yes " +
            "-o ExitOnForwardFailure=yes -o ConnectTimeout=12 -o ServerAliveInterval=15 " +
            "-o PermitLocalCommand=yes -o \"LocalCommand=echo TUNNEL_READY\" -L 127.0.0.1:" + p + ":127.0.0.1:" + p + " " + user)
            { UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true };
        var proc = new Process { StartInfo = start, EnableRaisingEvents = true, SynchronizingObject = this };
        proc.Exited += delegate {
            if (tunnel == proc) { StopTunnel(); status.Text = "Tunnel ended. Check the trusted host key, login key and port."; }
        };
        proc.OutputDataReceived += delegate(object sender, DataReceivedEventArgs line) {
            if (line.Data == "TUNNEL_READY" && !IsDisposed)
                BeginInvoke(new Action(delegate { if (proc == tunnel) status.Text = "Tunnel ready. Paste the full invitation in the game and join."; }));
        };
        try {
            proc.Start();
            tunnel = proc;
            connect.Text = "Disconnect";
            status.Text = "Connecting to trusted host...";
            proc.BeginOutputReadLine();
        } catch (Exception e) { proc.Dispose(); tunnel = null; status.Text = e.Message; }
    }

    [STAThread]
    static void Main() {
        Application.EnableVisualStyles();
        Application.Run(new Setup());
    }
}
