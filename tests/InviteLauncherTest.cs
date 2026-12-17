// Build only in a disposable Mono home. The two child processes are test
// fixtures. No calls to Steam or the retail game are made from this test.
using System;
using System.Diagnostics;
using System.IO;
using System.Threading;
using System.Windows.Forms;

partial class Setup {
    static void Until(Func<bool> check) {
        var clock = Stopwatch.StartNew();
        while (!check()) {
            Application.DoEvents();
            Thread.Sleep(25);
            if (clock.ElapsedMilliseconds > 12000) throw new Exception("Launcher state timed out");
        }
    }

    [STAThread]
    public static void TestListener() {
        string temp = Environment.GetEnvironmentVariable("INVITE_FIXTURE");
        if (String.IsNullOrEmpty(temp) || !Root.StartsWith(temp + "/") || Directory.Exists(Root))
            throw new Exception("Expected an unused isolated profile");
        Directory.CreateDirectory(SteamDir);
        Directory.CreateDirectory(Client);
        Directory.CreateDirectory(Path.Combine(Root, "sdk/bin"));
        if (Path.GetFileName(Root) != "0.1.0-alpha.1-steam.3") throw new Exception("Lost steam.3 installation");
        File.WriteAllText(Marker,"0.1.0-alpha.1-steam.3");
        File.WriteAllText(Path.Combine(Client, "GazOnline.swf"),"fixture");
        File.WriteAllText(Path.Combine(Client, "Online.swf"),"fixture");
        File.WriteAllText(Path.Combine(SteamDir, "steam_appid.txt"),"1169100");
        string probe = Path.Combine(SteamDir, "gaz_probe.exe");
        string game = Path.Combine(Root, "sdk/bin/adl.exe");
        File.WriteAllText(probe,"");
        File.WriteAllText(game,@"#!/bin/sh
set -eu
test ""$4"" = -- && test ""$5"" = steam && test ""$6"" = 12345 && test ""${#7}"" = 48 || exit 1
echo guest >> ""$INVITE_FIXTURE/launch""
sleep 1
");
        Process.Start("chmod", "+x \"" + probe + "\" \"" + game + "\"").WaitForExit();
        Application.EnableVisualStyles();
        using (var form = new Setup()) {
            form.Show();
            Until(() => form.status.Text.StartsWith("Ready for Steam invites"));
            string marker = Path.Combine(temp,"launch");
            if (File.Exists(marker)) throw new Exception("Unaccepted invite launched a game");
            form.toggle.PerformClick();
            if (form.steam != null || form.automatic) throw new Exception("Pause failed");
            form.toggle.PerformClick();
            Until(() => form.status.Text.StartsWith("Ready for Steam invites"));
            File.WriteAllText(Path.Combine(temp,"accept"),"");
            Until(() => File.Exists(marker) && form.primary != null);
            Until(() => form.primary == null && form.status.Text.StartsWith("Ready for Steam invites"));
            if (File.ReadAllLines(marker).Length != 1) throw new Exception("Duplicate guest launch");
            form.Close();
            if (form.steam != null) throw new Exception("Listener leaked");
        }
        Console.WriteLine("PASS automatic readiness, pause, accepted invite, single guest, rearm and close");
    }
}

class InviteLauncherTest {
    [STAThread]
    public static void Main() { Setup.TestListener(); }
}
