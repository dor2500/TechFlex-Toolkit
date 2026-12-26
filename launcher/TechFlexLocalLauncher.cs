// TechFlex local launcher (draft): replaces the ps2exe build of TechFlex-Toolkit.exe.
// It starts the Windows PowerShell that ships with Windows and runs TechFlex-Toolkit.ps1
// from the same folder as this EXE, as plain text. No script is packed inside the EXE,
// which is what antivirus heuristics flag in ps2exe builds.
// Build (Windows, no downloads):
//   %WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe -nologo -target:winexe -optimize+
//     -r:System.Windows.Forms.dll -win32manifest:TechFlexLocalLauncher.manifest
//     -win32icon:assets\app.ico -out:dist\TechFlex-Toolkit.exe TechFlexLocalLauncher.cs
using System;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Windows.Forms;

static class TechFlexLocalLauncher
{
    [STAThread]
    static int Main(string[] args)
    {
        string appDir = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(appDir, "TechFlex-Toolkit.ps1");
        if (!File.Exists(script))
        {
            MessageBox.Show("TechFlex-Toolkit.ps1 was not found next to this file:\n" + script +
                "\n\nExtract the whole ZIP to one folder and try again.",
                "TechFlex Toolkit", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 2;
        }

        // Full path to the PowerShell that ships with Windows, never one from PATH or this folder.
        string sysDir = Environment.GetFolderPath(Environment.SpecialFolder.System);
        string ps = Path.Combine(sysDir, @"WindowsPowerShell\v1.0\powershell.exe");
        if (!File.Exists(ps))
        {
            MessageBox.Show("Windows PowerShell was not found:\n" + ps,
                "TechFlex Toolkit", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 3;
        }

        var sb = new StringBuilder();
        sb.Append("-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File ");
        sb.Append(Quote(script));
        // Pass the launcher's own arguments on (for example -Pro or -InitialLanguage).
        foreach (string a in args) { sb.Append(' ').Append(Quote(a)); }

        var psi = new ProcessStartInfo(ps)
        {
            Arguments = sb.ToString(),
            UseShellExecute = false,   // the child keeps this EXE's admin token (see the manifest)
            CreateNoWindow = true,
            WorkingDirectory = appDir
        };
        try { Process.Start(psi); return 0; }
        catch (Exception ex)
        {
            MessageBox.Show(ex.Message, "TechFlex Toolkit", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    // Windows command-line quoting for one argument.
    static string Quote(string s)
    {
        if (s.Length > 0 && s.IndexOfAny(new[] { ' ', '\t', '"' }) < 0) return s;
        var sb = new StringBuilder("\"");
        int slashes = 0;
        foreach (char c in s)
        {
            if (c == '\\') { slashes++; continue; }
            if (c == '"') { sb.Append('\\', slashes * 2 + 1); sb.Append('"'); slashes = 0; continue; }
            sb.Append('\\', slashes); slashes = 0; sb.Append(c);
        }
        sb.Append('\\', slashes * 2).Append('"');
        return sb.ToString();
    }
}
