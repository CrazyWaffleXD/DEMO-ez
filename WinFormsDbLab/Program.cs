using System;
using System.Windows.Forms;

namespace DemoEz.WinFormsDbLab;

internal static class Program
{
    [STAThread]
    private static void Main()
    {
        ApplicationConfiguration.Initialize();
        Application.Run(new MainForm());
    }
}
