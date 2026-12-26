; HostTests.pb - prüft das Zusammenspiel mit dem Programm: Rückrufe, die mitten in einem Aufruf oder
; Klick laufen, Tab ohne andere Gadgets, Fokus bei gesperrtem Fenster
;
; Alle Prüfungen hier sind Regressionstests zum unabhängigen Review von 0.1.0. Hilfen stehen in
; Window.pbi und Control.pbi.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

Global a, b, c, field, slider, other, lost, armed, parameter, result, error, created, createdError, upAt = 200 | 65 << 16

; --- Rückrufe des Programms ---

; Fensterprozedur: ruft Shutdown oder ViewCreate auf, wenn AsmUI gerade ein Fenster anlegt oder zerstört
Procedure WindowMessage(window, message, wParam, lParam)
  If armed And message = armed And (parameter = 0 Or wParam & $FFFF = parameter)
    armed = 0
    created = AUI::ViewCreate(window, 0, 0, 10, 10) : createdError = AUI::LastError()
    result = AUI::Shutdown() : error = AUI::LastError()
  EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

; Das Gadget verliert den Fokus, das läuft mitten in SetFocus
Procedure Lost()
  Protected message.MSG, stop
  Select lost
    Case 1 : AUI::ControlEnable(slider, #False)
    Case 2 : AUI::ControlShow(slider, #False)
    Case 3 : AUI::ControlEnable(field, #False)
    Case 10 : AUI::TestSet(field, 4, 0)
    Case 4 : AUI::ObjectFree(slider)
    Case 5 ; Dialog, in dem Bewegung und Loslassen ankommen
      PostMessage_(window, #WM_MOUSEMOVE, #MK_LBUTTON, 250 | 65 << 16)
      PostMessage_(window, #WM_LBUTTONUP, 0, upAt)
      stop = ElapsedMilliseconds() + 60
      While ElapsedMilliseconds() < stop
        While PeekMessage_(@message, 0, 0, 0, #PM_REMOVE) : DispatchMessage_(@message) : Wend
        Delay(1)
      Wend
    Case 6 : AUI::ControlSetValue(1, 1) ; setzt den Fehlercode
    Case 7 : AUI::ObjectFree(view)
    Case 8 : result = AUI::Shutdown()
    Case 9 : AUI::ControlFocus(AUI::ButtonCreate(other, 0, 0, 20, 20, "")) : lost = 0 : SetFocus_(window)
  EndSelect
  lost = 0
EndProcedure

Procedure Start()
  AUI::Init()
  view = AUI::ViewCreate(WindowID(0), 0, 0, 400, 300) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
  a = AUI::ButtonCreate(view, 10, 10, 100, 30, "A") : b = AUI::ButtonCreate(view, 120, 10, 100, 30, "B")
  slider = AUI::SliderCreate(view, 10, 50, 300, 30, 0, 100) : c = slider
  field = AUI::TextFieldCreate(view, 10, 100, 300, 30, "Hallo Welt")
  Pump() : Clicks = 0
EndProcedure

; Fokus auf das Gadget, dann ein Klick, bei dem Lost() läuft
Procedure ClickWith(action, x, y)
  SetFocus_(GadgetID(1)) : Pump() : Clicks = 0 : lost = action
  Mouse(view, #WM_LBUTTONDOWN, x, y)
EndProcedure

Procedure Captured()
  ProcedureReturn Bool(GetCapture_() = window)
EndProcedure

Procedure SetKey(key, down)
  Protected Dim state.a(255)
  GetKeyboardState_(@state(0)) : state(key) = down * $80 : SetKeyboardState_(@state(0))
EndProcedure

Procedure.s Who()
  Protected focus = AUI::TestFocus(view)
  Select GetFocus_()
    Case window
      Select focus
        Case a : ProcedureReturn "A"
        Case b : ProcedureReturn "B"
        Case c : ProcedureReturn "C"
      EndSelect
  EndSelect
  If IsGadget(1) And GetFocus_() = GadgetID(1) : ProcedureReturn "G" : EndIf
  If other And GetFocus_() = AUI::ViewWindow(other) : ProcedureReturn "V" : EndIf
  ProcedureReturn "?"
EndProcedure

Procedure CheckTab(expected$, back, name$)
  Protected i, text$ = Who()
  For i = 2 To Len(expected$) : Key(#VK_TAB, back) : text$ + Who() : Next
  Check(Bool(text$ = expected$), name$, ": " + text$ + " statt " + expected$)
EndProcedure

Define i, k, d, n

OpenTestWindow(0, 600, 400)
StringGadget(1, 10, 350, 100, 20, "eins")
BindGadgetEvent(1, @Lost(), #PB_EventType_LostFocus)
SetWindowCallback(@WindowMessage(), 0)

; --- Shutdown und ViewCreate mitten in ViewCreate, ObjectFree und Shutdown ---

Procedure CheckBusy(name$)
  Check(Bool(armed = 0), name$ + ": Rückruf lief")
  Check(Bool(result = -1 And error = AUI::#ErrorCode_Busy), name$ + ": Shutdown wird abgelehnt", ": " + Str(result) + ", Fehlercode " + Str(error))
EndProcedure

Start() : armed = #WM_PARENTNOTIFY : parameter = #WM_CREATE : i = AUI::ViewCreate(WindowID(0), 0, 0, 50, 50)
CheckBusy("in ViewCreate") : Check(Bool(i And created), "beide Views entstehen")
armed = #WM_PARENTNOTIFY : parameter = #WM_DESTROY : i = AUI::ObjectFree(view) : CheckBusy("in ObjectFree") : CheckQuad(i, 1, "ObjectFree gelingt")
CheckQuad(AUI::Shutdown(), 0, "danach geht Shutdown ohne Leck")
Start() : AUI::ControlFocus(a) : Pump() : armed = #WM_SETFOCUS : parameter = 0 : AUI::ObjectFree(view) : CheckBusy("in ObjectFree mit Fokus")
CheckQuad(AUI::Shutdown(), 0, "danach auch ohne Leck")
Start() : armed = #WM_PARENTNOTIFY : parameter = #WM_DESTROY : i = AUI::Shutdown() : CheckBusy("in Shutdown") : CheckQuad(i, 0, "das äußere Shutdown hat kein Leck")
Check(Bool(created = 0 And createdError = AUI::#ErrorCode_Busy), "ViewCreate in Shutdown wird abgelehnt", ": " + Str(created) + ", Fehlercode " + Str(createdError))
Start() : Check(view, "danach lassen sich wieder Views anlegen")

; --- Klick, während das Programm auf den Fokuswechsel reagiert ---

ClickWith(1, 200, 65)
Check(Bool(AUI::ControlGetValue(slider) = 0 And AUI::TestGet(slider, 0) & 32 = 0 And Captured() = 0), "beim Klick gesperrter Slider bleibt stehen", ": " + Str(AUI::ControlGetValue(slider)) + ", Flags " + Str(AUI::TestGet(slider, 0)))
Mouse(view, #WM_MOUSEMOVE, 280, 65) : Mouse(view, #WM_LBUTTONUP, 280, 65) : CheckEvents(0, 0, 0, "er meldet nichts")
AUI::ControlEnable(slider, #True)
ClickWith(2, 200, 65) : Mouse(view, #WM_LBUTTONUP, 200, 65)
CheckQuad(AUI::ControlGetValue(slider), 0, "beim Klick versteckter Slider bleibt stehen") : CheckEvents(0, 0, 0, "er meldet auch nichts") : AUI::ControlShow(slider, #True)
ClickWith(5, 200, 65)
Check(Bool(AUI::ControlGetValue(slider) = 0 And AUI::TestGet(slider, 0) & 32 = 0 And Captured() = 0), "Dialog beim Klick: nichts bleibt gedrückt", ": " + Str(AUI::ControlGetValue(slider)) + ", Flags " + Str(AUI::TestGet(slider, 0)))
CheckEvents(0, 0, 0, "Bewegung und Loslassen im Dialog zählen nicht")
upAt = 20 | 20 << 16 : ClickWith(5, 20, 20) : CheckEvents(0, 0, 0, "Dialog beim Klick auf einen Button")
ClickWith(3, 200, 115) : Mouse(view, #WM_LBUTTONUP, 200, 115) : CheckQuad(AUI::TextFieldSelectionStart(field), 0, "beim Klick gesperrtes Textfeld: der Cursor bleibt") : AUI::ControlEnable(field, #True)
ClickWith(0, 200, 65) : Check(Bool(AUI::ControlGetValue(slider) > 50 And Captured()), "ohne Eingriff geht der Klick") : Mouse(view, #WM_LBUTTONUP, 200, 65) : CheckEvents(1, AUI::#Event_Change, slider, "und meldet sich")
ClickWith(4, 200, 65) : CheckQuad(Captured(), 0, "beim Klick freigegebener Slider") : Mouse(view, #WM_LBUTTONUP, 200, 65) : CheckEvents(0, 0, 0, "und kein Ereignis")
ClickWith(7, 20, 20) : CheckQuad(AUI::ViewWindow(view), 0, "beim Klick freigegebene View")
ReleaseCapture_() : CheckQuad(AUI::Shutdown(), 0, "kein Leck")
Start() : ClickWith(8, 20, 20) : CheckQuad(result, 0, "Shutdown beim Klick ist erlaubt") : Start()

; Ein Control, das vom Drücken nichts erfuhr, erfährt auch vom Abbruch nichts
i = AUI::TestCreate(view, 1, 10, 150, 50, 30, $FF000000, #True) : k = 0 : field = i
AUI::TestLogCount(1) : ClickWith(10, 20, 160)
For d = 0 To AUI::TestLogCount(0) - 1 : n = PeekL(AUI::TestLogEntry(d) + 4) : If n >= 3 And n <= 6 : k + 1 : EndIf : Next
Check(Bool(k = 0 And AUI::TestLogCount(0) > 0), "abgebrochener Klick: weder Drücken noch Abbruch", ": " + Str(k) + " Nachrichten") : AUI::ObjectFree(i)
Mouse(view, #WM_LBUTTONUP, 20, 160) : AUI::ObjectFree(view) : Start()

; Ein Loslassen ging verloren
Mouse(view, #WM_LBUTTONDOWN, 20, 20) : Mouse(view, #WM_LBUTTONDOWN, 20, 20) : Mouse(view, #WM_LBUTTONUP, 20, 20)
CheckEvents(1, AUI::#Event_Click, a, "zweimal gedrückt, einmal losgelassen: ein Klick") : CheckQuad(AUI::TestGet(a, 0) & 32, 0, "danach nicht mehr gedrückt")
Mouse(view, #WM_LBUTTONDOWN, 20, 20) : Mouse(view, #WM_LBUTTONDOWN, 130, 20)
Check(Bool(AUI::TestGet(a, 0) & 32 = 0 And AUI::TestGet(b, 0) & 32 And Captured()), "zweites Drücken auf einem anderen Button")
Mouse(view, #WM_LBUTTONUP, 130, 20) : CheckEvents(1, AUI::#Event_Click, b, "nur der zweite meldet sich")
CheckQuad(AUI::TestGet(b, 0) & 32, 0, "auch der zweite ist losgelassen")

; --- Fokus ---

SetFocus_(GadgetID(1)) : Pump() : SetKey(#VK_TAB, 1)
CheckQuad(AUI::ControlFocus(b), 1, "ControlFocus bei gedrückter Tab-Taste") : Check(Bool(Who() = "B"), "das gewünschte Control hat den Fokus", ": " + Who())
SetFocus_(GadgetID(1)) : Pump() : Mouse(view, #WM_LBUTTONDOWN, 200, 115) : Mouse(view, #WM_LBUTTONUP, 200, 115)
Check(Bool(AUI::TestFocus(view) = field), "Klick bei gedrückter Tab-Taste")
SetFocus_(GadgetID(1)) : Pump() : SetFocus_(window) : Check(Bool(Who() = "A"), "kommt der Fokus wirklich mit Tab, gewinnt das erste Control", ": " + Who()) : SetKey(#VK_TAB, 0)
SetFocus_(GadgetID(1)) : Pump() : lost = 6 : i = AUI::ControlFocus(b)
Check(Bool(i = 1 And AUI::LastError() = 0), "ControlFocus: ein Fehler im Rückruf zählt nicht", ": " + Str(i) + ", Fehlercode " + Str(AUI::LastError()))
SetFocus_(GadgetID(1)) : Pump() : lost = 4 : i = AUI::ControlFocus(slider)
Check(Bool(i = 0 And AUI::LastError() = AUI::#ErrorCode_InvalidHandle), "ControlFocus: das Control verschwindet dabei")
SetFocus_(GadgetID(1)) : Pump() : EnableWindow_(WindowID(0), 0) : i = AUI::ControlFocus(b)
Check(Bool(i = 0 And AUI::LastError() = AUI::#ErrorCode_NotFocusable), "ControlFocus bei gesperrtem Fenster", ": " + Str(i) + ", Fehlercode " + Str(AUI::LastError()))
EnableWindow_(WindowID(0), 1) : CheckQuad(AUI::ControlFocus(b), 1, "danach geht es wieder")

; Im Rückruf bekommt erst eine andere View den Fokus, die Tab-Taste ist unten
other = AUI::ViewCreate(WindowID(0), 420, 0, 100, 100) : SetFocus_(GadgetID(1)) : Pump() : SetKey(#VK_TAB, 1) : lost = 9 : AUI::ControlFocus(b)
Check(Bool(Who() = "B"), "verschachtelter Fokuswechsel", ": " + Who()) : SetKey(#VK_TAB, 0)
SetFocus_(GadgetID(1)) : Pump() : SetKey(#VK_TAB, 1) : SetFocus_(window) : Check(Bool(Who() = "A"), "danach zählt Tab wieder", ": " + Who()) : SetKey(#VK_TAB, 0)
AUI::Shutdown() : other = 0

; --- Tab ---

Start() : c = slider : AUI::ObjectFree(field) : AUI::ControlFocus(a) : Pump()
CheckTab("ABCGABCG", #False, "Tab mit einem Gadget daneben") : AUI::ControlFocus(a) : CheckTab("AGCBAGCB", #True, "rückwärts")
DisableGadget(1, 1) : AUI::ControlFocus(a) : Pump()
CheckTab("ABCABCA", #False, "Tab, wenn das Gadget gesperrt ist") : AUI::ControlFocus(a) : CheckTab("ACBACB", #True, "rückwärts")
FreeGadget(1) : AUI::ControlFocus(a) : Pump()
CheckTab("ABCABCA", #False, "Tab, wenn die View allein im Fenster ist") : AUI::ControlFocus(a) : CheckTab("ACBACB", #True, "rückwärts")
other = AUI::ViewCreate(WindowID(0), 0, 310, 400, 60) : d = AUI::ButtonCreate(other, 10, 10, 100, 30, "D")
AUI::ControlFocus(a) : CheckTab("ABCVABC", #False, "Tab mit zwei Views")
AUI::ControlEnable(d, #False) : AUI::ControlFocus(a) : CheckTab("ABCABC", #False, "Tab, wenn in der zweiten alles gesperrt ist")
AUI::ControlEnable(b, #False) : AUI::ControlEnable(c, #False) : CheckTab("AAA", #False, "Tab mit einem einzigen Control")
AUI::ObjectFree(other) : other = 0

; View in einem Container
StringGadget(1, 10, 370, 100, 20, "") : ContainerGadget(2, 0, 310, 300, 50) : other = AUI::ViewCreate(GadgetID(2), 0, 0, 300, 50) : CloseGadgetList()
AUI::ButtonCreate(other, 0, 0, 50, 30, "") : AUI::ControlFocus(a) : k = 0
For i = 1 To 6 : Key(#VK_TAB) : If GetFocus_() = GadgetID(1) : k | 1 : EndIf : If GetFocus_() = AUI::ViewWindow(other) : k | 2 : EndIf : If GetFocus_() = window : k | 4 : EndIf : Next
CheckQuad(k, 7, "Tab erreicht Gadget, View und View im Container")
CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")
TestEnd()
