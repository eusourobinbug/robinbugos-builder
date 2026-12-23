// ============================================================================
//  ROBIN BUG OS - lançador da Central do Bug
//  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug!
//  Este .exe só abre a Central (App\RobinBug-Central.ps1) sem janela preta,
//  já como administrador (o manifesto pede a permissão do Windows).
//  É compilado no seu próprio PC por App\lancador\compilar.ps1.
// ============================================================================
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Windows.Forms;

[assembly: AssemblyTitle("Robin Bug Central")]
[assembly: AssemblyProduct("Robin Bug OS")]
[assembly: AssemblyDescription("Central do Bug - gera a ISO do Robin Bug OS")]
[assembly: AssemblyCompany("@eusourobinbug")]
[assembly: AssemblyVersion("1.0.0.0")]
[assembly: AssemblyFileVersion("1.0.0.0")]

static class Programa
{
    [STAThread]
    static void Main()
    {
        string pasta = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(pasta, @"App\RobinBug-Central.ps1");
        if (!File.Exists(script))
        {
            MessageBox.Show("Não achei o arquivo:\n" + script + "\n\nDeixe o \"Robin Bug Central.exe\" dentro da pasta RobinBugOS.",
                            "Robin Bug OS", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return;
        }
        string ps = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
        var info = new ProcessStartInfo(ps, "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + script + "\"");
        info.UseShellExecute = false;
        info.CreateNoWindow = true;
        info.WorkingDirectory = pasta;
        try { Process.Start(info); }
        catch (Exception e)
        {
            MessageBox.Show("Não consegui abrir a Central:\n" + e.Message, "Robin Bug OS", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }
}
