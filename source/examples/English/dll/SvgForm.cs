// SvgForm.cs - a form from form.svg in C#, with asmui.dll and asmui_svg.dll. Run tools\Build.ps1 first. Compile in this folder (the compiler is
// part of Windows):
//
//   C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /platform:x64 /target:winexe SvgForm.cs AsmView.cs ..\..\..\build\AsmUI\dll\AsmUI.cs ..\..\..\build\AsmUI\dll\AsmUI_Svg.cs
//
// To run it, put asmui.dll, asmui_svg.dll and examples\English\form.svg next to SvgForm.exe.

using System;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows.Forms;

class SvgForm : Form
{
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr context);
    [DllImport("user32.dll")] static extern int GetDpiForSystem();

    readonly AsmView area = new AsmView();
    IntPtr name, mail, size, amount, progress, status, save, cancel;

    SvgForm()
    {
        int dpi = GetDpiForSystem();
        Text = "Form from SVG in C#";
        ClientSize = new Size(460 * dpi / 96, 340 * dpi / 96);
        StartPosition = FormStartPosition.CenterScreen;
        area.Dock = DockStyle.Fill;
        Controls.Add(area);
    }

    protected override void OnLoad(EventArgs e)
    {
        base.OnLoad(e);
        IntPtr gui = AUISvg.GuiLoad(area.View, Path.Combine(Application.StartupPath, "form.svg"));
        if (gui == IntPtr.Zero)
        {
            MessageBox.Show("form.svg cannot be loaded, error " + AUI.LastError());
            Close();
            return;
        }
        System.Diagnostics.Debug.Write(AUISvg.Report()); // mistyped and duplicate names
        name = AUISvg.GuiControl(gui, "field-name");
        mail = AUISvg.GuiControl(gui, "field-mail");
        size = AUISvg.GuiControl(gui, "slider-storage");
        amount = AUISvg.GuiControl(gui, "label-amount");
        progress = AUISvg.GuiControl(gui, "progress-level");
        status = AUISvg.GuiControl(gui, "label-status");
        cancel = AUISvg.GuiControl(gui, "button-cancel");
        save = AUISvg.GuiControl(gui, "button-create");
        AUI.LayoutFill(gui, 0); // grows with the window, but never smaller than the design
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
        if (handle == save) AUI.ControlSetText(status, "Account created");
        if (handle == cancel) Close();
        if (handle == area.View) AUI.ThemeTitleBar(Handle); // Event_Theme: the theme changed in Windows
    }

    [STAThread]
    static int Main()
    {
        SetProcessDpiAwarenessContext(new IntPtr(-4)); // per monitor, version 2
        if (AUI.Version() != AUI.Version_Binding || AUI.Init() == 0) return 1;
        AUI.ThemeSet(AUI.Theme_System);
        Application.Run(new SvgForm());
        return AUI.Shutdown();
    }
}
