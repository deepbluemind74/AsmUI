// SvgFormular.cs - ein Formular aus formular.svg in C#, mit asmui.dll und asmui_svg.dll. Vorher tools\Build.ps1
// ausführen, dann in diesem Ordner (der Compiler gehört zu Windows):
//
//   C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /platform:x64 /target:winexe SvgFormular.cs AsmView.cs ..\..\..\build\AsmUI\dll\AsmUI.cs ..\..\..\build\AsmUI\dll\AsmUI_Svg.cs
//
// Zum Starten gehören asmui.dll, asmui_svg.dll und examples\Deutsch\formular.svg neben SvgFormular.exe.

using System;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows.Forms;

class SvgFormular : Form
{
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr context);
    [DllImport("user32.dll")] static extern int GetDpiForSystem();

    readonly AsmView area = new AsmView();
    IntPtr name, mail, size, amount, progress, status, save, cancel;

    SvgFormular()
    {
        int dpi = GetDpiForSystem();
        Text = "Formular aus SVG in C#";
        ClientSize = new Size(460 * dpi / 96, 340 * dpi / 96);
        StartPosition = FormStartPosition.CenterScreen;
        area.Dock = DockStyle.Fill;
        Controls.Add(area);
    }

    protected override void OnLoad(EventArgs e)
    {
        base.OnLoad(e);
        IntPtr gui = AUISvg.GuiLoad(area.View, Path.Combine(Application.StartupPath, "formular.svg"));
        if (gui == IntPtr.Zero)
        {
            MessageBox.Show("formular.svg lässt sich nicht laden, Fehler " + AUI.LastError());
            Close();
            return;
        }
        System.Diagnostics.Debug.Write(AUISvg.Report()); // vertippte und doppelte Namen
        name = AUISvg.GuiControl(gui, "field-name");
        mail = AUISvg.GuiControl(gui, "field-mail");
        size = AUISvg.GuiControl(gui, "slider-speicher");
        amount = AUISvg.GuiControl(gui, "label-menge");
        progress = AUISvg.GuiControl(gui, "progress-stand");
        status = AUISvg.GuiControl(gui, "label-status");
        cancel = AUISvg.GuiControl(gui, "button-abbrechen");
        save = AUISvg.GuiControl(gui, "button-anlegen");
        AUI.LayoutFill(gui, 0); // wächst mit dem Fenster, aber nicht kleiner als der Entwurf
        MinimumSize = Size - ClientSize + new Size(AUISvg.GuiWidth(gui) * DeviceDpi / 96, AUISvg.GuiHeight(gui) * DeviceDpi / 96);

        AUI.ControlSetValue(size, 50);
        AUI.ControlSetText(amount, "50 GB");
        AUI.ControlEnable(save, 0);
        AUI.ControlFocus(name);
        AUI.EventSetCallback(OnEvent, IntPtr.Zero);
        AUI.ThemeTitleBar(Handle);
    }

    void OnEvent(IntPtr window, int type, IntPtr handle, IntPtr info)
    {
        if (handle == size) AUI.ControlSetText(amount, AUI.ControlGetValue(size) + " GB");
        if (handle == name || handle == mail)
        {
            int done = (AUI.ControlGetText(name) != "" ? 50 : 0) + (AUI.ControlGetText(mail) != "" ? 50 : 0);
            AUI.ControlSetValue(progress, done);
            AUI.ControlEnable(save, done == 100 ? 1 : 0);
        }
        if (handle == save) AUI.ControlSetText(status, "Konto angelegt");
        if (handle == cancel) Close();
        if (handle == area.View) AUI.ThemeTitleBar(Handle); // Event_Theme: in Windows änderte sich das Design
    }

    [STAThread]
    static int Main()
    {
        SetProcessDpiAwarenessContext(new IntPtr(-4)); // je Bildschirm, Version 2
        if (AUI.Version() != AUI.Version_Binding || AUI.Init() == 0) return 1;
        AUI.ThemeSet(AUI.Theme_System);
        Application.Run(new SvgFormular());
        return AUI.Shutdown();
    }
}
