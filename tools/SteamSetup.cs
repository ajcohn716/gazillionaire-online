// Authorized private test only. The runtime is installed on first Steam use.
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
    Process steam;

    void AddSteam() {
        Place(new Label(), 24, 301, 566, 25, "Steam playtest   •   Hosts copy a guest seat first. Guests leave Play closed.");
        Place(loadFriends, 24, 330, 162, 34, "Steam friends");
        Place(friends, 196, 334, 394, 30, "");
        Place(invite, 24, 374, 166, 34, "Invite friend");
        Place(wait, 196, 374, 196, 34, "Wait for invite");
        Place(stop, 402, 374, 188, 34, "Stop Steam link");
        loadFriends.Click += delegate { StartSteam("friends"); };
        invite.Click += delegate { StartSteam("seat-host"); };
        wait.Click += delegate { StartSteam("seat-invite"); };
        stop.Click += delegate { StopSteam(); status.Text = "Steam link stopped."; };
        friends.SelectedIndexChanged += delegate { SteamState(); };
    }

    void SteamState() {
        bool idle = File.Exists(Marker) && !busy && steam == null;
        loadFriends.Enabled = friends.Enabled = idle;
        invite.Enabled = wait.Enabled = idle && friends.SelectedIndex >= 0;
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
            if (MessageBox.Show("Enable Steam for the private Gazillionaire playtest? This sets up the local test context for Gazillionaire (1169100). Sign in to your own licensed Steam account first.",
                "Private Steam test", MessageBoxButtons.OKCancel) != DialogResult.OK) return false;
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
            "Steamworks API runtime © 1996–2026 Valve Corporation. All rights reserved. Private playtest only.");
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
            if (!Provision()) return;
            string args = mode, secret = "";
            if (mode == "friends") friends.Items.Clear();
            else {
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
                } else {
                    byte[] random = new byte[24];
                    using (var rng = RandomNumberGenerator.Create()) rng.GetBytes(random);
                    secret = BitConverter.ToString(random).Replace("-", "").ToLowerInvariant();
                }
            }
            var start = new ProcessStartInfo(Path.Combine(SteamDir, "gaz_probe.exe"), args) {
                WorkingDirectory = SteamDir, CreateNoWindow = true, UseShellExecute = false,
                RedirectStandardInput = true, RedirectStandardOutput = true, RedirectStandardError = true
            };
            var proc = new Process { StartInfo = start };
            steam = proc;
            SteamState();
            status.Text = "Connecting to Steam...";
            proc.Start();
            proc.BeginErrorReadLine();
            if (secret.Length != 0) proc.StandardInput.WriteLine(secret);
            proc.StandardInput.Close();
            string nonce = mode == "seat-invite" ? secret : "";
            ReadSteam(proc, mode, nonce);
        } catch (Exception e) { StopSteam(); status.Text = e.Message; }
    }

    async void ReadSteam(Process proc, string mode, string nonce) {
        try {
            while (steam == proc) {
                string line = await proc.StandardOutput.ReadLineAsync();
                if (steam != proc) return;
                if (line == null) break;
                if (mode == "friends") {
                    string item = Friend(line);
                    if (item != null) friends.Items.Add(item);
                } else if (line.StartsWith("Invitation requested") || line.StartsWith("Waiting for invitation") ||
                           line.StartsWith("Invitation accepted")) status.Text = line;
                else if (Regex.IsMatch(line, @"^route=(local|direct|SDR|relayed-unspecified) "))
                    status.Text = "Steam connected (" + line.Split(' ')[0].Substring(6) + "). Keep this window open.";
                else if (nonce != "" && line.StartsWith("ipc=") && ValidPort(line.Substring(4))) {
                    Launch("app.xml -- steam " + line.Substring(4) + " " + nonce);
                    nonce = "";
                }
            }
            if (steam != proc) return;
            proc.WaitForExit();
            int rc = proc.ExitCode;
            if (rc == 0 && mode == "friends") {
                if (friends.Items.Count > 0) friends.SelectedIndex = 0;
                status.Text = friends.Items.Count == 0 ? "No Steam friends found." : "Select the friend you want to play with.";
            } else status.Text = rc == 1 ? "Steam initialization failed. Check Steam and the authorized test context." :
                rc == 2 ? "Check Steam sign-in and ownership of Gazillionaire." :
                rc == 0 ? "Steam session finished." : "Steam link ended (" + rc + "). Check the friend and try a fresh invitation.";
        } catch (Exception e) { if (steam == proc) status.Text = e.Message; }
        finally { if (steam == proc) StopSteam(); }
    }

    void StopSteam() {
        var old = steam;
        steam = null;
        if (old != null) {
            try { if (!old.HasExited) old.Kill(); } catch (InvalidOperationException) { }
            old.Dispose();
        }
        SteamState();
    }
}
