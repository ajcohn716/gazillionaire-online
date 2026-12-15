using System;
using System.IO;
using System.Windows.Forms;

class SetupTest {
    [STAThread]
    static void Main(string[] args) {
        if (!Setup.Valid("seat-2@host.example", "1024") || !Setup.Valid("a@b", "65535"))
            throw new Exception("Valid tunnel rejected");
        foreach (string host in new[] { "-o@host", "a@b -v", "a@b\n", "a@host&echo", "a@b:22" })
            if (Setup.Valid(host, "1024")) throw new Exception("Bad SSH destination");
        foreach (string port in new[] { "22", "65536", "1024\n", "1234 invitation" })
            if (Setup.Valid("a@b", port)) throw new Exception("Bad port");
        if (args.Length == 0) return;
        Setup.Prepare(args[0], args[1], Console.WriteLine);
        foreach (string path in new[] { "LICENSE", "tools/windows_build.py", "python/python.exe",
                "sdk/bin/adl.exe", "jdk-17.0.18+8/bin/java.exe", "ffdec/ffdec.jar", "sdk/lib/mxmlc.jar" })
            if (!File.Exists(Path.Combine(args[1], path))) throw new Exception("Missing " + path);
        Console.WriteLine("PASS Windows wizard payload");
    }
}
