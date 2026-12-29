; TabMenuTests.pb - prüft das Kontextmenü für Reiter: TabsEnableMenu, #Event_Menu und wo MenuShow mit einer Seite aufklappt
;
; Mausklicks und Tasten laufen über Windows, das daraus WM_CONTEXTMENU macht, so wie bei echten. Schließen und
; Verschieben prüft TabMoveTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

Global tabs, menu, ThreadResult, Asked, Menus, Others, Page, Free
Global Dim p(9)

; Das Fenster des Programms: Hier kommt an, was die Reiter nicht wollen
Procedure Host(hwnd, message, wParam, lParam)
  If message = #WM_CONTEXTMENU : Asked + 1 : EndIf
  If message = #WM_SYSCOMMAND And wParam & $FFF0 = #SC_KEYMENU : ProcedureReturn 0 : EndIf ; sonst wartete Windows dort auf Tasten
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Procedure Gather()
  Protected event, idle, message.MSG
  While idle < 3
    event = WindowEvent()
    If event = AUI::#Event
      If EventType() = AUI::#Event_Menu : Menus + 1 : Page = EventData() : Else : Others + 1 : EndIf
    EndIf
    If event Or PeekMessage_(@message, 0, 0, 0, #PM_NOREMOVE) : idle = 0 : Else : idle + 1 : EndIf
  Wend
EndProcedure

; So viele #Event_Menu, das letzte von dieser Seite, und so viele #WM_CONTEXTMENU sind seit dem letzten Mal gekommen
Procedure CheckMenu(events, from, messages, name$)
  Gather()
  Check(Bool(Menus = events And (events = 0 Or Page = from) And Asked = messages), name$, ": " + Str(Menus) + " Ereignisse von " + Str(Page) + " und " + Str(Asked) + " Nachrichten statt " + Str(events) + " von " + Str(from) + " und " + Str(messages))
  Menus = 0 : Asked = 0 : Others = 0 : Page = 0
EndProcedure

Procedure MiddleX(page, what = 0)
  Protected box.RECT : AUI::TestBox(AUI::TestTab(page, what), @box) : ProcedureReturn (box\left + box\right) / 2
EndProcedure
Procedure MiddleY(page, what = 0)
  Protected box.RECT : AUI::TestBox(AUI::TestTab(page, what), @box) : ProcedureReturn (box\top + box\bottom) / 2
EndProcedure

Procedure RightClick(x, y)
  Mouse(view, #WM_RBUTTONDOWN, x, y) : Mouse(view, #WM_RBUTTONUP, x, y)
EndProcedure
Procedure RightOn(page, what = 0)
  RightClick(MiddleX(page, what), MiddleY(page, what))
EndProcedure

Procedure MenuKey()
  PostMessage_(GetFocus_(), #WM_KEYDOWN, #VK_APPS, 1) : PostMessage_(GetFocus_(), #WM_KEYUP, #VK_APPS, 1 | 3 << 30) : PostMessage_(GetFocus_(), #WM_CONTEXTMENU, GetFocus_(), -1) : Gather()
EndProcedure

Procedure ShiftF10(count = 0)
  Protected Dim keys.a(255), Dim old.a(255), i
  GetKeyboardState_(@old(0)) : CopyArray(old(), keys()) : keys(#VK_SHIFT) = $80 : SetKeyboardState_(@keys(0))
  PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, #VK_F10, 1) : Gather()
  For i = 1 To count : PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, #VK_F10, 1 | 1 << 30) : Gather() : Next
  PostMessage_(GetFocus_(), #WM_SYSKEYUP, #VK_F10, 1 | 3 << 30) : Gather() : SetKeyboardState_(@old(0))
EndProcedure

Procedure ForeignThread(unused)
  ThreadResult = AUI::TabsEnableMenu(tabs, 1)
EndProcedure

Procedure Popup() : ProcedureReturn AUI::TestMenu(3, 1) : EndProcedure
Procedure CloseMenu() : PostMessage_(GetFocus_(), #WM_KEYDOWN, #VK_ESCAPE, 1) : Gather() : EndProcedure

; Klappt das offene Menü an diesem Reiter auf? Unter ihm oder, wenn der Platz fehlt, darüber
Procedure.s Misplaced(page)
  Protected box.RECT, tab.RECT, work.RECT, point.POINT, left
  If Popup() = 0 : ProcedureReturn "kein Menü" : EndIf
  SystemParametersInfo_(#SPI_GETWORKAREA, 0, @work, 0) : GetWindowRect_(Popup(), @box)
  AUI::TestBox(AUI::TestTab(page, 0), @tab) : ClientToScreen_(window, @point) : OffsetRect_(@tab, point\x, point\y)
  left = tab\left : If left > work\right - (box\right - box\left) : left = work\right - (box\right - box\left) : EndIf : If left < work\left : left = work\left : EndIf
  If box\left <> left Or (box\top <> tab\bottom And box\bottom <> tab\top) : ProcedureReturn Edges(@box) + " am Reiter" + Edges(@tab) : EndIf
EndProcedure

Procedure Four(parent)
  Protected i
  tabs = AUI::TabsCreate(parent, 10, 10, 400, 200)
  For i = 0 To 3
    p(i) = AUI::TabsAdd(tabs, StringField("alpha,beta mit viel mehr Text,c,delta", i + 1, ",")) : AUI::ButtonCreate(p(i), 10, 10, 80, 30, Str(i))
  Next
  AUI::ControlSetValue(tabs, 0) : Gather() : Menus = 0 : Asked = 0 : Others = 0
EndProcedure

Define i, j, k, ok, detail$, thread, button, inner, deep, area, before, item, wants, box.RECT

; --- Fehler ---

OpenTestWindow(0, #W, #H) : SetWindowCallback(@Host(), 0)
CheckQuad(AUI::TabsEnableMenu(0, 1), 0, "ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
Four(view) : button = AUI::ButtonCreate(view, 10, 300, 80, 30, "daneben") : menu = AUI::MenuCreate(view) : item = AUI::MenuAdd(menu, "Schließen")
CheckQuad(AUI::TabsEnableMenu(4711, 1), 0, "kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "kein Handle")
CheckQuad(AUI::TabsEnableMenu(button, 1), 0, "ein Button") : CheckError(AUI::#ErrorCode_WrongType, "ein Button")
CheckQuad(AUI::TabsEnableMenu(p(0), 1), 0, "eine Seite") : CheckError(AUI::#ErrorCode_WrongType, "eine Seite")
CheckQuad(AUI::TabsEnableMenu(view, 1), 0, "eine View") : CheckError(AUI::#ErrorCode_WrongType, "eine View")
i = AUI::TabsCreate(view, 0, 0, 10, 10) : AUI::ObjectFree(i) : CheckQuad(AUI::TabsEnableMenu(i, 1), 0, "freigegeben") : CheckError(AUI::#ErrorCode_InvalidHandle, "freigegeben")
thread = CreateThread(@ForeignThread(), 0) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "nicht aus einem anderen Thread")

; --- Am Anfang aus: alles wie in 1.7 ---

For i = 0 To 3 : RightOn(p(i)) : CheckMenu(0, 0, 1, "aus: Rechtsklick auf Reiter " + Str(i)) : Next
AUI::ControlFocus(tabs) : MenuKey() : CheckMenu(0, 0, 1, "aus: Menütaste") : ShiftF10() : CheckMenu(0, 0, 1, "aus: Umschalt+F10")

; --- Maus ---

CheckQuad(AUI::TabsEnableMenu(tabs, 7), 1, "einschalten") : AUI::ControlFocus(button) : AUI::TabsSetClosable(tabs, 1) : AUI::TabsSetMovable(tabs, 1)
For i = 0 To 3
  RightOn(p(i)) : CheckMenu(1, p(i), 0, "Rechtsklick auf Reiter " + Str(i)) : RightOn(p(i), 1) : CheckMenu(1, p(i), 0, "auch auf seinem Kreuz")
Next
CheckQuad(AUI::ControlGetValue(tabs), 0, "der gewählte bleibt gewählt") : CheckQuad(AUI::ViewGetFocus(view), button, "und der Fokus, wo er war")
Mouse(view, #WM_RBUTTONDOWN, MiddleX(p(1)), 20) : CheckMenu(0, 0, 0, "erst beim Loslassen") : Mouse(view, #WM_RBUTTONUP, MiddleX(p(2)), 20) : CheckMenu(1, p(2), 0, "es zählt, wo losgelassen wird")
AUI::TabsMove(p(0), 3) : RightOn(p(0)) : CheckMenu(1, p(0), 0, "nach dem Verschieben") : RightOn(p(1)) : CheckMenu(1, p(1), 0, "und der Nachbar") : AUI::TabsMove(p(0), 0)
AUI::ControlResize(tabs, 10, 10, 120, 200) : ok = #True
For i = 0 To 3 : RightOn(p(i)) : Gather() : If Menus <> i + 1 Or Page <> p(i) Or Asked : ok = #False : EndIf : Next : Check(ok, "sehr schmale Reiter") : Menus = 0
AUI::ControlResize(tabs, 10, 10, 500, 200)

; Was kein bedienbarer Reiter ist, meldet sich wie bisher
RightClick(505, 20) : CheckMenu(0, 0, 1, "der Streifen daneben") : RightClick(300, 150) : CheckMenu(0, 0, 1, "der Inhalt der Seite") : RightClick(40, 65) : CheckMenu(0, 0, 1, "ein Button darin")
AUI::ControlEnable(p(2), 0) : RightOn(p(2)) : CheckMenu(0, 0, 1, "ein gesperrter Reiter") : AUI::ControlEnable(p(2), 1) : RightOn(p(2)) : CheckMenu(1, p(2), 0, "wieder frei")

; Beim Ziehen
AUI::TestBox(AUI::TestTab(p(0), 0), @box) : Mouse(view, #WM_LBUTTONDOWN, box\left + 8, 20) : Mouse(view, #WM_MOUSEMOVE, 2000, 20) : Gather() : Menus = 0 : Asked = 0
RightOn(p(0)) : CheckMenu(0, 0, 0, "während des Ziehens") : RightOn(p(1)) : CheckMenu(0, 0, 0, "auch nicht auf einem anderen") : ReleaseCapture_() : Gather() : Asked = 0
RightOn(p(0)) : CheckMenu(1, p(0), 0, "danach wieder")

; --- Tastatur ---

AUI::ControlSetValue(tabs, 1) : AUI::ControlFocus(tabs) : MenuKey() : CheckMenu(1, p(1), 0, "Menütaste auf dem Reiter") : ShiftF10(3) : CheckMenu(1, p(1), 0, "Umschalt+F10, gehalten nur einmal")
AUI::ControlFocus(AUI::ButtonCreate(p(1), 10, 60, 80, 30, "x")) : MenuKey() : CheckMenu(0, 0, 1, "mit dem Fokus in der Seite") : AUI::ControlFocus(button) : MenuKey() : CheckMenu(0, 0, 1, "mit dem Fokus daneben")

; --- Verschachtelt ---

AUI::ControlSetValue(tabs, 0) : inner = AUI::TabsCreate(p(0), 100, 10, 200, 120) : deep = AUI::TabsAdd(inner, "innen")
RightOn(deep) : CheckMenu(0, 0, 1, "innen nicht eingeschaltet") : AUI::TabsEnableMenu(inner, 1) : RightOn(deep) : CheckMenu(1, deep, 0, "innen meldet sich die innere Seite") : AUI::ControlFocus(inner) : MenuKey() : CheckMenu(1, deep, 0, "auch mit der Tastatur")
AUI::TabsEnableMenu(tabs, 0) : RightOn(deep) : CheckMenu(1, deep, 0, "außen aus, innen an") : RightOn(p(0)) : CheckMenu(0, 0, 1, "ausgeschaltet") : AUI::TabsEnableMenu(tabs, 1) : AUI::ObjectFree(inner)

; --- Das Menü ---

For i = 0 To 3
  CheckQuad(AUI::MenuShow(menu, p(i)), 1, "MenuShow mit Seite " + Str(i)) : detail$ = Misplaced(p(i)) : Check(Bool(detail$ = ""), "klappt unter ihrem Reiter auf", " " + detail$) : CloseMenu()
Next
AUI::ControlFocus(tabs) : MenuKey() : CheckMenu(1, p(0), 0, "vor dem Menü") : AUI::MenuShow(menu, p(0)) : MenuKey() : CheckMenu(0, 0, 0, "bei offenem Menü kommt keine Meldung") : If Popup() : CloseMenu() : EndIf
AUI::MenuShow(menu, p(0)) : PostMessage_(GetFocus_(), #WM_KEYDOWN, #VK_DOWN, 1) : PostMessage_(GetFocus_(), #WM_KEYDOWN, #VK_RETURN, 1) : Pump() : CheckEvents(1, AUI::#Event_Click, item, "Eintrag gewählt")
CheckQuad(AUI::ViewGetFocus(view), tabs, "danach hat der Reiter den Fokus") : AUI::MenuShow(menu, button) : GetWindowRect_(Popup(), @box) : ScreenToClient_(window, @box) : CheckQuad(box\left, 10, "andere Controls wie bisher") : CloseMenu()

; Jede Skalierung, jeder Zoom, auch gescrollt
AUI::ObjectFree(tabs) : ok = #True : detail$ = "" : area = AUI::ScrollAreaCreate(view, 0, 0, 500, 280)
For k = 0 To 1
  If k : Four(area) : AUI::ButtonCreate(area, 0, 900, 50, 30, "unten") : Else : Four(view) : EndIf
  For i = 96 To 192 Step 24
    If i = 168 : Continue : EndIf
    For j = 0 To 4
      AUI::TestSetDpi(view, i) : AUI::ViewSetZoom(view, Val(StringField("25,85,100,150,400", j + 1, ","))) : If k : AUI::ControlSetValue(area, 7) : EndIf : Gather()
      AUI::MenuShow(menu, p(1)) : If ok And Misplaced(p(1)) : ok = #False : detail$ = ": " + Str(i) + " DPI, Zoom " + Str(AUI::ViewGetZoom(view)) + ", " + Misplaced(p(1)) : EndIf : CloseMenu()
    Next
  Next
  AUI::ObjectFree(tabs)
Next : Check(ok, "unter dem Reiter bei 96 bis 192 DPI und Zoom 25 bis 400 %", detail$)
AUI::ObjectFree(area) : AUI::TestSetDpi(view, 96) : AUI::ViewSetZoom(view, 100)

; --- Freigaben zwischen Klick und Ereignis ---

For j = 1 To 3 ; beim ersten Mal entstehen noch Schriften und Zeichenflächen, die bleiben
  If j = 2 : before = AUI::TestCounter(0) : EndIf
  Four(view) : AUI::TabsEnableMenu(tabs, 1)
  RightOn(p(1)) : AUI::ObjectFree(p(1)) : CheckMenu(1, p(1), 0, "Seite schon frei") : CheckQuad(AUI::MenuShow(menu, p(1)), 0, "MenuShow mit ihr") : CheckError(AUI::#ErrorCode_InvalidHandle, "MenuShow mit ihr")
  RightOn(p(2)) : AUI::ObjectFree(tabs) : CheckMenu(1, p(2), 0, "alle Reiter frei") : CheckQuad(AUI::MenuShow(menu, p(2)), 0, "MenuShow danach")
  Four(view) : AUI::MenuShow(menu, p(0)) : Check(Popup(), "Menü am Reiter") : AUI::ObjectFree(p(0)) : Gather() : AUI::ControlFocus(tabs) : AUI::MenuShow(menu, p(1)) : AUI::ObjectFree(tabs) : Gather() : If Popup() : CloseMenu() : EndIf
Next : CheckQuad(AUI::TestCounter(0), before, "bei offenem Menü freigegeben: kein Leck")

; --- Zufall gegen ein Modell ---

Four(view) : AUI::TabsSetClosable(tabs, 1) : AUI::TabsSetMovable(tabs, 1) : wants = 0 : ok = #True : detail$ = "" : RandomSeed(2712)
Define Dim usable(3) : For i = 0 To 3 : usable(i) = 1 : Next
For i = 1 To 600
  k = Random(3)
  Select Random(6)
    Case 0 : wants = Random(1) : AUI::TabsEnableMenu(tabs, wants)
    Case 1 : AUI::TabsMove(p(k), Random(3))
    Case 2 : usable(k) = Random(1) : AUI::ControlEnable(p(k), usable(k))
    Case 3 : AUI::TabsSetClosable(p(k), Random(1))
    Case 4 : AUI::ControlResize(tabs, 10, 10, 150 + Random(300), 200)
    Default
      Gather() : Menus = 0 : Asked = 0 : Page = 0 : RightOn(p(k)) : Gather()
      If Menus <> Bool(wants And usable(k)) Or Asked <> 1 - Menus Or (Menus And Page <> p(k)) : ok = #False : detail$ = ": Schritt " + Str(i) + ", " + Str(Menus) + " Ereignisse, " + Str(Asked) + " Nachrichten" : Break : EndIf
  EndSelect
Next : Check(ok, "600 zufällige Schritte gleich Modell", detail$)

AUI::TabsEnableMenu(tabs, 1) : For i = 0 To 3 : AUI::ControlEnable(p(i), 1) : Next : RightOn(p(0)) : AUI::ObjectFree(view) : Gather() : CheckQuad(AUI::MenuShow(menu, Page), 0, "die View ist schon frei")
CheckQuad(AUI::Shutdown(), 0, "Shutdown ohne Leck")
CheckMask("TabsEnableMenu", 0, "TabsEnableMenu hält die ABI ein")
TestEnd()
