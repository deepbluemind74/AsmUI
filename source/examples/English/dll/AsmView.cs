// AsmView.cs - an AsmUI view as a control for Windows Forms, used by both examples and free to reuse
//
// Just compile it along with your program, area.View exists from OnLoad of the form on.

using System;
using System.Runtime.InteropServices;
using System.Windows.Forms;

class AsmView : Control
{
    [DllImport("user32.dll")] static extern IntPtr SetFocus(IntPtr window);
    [DllImport("user32.dll")] static extern int GetDpiForWindow(IntPtr window);

    public IntPtr View { get; private set; }

    public AsmView()
    {
        SetStyle(ControlStyles.Selectable, true);
        TabStop = true;
    }

    // Windows should look for the next tab stop in here too. Otherwise Tab would stop at the last control if there is
    // nothing else in the window
    protected override CreateParams CreateParams
    {
        get { CreateParams p = base.CreateParams; p.ExStyle |= 0x10000; return p; } // WS_EX_CONTROLPARENT
    }

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        View = AUI.ViewCreate(Handle, 0, 0, 100, 100);
        OnResize(e);
    }

    // AsmUI uses units that grow with the scaling, Windows Forms uses pixels
    protected override void OnResize(EventArgs e)
    {
        base.OnResize(e);
        if (View == IntPtr.Zero) return;
        int dpi = GetDpiForWindow(Handle);
        AUI.ViewResize(View, 0, 0, Width * 96 / dpi, Height * 96 / dpi);
    }

    protected override void OnGotFocus(EventArgs e)
    {
        base.OnGotFocus(e);
        SetFocus(AUI.ViewWindow(View));
    }

    // Otherwise Windows Forms would keep the arrow keys and Enter for itself
    protected override bool IsInputKey(Keys key)
    {
        return (key & Keys.KeyCode) != Keys.Tab;
    }

    // A click into the view makes this control the active one for Windows Forms as well
    protected override void WndProc(ref Message message)
    {
        const int WM_PARENTNOTIFY = 0x210, WM_LBUTTONDOWN = 0x201;
        if (message.Msg == WM_PARENTNOTIFY && ((int)(long)message.WParam & 0xFFFF) == WM_LBUTTONDOWN) Select();
        base.WndProc(ref message);
    }
}
