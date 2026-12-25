// AsmView.cs - eine View von AsmUI als Control für Windows Forms, für beide Beispiele und zum Übernehmen
//
// Einfach mit übersetzen, ab OnLoad des Formulars gibt es area.View.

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

    // Windows soll den nächsten Tabstopp auch hier drin suchen. Sonst bliebe Tab am letzten Control stehen, wenn es im
    // Fenster nichts anderes gibt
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

    // AsmUI rechnet in Einheiten, die mit der Skalierung wachsen, Windows Forms in Pixeln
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

    // Sonst behielte Windows Forms die Pfeiltasten und die Eingabetaste für sich
    protected override bool IsInputKey(Keys key)
    {
        return (key & Keys.KeyCode) != Keys.Tab;
    }

    // Ein Klick in die View macht auch für Windows Forms dieses Control zum aktiven
    protected override void WndProc(ref Message message)
    {
        const int WM_PARENTNOTIFY = 0x210, WM_LBUTTONDOWN = 0x201;
        if (message.Msg == WM_PARENTNOTIFY && ((int)(long)message.WParam & 0xFFFF) == WM_LBUTTONDOWN) Select();
        base.WndProc(ref message);
    }
}
