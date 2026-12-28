; WindowTests.pb - prüft View und Control-Grundlage: Lage, DPI, Zeichnen, Maus, Tastatur, Fokus
;
; Hilfen für Fenster und Eingaben stehen in Window.pbi. Die echten Controls prüft ControlTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"

#Visible = 1 : #Enabled = 2 : #Focusable = 4 : #Hover = 16 : #Pressed = 32 : #Focused = 64 ; WIDGET.flags
Enumeration 1 ; WGT_ON_...
  #OnLayout : #OnState : #OnDown : #OnMove : #OnUp : #OnCancel : #OnKeyDown : #OnKeyUp : #OnChar
EndEnumeration
Enumeration ; TestSet
  #SetColor : #SetEats : #SetGrow : #SetVisible : #SetEnabled : #SetFocus
EndEnumeration
#ColorR = $FFC02020 : #ColorG = $FF20C020 : #ColorB = $FF2020C0
#WM_DPICHANGED_AFTERPARENT = $2E3

Structure Entry ; TESTENTRY
  tag.l
  event.l
  a.i
  b.i
EndStructure

Global Ground
Global ThreadResult, MenuKeys, FreeOnFocus, NewMap Handles(), NewList Monitors.RECT()

; Protokoll der Controls als Text "Tag:Nachricht(a,b)" ohne LAYOUT, danach ist es leer
Procedure.s TakeLog(coordinates = #False)
  Protected i, *entry.Entry, result$, names$ = "LAYOUT,STATE,DOWN,MOVE,UP,CANCEL,KEYDOWN,KEYUP,CHAR"
  For i = 0 To AUI::TestLogCount(0) - 1
    *entry = AUI::TestLogEntry(i)
    If *entry\event <> #OnLayout
      result$ + " " + Str(*entry\tag) + ":" + StringField(names$, *entry\event, ",")
      If *entry\event = #OnState Or *entry\event >= #OnKeyDown : result$ + "(" + Str(*entry\a) + ")" : EndIf
      If coordinates : result$ + "(" + Str(*entry\a) + "," + Str(*entry\b) + ")" : EndIf
    EndIf
  Next
  AUI::TestLogCount(1)
  ProcedureReturn Mid(result$, 2)
EndProcedure

Procedure CheckLog(expected$, name$)
  Protected actual$ = TakeLog()
  Check(Bool(actual$ = expected$), name$, ": '" + actual$ + "' statt '" + expected$ + "'")
EndProcedure

; Name des Elements mit dem Fokus: "G1" für ein Gadget, "Tag" für ein Control
Procedure.s Focused(view)
  Protected focus = GetFocus_(), gadget, i
  If focus = AUI::ViewWindow(view)
    For i = 1 To 4
      If FindMapElement(Handles(), Str(i)) And Handles() = AUI::TestFocus(view) : ProcedureReturn Str(i) : EndIf
    Next
    ProcedureReturn "View"
  EndIf
  For gadget = 1 To 3
    If IsGadget(gadget) And focus = GadgetID(gadget) : ProcedureReturn "G" + Str(gadget) : EndIf
  Next
  ProcedureReturn "?"
EndProcedure

; Vergleicht *Image mit Rechtecken aus boxes$ "x,y,rechts,unten,farbe;...", spätere liegen oben
Procedure CheckImage(w, h, boxes$, name$)
  Protected x, y, i, count = CountString(boxes$, ";") + 1, expected, box$
  Protected Dim boxes.RECT(count), Dim colors(count)
  For i = 1 To count
    box$ = StringField(boxes$, i, ";")
    boxes(i)\left = Val(StringField(box$, 1, ",")) : boxes(i)\top = Val(StringField(box$, 2, ","))
    boxes(i)\right = Val(StringField(box$, 3, ",")) : boxes(i)\bottom = Val(StringField(box$, 4, ","))
    colors(i) = Val(StringField(box$, 5, ","))
  Next
  DisableDebugger
  For y = 0 To h - 1
    For x = 0 To w - 1
      expected = Ground
      For i = 1 To count
        If x >= boxes(i)\left And x < boxes(i)\right And y >= boxes(i)\top And y < boxes(i)\bottom : expected = colors(i) : EndIf
      Next
      If (PeekL(*Image + (y * w + x) * 4) ! expected) & $FFFFFF
        Check(#False, name$, ": Pixel " + Str(x) + "," + Str(y) + " ist $" + Hex(PeekL(*Image + (y * w + x) * 4) & $FFFFFF) + " statt $" + Hex(expected & $FFFFFF))
        ProcedureReturn
      EndIf
    Next
  Next
  EnableDebugger
  Check(#True, name$)
EndProcedure

Procedure CheckRect(handle, left, top, right, bottom, name$)
  Protected actual$ = Str(AUI::TestGet(handle, 1)) + "," + Str(AUI::TestGet(handle, 2)) + "," + Str(AUI::TestGet(handle, 3)) + "," + Str(AUI::TestGet(handle, 4))
  Protected expected$ = Str(left) + "," + Str(top) + "," + Str(right) + "," + Str(bottom)
  Check(Bool(actual$ = expected$), name$, ": " + actual$ + " statt " + expected$)
EndProcedure

; Lage eines Kindfensters im übergeordneten Fenster
Procedure.s ChildBox(window)
  Protected box.RECT, corner.POINT
  GetWindowRect_(window, @box)
  corner\x = box\left : corner\y = box\top
  ScreenToClient_(GetParent_(window), @corner)
  ProcedureReturn Str(corner\x) + "," + Str(corner\y) + "," + Str(box\right - box\left) + "," + Str(box\bottom - box\top)
EndProcedure

Procedure AddMonitor(monitor, dc, *box.RECT, *unused)
  AddElement(Monitors()) : CopyStructure(*box, @Monitors(), RECT)
  ProcedureReturn #True
EndProcedure

; Zählt den Menüaufruf, den Windows aus einem unbenutzten F10 macht. Gibt auf Wunsch ein Control
; frei, sobald ein Eingabefeld den Fokus verliert.
Procedure WindowMessage(window, message, wparam, lparam)
  If message = #WM_SYSCOMMAND And wparam & $FFF0 = #SC_KEYMENU : MenuKeys + 1 : ProcedureReturn 0 : EndIf
  If message = #WM_COMMAND And wparam >> 16 & $FFFF = #EN_KILLFOCUS And FreeOnFocus
    AUI::ObjectFree(FreeOnFocus) : FreeOnFocus = 0
    AUI::ViewWindow(4711) ; ein Fehlercode, den die Fensterprozedur nicht stehen lassen darf
  EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Procedure ForeignThread(*unused)
  ThreadResult = AUI::ViewCreate(WindowID(0), 0, 0, 10, 10)
EndProcedure


Define view, second, a, b, c, d, i, n, ok, before, gdi, user, window, value.q, dpi, error, detail$, thread, any

; --- Fehler ---

OpenTestWindow(0, #W, #H)
CheckQuad(AUI::ViewCreate(WindowID(0), 0, 0, 10, 10), 0, "View ohne Init")
CheckError(AUI::#ErrorCode_NotInitialized, "View ohne Init")
Check(AUI::Init(), "Init")
CheckQuad(AUI::ViewCreate(0, 0, 0, 10, 10), 0, "View ohne Fenster")
CheckError(AUI::#ErrorCode_InvalidWindow, "View ohne Fenster")
CheckQuad(AUI::ViewCreate(12345678, 0, 0, 10, 10), 0, "View mit falschem Fensterhandle")
CheckError(AUI::#ErrorCode_InvalidWindow, "View mit falschem Fensterhandle")
CheckQuad(AUI::ViewCreate(GetDesktopWindow_(), 0, 0, 10, 10), 0, "View im Fenster eines fremden Threads")
CheckError(AUI::#ErrorCode_WrongThread, "View im Fenster eines fremden Threads")
thread = CreateThread(@ForeignThread(), 0) : WaitThread(thread, 10000)
CheckQuad(ThreadResult, 0, "View aus einem fremden Thread")
CheckQuad(AUI::ViewWindow(4711), 0, "ViewWindow mit falschem Handle")
CheckError(AUI::#ErrorCode_InvalidHandle, "ViewWindow mit falschem Handle")
CheckQuad(AUI::ViewResize(4711, 0, 0, 1, 1), 0, "ViewResize mit falschem Handle")
CheckQuad(AUI::ObjectFree(4711), 0, "ObjectFree mit falschem Handle")
CheckError(AUI::#ErrorCode_InvalidHandle, "ObjectFree mit falschem Handle")

; --- Lage ---

dpi = GetDpiForWindow(WindowID(0))
value = GetSysColor_(#COLOR_BTNFACE)
Ground = RGB(Blue(value), Green(value), Red(value)) ; Reihenfolge wie im Bild
PrintN("      Fenster hat " + Str(dpi) + " DPI")
view = AUI::ViewCreate(WindowID(0), 10, 20, 400, 300)
Check(view, "ViewCreate")
CheckError(AUI::#ErrorCode_None, "ViewCreate")
window = AUI::ViewWindow(view)
Check(Bool(IsWindow_(window) And GetParent_(window) = WindowID(0) And IsWindowVisible_(window)), "ViewWindow liefert das Kindfenster")
Check(Bool(ChildBox(window) = "10,20,400,300"), "Lage wie angegeben", ": " + ChildBox(window))
Check(AUI::ViewResize(view, 0, 0, 500, 350), "ViewResize")
Check(Bool(ChildBox(window) = "0,0,500,350"), "Lage nach ViewResize", ": " + ChildBox(window))
Check(AUI::ViewResize(view, 5, 5, -10, -10), "negative Größe")
Check(Bool(ChildBox(window) = "5,5,0,0"), "negative Größe zählt als 0", ": " + ChildBox(window))
AUI::ViewResize(view, 0, 0, 400, 300)

; --- Zeichnen: jedes Control an seinem Platz, nur Betroffenes neu ---

a = AUI::TestCreate(view, 1, 10, 10, 100, 40, #ColorR, #True)
b = AUI::TestCreate(view, 2, 110, 10, 100, 40, #ColorG, #True)
c = AUI::TestCreate(view, 3, 200, 200, 100, 40, #ColorB, #False)
Check(Bool(a And b And c), "Controls anlegen")
CheckQuad(AUI::ViewWindow(a), 0, "ViewWindow mit einem Control")
CheckError(AUI::#ErrorCode_WrongType, "ViewWindow mit einem Control")
For i = 1 To 6 : PostMessage_(WindowID(0), #WM_NULL, 0, 0) : Next ; siehe Pump()
Pump() : Capture(window, 400, 300)
CheckImage(400, 300, "10,10,110,50," + Str(#ColorR) + ";110,10,210,50," + Str(#ColorG) + ";200,200,300,240," + Str(#ColorB), "erstes Bild")

Procedure.s Draws() ; Aufrufe von draw seit der letzten Abfrage, je Control
  Protected i, result$
  For i = 1 To 3
    result$ + Str(AUI::TestGet(Handles(Str(i)), 5)) + " "
  Next
  ProcedureReturn RTrim(result$)
EndProcedure
Handles("1") = a : Handles("2") = b : Handles("3") = c
Draws() : Pump()
Check(Bool(Draws() = "0 0 0"), "ohne Änderung wird nicht gezeichnet")
AUI::TestSet(b, #SetColor, #ColorB) : Pump()
detail$ = Draws() : Check(Bool(detail$ = "0 1 0"), "nur das geänderte Control wird gezeichnet", ": " + detail$)
AUI::TestSet(a, #SetColor, #ColorG) : AUI::TestSet(c, #SetColor, #ColorR) : Pump()
detail$ = Draws() : Check(Bool(detail$ = "1 0 1"), "zwei entfernte Änderungen lassen das dritte in Ruhe", ": " + detail$)
Capture(window, 400, 300)
CheckImage(400, 300, "10,10,110,50," + Str(#ColorG) + ";110,10,210,50," + Str(#ColorB) + ";200,200,300,240," + Str(#ColorR), "Bild nach den Änderungen")
AUI::TestSet(b, #SetGrow, 30) : AUI::TestSet(b, #SetColor, #ColorR) : Pump() : Capture(window, 400, 300)
CheckImage(400, 300, "10,10,110,50," + Str(#ColorG) + ";110,10,210,50," + Str(#ColorR) + ";200,200,300,240," + Str(#ColorR), "Control zeichnet nicht über seinen Rand")
AUI::TestResize(c, 60, 30, 100, 40) : Pump() : Capture(window, 400, 300)
CheckImage(400, 300, "10,10,110,50," + Str(#ColorG) + ";110,10,210,50," + Str(#ColorR) + ";60,30,160,70," + Str(#ColorR), "verschoben und überlappend, spätere liegen oben")
AUI::TestSet(c, #SetVisible, 0) : Pump() : Capture(window, 400, 300)
CheckImage(400, 300, "10,10,110,50," + Str(#ColorG) + ";110,10,210,50," + Str(#ColorR), "verstecktes Control verschwindet")
AUI::TestSet(c, #SetVisible, 1) : Pump()
Capture(window, 400, 300, #True)
CheckImage(400, 300, "10,10,110,50," + Str(#ColorG) + ";110,10,210,50," + Str(#ColorR) + ";60,30,160,70," + Str(#ColorR), "WM_PRINTCLIENT zeichnet dasselbe")
AUI::ObjectFree(c) : Pump() : Capture(window, 400, 300)
CheckImage(400, 300, "10,10,110,50," + Str(#ColorG) + ";110,10,210,50," + Str(#ColorR), "freigegebenes Control verschwindet")
CheckQuad(AUI::TestCounter(1), 1, "free wurde einmal aufgerufen")

; Größer als der Puffer: mehrere Streifen, dazu viele kleine ungültige Rechtecke
second = AUI::ViewCreate(WindowID(0), 0, 0, #W, #H)
d = AUI::TestCreate(second, 4, 100, 100, 900, 500, #ColorR, #False)
SetWindowPos_(AUI::ViewWindow(second), 0, 0, 0, 0, 0, #SWP_NOMOVE | #SWP_NOSIZE | #SWP_NOACTIVATE) ; HWND_TOP
RedrawWindow_(AUI::ViewWindow(second), 0, 0, #RDW_INVALIDATE) : AUI::TestGet(d, 5) : Pump()
n = AUI::TestGet(d, 5)
Check(Bool(n = 3), "große View in drei Streifen", ": " + Str(n))
Capture(AUI::ViewWindow(second), #W, #H)
CheckImage(#W, #H, "100,100,1000,600," + Str(#ColorR), "Streifen passen aneinander")
AUI::TestSet(d, #SetColor, #ColorG) : Pump()
Define part.RECT
AUI::TestSet(d, #SetColor, #ColorB) : ValidateRect_(AUI::ViewWindow(second), 0)
detail$ = "100,100,1000,600," + Str(#ColorG)
For i = 0 To 29
  part\left = 110 + i * 25 : part\top = 110 + i * 10 : part\right = part\left + 7 : part\bottom = part\top + 5
  InvalidateRect_(AUI::ViewWindow(second), @part, 0)
  detail$ + ";" + Str(part\left) + "," + Str(part\top) + "," + Str(part\right) + "," + Str(part\bottom) + "," + Str(#ColorB)
Next
Pump() : Capture(AUI::ViewWindow(second), #W, #H)
CheckImage(#W, #H, detail$, "30 einzelne Rechtecke, sonst nichts")
Check(AUI::ObjectFree(second), "View mit Control freigeben")
CheckQuad(AUI::TestGet(d, 0), 0, "Control der View ist mit freigegeben")
CheckQuad(AUI::TestCounter(1), 2, "auch sein free wurde aufgerufen")
Pump()

; --- DPI ---

ok = #True
For i = 1 To 20000
  value = Random(200000) - 100000 : n = 96 + Random(400)
  If AUI::TestScale(value, n) <> Round(value * n / 96 + 0.5, #PB_Round_Down) : ok = #False : detail$ = ": " + Str(value) + " bei " + Str(n) : EndIf
Next
Check(ok, "Umrechnung gleich Referenz", detail$)
Check(Bool(AUI::TestScale(2147483647, 480) = 1 << 26 And AUI::TestScale(-2147483648, 480) = -(1 << 26)), "Umrechnung ist begrenzt")
c = AUI::TestCreate(view, 3, 33, 77, 11, 13, #ColorB, #False) : d = AUI::TestCreate(view, 4, 44, 77, 5, 13, #ColorR, #False)
AUI::TestLogCount(1)
AUI::TestSetDpi(view, 144)
CheckRect(a, 15, 15, 165, 75, "144 DPI: erstes Control")
CheckRect(c, 50, 116, 66, 135, "144 DPI: krumme Werte")
CheckRect(d, 66, 116, 74, 135, "144 DPI: Nachbar schließt ohne Lücke an")
Check(Bool(ChildBox(window) = "0,0,600,450"), "144 DPI: View wächst mit", ": " + ChildBox(window))
CheckQuad(AUI::TestLogCount(1), 4, "jedes Control erfährt von der neuen DPI")
Pump() : Capture(window, 600, 450)
CheckImage(600, 450, "15,15,165,75," + Str(#ColorG) + ";165,15,315,75," + Str(#ColorR) + ";50,116,66,135," + Str(#ColorB) + ";66,116,74,135," + Str(#ColorR), "144 DPI: Bild")
Mouse(view, #WM_LBUTTONDOWN, 164, 74) : Mouse(view, #WM_LBUTTONUP, 164, 74)
Check(FindString(TakeLog(), "1:DOWN"), "144 DPI: Maus trifft bis zur Kante")
SendMessage_(window, #WM_DPICHANGED_AFTERPARENT, 0, 0)
CheckRect(a, MulDiv_(10, dpi, 96), MulDiv_(10, dpi, 96), MulDiv_(110, dpi, 96), MulDiv_(50, dpi, 96), "WM_DPICHANGED_AFTERPARENT übernimmt die DPI des Fensters")
AUI::ObjectFree(c) : AUI::ObjectFree(d)
Pump() : Capture(window, 400, 300)
CheckImage(400, 300, "10,10,110,50," + Str(#ColorG) + ";110,10,210,50," + Str(#ColorR), "zurück auf der alten DPI: Bild")

; Echter Wechsel auf einen anderen Bildschirm und zurück. PureBasic skaliert dabei Fenster und Gadgets
; selbst, die View muss gleich liegen wie ein Gadget mit denselben Maßen.
EnumDisplayMonitors_(0, 0, @AddMonitor(), 0)
AUI::ViewResize(view, 13, 21, 201, 101)
ContainerGadget(9, 13, 21, 201, 101) : CloseGadgetList() : HideGadget(9, #True)
n = 0
ForEach Monitors()
  SetWindowPos_(WindowID(0), 0, Monitors()\left + 40, Monitors()\top + 40, 0, 0, #SWP_NOSIZE | #SWP_NOZORDER | #SWP_NOACTIVATE)
  Pump() : i = GetDpiForWindow(WindowID(0))
  If i = dpi : Continue : EndIf
  n + 1 : detail$ = Str(dpi) + " auf " + Str(i) + " DPI"
  Check(Bool(ChildBox(window) = ChildBox(GadgetID(9))), "Bildschirmwechsel von " + detail$, ": View " + ChildBox(window) + ", Gadget " + ChildBox(GadgetID(9)))
  CheckRect(a, MulDiv_(10, i, 96), MulDiv_(10, i, 96), MulDiv_(110, i, 96), MulDiv_(50, i, 96), "Controls auch")
  SetWindowPos_(WindowID(0), 0, 40, 40, 0, 0, #SWP_NOSIZE | #SWP_NOZORDER | #SWP_NOACTIVATE) : Pump()
  Check(Bool(GetDpiForWindow(WindowID(0)) = dpi And ChildBox(window) = ChildBox(GadgetID(9))), "und zurück", ": View " + ChildBox(window))
Next
If n = 0 And GetAwarenessFromDpiAwarenessContext(GetThreadDpiAwarenessContext()) = 2 ; DPI je Bildschirm
  PrintN("NOT TESTED  Wechsel zwischen Bildschirmen, alle haben " + Str(dpi) + " DPI")
EndIf
SetWindowPos_(WindowID(0), 0, 40, 40, 0, 0, #SWP_NOSIZE | #SWP_NOZORDER | #SWP_NOACTIVATE)
FreeGadget(9) : AUI::ViewResize(view, 0, 0, 400, 300) : Pump()

; --- Maus ---

SendMessage_(window, #WM_MOUSELEAVE, 0, 0)
SetActiveWindow_(WindowID(0)) : SetFocus_(WindowID(0)) : Pump() : Clicks = 0 : TakeLog()
Mouse(view, #WM_MOUSEMOVE, 20, 20) : CheckLog("1:STATE(16)", "Maus kommt auf das Control")
CheckQuad(AUI::TestGet(a, 0), 7 | #Hover, "Flags mit Maus")
Mouse(view, #WM_MOUSEMOVE, 30, 20) : CheckLog("", "Bewegung ohne Taste meldet nichts")
Mouse(view, #WM_MOUSEMOVE, 110, 49) : CheckLog("1:STATE(16) 2:STATE(16)", "Wechsel zum Nachbarn")
Mouse(view, #WM_MOUSEMOVE, 110, 50) : CheckLog("2:STATE(16)", "Unterkante gehört nicht mehr dazu")
Mouse(view, #WM_MOUSEMOVE, 209, 20) : CheckLog("2:STATE(16)", "letzte Spalte gehört dazu")
Mouse(view, #WM_MOUSEMOVE, 210, 20) : CheckLog("2:STATE(16)", "rechte Kante gehört nicht mehr dazu")
UpdateWindow_(window) : AUI::TestGet(a, 5)
Mouse(view, #WM_MOUSEMOVE, 20, 20) : TakeLog()
UpdateWindow_(window) : CheckQuad(AUI::TestGet(a, 5), 1, "neuer Zustand wird gezeichnet")
Pump() : CheckLog("1:STATE(16)", "Windows meldet, dass die Maus das Fenster verlassen hat")
Mouse(view, #WM_MOUSEMOVE, 20, 20) : SendMessage_(window, #WM_MOUSELEAVE, 0, 0) : Pump()
CheckLog("1:STATE(16) 1:STATE(16)", "Maus verlässt das Fenster")

SetFocus_(WindowID(0)) : Mouse(view, #WM_LBUTTONDOWN, 20, 20)
CheckQuad(GetCapture_(), window, "Drücken bindet die Maus")
CheckLog("1:STATE(64) 1:STATE(16) 1:STATE(32) 1:DOWN", "Drücken: Fokus, Maus, gedrückt")
CheckQuad(GetFocus_(), window, "Drücken holt den Tastaturfokus")
Mouse(view, #WM_LBUTTONUP, 25, 22)
CheckLog("1:STATE(32) 1:UP", "Loslassen")
CheckQuad(GetCapture_(), 0, "Loslassen gibt die Maus frei")
CheckQuad(Clicks, 0, "Klick kommt nicht mitten in der Nachricht an")
Pump()
Check(Bool(Clicks = 1 And ClickHandle = a And ClickType = AUI::#Event_Click And ClickWindow = 0), "Klick kommt über WindowEvent()", ": " + Str(Clicks) + " " + Str(ClickHandle) + " " + Str(ClickType) + " " + Str(ClickWindow))
TakeLog() : Clicks = 0
Mouse(view, #WM_LBUTTONDOWN, 20, 20) : TakeLog()
Mouse(view, #WM_MOUSEMOVE, 120, 20) : CheckLog("1:STATE(16) 1:MOVE", "gedrückt aus dem Control gezogen, der Nachbar merkt nichts")
Mouse(view, #WM_MOUSEMOVE, 20, 20) : CheckLog("1:STATE(16) 1:MOVE", "und wieder hinein")
Mouse(view, #WM_MOUSEMOVE, -5, -7)
Check(Bool(FindString(TakeLog(#True), "1:MOVE(-5,-7)")), "negative Koordinaten außerhalb der View")
Mouse(view, #WM_LBUTTONUP, 120, 20) : CheckLog("1:STATE(32) 1:UP 2:STATE(16)", "außerhalb losgelassen, danach zählt der Nachbar")
Pump() : CheckQuad(Clicks, 0, "außerhalb losgelassen ist kein Klick")
Mouse(view, #WM_LBUTTONDOWN, 20, 20) : TakeLog() : ReleaseCapture_()
CheckLog("1:STATE(32) 1:CANCEL", "Mausbindung verloren")
Mouse(view, #WM_LBUTTONUP, 20, 20) : Pump() : CheckQuad(Clicks, 0, "danach ist Loslassen kein Klick")
Mouse(view, #WM_LBUTTONDOWN, 300, 250) : CheckQuad(GetCapture_(), 0, "Klick ins Leere bindet nichts")

Mouse(view, #WM_LBUTTONDOWN, 20, 20) : TakeLog() : AUI::TestSet(a, #SetEnabled, 0)
Check(Bool(FindString(TakeLog(), "1:CANCEL") And GetCapture_() = 0), "Sperren bricht einen Klick ab")
CheckQuad(AUI::TestGet(a, 0), #Visible | #Focusable, "gesperrtes Control hat keine Zustände mehr")
CheckQuad(AUI::TestFocus(view), b, "Fokus geht beim Sperren zum nächsten")
Mouse(view, #WM_LBUTTONDOWN, 20, 20) : Check(Bool(FindString(TakeLog(), "1:") = 0), "gesperrtes Control bekommt keine Maus")
AUI::TestSet(a, #SetEnabled, 1)
c = AUI::TestCreate(view, 3, 10, 10, 50, 40, #ColorB, #False)
AUI::TestSet(c, #SetEnabled, 0) : TakeLog()
Mouse(view, #WM_LBUTTONDOWN, 20, 20) : CheckLog("", "gesperrtes Control verdeckt das darunter")
AUI::TestSet(c, #SetVisible, 0) : TakeLog()
Mouse(view, #WM_LBUTTONDOWN, 20, 20) : Check(FindString(TakeLog(), "1:DOWN"), "verstecktes Control verdeckt nichts")
Mouse(view, #WM_LBUTTONUP, 20, 20)
AUI::ObjectFree(c)
c = AUI::TestCreate(view, 3, 200, 200, 50, 50, #ColorB, #True)
Mouse(view, #WM_LBUTTONDOWN, 210, 210) : AUI::ObjectFree(c) : TakeLog()
CheckQuad(GetCapture_(), 0, "Freigeben eines gedrückten Controls gibt die Maus frei")
Mouse(view, #WM_LBUTTONUP, 210, 210) : Mouse(view, #WM_MOUSEMOVE, 210, 210) : CheckLog("", "danach passiert nichts mehr")
Pump()

; --- Tastatur und Fokus, gemeinsam mit PureBasic-Gadgets ---

AUI::ObjectFree(view)
StringGadget(1, 10, 400, 100, 20, "eins")
view = AUI::ViewCreate(WindowID(0), 0, 0, 400, 300)
ButtonGadget(2, 10, 430, 100, 20, "zwei")
window = AUI::ViewWindow(view)
CheckQuad(GetWindowLongPtr_(window, #GWL_STYLE) & #WS_TABSTOP, 0, "leere View ist kein Tab-Ziel")
a = AUI::TestCreate(view, 1, 10, 10, 50, 20, #ColorR, #True) : b = AUI::TestCreate(view, 2, 10, 40, 50, 20, #ColorR, #True)
c = AUI::TestCreate(view, 3, 10, 70, 50, 20, #ColorR, #True) : d = AUI::TestCreate(view, 4, 10, 100, 50, 20, #ColorR, #False)
Handles("1") = a : Handles("2") = b : Handles("3") = c : Handles("4") = d
Check(Bool(GetWindowLongPtr_(window, #GWL_STYLE) & #WS_TABSTOP), "View mit fokussierbarem Control ist ein Tab-Ziel")
AUI::TestSet(b, #SetEnabled, 0)
SetFocus_(GadgetID(1)) : Pump() : CheckQuad(AUI::TestCounter(2), 0, "ohne Fokus kein Hook")
detail$ = Focused(view)
For i = 1 To 5 : Key(#VK_TAB) : detail$ + " " + Focused(view) : If i = 1 : n = AUI::TestCounter(2) : EndIf : Next
Check(Bool(detail$ = "G1 1 3 G2 G1 1"), "Tab: Gadget, Controls ohne gesperrtes, Gadget", ": " + detail$)
CheckQuad(n, 1, "mit Fokus ist der Hook aktiv")
SetFocus_(GadgetID(1)) : Pump() : detail$ = Focused(view)
For i = 1 To 4 : Key(#VK_TAB, #True) : detail$ + " " + Focused(view) : Next
Check(Bool(detail$ = "G1 G2 3 1 G1"), "Umschalt+Tab: alles rückwärts", ": " + detail$)
SetFocus_(GadgetID(1)) : Pump() : Key(#VK_TAB) : TakeLog() : Key(#VK_TAB, #False, #True)
Check(Bool(AUI::TestFocus(view) = a), "Strg+Tab wechselt nicht innerhalb der View")

AUI::TestSet(c, #SetFocus, 1) : Pump() : TakeLog()
Check(Bool(Focused(view) = "3" And AUI::TestGet(c, 0) & #Focused And AUI::TestGet(a, 0) & #Focused = 0), "Fokus direkt setzen")
Key(#VK_A) : CheckLog("3:KEYDOWN(65) 3:CHAR(97)", "Taste geht an das Control mit Fokus")
AUI::TestSet(c, #SetEats, 1) : Key(#VK_RETURN) : CheckLog("3:KEYDOWN(13) 3:CHAR(13)", "Eingabetaste")
SetWindowCallback(@WindowMessage(), 0)
SendMessage_(window, #WM_KEYDOWN, #VK_F10, 1) : SendMessage_(window, #WM_KEYUP, #VK_F10, 1) : CheckQuad(MenuKeys, 0, "benutzte Taste geht nicht an Windows")
AUI::TestSet(c, #SetEats, 0)
SendMessage_(window, #WM_KEYDOWN, #VK_F10, 1) : SendMessage_(window, #WM_KEYUP, #VK_F10, 1) : CheckQuad(MenuKeys, 1, "unbenutzte Taste geht an Windows")
TakeLog()
SendMessage_(window, #WM_KEYUP, #VK_A, 0) : CheckLog("3:KEYUP(65)", "Taste losgelassen")
SetFocus_(GadgetID(1)) : CheckLog("3:STATE(64)", "Fokus geht zu einem Gadget")
CheckQuad(AUI::TestCounter(2), 0, "Hook ist wieder weg")
SetFocus_(window) : CheckLog("3:STATE(64)", "Fokus kommt ohne Tab zurück zum selben Control")
d = AUI::TestCreate(view, 4, 300, 200, 50, 50, #ColorB, #True)
SetFocus_(GadgetID(1)) : Pump() : FreeOnFocus = d : TakeLog()
i = MulDiv_(310, dpi, 96) | MulDiv_(210, dpi, 96) << 16
AUI::Init() : SendMessage_(window, #WM_LBUTTONDOWN, #MK_LBUTTON, i) ; Init setzt den Fehlercode
CheckError(AUI::#ErrorCode_AlreadyInitialized, "Control verschwindet beim Fokuswechsel")
Check(Bool(AUI::TestGet(d, 0) = 0 And FreeOnFocus = 0), "Control verschwindet beim Fokuswechsel")
CheckQuad(AUI::TestFocus(view), c, "der Fokus geht an das vorige")
CheckQuad(GetCapture_(), 0, "Klick auf ein verschwundenes Control bindet nichts")
Check(Bool(FindString(TakeLog(), "4:DOWN") = 0), "und meldet nichts")
SetWindowCallback(0, 0)
AUI::ObjectFree(c) : CheckQuad(AUI::TestFocus(view), a, "nach dem letzten bekommt das vorige den Fokus")
AUI::ObjectFree(a) : CheckQuad(AUI::TestFocus(view), 0, "kein Control mehr für den Fokus")
CheckQuad(GetWindowLongPtr_(window, #GWL_STYLE) & #WS_TABSTOP, 0, "View ist kein Tab-Ziel mehr")
Key(#VK_A) : TakeLog() : Check(#True, "Taste ohne Control mit Fokus")

CheckQuad(AUI::TestSet(view, #SetColor, 0), 0, "View ist kein Control")
CheckError(AUI::#ErrorCode_WrongType, "View ist kein Control")

; --- LastError bleibt von Nachrichten unberührt ---

AUI::ViewWindow(4711) : SendMessage_(window, #WM_MOUSEMOVE, 0, 1) : SendMessage_(window, #WM_NULL, 0, 0)
CheckError(AUI::#ErrorCode_InvalidHandle, "Nachrichten ändern LastError nicht")

; --- Lebensdauer ---

any = OpenTestWindow(#PB_Any, 200, 100)
second = AUI::ViewCreate(WindowID(any), 0, 0, 200, 100)
c = AUI::TestCreate(second, 9, 0, 0, 50, 50, #ColorR, #True)
AUI::TestSet(c, #SetFocus, 1) : Clicks = 0
Mouse(second, #WM_LBUTTONDOWN, 5, 5) : Mouse(second, #WM_LBUTTONUP, 5, 5) : Pump()
Check(Bool(Clicks = 1 And ClickWindow = any), "Fensternummer bei #PB_Any")
n = AUI::TestCounter(1) : CloseWindow(any)
CheckQuad(AUI::ViewWindow(second), 0, "CloseWindow gibt die View frei")
CheckError(AUI::#ErrorCode_InvalidHandle, "CloseWindow gibt die View frei")
CheckQuad(AUI::TestCounter(1), n + 1, "und ihre Controls")
; Windows aktiviert danach das andere Fenster und gibt manchmal dessen View den Fokus zurück.
CheckQuad(AUI::TestCounter(2), Bool(GetFocus_() = window), "Hook nur, wenn die andere View den Fokus hat")
SetFocus_(GadgetID(1)) : Pump() : CheckQuad(AUI::TestCounter(2), 0, "und danach keiner mehr")

gdi = GetGuiResources_(GetCurrentProcess_(), 0)
For i = 1 To 500 : InvalidateRect_(window, 0, 0) : UpdateWindow_(window) : Next
gdi = GetGuiResources_(GetCurrentProcess_(), 0) - gdi
Check(Bool(gdi < 50), "500 Bilder: keine GDI-Objekte übrig", ": " + Str(gdi))
before = AUI::TestCounter(0)
For i = 1 To 600
  If i = 100 : gdi = GetGuiResources_(GetCurrentProcess_(), 0) : user = GetGuiResources_(GetCurrentProcess_(), 1) : EndIf
  second = AUI::ViewCreate(WindowID(0), 0, 0, 100, 100)
  For n = 1 To 5 : c = AUI::TestCreate(second, n, n * 10, 0, 10, 10, #ColorR, #True) : Next
  AUI::TestSet(c, #SetFocus, 1) : UpdateWindow_(AUI::ViewWindow(second))
  AUI::ObjectFree(second)
Next
CheckQuad(AUI::TestCounter(0), before, "600 Views: Zähler unverändert")
n = GetGuiResources_(GetCurrentProcess_(), 0) - gdi : i = GetGuiResources_(GetCurrentProcess_(), 1) - user
; Windows legt selbst einmalig ein paar Objekte an. Ein Leck von uns wären mindestens 500.
Check(Bool(n < 50 And i < 50), "600 Views: keine GDI- oder Fensterobjekte übrig", ": " + Str(n) + " und " + Str(i))

ok = #True : detail$ = "" : n = 0
Repeat ; Speichermangel an jeder Stelle
  n + 1 : before = AUI::TestCounter(0) : AUI::TestFailAlloc(n)
  second = AUI::ViewCreate(WindowID(0), 0, 0, 100, 100) : error = AUI::LastError() : c = 0
  If second : c = AUI::TestCreate(second, 1, 0, 0, 10, 10, #ColorR, #True) : error = AUI::LastError() : AUI::ObjectFree(second) : EndIf
  If c = 0 And error <> AUI::#ErrorCode_OutOfMemory : ok = #False : detail$ = ": Fehlercode " + Str(error) + " bei " + Str(n) : EndIf
  If AUI::TestCounter(0) <> before : ok = #False : detail$ = ": Reste bei " + Str(n) : EndIf
Until c Or ok = #False Or n > 20
AUI::TestFailAlloc(0)
Check(Bool(ok And n = 3), "Speichermangel bei View und Control", detail$ + " (" + Str(n) + ")")

CheckQuad(AUI::Shutdown(), 0, "Shutdown mit offener View: kein Leck")
CheckQuad(IsWindow_(window), 0, "Shutdown schließt die View")
Check(AUI::Init(), "erneutes Init")
view = AUI::ViewCreate(WindowID(0), 0, 0, 100, 100)
Check(view, "View nach erneutem Init")
CheckQuad(AUI::Shutdown(), 0, "erneutes Shutdown")
CheckQuad(AUI::LastError(), 0, "Shutdown, Fehlercode")

AUI::Version()
CheckAllFunctions("ControlGetX,ControlGetY,ControlGetWidth,ControlGetHeight,ControlGetVisible,ViewEnableZoom,Font,ViewSetZoom,ViewGetZoom,ViewGetFocus,Animation,Drop,Drag,TestAnimation,TestFades,TestDrag,TestTab,TestBox,TestPoint,ViewSetAccessKeys,ControlSetAccessible,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,List,Combo,Menu,TestList,TestPopup,TestMenu,TestBar,ScrollArea,Option,Board,Image,Picture,ErrorSet,TestPicture,TestSlotFree,Row,Column,Layout,Theme,Label,Button,Checkbox,Switch,Slider,Progress,Control,TextField,TestFailCom,TestIme,TestProvider,TestAccess,TestContrast,TestSystem,TestColor,TestAcross,TestScroll,TestTable,Table,Editor,TestEditor") ; ControlTests.pb, FieldTests.pb, AccessTests.pb
TestEnd()
