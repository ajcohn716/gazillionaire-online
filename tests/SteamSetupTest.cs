using System;
using System.IO;
using System.Reflection;

class SteamSetupTest {
    static void Main(string[] args) {
        foreach (string route in new[] { "local", "direct", "SDR", "relayed-unspecified" })
            if (Setup.Route("route=" + route + " flags=12") != route) throw new Exception("Route parsing");
        if (Setup.Route("route=other flags=12") != null || Setup.Route("route=local") != null)
            throw new Exception("Malformed route");
        if (Setup.Friend("friend=12345678901234567 41c3a90a42") != "AéB   12345678901234567")
            throw new Exception("UTF-8 friend selection");
        foreach (var line in new[] { "friend=1234 80", "friend=12345678901234567 -oops",
                                      "friend=12345678901234567 41\nipc=8888" })
            if (Setup.Friend(line) != null) throw new Exception("Invalid friend");
        string folder = Path.Combine(Path.GetTempPath(), Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(folder);
        try {
            string invalid = Path.Combine(folder, "invalid.dll");
            File.WriteAllText(invalid, "not a runtime");
            try {
                using (var bad = File.OpenRead(invalid)) Setup.Runtime(bad, folder);
                throw new Exception("Accepted wrong runtime");
            } catch (InvalidDataException) { }
            if (File.Exists(Path.Combine(folder,"steam_api64.dll"))) throw new Exception("Installed wrong runtime");
            foreach (var path in args) {
                var exe = Assembly.LoadFile(Path.GetFullPath(path));
                if (exe.GetManifestResourceNames().Length != 4) throw new Exception("Unexpected payload");
                foreach (string name in new[] { "probe", "kit", "llvmLicense" })
                    using (var stream = exe.GetManifestResourceStream(name))
                        if (stream.Length == 0) throw new Exception("Missing resource");
                using (var input = exe.GetManifestResourceStream("steam64")) Setup.Runtime(input, folder);
            }
            if (args.Length != 0 && !File.Exists(Path.Combine(folder, "steam_api64.dll"))) throw new Exception("Missing runtime");
        } finally { Directory.Delete(folder,true); }
        Console.WriteLine("PASS Steam selection and runtime validation");
    }
}
