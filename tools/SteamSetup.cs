// Unofficial playtest. The runtime is installed on first Steam use.
// The development context stays local and the TCP client remains independent.
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;

partial class Setup {
    const string RuntimeHash = "e6d9bafb9a41e42fba7b21553db49f8719027af3f0deb23ff86cfc44d60e776d";
    static readonly string SteamDir = Path.Combine(Root, "steam");
    readonly ComboBox friends = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Sorted = true };
    readonly Button loadFriends = new Button(), invite = new Button(), wait = new Button(), stop = new Button();
    readonly Button toggle = new Button();
    readonly Label steamInfo = new Label();
    readonly Timer retry = new Timer { Interval = 5000 };
    Process steam, primary;
    bool automatic, idleListener, closing;

    void AddSteam() {
        Place(steamInfo, 24, 298, 390, 51, "Steam invitations start after installation.");
        Place(toggle, 420, 300, 170, 36, "Enable invites");
        Place(loadFriends, 24, 351, 162, 34, "Steam friends");
        Place(friends, 196, 355, 394, 30, "");
        Place(invite, 24, 395, 166, 34, "Invite friend");
        Place(wait, 196, 395, 196, 34, "Wait for selected");
        Place(stop, 402, 395, 188, 34, "Stop Steam link");
        loadFriends.Click += delegate { StartSteam("friends"); };
        invite.Click += delegate { StartSteam("seat-host"); };
        wait.Click += delegate { StartSteam("seat-invite"); };
        stop.Click += delegate { PauseInvites(); };
        friends.SelectedIndexChanged += delegate { SteamState(); };
        toggle.Click += delegate {
            if (automatic) PauseInvites();
            else EnableInvites();
        };
        Shown += delegate { if (play.Enabled) EnableInvites(); };
        retry.Tick += delegate { retry.Stop(); Listen(); };
    }

    void EnableInvites() {
        if (closing || busy || steam != null || primary != null) return;
        try {
            automatic = Provision();
            if (automatic) Listen();
        } catch (Exception e) { automatic = false; status.Text = e.Message; }
        SteamState();
    }

    void Listen() {
        if (automatic && !closing && primary == null && steam == null) StartSteam("seat-listen");
    }

    void PauseInvites() {
        automatic = false;
        retry.Stop();
        StopSteam();
        status.Text = "Steam invitations paused. Choose Enable invites to resume.";
    }

    void TrackGame(Process child) {
        primary = child;
        SteamState();
        child.SynchronizingObject = this;
        child.Exited += delegate {
            if (closing || primary != child) return;
            primary = null;
            child.Dispose();
            SteamState();
            Listen();
        };
        child.EnableRaisingEvents = true;
    }

    void SteamState() {
        bool ready = !busy && !closing && Installed();
        bool idle = ready && primary == null && steam == null;
        play.Enabled = ready && primary == null && (steam == null || idleListener);
        toggle.Enabled = idle || idleListener;
        toggle.Text = automatic ? "Pause invites" : "Enable invites";
        steamInfo.Text = !ready ? "Steam invitations start after installation." :
            primary != null ? "Game running. Close the game to receive new invitations." :
            automatic ? "Guests accept in Steam. You can minimize this window. Hosts choose Play and invite from the lobby." :
            "Automatic invites are off. Enable them or select a single friend below.";
        loadFriends.Visible = friends.Visible = invite.Visible = wait.Visible = !automatic;
        loadFriends.Enabled = friends.Enabled = idle;
        invite.Enabled = wait.Enabled = idle && friends.SelectedIndex >= 0;
        stop.Visible = !automatic || (steam != null && !idleListener);
        stop.Enabled = steam != null;
    }

    internal static void Runtime(Stream input, string folder) {
        string dll = Path.Combine(folder, "steam_api64.dll");
        string temp = Path.Combine(folder, Guid.NewGuid().ToString("N"));
        try {
            using (var output = File.Create(temp)) input.CopyTo(output);
            if (Hash(temp) != RuntimeHash) throw new InvalidDataException("Steam runtime checksum failed.");
            File.Copy(temp, dll, true);
        } finally { File.Delete(temp); }
    }

    static bool Provision() {
        string dll = Path.Combine(SteamDir, "steam_api64.dll");
        string context = Path.Combine(SteamDir, "steam_appid.txt");
        Directory.CreateDirectory(SteamDir);
        var assembly = Assembly.GetExecutingAssembly();
        if (!File.Exists(context)) {
            if (MessageBox.Show("Enable Steam invitations for Gazillionaire (1169100)? While this launcher is open, Steam may show you in game. Accept an invite from a friend in Steam to join. You can pause invitations here.",
                "Unofficial Steam playtest", MessageBoxButtons.OKCancel) != DialogResult.OK) return false;
            File.WriteAllText(context, "1169100");
        }
        if (File.ReadAllText(context).Trim() != "1169100") throw new InvalidDataException("Unexpected Steam context.");
        if (!File.Exists(dll) || Hash(dll) != RuntimeHash)
            using (var input = assembly.GetManifestResourceStream("steam64")) Runtime(input, SteamDir);
        using (var input = assembly.GetManifestResourceStream("probe"))
        using (var output = File.Create(Path.Combine(SteamDir, "gaz_probe.exe"))) input.CopyTo(output);
        using (var input = assembly.GetManifestResourceStream("llvmLicense"))
        using (var output = File.Create(Path.Combine(SteamDir, "LLVM-LICENSE.txt"))) input.CopyTo(output);
        File.WriteAllText(Path.Combine(SteamDir, "NOTICE.txt"),
            "Steamworks API runtime © 1996–2026 Valve Corporation. All rights reserved.");
        return true;
    }

    internal static string Friend(string line) {
        var match = Regex.Match(line, @"\Afriend=([0-9]{17}) ((?:[a-f0-9]{2}){0,128})\z");
        if (!match.Success) return null;
        string hex = match.Groups[2].Value;
        byte[] data = new byte[hex.Length/2];
        for (int i=0; i<data.Length; i++) data[i] = Convert.ToByte(hex.Substring(i*2,2),16);
        return Regex.Replace(Encoding.UTF8.GetString(data), @"[\p{C}\p{Zl}\p{Zp}]", "") + "   " + match.Groups[1].Value;
    }

    void StartSteam(string mode) {
        if (steam != null) return;
        try {
            if (mode != "seat-listen" && !Provision()) return;
            string args = mode, secret = "";
            if (mode == "friends") friends.Items.Clear();
            else if (mode != "seat-listen") {
                string friend = (string)friends.SelectedItem;
                args += " " + friend.Substring(friend.Length-17);
                if (mode == "seat-host") {
                    string code = Clipboard.GetText().Trim();
                    var seat = Regex.Match(code, @"\A([1-9][0-9]{3,4}) ([a-f0-9]{48} [a-f0-9]{48})\z");
                    if (!seat.Success || !ValidPort(seat.Groups[1].Value)) {
                        status.Text = "Create a lobby in Play, then click Copy for the guest seat."; return;
                    }
                    if (MessageBox.Show("Invite " + friend + " to the copied guest seat?", "Send Steam invitation",
                        MessageBoxButtons.OKCancel) != DialogResult.OK) return;
                    args += " " + seat.Groups[1].Value;
                    secret = seat.Groups[2].Value;
                    if (Clipboard.GetText().Trim() == code) Clipboard.Clear();
                }
            }
            bool guest = mode == "seat-listen" || mode == "seat-invite";
            if (guest) {
                byte[] random = new byte[24];
                using (var rng = RandomNumberGenerator.Create()) rng.GetBytes(random);
                secret = BitConverter.ToString(random).Replace("-", "").ToLowerInvariant();
            }
            var start = new ProcessStartInfo(Path.Combine(SteamDir, "gaz_probe.exe"), args) {
                WorkingDirectory = SteamDir, CreateNoWindow = true, UseShellExecute = false,
                RedirectStandardInput = true, RedirectStandardOutput = true, RedirectStandardError = true
            };
            var proc = new Process { StartInfo = start };
            steam = proc;
            idleListener = mode == "seat-listen";
            SteamState();
            status.Text = "Connecting to Steam...";
            proc.Start();
            proc.BeginErrorReadLine();
            if (secret.Length != 0) proc.StandardInput.WriteLine(secret);
            proc.StandardInput.Close();
            ReadSteam(proc, mode, guest ? secret : "");
        } catch (Exception e) { automatic = false; StopSteam(); status.Text = e.Message; }
    }

    internal static string Route(string line) {
        var match = Regex.Match(line, @"^route=(local|direct|SDR|relayed-unspecified) ");
        return match.Success ? match.Groups[1].Value : null;
    }

    async void ReadSteam(Process proc, string mode, string nonce) {
        bool accepted = false, verified = false, listenAgain = false;
        try {
            while (steam == proc) {
                string line = await proc.StandardOutput.ReadLineAsync();
                if (steam != proc) return;
                if (line == null) break;
                string route = Route(line);
                if (mode == "friends") {
                    string item = Friend(line);
                    if (item != null) friends.Items.Add(item);
                } else if (line == "Listening for Steam invitations") {
                    status.Text = "Ready for Steam invites. Accept in Steam to join automatically.";
                } else if (line.StartsWith("Invitation accepted")) {
                    accepted = true;
                    idleListener = false;
                    SteamState();
                    status.Text = "Checking your friend's lobby...";
                } else if (accepted && line == "Verified lobby owner") {
                    verified = true;
                } else if (line.StartsWith("Invitation requested") || line.StartsWith("Waiting for invitation"))
                    status.Text = line;
                else if (route != null)
                    status.Text = "Steam connected (" + route + "). Keep this window open.";
                else if (verified && nonce != "" && line.StartsWith("ipc=") && ValidPort(line.Substring(4))) {
                    Launch("app.xml -- steam " + line.Substring(4) + " " + nonce);
                    nonce = "";
                }
            }
            if (steam != proc) return;
            proc.WaitForExit();
            int rc = proc.ExitCode;
            listenAgain = accepted && (rc == 0 || rc == 5);
            if (rc == 0 && mode == "friends") {
                if (friends.Items.Count > 0) friends.SelectedIndex = 0;
                status.Text = friends.Items.Count == 0 ? "No Steam friends found." : "Select the friend you want to play with.";
            } else status.Text = rc == 1 ? "Steam initialization failed. Check Steam and the authorized test context." :
                rc == 2 ? "Check Steam sign-in and ownership of Gazillionaire." :
                rc == 0 ? "Steam session finished." : "Steam link ended (" + rc + "). Check the friend and try a fresh invitation.";
        } catch (Exception e) { if (steam == proc) status.Text = e.Message; }
        finally {
            if (steam == proc) {
                if (!listenAgain) automatic = false;
                StopSteam();
                if (automatic && !closing && primary == null) retry.Start();
            }
        }
    }

    void StopSteam() {
        var old = steam;
        steam = null;
        idleListener = false;
        if (old != null) {
            try { if (!old.HasExited) { old.Kill(); old.WaitForExit(2000); } } catch (InvalidOperationException) { }
            old.Dispose();
        }
        SteamState();
    }
}
