// Binding.cs - prüft AsmUI.cs und AsmUI_Svg.cs und damit jede Funktion von asmui.dll und asmui_svg.dll aus einer
// anderen Sprache
//
// Die Ausgabe sieht aus wie die der PureBasic-Tests, tools\Test.ps1 wertet sie genauso aus. Das Fenster liegt außerhalb
// des Bildschirms und nimmt keinen Fokus, die Maus kommt als Fensternachricht.

using System;
using System.Collections.Generic;
using System.Drawing;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Automation;
using System.Windows.Forms;

class Quiet : Form
{
    protected override bool ShowWithoutActivation { get { return true; } }

    protected override CreateParams CreateParams
    {
        get { CreateParams p = base.CreateParams; p.ExStyle |= 0x08000080; return p; } // NOACTIVATE, TOOLWINDOW
    }
}

static class Binding
{
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr window, int message, IntPtr wparam, IntPtr lparam);
    [DllImport("kernel32.dll")] static extern uint SetErrorMode(uint mode);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr handle);

    static int passed, failed;
    static readonly List<string> events = new List<string>();
    static string paint = "", last = "";
    static int freed;

    static void Check(bool ok, string name, string detail)
    {
        if (ok) passed++; else failed++;
        Console.WriteLine((ok ? "ok    " : "FAIL  ") + name + (ok ? "" : ": " + detail));
    }

    static void Equal(object actual, object expected, string name)
    {
        Check(Equals(actual, expected), name, actual + " statt " + expected);
    }

    static void Click(IntPtr view, int x, int y)
    {
        IntPtr place = new IntPtr(y << 16 | x), window = AUI.ViewWindow(view);
        SendMessage(window, 0x201, new IntPtr(1), place);
        SendMessage(window, 0x202, IntPtr.Zero, place);
    }

    static void Pump()
    {
        for (int i = 0; i < 5; i++) Application.DoEvents();
    }

    // Räumt alles weg, worauf nur noch AsmUI zeigt
    static void Collect()
    {
        for (int i = 0; i < 3; i++) { GC.Collect(); GC.WaitForPendingFinalizers(); }
    }

    static void Connect(string mark)
    {
        AUI.EventSetCallback(delegate(IntPtr window, int type, IntPtr handle, IntPtr info)
        {
            events.Add(mark + type + ":" + handle + ":" + info + ":" + window);
        }, new IntPtr(0x123456789AL));
    }

    static IntPtr Create(IntPtr view, string mark)
    {
        return AUI.CustomCreate(view, 200, 0, 60, 20, "Größe", AUI.Role_Slider,
            delegate(IntPtr control, IntPtr info, int message, int value, float x, float y)
            {
                if (message == AUI.Custom_Free) freed += (int)info;
                if (message == AUI.Custom_MouseDown) { AUI.CustomChange(control, (int)x + (int)y); return 1; }
                if (message != AUI.Custom_Paint) return 0;
                int ok = AUI.PaintBox(0, 0, x, y, 0x0000FF, 0, 0) + AUI.PaintCircle(9, 9, 5, 0, 1) + AUI.PaintLine(0, 0, x, y, 0, 2) +
                    AUI.PaintText(0, 0, x, y, "Größe", 0, AUI.Text_Center, 12) + AUI.PaintFocus() + AUI.PaintClip(0, 0, x, y) +
                    AUI.PathMove(0, 0) + AUI.PathLine(9, 0) + AUI.PathCurve(9, 5, 5, 9, 0, 9) + AUI.PathArc(20, 20, 5, 0, 90) +
                    AUI.PathClose() + AUI.PathGradient(0, 0, x, y, 0xFFFFFF) + AUI.PathGradientColor(0.5f, 0xFF) + AUI.PathFill(0) +
                    AUI.PathGradientRadial(9, 9, 5, 0xFFFFFF) + AUI.PathDash(4, 2, 0) + AUI.PathStroke(0, 1);
                paint = mark + ok + ":" + x + ":" + y + ":" + (AUI.PaintSetFont(IntPtr.Zero) == 1 && AUI.PaintTextWidth("Größe", 0, 12) > 20);
                return 1;
            }, new IntPtr(7));
    }

    // Zeilen eines eigenen Controls, gefragt von einem Client in einem anderen Thread
    static void Rows(IntPtr view)
    {
        IntPtr list = AUI.CustomCreate(view, 270, 0, 60, 50, "Größen", AUI.Role_List,
            delegate(IntPtr control, IntPtr info, int message, int value, float x, float y)
            {
                if (message == AUI.Custom_Row) return AUI.CustomRow("Größe " + value, 2.5f, value * 10, 50, 10);
                return 0;
            }, IntPtr.Zero);
        Equal(AUI.CustomSetRowCount(list, 3), 1, "CustomSetRowCount");
        IntPtr window = AUI.ViewWindow(view);
        string found = "";
        Thread thread = new Thread(delegate()
        {
            try
            {
                AutomationElement root = AutomationElement.FromHandle(window);
                AutomationElement row = root.FindFirst(TreeScope.Descendants, new PropertyCondition(AutomationElement.NameProperty, "Größe 2"));
                System.Windows.Rect a = root.Current.BoundingRectangle, b = row.Current.BoundingRectangle;
                found = (b.Left - a.Left) + "," + (b.Top - a.Top) + "," + b.Width + "," + b.Height;
            }
            catch (Exception error) { found = error.Message; }
        });
        thread.Start();
        while (!thread.Join(1)) Application.DoEvents();
        Equal(found, "273,20,50,10", "CustomRow: Text und Lage kommen an");
        Collect();
        AUI.ObjectFree(list);
    }

    // Jede Funktion einmal mit Nullen: Name, Parameter und Aufruf müssen zur DLL passen, und nichts darf abstürzen
    static void CallAll(Type module, int least)
    {
        int count = 0;
        foreach (MethodInfo method in module.GetMethods(BindingFlags.Public | BindingFlags.Static | BindingFlags.DeclaredOnly))
        {
            if (method.Name == "Init" || method.Name == "Shutdown" || method.Name == "Version" || method.Name == "LastError") continue;
            last = module.Name + "." + method.Name;
            ParameterInfo[] parameters = method.GetParameters();
            object[] values = new object[parameters.Length];
            for (int i = 0; i < values.Length; i++)
            {
                Type type = parameters[i].ParameterType;
                values[i] = type == typeof(string) ? "x" : type.IsValueType ? Activator.CreateInstance(type) : null;
            }
            object result = method.Invoke(null, values);
            int error = AUI.LastError();
            bool handle = values.Length > 0 && parameters[0].ParameterType == typeof(IntPtr);
            if (handle && method.Name != "ObjectFree" && !method.Name.StartsWith("FontText") || error != 0) // Schrift 0 ist die der Controls
            {
                bool nothing = Equals(result, 0) || Equals(result, IntPtr.Zero) || Equals(result, 0f) || Equals(result, "") || Equals(result, -1);
                Check(error != 0 && nothing, last + " mit Nullen", result + ", Fehlercode " + error);
            }
            else Check(result != null, last + " mit Nullen", "kein Ergebnis");
            count++;
        }
        Check(count >= least, "alle Funktionen von " + module.Name + " aufgerufen", count + "");
    }

    static Bitmap Shot(IntPtr view)
    {
        Bitmap bitmap = new Bitmap(400, 200, System.Drawing.Imaging.PixelFormat.Format32bppRgb);
        using (Graphics graphics = Graphics.FromImage(bitmap))
        {
            IntPtr dc = graphics.GetHdc();
            SendMessage(AUI.ViewWindow(view), 0x318, dc, new IntPtr(4)); // WM_PRINTCLIENT
            graphics.ReleaseHdc(dc);
        }
        return bitmap;
    }

    // Bilder und eine Oberfläche aus asmui_svg.dll, benutzt mit asmui.dll
    static void Svg(IntPtr view, IntPtr button, IntPtr list)
    {
        const string head = "<svg xmlns='http://www.w3.org/2000/svg' width='40' height='20'>";
        Equal(AUISvg.Load("gibtesnicht.svg"), IntPtr.Zero, "AUISvg.Load ohne Datei");
        Equal(AUI.LastError(), AUI.ErrorCode_FileNotFound, "AUISvg.Load, Fehlercode");
        Equal(AUISvg.Parse(null), IntPtr.Zero, "AUISvg.Parse mit null");
        Equal(AUI.LastError(), AUI.ErrorCode_InvalidSvg, "AUISvg.Parse, Fehlercode");
        string file = System.IO.Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Größe Ω " + System.Diagnostics.Process.GetCurrentProcess().Id + ".svg");
        System.IO.File.WriteAllText(file, head + "<rect width='40' height='20' fill='#00f'/><grün/></svg>");
        IntPtr picture = AUISvg.Load(file);
        System.IO.File.Delete(file);
        Check(picture != IntPtr.Zero, "AUISvg.Load", "Fehlercode " + AUI.LastError());
        Equal(AUISvg.Report(), "grün: 1\n", "AUISvg.Report");
        Equal(AUI.PictureWidth(picture) + "x" + AUI.PictureHeight(picture), "40x20", "PictureWidth und PictureHeight");
        IntPtr image = AUI.ImageCreate(view, 300, 0, 40, 20, picture);
        Equal(AUI.ControlSetPicture(button, picture) + AUI.ListSetPicture(list, 0, picture), 2, "ControlSetPicture und ListSetPicture");
        IntPtr custom = AUI.CustomCreate(view, 300, 40, 40, 20, "", AUI.Role_Image,
            delegate(IntPtr control, IntPtr info, int message, int value, float x, float y)
            {
                return message == AUI.Custom_Paint ? AUI.PaintPicture(0, 0, x, y, info, 0, 255) : 0;
            }, picture);
        using (Bitmap bitmap = Shot(view))
        {
            Equal(bitmap.GetPixel(320, 10).ToArgb(), Color.Blue.ToArgb(), "ImageCreate, Farbe");
            Equal(bitmap.GetPixel(320, 50).ToArgb(), Color.Blue.ToArgb(), "PaintPicture, Farbe");
        }
        AUI.ObjectFree(custom);
        AUI.ObjectFree(image);
        AUI.ObjectFree(picture);

        using (Bitmap photo = new Bitmap(40, 20, System.Drawing.Imaging.PixelFormat.Format24bppRgb))
        {
            using (Graphics graphics = Graphics.FromImage(photo)) graphics.Clear(Color.Lime);
            file = System.IO.Path.ChangeExtension(file, ".png");
            photo.Save(file, System.Drawing.Imaging.ImageFormat.Png);
            IntPtr loaded = AUI.PictureLoad(file);
            System.IO.File.Delete(file);
            Check(loaded != IntPtr.Zero, "PictureLoad", "Fehlercode " + AUI.LastError());
            IntPtr handle = photo.GetHbitmap();
            IntPtr copied = AUI.PictureFromImage(handle);
            DeleteObject(handle);
            Check(copied != IntPtr.Zero, "PictureFromImage", "Fehlercode " + AUI.LastError());
            IntPtr first = AUI.ImageCreate(view, 300, 0, 40, 20, loaded), second = AUI.ImageCreate(view, 300, 40, 40, 20, copied);
            using (Bitmap bitmap = Shot(view))
            {
                Equal(bitmap.GetPixel(320, 10).ToArgb(), Color.Lime.ToArgb(), "PictureLoad, Farbe");
                Equal(bitmap.GetPixel(320, 50).ToArgb(), Color.Lime.ToArgb(), "PictureFromImage, Farbe");
            }
            Equal(AUI.ObjectFree(first) + AUI.ObjectFree(second) + AUI.ObjectFree(loaded) + AUI.ObjectFree(copied), 4, "Fotos freigeben");
        }

        IntPtr font = AUI.FontCreate("Consolas", 700, 1, AUI.Font_Italic | AUI.Font_Tabular);
        Check(font != IntPtr.Zero && AUI.FontTextWidth(font, 12, "Größe") > AUI.FontTextWidth(IntPtr.Zero, 12, "Größe"), "FontCreate und FontTextWidth", "Fehlercode " + AUI.LastError());
        Check(AUI.FontTextHeight(font, 20, "Größe Größe", 60) > 2 * AUI.FontTextHeight(font, 10, "Größe", 0), "FontTextHeight", "Fehlercode " + AUI.LastError());
        Equal(AUI.ControlSetFont(button, font, 20) + AUI.ObjectFree(font) + AUI.ControlSetFont(button, IntPtr.Zero, 0), 3, "ControlSetFont");

        byte[] bytes = System.IO.File.ReadAllBytes(System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Fonts), "georgia.ttf"));
        GCHandle pinned = GCHandle.Alloc(bytes, GCHandleType.Pinned);
        font = AUI.FontFromMemory(pinned.AddrOfPinnedObject(), bytes.Length, 0, 0, 0);
        pinned.Free();
        IntPtr georgia = AUI.FontCreate("Georgia", 0, 0, 0);
        Check(font != IntPtr.Zero && AUI.FontTextWidth(font, 12, "Größe") == AUI.FontTextWidth(georgia, 12, "Größe"), "FontFromMemory", "Fehlercode " + AUI.LastError());
        Equal(AUI.ObjectFree(font) + AUI.ObjectFree(georgia), 2, "Schriften freigeben");

        IntPtr gui = AUISvg.GuiParse(view, head + "<rect id='button-größe' width='40' height='20'><title>Größe 🙂</title></rect></svg>");
        Check(gui != IntPtr.Zero, "AUISvg.GuiParse", "Fehlercode " + AUI.LastError());
        Equal(AUISvg.GuiWidth(gui) + "x" + AUISvg.GuiHeight(gui), "40x20", "GuiWidth und GuiHeight");
        IntPtr inside = AUISvg.GuiControl(gui, "button-größe");
        Equal(AUI.ControlGetText(inside), "Größe 🙂", "GuiControl, Text des Controls");
        Equal(AUI.ControlResize(gui, 350, 150, 40, 20), 1, "Oberfläche verschieben");
        Equal(AUI.ControlGetX(gui) + "," + AUI.ControlGetY(gui) + "," + AUI.ControlGetWidth(gui) + "," + AUI.ControlGetHeight(gui) + "," + AUI.ControlGetVisible(gui), "350,150,40,20,1", "Lage und Sichtbarkeit");
        Equal(AUI.ViewEnableZoom(view, 1) + AUI.ViewEnableZoom(view, 0), 2, "ViewEnableZoom");
        Equal(AUI.ViewEnableSubmit(view, 1) + AUI.ViewEnableSubmit(view, 0) + AUI.ViewEnableFocus(view, 1) + AUI.ViewEnableFocus(view, 0), 4, "ViewEnableSubmit und ViewEnableFocus");
        Equal(AUI.ViewEnableLeave(view, 1) + AUI.ViewEnableLeave(view, 0), 2, "ViewEnableLeave");
        events.Clear();
        Click(view, 370, 160);
        Pump();
        Check(events.Count == 1 && events[0].StartsWith("a1:" + inside + ":"), "Ereignis aus der Oberfläche", events.Count + "");
        events.Clear();
        AUI.ObjectFree(gui);
    }

    static void Run()
    {
        Equal(AUI.Version(), AUI.Version_Binding, "Version");
        Equal(AUI.ButtonCreate(IntPtr.Zero, 0, 0, 1, 1, "x"), IntPtr.Zero, "ButtonCreate ohne Init");
        Equal(AUI.LastError(), AUI.ErrorCode_NotInitialized, "ButtonCreate ohne Init, Fehlercode");
        Equal(AUI.Init(), 1, "Init");
        CallAll(typeof(AUI), 142);
        CallAll(typeof(AUISvg), 8);
        AUI.ThemeSet(AUI.Theme_Light);
        AUI.ThemeSetColor(AUI.Theme_System, AUI.Palette_Background, AUI.Palette_Default); // CallAll hat sie schwarz gemacht

        Quiet form = new Quiet();
        form.StartPosition = FormStartPosition.Manual;
        form.Location = new Point(-3000, -3000);
        form.ClientSize = new Size(400, 200);
        form.Show();
        IntPtr view = AUI.ViewCreate(form.Handle, 0, 0, 400, 200);
        IntPtr button = AUI.ButtonCreate(view, 0, 0, 100, 30, "Größe 🙂");
        IntPtr field = AUI.TextFieldCreate(view, 0, 40, 100, 30, "");
        Check(view != IntPtr.Zero && button != IntPtr.Zero && field != IntPtr.Zero, "View und Controls", "Fehlercode " + AUI.LastError());
        Equal(AUI.ControlGetText(button), "Größe 🙂", "ControlGetText");
        Equal(AUI.ControlSetText(field, "Ω\u4e2d"), 1, "ControlSetText");
        Equal(AUI.ControlGetText(field), "Ω\u4e2d", "ControlSetText, Text");
        Equal(AUI.ControlSetText(field, null), 1, "ControlSetText mit null");
        Equal(AUI.ControlGetText(field), "", "danach ist es leer");
        Equal(AUI.TextFieldSetFrame(field, 0) + AUI.TextFieldSetFrame(field, 1), 2, "TextFieldSetFrame");
        Equal(AUI.ControlGetText(new IntPtr(4711)), "", "ControlGetText mit falschem Handle");
        Equal(AUI.LastError(), AUI.ErrorCode_InvalidHandle, "ControlGetText, Fehlercode");

        IntPtr list = AUI.ListCreate(view, 0, 80, 100, 60);
        Equal(AUI.ListAdd(list, "Eins") + AUI.ListAdd(list, "Zwei"), 3, "ListAdd");
        Equal(AUI.ListGetText(list, 1), "Zwei", "ListGetText");
        AUI.ListSetData(list, 1, new IntPtr(0x123456789AL));
        Equal(AUI.ListGetData(list, 1), new IntPtr(0x123456789AL), "ListGetData mit 64 Bit");
        IntPtr table = AUI.TableCreate(view, 120, 80, 100, 60);
        AUI.TableAddColumn(table, "A", 40, AUI.Column_Left);
        AUI.TableAddColumn(table, "B", 40, AUI.Column_Right);
        AUI.ListAdd(table, "x\ny");
        Equal(AUI.TableGetText(table, 0, 1), "y", "TableGetText");
        Check(AUI.ThemeContrast(AUI.Theme_Light) > 4.5f, "ThemeContrast als float", AUI.ThemeContrast(AUI.Theme_Light) + "");

        Application.OleRequired();
        Equal(AUI.DropEnable(list, AUI.Drop_Text | AUI.Drop_Files), 1, "DropEnable");
        Equal(AUI.DropText(), "", "DropText, solange nichts abgelegt ist");

        Connect("a");
        IntPtr custom = Create(view, "a");
        Collect();
        Click(view, 50, 15);
        Equal(events.Count, 0, "kein Rückruf mitten im Aufruf");
        Pump();
        Equal(string.Join(" ", events.ToArray()), "a1:" + button + ":" + 0x123456789AL + ":" + form.Handle, "Ereignis Click");
        events.Clear();
        Click(view, 230, 10);
        Collect();
        Pump();
        Equal(AUI.ControlGetValue(custom), 40, "eigenes Control, Maus mit x und y");
        Equal(string.Join(" ", events.ToArray()), "a2:" + custom + ":" + 0x123456789AL + ":" + form.Handle, "Ereignis Change");
        using (Bitmap bitmap = Shot(view)) Equal(bitmap.GetPixel(258, 2).ToArgb(), Color.Red.ToArgb(), "eigenes Control, Farbe");
        Equal(paint, "a17:60:20:True", "eigenes Control, alle Zeichenfunktionen");
        Svg(view, button, list);
        Rows(view);

        events.Clear();
        Connect("b");
        Collect();
        Click(view, 50, 15);
        Pump();
        Check(events.Count == 1 && events[0].StartsWith("b1:"), "neuer Rückruf", events.Count + "");
        AUI.EventSetCallback(null, IntPtr.Zero);
        Click(view, 50, 15);
        Pump();
        Equal(events.Count, 1, "ohne Rückruf");
        form.Dispose();
        Equal(freed, 7, "Custom_Free nach dem Schließen");
        Equal(AUI.ViewWindow(view), IntPtr.Zero, "die View ist mit dem Fenster weg");
        Equal(AUI.Shutdown(), 0, "Shutdown ohne Leck");
    }

    [STAThread]
    static int Main()
    {
        SetErrorMode(3);
        Console.OutputEncoding = new UTF8Encoding(false);
        try { Run(); }
        catch (Exception error)
        {
            Console.WriteLine("CRASH nach " + last + ": " + error);
            return 3;
        }
        Console.WriteLine("RESULT ok=" + passed + " fail=" + failed);
        return failed > 0 ? 1 : 0;
    }
}
