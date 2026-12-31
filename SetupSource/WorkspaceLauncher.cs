using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

[assembly: System.Reflection.AssemblyVersion("1.1.0.0")]
[assembly: System.Reflection.AssemblyProduct("Workspace Desktop")]
[assembly: System.Reflection.AssemblyCompany("@bekirand")]

static class WorkspaceLauncher {
    [STAThread]
    static int Main(string[] args) {
        if (args.Length != 2 || (args[0] != "Show" && args[0] != "Hide" && args[0] != "History"))
            return 2;
        string folder = args[1].TrimEnd('\\', '/');
        if (folder.Length < 4 || folder[1] != ':' || folder[2] != '\\' ||
            folder.IndexOfAny(Path.GetInvalidPathChars()) >= 0)
            return 2;

        try {
            string app = AppDomain.CurrentDomain.BaseDirectory;
            string handler = Path.Combine(app, "WorkspaceDesktop.ps1");
            if (!File.Exists(handler)) throw new FileNotFoundException(handler);
            // Pass the path as one literal argument to -File. No command interpreter.
            var start = new ProcessStartInfo {
                FileName = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"),
                WorkingDirectory = app,
                Arguments = "-NoLogo -STA -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File \"" +
                    handler + "\" -Action " + args[0] + " -Folder \"" + folder + "\"",
                UseShellExecute = false,
                CreateNoWindow = true,
                RedirectStandardError = true
            };
            using (var child = Process.Start(start)) {
                string error = child.StandardError.ReadToEnd();
                child.WaitForExit();
                // The handler shows its own dialog. Surface errors before the script started.
                if (child.ExitCode != 0 && !String.IsNullOrWhiteSpace(error))
                    Report(error);
                return child.ExitCode;
            }
        } catch (Exception ex) {
            Report(ex.Message);
            return 1;
        }
    }

    static void Report(string message) {
        MessageBox.Show(message, "Workspace Desktop", MessageBoxButtons.OK, MessageBoxIcon.Warning);
    }
}
