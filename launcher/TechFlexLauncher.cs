// TechFlex Online launcher: a tiny EXE that starts Windows PowerShell and runs
//   irm https://dor2500.github.io/tf/ | iex
// so the latest TechFlex Toolkit is always the one that runs. Built by build.ps1 with the
// C# compiler that ships with Windows (.NET Framework 4), no extra downloads.
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Windows.Forms;

[assembly: AssemblyTitle("TechFlex Toolkit Online Launcher")]
[assembly: AssemblyDescription("Starts PowerShell and runs the latest TechFlex Toolkit from dor2500.github.io/tf")]
[assembly: AssemblyCompany("dor2500")]
[assembly: AssemblyProduct("TechFlex-Toolkit")]
[assembly: AssemblyCopyright("Copyright (c) 2026 dor2500 (MIT License)")]
[assembly: AssemblyVersion("1.12.1.0")]
[assembly: AssemblyFileVersion("1.12.1.0")]

static class TechFlexLauncher
{
    // Fixed HTTPS address on the project's own GitHub Pages site. Never taken from arguments.
    const string Url = "https://dor2500.github.io/tf/";

    [STAThread]
    static int Main()
    {
        // Full path to the PowerShell that ships with Windows, so a powershell.exe planted
        // in the current folder or on PATH is never the one that runs.
        string sysDir = Environment.GetFolderPath(Environment.SpecialFolder.System);
        string ps = Path.Combine(sysDir, @"WindowsPowerShell\v1.0\powershell.exe");
        if (!File.Exists(ps))
        {
            MessageBox.Show("Windows PowerShell was not found:\n" + ps, "TechFlex Toolkit", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 2;
        }
        string cmd =
            "$Host.UI.RawUI.WindowTitle='TechFlex Toolkit';" +
            "[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12;" +
            "try { irm '" + Url + "' -UseBasicParsing | iex } catch { Write-Host $_.Exception.Message -ForegroundColor Red; Read-Host 'Press Enter to close' }";
        var psi = new ProcessStartInfo(ps)
        {
            Arguments = "-NoProfile -ExecutionPolicy Bypass -Command \"" + cmd.Replace("\"", "\\\"") + "\"",
            UseShellExecute = false,
            WorkingDirectory = sysDir
        };
        try { Process.Start(psi); return 0; }
        catch (Exception ex)
        {
            MessageBox.Show(ex.Message, "TechFlex Toolkit", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }
}
