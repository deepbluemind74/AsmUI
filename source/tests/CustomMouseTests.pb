; CustomMouseTests.pb - prüft rechte Maustaste, Kontextmenü und Mauszeiger eigener Controls
;
; Freigaben und Dialoge in den Nachrichten dazu prüft CustomTests.pb. Am Ende vergleicht ein Modell zufällige Folgen
; beider Maustasten mit dem, was die Prozeduren erfahren.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 19
CompilerEndIf

Global KeyMenus, ShowAt, Log$, Asked, UseDown, UseUp, UseMenu, Menu, ThreadResult

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure.l Proc(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Select Event
    Case AUI::#Custom_Paint : AUI::PaintBox(0, 0, X, Y, RGB(200, 30, 30), 0, 0) : ProcedureReturn 0
    Case AUI::#Custom_Free : ProcedureReturn 0
  EndSelect
  Log$ + Chr('A' + *Info) + Str(Event) + ":" + Str(Value)
  If Event <> AUI::#Custom_MouseCancel : Log$ + "@" + Str(X) + "," + Str(Y) : EndIf
  Log$ + " "
  Select Event
    Case AUI::#Custom_RightDown : ProcedureReturn UseDown
    Case AUI::#Custom_RightUp : ProcedureReturn UseUp
    Case AUI::#Custom_Menu : If Menu : AUI::MenuShow(Menu, Control) : EndIf : ProcedureReturn UseMenu
  EndSelect
EndProcedure

; Wie bisher erfährt das Programm vom Kontextmenü, wenn es sonst niemand will
Procedure Host(window, message, wParam, lParam)
  If message = #WM_CONTEXTMENU : Asked + 1 : If ShowAt : AUI::MenuShow(Menu, ShowAt) : EndIf : EndIf
  If message = #WM_SYSCOMMAND And wParam & $FFF0 = #SC_KEYMENU : KeyMenus + 1 : ProcedureReturn 0 : EndIf ; sonst wartete Windows dort auf Tasten
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Procedure.s TakeLog()
  Protected result$
  Pump() : result$ = Trim(Log$) + "|" + Str(Asked) : Log$ = "" : Asked = 0
  ProcedureReturn result$
EndProcedure

Procedure Uses(down, up, choice)
  UseDown = down : UseUp = up : UseMenu = choice
EndProcedure

Procedure RightClick(x, y)
  Mouse(view, #WM_RBUTTONDOWN, x, y) : Mouse(view, #WM_RBUTTONUP, x, y)
EndProcedure

Procedure Fresh(dpi = 96)
  If view : AUI::ObjectFree(view) : EndIf
  view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, dpi)
  SetWindowPos_(window, 0, 0, 0, #Wide, #High, #SWP_NOZORDER | #SWP_NOACTIVATE) : Uses(0, 0, 0) : TakeLog() : Clicks = 0
EndProcedure

Procedure CheckCursor(cursor, name$)
  Check(Bool(GetCursor_() = LoadCursor_(0, cursor)), name$)
EndProcedure

; Umschalt+F10 drücken, count-mal wiederholen und loslassen
Procedure ShiftF10(count = 0)
  Protected Dim keys.a(255), Dim old.a(255), i
  GetKeyboardState_(@old(0)) : CopyArray(old(), keys()) : keys(#VK_SHIFT) = $80 : SetKeyboardState_(@keys(0)) : KeyMenus = 0
  PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, #VK_F10, 1) : Pump()
  For i = 1 To count : PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, #VK_F10, 1 | 1 << 30) : Pump() : Next
  PostMessage_(GetFocus_(), #WM_SYSKEYUP, #VK_F10, 1 | 3 << 30) : Pump() : SetKeyboardState_(@old(0))
EndProcedure

Procedure ForeignThread(control) : ThreadResult = AUI::CustomSetCursor(control, 1) + AUI::CustomSetCursorHandle(control, LoadCursor_(0, #IDC_HAND)) : EndProcedure

Define a, b, c, area, i, k, n, x, y, w, ok, name$, expect$, is$, over, at, held, by, down, up, choice, told, disabled, left, right
Dim seen.i(1) : Dim seenX.i(1) : Dim seenY.i(1)

CheckQuad(AUI::CustomSetCursor(1, 1), 0, "CustomSetCursor ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "CustomSetCursor ohne Init") : CheckQuad(AUI::CustomSetCursorHandle(1, 1), 0, "CustomSetCursorHandle ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "CustomSetCursorHandle ohne Init")
AUI::Init() : OpenTestWindow(0, #W, #H) : SetWindowCallback(@Host(), 0) : Fresh()

; --- Unbenutzt geht alles weiter wie ohne ---

a = AUI::CustomCreate(view, 10, 10, 60, 40, "", 0, @Proc(), 0) : b = AUI::CustomCreate(view, 80, 10, 60, 40, "", 0, @Proc(), 1) : c = AUI::ButtonCreate(view, 200, 10, 60, 40, "c") : TakeLog()
Mouse(view, #WM_RBUTTONDOWN, 15, 17) : CheckText(TakeLog(), "A11:1@5,7|0", "gedrückt") : CheckQuad(GetCapture_(), 0, "unbenutzt bleibt die Maus frei") : Mouse(view, #WM_RBUTTONUP, 16, 18) : CheckText(TakeLog(), "A13:0@6,8|1", "losgelassen: Kontextmenü, dann das Programm")
CheckQuad(AUI::CustomState(a) & (AUI::#State_Pressed | AUI::#State_Focused), 0, "weder gedrückt noch mit Fokus")
Mouse(view, #WM_RBUTTONDOWN, 15, 17) : Mouse(view, #WM_RBUTTONUP, 85, 17) : CheckText(TakeLog(), "A11:1@5,7 B13:0@5,7|1", "über einem anderen losgelassen")
RightClick(210, 20) : CheckText(TakeLog(), "|1", "Button: das Programm") : RightClick(300, 200) : CheckText(TakeLog(), "|1", "leere Stelle: das Programm") : CheckEvents(0, 0, 0, "die rechte Taste löst nichts aus")
UseMenu = 1 : RightClick(15, 17) : CheckText(TakeLog(), "A11:1@5,7 A13:0@5,7|0", "#Custom_Menu benutzt")
AUI::ControlFocus(b) : Send(#WM_CONTEXTMENU, window, -1) : CheckText(TakeLog(), "B13:1@0,0|0", "Menütaste") : UseMenu = 0 : Send(#WM_CONTEXTMENU, window, -1) : CheckText(TakeLog(), "B13:1@0,0|1", "Menütaste, unbenutzt")
AUI::ControlEnable(a, 0) : RightClick(15, 17) : CheckText(TakeLog(), "|1", "gesperrt") : AUI::ControlEnable(a, 1)
For i = AUI::#Role_Button To AUI::#Role_List
  k = AUI::CustomCreate(view, 300, 10, 60, 40, "x", i, @Proc(), 2) : Pump() : Clicks = 0 : Log$ = "" : RightClick(305, 17) : name$ = "Rolle " + Str(i)
  If i = AUI::#Role_Progress Or i = AUI::#Role_Image Or i = AUI::#Role_Text : CheckText(TakeLog(), "|1", name$ + " bekommt keine Maus") : Else : CheckText(TakeLog(), "C11:1@5,7 C13:0@5,7|1", name$) : EndIf
  CheckEvents(0, 0, 0, name$ + " löst nichts aus") : AUI::ObjectFree(k)
Next

; --- Benutzt ---

UseDown = 1 : Mouse(view, #WM_RBUTTONDOWN, 15, 17) : CheckText(TakeLog(), "A11:1@5,7|0", "benutzt") : CheckQuad(GetCapture_(), window, "jetzt gehört ihm die Maus")
Mouse(view, #WM_MOUSEMOVE, 90, 100) : CheckText(TakeLog(), "A3:0@80,90|0", "hinausgezogen, Value nennt nur die linke Taste") : CheckQuad(AUI::CustomState(b), AUI::#State_Focused, "das andere merkt nichts davon")
Mouse(view, #WM_RBUTTONUP, 90, 20) : CheckText(TakeLog(), "A12:0@80,10|0", "daneben losgelassen: kein Kontextmenü") : CheckQuad(GetCapture_(), 0, "die Maus ist wieder frei") : CheckQuad(AUI::CustomState(b) & AUI::#State_Hover, AUI::#State_Hover, "sie steht jetzt über dem anderen")
RightClick(15, 17) : CheckText(TakeLog(), "A11:1@5,7 A12:1@5,7 A13:0@5,7|1", "darüber losgelassen, unbenutzt") : UseUp = 1 : RightClick(15, 17) : CheckText(TakeLog(), "A11:1@5,7 A12:1@5,7|0", "darüber losgelassen, benutzt")
Mouse(view, #WM_RBUTTONDOWN, 15, 17) : TakeLog() : Click(20, 20) : Click(210, 20) : CheckText(TakeLog(), "|0", "die linke Taste zählt so lange nicht") : CheckEvents(0, 0, 0, "auch kein Klick") : Mouse(view, #WM_RBUTTONUP, 15, 17) : CheckText(TakeLog(), "A12:1@5,7|0", "das Loslassen kommt trotzdem")
Mouse(view, #WM_LBUTTONDOWN, 15, 17) : TakeLog() : Mouse(view, #WM_RBUTTONDOWN, 15, 17) : CheckText(TakeLog(), "|0", "und umgekehrt") : Mouse(view, #WM_LBUTTONUP, 15, 17) : CheckText(TakeLog(), "A4:1@5,7|0", "die linke lässt los") : Mouse(view, #WM_RBUTTONUP, 15, 17) : CheckText(TakeLog(), "A13:0@5,7|1", "die rechte danach")
Mouse(view, #WM_RBUTTONDOWN, 15, 17) : TakeLog() : ReleaseCapture_() : CheckText(TakeLog(), "A5:0|0", "Abbruch") : Mouse(view, #WM_RBUTTONUP, 15, 17) : CheckText(TakeLog(), "A13:0@5,7|1", "nach dem Abbruch kommt kein #Custom_RightUp")
Mouse(view, #WM_RBUTTONDOWN, 15, 17) : TakeLog() : AUI::ControlEnable(a, 0) : CheckText(TakeLog(), "A5:0|0", "gesperrt") : CheckQuad(GetCapture_(), 0, "gesperrt, die Maus ist frei") : AUI::ControlEnable(a, 1) : Click(20, 20) : CheckText(TakeLog(), "A2:1@10,10 A4:1@10,10|0", "danach geht die linke wieder")
Mouse(view, #WM_RBUTTONDOWN, 15, 17) : TakeLog() : AUI::ControlShow(a, 0) : CheckText(TakeLog(), "A5:0|0", "versteckt") : AUI::ControlShow(a, 1) : k = AUI::CustomCreate(view, 300, 10, 60, 40, "", 0, @Proc(), 2) : Mouse(view, #WM_RBUTTONDOWN, 305, 17) : TakeLog() : AUI::ObjectFree(k) : CheckText(TakeLog(), "|0", "freigegeben") : CheckQuad(GetCapture_(), 0, "freigegeben, die Maus ist frei") : RightClick(15, 17) : CheckText(TakeLog(), "A11:1@5,7 A12:1@5,7|0", "das nächste geht")
Fresh(144) : a = AUI::CustomCreate(view, 10, 10, 60, 40, "", 0, @Proc(), 0) : TakeLog() : Uses(1, 0, 1) : RightClick(30, 45) : CheckText(TakeLog(), "A11:1@10,20 A12:1@10,20 A13:0@10,20|0", "150 %: logische Einheiten")
Fresh() : area = AUI::ScrollAreaCreate(view, 10, 10, 200, 100) : a = AUI::CustomCreate(area, 10, 60, 60, 400, "", 0, @Proc(), 0) : AUI::ControlSetValue(area, 100) : TakeLog() : RightClick(25, 20) : CheckText(TakeLog(), "A11:1@5,50 A13:0@5,50|1", "im Scrollbereich") : RightClick(25, 115) : CheckText(TakeLog(), "|1", "unter dem Rand des Bereichs")

; --- Ein Menü der View als Kontextmenü ---

Fresh() : a = AUI::CustomCreate(view, 10, 10, 60, 40, "", 0, @Proc(), 0) : Menu = AUI::MenuCreate(view) : k = AUI::MenuAdd(Menu, "Eins") : AUI::MenuAdd(Menu, "Zwei") : Uses(0, 0, 1) : AUI::ControlFocus(a) : TakeLog()
RightClick(15, 17) : CheckText(TakeLog(), "A11:1@5,7 A13:0@5,7|0", "Menü öffnen") : Check(Bool(AUI::TestMenu(0, 0)), "das Menü ist offen") : Key(#VK_DOWN) : Key(#VK_RETURN) : CheckEvents(1, AUI::#Event_Click, k, "gewählt") : CheckQuad(AUI::TestMenu(0, 0), 0, "und wieder zu")
SetFocus_(window) : TakeLog() : Send(#WM_CONTEXTMENU, window, -1) : CheckText(TakeLog(), "A13:1@0,0|0", "mit der Menütaste") : Check(Bool(AUI::TestMenu(0, 0)), "das Menü ist offen") : Key(#VK_ESCAPE) : CheckQuad(AUI::TestMenu(0, 0), 0, "Escape")
Uses(1, 0, 1) : RightClick(15, 17) : CheckText(TakeLog(), "A11:1@5,7 A12:1@5,7 A13:0@5,7|0", "auch wenn es die Taste benutzt") : Check(Bool(AUI::TestMenu(0, 0)), "das Menü ist offen") : Key(#VK_ESCAPE)
; Umschalt+F10: Beim Loslassen darf Windows nicht in sein Systemmenü gehen, es nähme dort alle Tasten an
Uses(0, 0, 1) : SetFocus_(window) : TakeLog() : ShiftF10() : CheckText(TakeLog(), "A13:1@0,0|0", "Umschalt+F10") : CheckQuad(AUI::TestMenu(0, 0), 1, "Umschalt+F10 öffnet das Menü") : CheckQuad(KeyMenus, 0, "Umschalt+F10 ohne Systemmenü") : Key(#VK_ESCAPE)
TakeLog() : ShiftF10(5) : CheckText(TakeLog(), "A13:1@0,0|0", "gehalten nur einmal") : CheckQuad(AUI::TestMenu(0, 0), 1, "gehalten bleibt es offen") : CheckQuad(KeyMenus, 0, "gehalten ohne Systemmenü") : Key(#VK_ESCAPE)
Uses(0, 0, 0) : k = Menu : Menu = 0 : TakeLog() : ShiftF10() : CheckText(TakeLog(), "A13:1@0,0|1", "Umschalt+F10, unbenutzt: das Programm") : CheckQuad(KeyMenus, 0, "Umschalt+F10, unbenutzt ohne Systemmenü")
; Hält am Rechner gerade jemand Umschalt, steht das auch im Zustand dieses Threads: Dann wäre es wieder Umschalt+F10
Define Dim none.a(255) : SetKeyboardState_(@none(0)) : PostMessage_(window, #WM_SYSKEYDOWN, #VK_F10, 1) : PostMessage_(window, #WM_SYSKEYUP, #VK_F10, 1 | 3 << 30) : CheckText(TakeLog() + " " + Str(KeyMenus), "|0 1", "F10 allein gehört Windows") : Menu = k
ButtonGadget(1, 0, #High + 10, 100, 30, "Gadget") : SetFocus_(GadgetID(1)) : Pump() : TakeLog() : ShiftF10() : CheckText(TakeLog(), "|1", "in einem Gadget") : CheckQuad(KeyMenus, 1, "dort macht Windows, was es immer macht") : ShowAt = a : ShiftF10() : CheckQuad(AUI::TestMenu(0, 0), 1, "Gadget, das Programm öffnet ein Menü von AsmUI") : CheckQuad(KeyMenus, 0, "Gadget, dann ohne Systemmenü") : Key(#VK_ESCAPE) : ShowAt = 0 : FreeGadget(1) : SetFocus_(window) : Menu = 0

; --- Mauszeiger ---

Fresh() : a = AUI::CustomCreate(view, 10, 10, 60, 40, "", 0, @Proc(), 0) : b = AUI::CustomCreate(view, 80, 10, 60, 40, "", 0, @Proc(), 1) : c = AUI::ButtonCreate(view, 200, 10, 60, 40, "c") : Pump()
Dim cursors.i(9) : cursors(0) = #IDC_ARROW : cursors(1) = #IDC_HAND : cursors(2) = #IDC_IBEAM : cursors(3) = #IDC_CROSS : cursors(4) = #IDC_SIZEWE : cursors(5) = #IDC_SIZENS : cursors(6) = #IDC_SIZEALL : cursors(7) = #IDC_NO : cursors(8) = #IDC_WAIT : cursors(9) = #IDC_HELP
CheckQuad(AUI::CustomSetCursor(c, 1), 0, "CustomSetCursor eines Buttons") : CheckError(AUI::#ErrorCode_WrongType, "CustomSetCursor eines Buttons") : CheckQuad(AUI::CustomSetCursor(777, 1), 0, "CustomSetCursor ohne Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "CustomSetCursor ohne Handle")
WaitThread(CreateThread(@ForeignThread(), a)) : CheckQuad(ThreadResult, 0, "aus einem fremden Thread")
Mouse(view, #WM_MOUSEMOVE, 15, 17) : CheckCursor(#IDC_ARROW, "am Anfang ein Pfeil") : AUI::CustomSetCursor(a, 1) : CheckCursor(#IDC_HAND, "ändert sich sofort") : AUI::CustomSetCursor(b, 2) : CheckCursor(#IDC_HAND, "ein anderes ändert nichts") : AUI::CustomSetCursor(a, 0) : AUI::CustomSetCursor(b, 0) : CheckCursor(#IDC_ARROW, "sofort zurück")
For i = AUI::#Cursor_Arrow To AUI::#Cursor_Help
  CheckQuad(AUI::CustomSetCursor(a, i), 1, "CustomSetCursor " + Str(i)) : Mouse(view, #WM_MOUSEMOVE, 300, 200) : CheckCursor(#IDC_ARROW, "daneben ein Pfeil") : Mouse(view, #WM_MOUSEMOVE, 15, 17) : CheckCursor(cursors(i), "Zeiger " + Str(i))
  SetCursor_(0) : Send(#WM_SETCURSOR, window, #HTCLIENT | #WM_MOUSEMOVE << 16) : CheckCursor(cursors(i), "Zeiger " + Str(i) + " bei WM_SETCURSOR")
Next
For i = 0 To 2 : k = Val(StringField("-1,10,2147483647", i + 1, ",")) : AUI::CustomSetCursor(a, 1) : CheckQuad(AUI::CustomSetCursor(a, k), 1, "Zeiger " + Str(k)) : Mouse(view, #WM_MOUSEMOVE, 16, 17) : Mouse(view, #WM_MOUSEMOVE, 15, 17) : CheckCursor(#IDC_ARROW, "Zeiger " + Str(k) + " zählt wie der Pfeil") : Next
AUI::CustomSetCursor(b, AUI::#Cursor_Text) : CheckCursor(#IDC_ARROW, "ein anderes Control ändert nichts") : Mouse(view, #WM_MOUSEMOVE, 85, 17) : CheckCursor(#IDC_IBEAM, "jedes hat seinen eigenen") : Mouse(view, #WM_LBUTTONDOWN, 85, 17) : Mouse(view, #WM_MOUSEMOVE, 15, 17) : CheckCursor(#IDC_IBEAM, "beim Ziehen bleibt er")
AUI::CustomSetCursor(b, AUI::#Cursor_Move) : CheckCursor(#IDC_SIZEALL, "beim Ziehen sofort geändert") : Mouse(view, #WM_LBUTTONUP, 15, 17) : Mouse(view, #WM_MOUSEMOVE, 15, 17) : CheckCursor(#IDC_ARROW, "losgelassen") : UseDown = 1 : Mouse(view, #WM_RBUTTONDOWN, 85, 17) : Mouse(view, #WM_MOUSEMOVE, 300, 200) : CheckCursor(#IDC_SIZEALL, "ebenso mit der rechten Taste") : Mouse(view, #WM_RBUTTONUP, 300, 200) : Mouse(view, #WM_MOUSEMOVE, 300, 200) : CheckCursor(#IDC_ARROW, "losgelassen")

; Eigene Zeiger. Windows hält einen, der gerade zu sehen ist, auch nach DestroyCursor_() fest, und GetCursor_() nennt ihn weiter
Procedure MakeCursor()
  Protected *and = AllocateMemory(128), *xor = AllocateMemory(128), result
  FillMemory(*and, 128, $FF) : result = CreateCursor_(GetModuleHandle_(0), 0, 0, 32, 32, *and, *xor) : FreeMemory(*and) : FreeMemory(*xor)
  ProcedureReturn result
EndProcedure
Procedure CheckOwn(handle, name$) : Check(Bool(GetCursor_() = handle And handle), name$, " " + Hex(GetCursor_()) + " statt " + Hex(handle)) : EndProcedure
Uses(0, 0, 0) : Dim own.i(2) : For i = 0 To 2 : own(i) = MakeCursor() : Next : AUI::CustomSetCursor(a, 0) : AUI::CustomSetCursor(b, 0)
CheckQuad(AUI::CustomSetCursorHandle(c, own(0)), 0, "eigener Zeiger für einen Button") : CheckError(AUI::#ErrorCode_WrongType, "eigener Zeiger für einen Button") : CheckQuad(AUI::CustomSetCursorHandle(777, own(0)), 0, "eigener Zeiger ohne Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "eigener Zeiger ohne Handle")
Mouse(view, #WM_MOUSEMOVE, 15, 17) : CheckQuad(AUI::CustomSetCursorHandle(a, own(0)), 1, "CustomSetCursorHandle") : CheckError(0, "CustomSetCursorHandle") : CheckOwn(own(0), "eigener Zeiger, sofort") : AUI::CustomSetCursorHandle(b, own(1)) : CheckOwn(own(0), "der eines anderen ändert nichts")
Mouse(view, #WM_MOUSEMOVE, 300, 200) : CheckCursor(#IDC_ARROW, "daneben ein Pfeil") : Mouse(view, #WM_MOUSEMOVE, 85, 17) : CheckOwn(own(1), "jedes hat seinen eigenen") : Mouse(view, #WM_MOUSEMOVE, 15, 17) : CheckOwn(own(0), "wieder der erste")
SetCursor_(0) : Send(#WM_SETCURSOR, window, #HTCLIENT | #WM_MOUSEMOVE << 16) : CheckOwn(own(0), "eigener Zeiger bei WM_SETCURSOR, vorher keiner") : AUI::CustomSetCursor(a, AUI::#Cursor_Hand) : CheckCursor(#IDC_HAND, "CustomSetCursor ersetzt ihn") : AUI::CustomSetCursorHandle(a, own(0)) : CheckOwn(own(0), "und umgekehrt") : AUI::CustomSetCursor(a, AUI::#Cursor_Arrow) : CheckCursor(#IDC_ARROW, "auch der Pfeil ersetzt ihn")
AUI::CustomSetCursor(a, AUI::#Cursor_Hand) : AUI::CustomSetCursorHandle(a, 0) : CheckCursor(#IDC_ARROW, "0 ist der Pfeil") : AUI::CustomSetCursorHandle(a, LoadCursor_(0, #IDC_UPARROW)) : CheckCursor(#IDC_UPARROW, "einer von Windows")
Mouse(view, #WM_LBUTTONDOWN, 15, 17) : Mouse(view, #WM_MOUSEMOVE, 300, 200) : CheckCursor(#IDC_UPARROW, "beim Ziehen bleibt er") : AUI::CustomSetCursorHandle(a, own(2)) : CheckOwn(own(2), "beim Ziehen sofort geändert") : Mouse(view, #WM_LBUTTONUP, 300, 200) : Mouse(view, #WM_MOUSEMOVE, 300, 200) : CheckCursor(#IDC_ARROW, "losgelassen")
For i = 0 To 6 ; was kein Zeiger ist, ergibt den Pfeil
  Select i : Case 0 : k = 5 : Case 1 : k = -1 : Case 2 : k = #IDC_HAND : Case 3 : k = window : Case 4 : k = $7FFFFFFFFFFFFFFF : Case 5 : k = GetStockObject_(#BLACK_BRUSH) : Case 6 : k = $123456780000000 : EndSelect
  AUI::CustomSetCursorHandle(a, own(0)) : Mouse(view, #WM_MOUSEMOVE, 15, 17) : CheckOwn(own(0), "vorher ein gültiger") : CheckQuad(AUI::CustomSetCursorHandle(a, k), 1, "ungültiger Zeiger " + Hex(k)) : CheckCursor(#IDC_ARROW, "ungültiger Zeiger " + Hex(k) + " ergibt den Pfeil") : Mouse(view, #WM_MOUSEMOVE, 16, 17) : CheckCursor(#IDC_ARROW, "auch bei der nächsten Bewegung")
Next
AUI::CustomSetCursorHandle(a, own(0)) : CheckOwn(own(0), "gleich zerstört") : DestroyCursor_(own(0)) : Mouse(view, #WM_MOUSEMOVE, 17, 17) : CheckCursor(#IDC_ARROW, "zerstört, während er zu sehen war") : Send(#WM_SETCURSOR, window, #HTCLIENT | #WM_MOUSEMOVE << 16) : CheckCursor(#IDC_ARROW, "zerstört, bei WM_SETCURSOR")
DestroyCursor_(own(1)) : Mouse(view, #WM_MOUSEMOVE, 85, 17) : CheckCursor(#IDC_ARROW, "zerstört, bevor er zu sehen war") : AUI::CustomSetCursorHandle(b, own(2)) : CheckOwn(own(2), "ein neuer geht wieder") : AUI::ObjectFree(b) : DestroyCursor_(own(2)) : Mouse(view, #WM_MOUSEMOVE, 85, 17) : CheckCursor(#IDC_ARROW, "das Control ist frei")

; --- Zufällige Folgen gegen ein Modell ---

Fresh() : a = AUI::CustomCreate(view, 10, 10, 60, 40, "", 0, @Proc(), 0) : b = AUI::CustomCreate(view, 80, 10, 60, 40, "", 0, @Proc(), 1) : c = AUI::ButtonCreate(view, 150, 10, 60, 40, "c") : TakeLog()
; at und by: 0 = a, 1 = b, 2 = Button, -1 = nichts; held: 0 = Maus frei, 1 = linke Taste, 2 = rechte Taste
Macro Where(control, x, y) : "@" + Str(x - 10 - control * 70) + "," + Str(y - 10) : EndMacro
RandomSeed(#SEED) : held = 0 : by = -1 : ok = #True : seen(0) = -1 : seen(1) = -1
For n = 1 To 6000
  x = 5 + Random(220) : y = 5 + Random(60) : at = -1 : expect$ = "" : told = 0 : name$ = ""
  For i = 0 To 2 : If x >= 10 + i * 70 And x < 70 + i * 70 And y >= 10 And y < 50 And Not (i = 0 And disabled) : at = i : EndIf : Next
  down = Random(1) : up = Random(1) : choice = Random(1) : Uses(down, up, choice)
  Select Random(11)
    Case 0 To 2 : name$ = "bewegt" : Mouse(view, #WM_MOUSEMOVE, x, y) : k = at : If held : k = by : EndIf
      If k = 0 Or k = 1
        If seen(k) <> Bool(held = 1) Or seenX(k) <> x Or seenY(k) <> y : expect$ = Chr('A' + k) + "3:" + Str(Bool(held = 1)) + Where(k, x, y) : EndIf
        seen(k) = Bool(held = 1) : seenX(k) = x : seenY(k) = y
      EndIf
    Case 3, 4 : If left : Continue : EndIf
      name$ = "links gedrückt" : left = 1 : Mouse(view, #WM_LBUTTONDOWN, x, y)
      If held = 0 And at >= 0 : held = 1 : by = at : If at < 2 : expect$ = Chr('A' + at) + "2:1" + Where(at, x, y) : seen(at) = -1 : EndIf : EndIf
    Case 5, 6 : name$ = "links losgelassen" : left = 0 : Mouse(view, #WM_LBUTTONUP, x, y)
      If held = 1 : held = 0 : If by < 2 : expect$ = Chr('A' + by) + "4:" + Str(Bool(at = by)) + Where(by, x, y) : seen(by) = -1 : EndIf : EndIf
    Case 7, 8 : If right : Continue : EndIf
      name$ = "rechts gedrückt" : right = 1 : Mouse(view, #WM_RBUTTONDOWN, x, y)
      If held = 0 And (at = 0 Or at = 1) : expect$ = Chr('A' + at) + "11:1" + Where(at, x, y) : seen(at) = -1 : If down : held = 2 : by = at : EndIf : EndIf
    Case 9, 10 : name$ = "rechts losgelassen" : right = 0 : Mouse(view, #WM_RBUTTONUP, x, y) : i = 1
      If held = 2 : held = 0 : over = Bool(at = by) : expect$ = Chr('A' + by) + "12:" + Str(over) + Where(by, x, y) : seen(by) = -1 : i = Bool(over And up = 0) : EndIf
      If i
        If at = 0 Or at = 1 : expect$ = Trim(expect$ + " " + Chr('A' + at) + "13:0" + Where(at, x, y)) : told = Bool(choice = 0) : Else : told = 1 : EndIf
      EndIf
    Case 11
      If Random(1)
        name$ = "Abbruch" : ReleaseCapture_() : If held And by < 2 : expect$ = Chr('A' + by) + "5:0" : EndIf : held = 0
      Else
        name$ = "sperren oder entsperren" : disabled ! 1 : AUI::ControlEnable(a, Bool(disabled = 0)) : If disabled And held And by = 0 : expect$ = "A5:0" : held = 0 : EndIf
      EndIf
  EndSelect
  Pump(1) : is$ = Trim(Log$) + "|" + Str(Asked) : Log$ = "" : Asked = 0
  If is$ <> expect$ + "|" + Str(told) : ok = #False : PrintN("Schritt " + Str(n) + " " + name$ + " " + Str(x) + "," + Str(y) + ": " + is$ + " statt " + expect$ + "|" + Str(told)) : Break : EndIf
  If Bool(GetCapture_() = window) <> Bool(held) : ok = #False : PrintN("Schritt " + Str(n) + " " + name$ + ": Maus gebunden stimmt nicht") : Break : EndIf
Next
Check(ok, "6000 zufällige Eingaben mit beiden Tasten stimmen mit dem Modell überein")

CheckQuad(AUI::Shutdown(), 0, "keine Lecks")
TestEnd()
