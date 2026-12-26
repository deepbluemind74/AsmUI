// HelloWorld.cs - AsmUI in C# with Windows Forms, with asmui.dll only. Run tools\Build.ps1 first. Compile in this folder (the compiler is part
// of Windows):
//
//   C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /platform:x64 /target:winexe HelloWorld.cs AsmView.cs ..\..\..\build\AsmUI\dll\AsmUI.cs
//
// To run it, put asmui.dll next to HelloWorld.exe.

using System;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows.Forms;

class HelloWorld : Form
{
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr context);
    [DllImport("user32.dll")] static extern int GetDpiForSystem();

    readonly AsmView area = new AsmView();
    IntPtr field, button, label;

    HelloWorld()
    {
        int dpi = GetDpiForSystem();
        Text = "AsmUI in C#";
        ClientSize = new Size(380 * dpi / 96, 200 * dpi / 96);
        StartPosition = FormStartPosition.CenterScreen;
        area.Dock = DockStyle.Fill;
        Controls.Add(area);
    }

    protected override void OnLoad(EventArgs e)
    {
        base.OnLoad(e);
        IntPtr view = area.View;
        IntPtr column = AUI.ColumnCreate(view, 12), row = AUI.RowCreate(view, 8);
        AUI.LayoutAdd(row, AUI.LabelCreate(view, 0, 0, 0, 0, "Your name", 0), 80, 0);
        field = AUI.TextFieldCreate(view, 0, 0, 0, 0, "");
        AUI.LayoutAdd(row, field, 100, 1);
        AUI.LayoutAdd(column, row, 32, 0);
        button = AUI.ButtonCreate(view, 0, 0, 0, 0, "Greet");
        AUI.LayoutAdd(column, button, 40, 0);
        label = AUI.LabelCreate(view, 0, 0, 0, 0, "", AUI.Label_Center);
        AUI.LayoutAdd(column, label, 28, 0);
        AUI.LayoutFill(column, 20);

        AUI.EventSetCallback(OnEvent, IntPtr.Zero);
        AUI.ThemeTitleBar(Handle);
    }

    // Receives all events as soon as the loop in Application.Run fetches messages
    void OnEvent(IntPtr window, int type, IntPtr handle, IntPtr info)
    {
        if (type != AUI.Event_Click || handle != button) return;
        string name = AUI.ControlGetText(field);
        AUI.ControlSetText(label, "Hello " + (name == "" ? "World" : name) + "!");
    }

    [STAThread]
    static int Main()
    {
        SetProcessDpiAwarenessContext(new IntPtr(-4)); // per monitor, version 2
        if (AUI.Version() != AUI.Version_Binding || AUI.Init() == 0) return 1;
        AUI.ThemeSet(AUI.Theme_System);
        Application.Run(new HelloWorld());
        return AUI.Shutdown();
    }
}
