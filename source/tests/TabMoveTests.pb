; TabMoveTests.pb - prüft, wie Reiter geschlossen und verschoben werden: Maus, Tasten, Abbruch, Freigabe mitten darin
;
; Ein Modell in PureBasic rechnet bei zufälligen Eingaben mit, in welcher Reihenfolge die Seiten stehen und welche
; Ereignisse kommen. Alles andere an Reitern prüft TabTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

Structure Page
  handle.i
  name$
  closable.l
  usable.l
  inside.i ; Button darauf
EndStructure

Global tabs, ThreadResult, NewList Page.Page(), Closes, Moves, Others, LastPage, LastWindow, Close, Move, Other, SeenPage
Global Dim p(9)

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

; Anfangsbuchstaben der Seiten von links nach rechts, die sichtbare groß
Procedure.s Order(object = 0)
  Protected i, text$, one$
  If object = 0 : object = tabs : EndIf
  For i = 0 To AUI::TabsCount(object) - 1
    one$ = Left(AUI::ControlGetText(AUI::TabsGetPage(object, i)), 1)
    If i = AUI::ControlGetValue(object) : text$ + UCase(one$) : Else : text$ + LCase(one$) : EndIf
  Next
  ProcedureReturn text$
EndProcedure

Procedure ForeignThread(page)
  ThreadResult = AUI::TabsCount(tabs) + AUI::TabsGetPage(tabs, 0) + AUI::TabsGetIndex(page) + 1 + AUI::TabsMove(page, 0) + AUI::TabsSetClosable(tabs, 1) + AUI::TabsSetMovable(tabs, 1)
EndProcedure

; Mitte eines Reiters oder seines Kreuzes
Procedure MiddleX(page, what = 0)
  Protected box.RECT : AUI::TestBox(AUI::TestTab(page, what), @box) : ProcedureReturn (box\left + box\right) / 2
EndProcedure
Procedure MiddleY(page, what = 0)
  Protected box.RECT : AUI::TestBox(AUI::TestTab(page, what), @box) : ProcedureReturn (box\top + box\bottom) / 2
EndProcedure
Procedure Wide(page, what = 0)
  Protected box.RECT : AUI::TestBox(AUI::TestTab(page, what), @box) : ProcedureReturn box\right - box\left
EndProcedure

Procedure Middle(message, page, what = 0)
  Mouse(view, message, MiddleX(page, what), MiddleY(page, what))
EndProcedure

; Hier fasst die Maus einen Reiter an, neben seinem Kreuz
Procedure Grab(page)
  Protected box.RECT : AUI::TestBox(AUI::TestTab(page, 0), @box) : ProcedureReturn box\left + 8
EndProcedure

; Arbeitet die Nachrichten ab und zählt die Ereignisse nach ihrer Art
Procedure Gather()
  Protected event, idle, message.MSG
  While idle < 3
    event = WindowEvent()
    If event = AUI::#Event
      Select EventType()
        Case AUI::#Event_Close : Close + 1 : SeenPage = EventData()
        Case AUI::#Event_Move : Move + 1 : SeenPage = EventData()
        Default : Other + 1
      EndSelect
      LastWindow = EventWindow()
    EndIf
    If event Or PeekMessage_(@message, 0, 0, 0, #PM_NOREMOVE) : idle = 0 : Else : idle + 1 : EndIf
  Wend
EndProcedure

; Die Ereignisse seit dem letzten Mal
Procedure Collect()
  Gather() : Closes = Close : Moves = Move : Others = Other : LastPage = SeenPage : Close = 0 : Move = 0 : Other = 0 : SeenPage = 0
EndProcedure

; Wie Key(), merkt sich aber die Ereignisse
Procedure Press(key, shift = #False, control = #False)
  Protected Dim state.a(255), Dim old.a(255)
  GetKeyboardState_(@old(0)) : CopyArray(old(), state()) : state(#VK_SHIFT) = shift * $80 : state(#VK_CONTROL) = control * $80 : state(key) = $80
  SetKeyboardState_(@state(0)) : PostMessage_(GetFocus_(), #WM_KEYDOWN, key, 1) : Gather() : SetKeyboardState_(@old(0))
EndProcedure

Procedure CheckAsked(closed, moved, page, name$)
  Collect()
  Check(Bool(Closes = closed And Moves = moved And (closed + moved = 0 Or (LastPage = page And LastWindow = 0))), name$, ": " + Str(Closes) + "-mal schließen, " + Str(Moves) + "-mal verschoben, Seite " + Str(LastPage) + " statt " + Str(page))
EndProcedure

; Vier Seiten a, b, c und d, je mit einem Button; b ist breiter
Procedure Four()
  Protected i
  tabs = AUI::TabsCreate(view, 100, 100, 400, 200)
  For i = 0 To 3
    p(i) = AUI::TabsAdd(tabs, StringField("alpha,beta mit viel mehr Text,c,delta", i + 1, ",")) : AUI::ButtonCreate(p(i), 10, 10, 80, 30, Str(i))
  Next
  AUI::ControlSetValue(tabs, 0) : Shot() : Collect()
EndProcedure

Procedure NoLeave(code, wparam, *message.MSG)
  If code >= 0 And *message\message = #WM_MOUSELEAVE : *message\message = #WM_NULL : EndIf
  ProcedureReturn CallNextHookEx_(0, code, wparam, *message)
EndProcedure

Define i, j, k, n, x, y, ok, before, wide0, wide1, thread, inner, deep, victim, field, combo, detail$, order$, expected$, wantCloses, wantMoves, drag, error, box.RECT
Define ctrl = #True, shift = #True

; --- Fehler ---

SetWindowsHookEx_(#WH_GETMESSAGE, @NoLeave(), 0, GetCurrentThreadId_())
OpenTestWindow(0, #W, #H)
CheckQuad(AUI::TabsCount(0) + AUI::TabsGetPage(0, 0) + AUI::TabsMove(0, 0) + AUI::TabsSetClosable(0, 1) + AUI::TabsSetMovable(0, 1), 0, "ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init")
CheckQuad(AUI::TabsGetIndex(0), -1, "Nummer ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Nummer ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
i = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(i), Green(i), Red(i))
CheckQuad(AUI::TabsCount(4711), 0, "Zahl: kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "Zahl: kein Handle")
CheckQuad(AUI::TabsGetPage(4711, 0), 0, "Seite: kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "Seite: kein Handle")
CheckQuad(AUI::TabsGetIndex(4711), -1, "Nummer: kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "Nummer: kein Handle")
CheckQuad(AUI::TabsMove(4711, 0), 0, "Verschieben: kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "Verschieben: kein Handle")
CheckQuad(AUI::TabsSetClosable(4711, 1), 0, "Schließen: kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "Schließen: kein Handle")
CheckQuad(AUI::TabsSetMovable(4711, 1), 0, "Ziehen: kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "Ziehen: kein Handle")
tabs = AUI::TabsCreate(view, 100, 100, 400, 200) : CheckQuad(AUI::TabsCount(tabs), 0, "keine Seite") : CheckError(0, "keine Seite")
CheckQuad(AUI::TabsGetPage(tabs, 0), 0, "keine Seite 0") : CheckError(AUI::#ErrorCode_InvalidIndex, "keine Seite 0") : AUI::ObjectFree(tabs)
Four() : field = AUI::ButtonCreate(view, 0, 0, 10, 10, "")
CheckQuad(AUI::TabsCount(p(0)) + AUI::TabsGetPage(p(0), 0) + AUI::TabsMove(tabs, 0) + AUI::TabsMove(field, 0) + AUI::TabsSetClosable(field, 1) + AUI::TabsSetMovable(p(0), 1), 0, "falsches Control") : CheckError(AUI::#ErrorCode_WrongType, "falsches Control")
CheckQuad(AUI::TabsGetIndex(tabs), -1, "Nummer der Reiter") : CheckError(AUI::#ErrorCode_WrongType, "Nummer der Reiter") : AUI::TabsSetClosable(field, 1) : CheckError(AUI::#ErrorCode_WrongType, "Button schließen")
AUI::TabsSetClosable(view, 1) : CheckError(AUI::#ErrorCode_WrongType, "View schließen") : AUI::ObjectFree(field)
thread = CreateThread(@ForeignThread(), p(0)) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "nicht aus einem anderen Thread")

; --- Reihenfolge ---

CheckQuad(AUI::TabsCount(tabs), 4, "vier Seiten") : ok = #True
For i = 0 To 3 : If AUI::TabsGetPage(tabs, i) <> p(i) Or AUI::TabsGetIndex(p(i)) <> i : ok = #False : EndIf : Next : Check(ok, "Seite und Nummer passen zusammen")
CheckQuad(AUI::TabsGetPage(tabs, 4), 0, "eine zu viel") : CheckError(AUI::#ErrorCode_InvalidIndex, "eine zu viel") : CheckQuad(AUI::TabsGetPage(tabs, -1), 0, "eine zu wenig") : CheckError(AUI::#ErrorCode_InvalidIndex, "eine zu wenig")
CheckQuad(AUI::TabsMove(p(0), 2), 1, "nach rechts") : CheckText(Order(), "bcAd", "nach rechts, die sichtbare bleibt")
AUI::TabsMove(p(0), 0) : CheckText(Order(), "Abcd", "ganz nach links") : AUI::TabsMove(p(0), 99) : CheckText(Order(), "bcdA", "zu weit: ans Ende") : AUI::TabsMove(p(3), -5) : CheckText(Order(), "dbcA", "negativ: an den Anfang")
CheckQuad(AUI::TabsMove(p(3), 0), 1, "wo sie schon steht") : CheckText(Order(), "dbcA", "ändert das nichts") : CheckError(0, "wo sie schon steht")
CheckAsked(0, 0, 0, "das Programm verschiebt ohne Ereignis") : CheckQuad(Others, 0, "auch sonst kommt keines")
Check(Bool(MiddleX(p(3)) < MiddleX(p(1)) And MiddleX(p(1)) < MiddleX(p(2)) And MiddleX(p(2)) < MiddleX(p(0))), "so stehen auch die Reiter")
ok = #True : RandomSeed(5)
For i = 1 To 300
  order$ = LCase(Order()) : k = Random(3) : n = Random(3) : expected$ = RemoveString(order$, Chr('a' + k)) : expected$ = Left(expected$, n) + Chr('a' + k) + Mid(expected$, n + 1)
  AUI::TabsMove(p(k), n) : If LCase(Order()) <> expected$ Or AUI::TabsGetIndex(p(k)) <> n Or AUI::TestBox(p(0), @box) & 1 = 0 : ok = #False : detail$ = ": " + Order() + " statt " + expected$ : Break : EndIf
Next : Check(ok, "300-mal verschoben", detail$) : AUI::ObjectFree(tabs)

; --- Schließen ---

Four() : wide0 = Wide(p(0)) : CheckQuad(AUI::TestTab(p(0), 1), 0, "am Anfang kein Kreuz")
Middle(#WM_MBUTTONDOWN, p(0)) : Middle(#WM_MBUTTONUP, p(0)) : AUI::ControlFocus(tabs) : Press(#VK_DELETE) : Press(#VK_F4, 0, ctrl) : CheckAsked(0, 0, 0, "Schließen ist nicht erlaubt")
CheckQuad(AUI::TabsSetClosable(p(1), 7), 1, "eine Seite") : Check(Bool(AUI::TestTab(p(1), 1) And AUI::TestTab(p(0), 1) = 0), "nur sie hat ein Kreuz") : AUI::TabsSetClosable(p(1), 0) : CheckQuad(AUI::TestTab(p(1), 1), 0, "wieder ohne")
CheckQuad(Wide(p(0)), wide0, "Breite ohne Kreuz") : CheckQuad(AUI::TabsSetClosable(tabs, 1), 1, "alle") : CheckQuad(AUI::TabsSetClosable(tabs, 1), 1, "noch einmal") : ok = #True
For i = 0 To 3 : If AUI::TestTab(p(i), 1) = 0 : ok = #False : EndIf : Next : Check(ok, "alle haben ein Kreuz") : CheckQuad(Wide(p(0)), wide0 + 14, "dafür sind sie breiter")
i = AUI::TabsAdd(tabs, "neu") : Check(AUI::TestTab(i, 1), "auch eine neue Seite") : AUI::TestBox(AUI::TestTab(p(3), 1), @box) : Check(Bool(box\right < MiddleX(i) - Wide(i) / 2), "das Kreuz davor gehört zum alten Reiter") : CheckText(Order(), "Abcdn", "und die Reihenfolge stimmt") : AUI::ObjectFree(i)
AUI::TestBox(AUI::TestTab(p(0), 0), @box) : x = box\right : AUI::TestBox(AUI::TestTab(p(0), 1), @box) : Check(Bool(box\right = x - 7 And box\right - box\left = 18 And box\bottom - box\top = 18), "Platz des Kreuzes", Edges(@box))
ShotAway() : Ink(box\left, box\top, box\right, box\bottom, Ground, @box) : Check(Bool(box\right - box\left >= 7 And box\right - box\left <= 11 And Abs(box\left + box\right - 2 * MiddleX(p(0), 1)) <= 2 And Abs(box\top + box\bottom - 2 * MiddleY(p(0), 1)) <= 2), "das Kreuz sitzt mittig", Edges(@box))
x = MiddleX(p(1), 1) : y = MiddleY(p(1), 1) : Mouse(view, #WM_MOUSEMOVE, x, y) : Shot() : CheckPixel(x - 7, y, #FillPressed, "Maus auf dem Kreuz") : AUI::TestBox(AUI::TestTab(p(1), 0), @box) : CheckPixel(box\left + 6, box\top + 4, #FillHover, "sie steht auch über dem Reiter")
Mouse(view, #WM_MOUSEMOVE, box\left + 20, y) : Shot() : CheckPixel(x - 7, y, #FillHover, "daneben nur noch auf dem Reiter") : ShotAway() : CheckPixel(box\left + 6, box\top + 4, #Ground, "und wieder weg")
Mouse(view, #WM_LBUTTONDOWN, x, y) : Mouse(view, #WM_MOUSEMOVE, x, y) : Shot() : CheckPixel(x - 7, y, #AccentPressed, "gedrückt") : CheckAsked(0, 0, 0, "Drücken schließt noch nicht") : CheckText(Order(), "Abcd", "und wählt nicht") : Mouse(view, #WM_LBUTTONUP, x, y) : CheckAsked(1, 0, p(1), "Klick auf das Kreuz") : CheckQuad(Others, 0, "sonst nichts")
CheckText(Order(), "Abcd", "die Seite bleibt, bis das Programm sie freigibt") : CheckQuad(AUI::TestFocus(view), AUI::TestTab(p(0), 0), "und der Fokus auch")
Mouse(view, #WM_LBUTTONDOWN, x, y) : Mouse(view, #WM_MOUSEMOVE, 5, 5) : Mouse(view, #WM_LBUTTONUP, 5, 5) : CheckAsked(0, 0, 0, "neben dem Kreuz losgelassen")
Middle(#WM_MBUTTONDOWN, p(2)) : CheckAsked(0, 0, 0, "mittlere Taste gedrückt") : Middle(#WM_MBUTTONUP, p(2)) : CheckAsked(1, 0, p(2), "und losgelassen") : Middle(#WM_MBUTTONDOWN, p(2), 1) : Middle(#WM_MBUTTONUP, p(2)) : CheckAsked(1, 0, p(2), "auf dem Kreuz begonnen")
Middle(#WM_MBUTTONDOWN, p(2)) : Middle(#WM_MBUTTONUP, p(1)) : CheckAsked(0, 0, 0, "auf einem anderen losgelassen") : Middle(#WM_MBUTTONUP, p(2)) : CheckAsked(0, 0, 0, "ohne Drücken") : Middle(#WM_MBUTTONDOWN, p(2)) : Mouse(view, #WM_MBUTTONUP, 5, 5) : Middle(#WM_MBUTTONUP, p(2)) : CheckAsked(0, 0, 0, "daneben losgelassen")
Middle(#WM_MBUTTONDOWN, p(2)) : AUI::ObjectFree(p(2)) : Mouse(view, #WM_MBUTTONUP, MiddleX(p(3)), 110) : CheckAsked(0, 0, 0, "inzwischen freigegeben") : p(2) = AUI::TabsAdd(tabs, "c") : AUI::TabsMove(p(2), 2)
AUI::ControlFocus(tabs) : Press(#VK_DELETE) : CheckAsked(1, 0, p(0), "Entf auf dem Reiter") : Send(#WM_KEYDOWN, #VK_DELETE, $40000001) : CheckAsked(0, 0, 0, "gehalten nur einmal") : Press(#VK_F4, 0, ctrl) : CheckAsked(1, 0, p(0), "Strg+F4")
Press(#VK_F4) : CheckAsked(0, 0, 0, "F4 allein") : field = AUI::TextFieldCreate(p(0), 10, 50, 100, 30, "Text") : AUI::ControlFocus(field) : Press(#VK_DELETE) : CheckAsked(0, 0, 0, "Entf gehört dem Textfeld") : CheckText(AUI::ControlGetText(field), "ext", "und löscht dort") : Press(#VK_F4, 0, ctrl) : CheckAsked(1, 0, p(0), "Strg+F4 aus dem Inhalt")
combo = AUI::ComboCreate(p(0), 10, 90, 100, 30) : AUI::ListAdd(combo, "x") : AUI::ControlFocus(combo) : Press(#VK_F4, 0, ctrl) : CheckAsked(1, 0, p(0), "auch aus einer ComboBox") : AUI::ObjectFree(combo)
AUI::ControlEnable(p(1), 0) : Check(Bool(AUI::TestBox(AUI::TestTab(p(1), 1), @box) & 2 = 0), "gesperrter Reiter: auch das Kreuz") : Click(MiddleX(p(1), 1), MiddleY(p(1), 1)) : Middle(#WM_MBUTTONDOWN, p(1)) : Middle(#WM_MBUTTONUP, p(1)) : CheckAsked(0, 0, 0, "gesperrt schließt nichts")
AUI::TabsSetClosable(p(1), 0) : AUI::TabsSetClosable(p(1), 1) : Check(Bool(AUI::TestBox(AUI::TestTab(p(1), 1), @box) & 2 = 0), "ein neues Kreuz auch") : AUI::ControlEnable(p(1), 1) : Check(Bool(AUI::TestBox(AUI::TestTab(p(1), 1), @box) & 2), "wieder frei") : Pump()
; innen und außen
inner = AUI::TabsCreate(p(0), 150, 10, 200, 120) : deep = AUI::TabsAdd(inner, "innen") : victim = AUI::ButtonCreate(deep, 5, 5, 50, 30, "x") : AUI::ControlFocus(victim)
Press(#VK_F4, 0, ctrl) : CheckAsked(1, 0, p(0), "innen geht es nicht, also außen") : AUI::TabsSetClosable(inner, 1) : Press(#VK_F4, 0, ctrl) : CheckAsked(1, 0, deep, "die innerste Seite zuerst")
AUI::ControlEnable(deep, 0) : Press(#VK_F4, 0, ctrl) : CheckAsked(1, 0, p(0), "innen gesperrt") : AUI::TabsSetClosable(tabs, 0) : Press(#VK_F4, 0, ctrl) : CheckAsked(0, 0, 0, "nirgends") : AUI::ObjectFree(inner) : AUI::TabsSetClosable(tabs, 1)
; Schließen, wie es ein Programm macht
AUI::ControlFocus(tabs) : Press(#VK_DELETE) : Collect() : AUI::ObjectFree(LastPage) : CheckText(Order(), "Bcd", "freigegeben: die nächste") : CheckQuad(AUI::TestFocus(view), AUI::TestTab(p(1), 0), "der Fokus geht mit") : AUI::ControlSetValue(tabs, 2) : AUI::ObjectFree(p(3)) : CheckText(Order(), "bC", "die letzte: die vorige")
x = MiddleX(p(1), 1) : y = MiddleY(p(1), 1) : Mouse(view, #WM_MOUSEMOVE, x, y) : AUI::ObjectFree(p(1)) : Shot() : Mouse(view, #WM_MOUSEMOVE, x, y) : CheckText(Order(), "C", "mit der Maus auf dem Kreuz") : Mouse(view, #WM_LBUTTONDOWN, MiddleX(p(2), 1), y) : AUI::ObjectFree(p(2)) : Mouse(view, #WM_LBUTTONUP, x, y) : CheckAsked(0, 0, 0, "gedrückt und freigegeben") : CheckQuad(AUI::TabsCount(tabs), 0, "keine mehr da")
AUI::ObjectFree(tabs)
; eng
Four() : AUI::TabsSetClosable(tabs, 1) : AUI::ControlResize(tabs, 100, 100, 140, 200) : ShotAway() : ok = #True
For i = 0 To 3 : If Bool(Wide(p(i), 1) > 0) <> Bool(Wide(p(i)) >= 46) : ok = #False : EndIf : detail$ + " " + Str(Wide(p(i))) + ":" + Str(Wide(p(i), 1)) : Next : Check(Bool(ok And Wide(p(2), 1) = 0), "zu schmal für das Kreuz", detail$)
AUI::ControlSetValue(tabs, 2) : AUI::ControlFocus(tabs) : Press(#VK_DELETE) : CheckAsked(1, 0, p(2), "Entf geht trotzdem") : AUI::ControlResize(tabs, 100, 100, 400, 200) : CheckQuad(Wide(p(2), 1), 18, "mit mehr Platz ist es wieder da") : AUI::ObjectFree(tabs)

; --- Ziehen ---

Four() : x = Grab(p(0)) : Mouse(view, #WM_LBUTTONDOWN, x, 115) : Mouse(view, #WM_MOUSEMOVE, 450, 115) : CheckText(Order(), "Abcd", "ohne Erlaubnis bleibt alles stehen") : Mouse(view, #WM_LBUTTONUP, 450, 115) : CheckAsked(0, 0, 0, "ohne Erlaubnis")
AUI::ControlFocus(tabs) : Press(#VK_RIGHT, shift, ctrl) : CheckText(Order(), "aBcd", "die Taste wählt dann nur") : Press(#VK_PRIOR, shift, ctrl) : CheckText(Order(), "Abcd", "Bild auf auch") : Collect()
CheckQuad(AUI::TabsSetMovable(tabs, 9), 1, "Verschieben erlauben") : AUI::TabsSetClosable(tabs, 1) : Shot()
x = Grab(p(0)) : Mouse(view, #WM_LBUTTONDOWN, x, 115) : Mouse(view, #WM_MOUSEMOVE, x + GetSystemMetrics_(68) - 1, 115) : Mouse(view, #WM_LBUTTONUP, x, 115) : CheckAsked(0, 0, 0, "ein Klick mit wackliger Hand") : CheckText(Order(), "Abcd", "verschiebt nichts")
Mouse(view, #WM_LBUTTONDOWN, x, 115) : k = MiddleX(p(1)) + 1 : Mouse(view, #WM_MOUSEMOVE, k - 2, 115) : CheckText(Order(), "Abcd", "vor der Mitte des Nachbarn") : Mouse(view, #WM_MOUSEMOVE, k, 115) : CheckText(Order(), "bAcd", "ab seiner Mitte") : ok = #True
For i = 1 To 5 : Mouse(view, #WM_MOUSEMOVE, k, 115) : If Order() <> "bAcd" : ok = #False : EndIf : Next : Check(ok, "er springt nicht hin und her") : CheckAsked(0, 0, 0, "unterwegs kommt kein Ereignis")
Mouse(view, #WM_MOUSEMOVE, 2000, -300) : CheckText(Order(), "bcdA", "weit hinaus: ans Ende") : Mouse(view, #WM_LBUTTONUP, 2000, -300) : CheckAsked(0, 1, p(0), "losgelassen") : CheckText(Order(), "bcdA", "dort bleibt er") : Mouse(view, #WM_MOUSEMOVE, 100, 115) : CheckText(Order(), "bcdA", "danach folgt er nicht mehr")
CheckQuad(AUI::TabsGetIndex(p(0)), 3, "seine neue Nummer") : CheckQuad(AUI::ControlGetValue(tabs), 3, "die sichtbare ist dieselbe Seite")
x = Grab(p(2)) : Mouse(view, #WM_LBUTTONDOWN, x, 115) : Collect() : CheckQuad(Others, 1, "Drücken wählt wie immer") : Mouse(view, #WM_MOUSEMOVE, -2000, 115) : CheckText(Order(), "Cbda", "weit nach links") : Mouse(view, #WM_MOUSEMOVE, 2000, 115) : CheckText(Order(), "bdaC", "und zurück über alle") : Mouse(view, #WM_MOUSEMOVE, MiddleX(p(1)) + 1, 115) : Mouse(view, #WM_MOUSEMOVE, MiddleX(p(1)) + Wide(p(1)) / 2 + 5, 115) : CheckText(Order(), "bCda", "wieder am alten Platz") : Mouse(view, #WM_LBUTTONUP, x, 115) : CheckAsked(0, 0, 0, "dann kommt kein Ereignis")
; Abbruch
x = Grab(p(1)) : Mouse(view, #WM_LBUTTONDOWN, x, 115) : Mouse(view, #WM_MOUSEMOVE, 2000, 115) : CheckText(Order(), "cdaB", "gezogen") : Send(#WM_KEYDOWN, #VK_ESCAPE) : CheckText(Order(), "Bcda", "Escape setzt ihn zurück") : Mouse(view, #WM_MOUSEMOVE, 2000, 115) : CheckText(Order(), "Bcda", "und beendet das Ziehen") : Mouse(view, #WM_LBUTTONUP, 2000, 115) : CheckAsked(0, 0, 0, "Escape")
Mouse(view, #WM_LBUTTONDOWN, x, 115) : Mouse(view, #WM_MOUSEMOVE, 2000, 115) : ReleaseCapture_() : CheckText(Order(), "Bcda", "die Maus verloren") : Mouse(view, #WM_LBUTTONUP, 2000, 115) : CheckAsked(0, 0, 0, "die Maus verloren")
Mouse(view, #WM_LBUTTONDOWN, x, 115) : Mouse(view, #WM_MOUSEMOVE, 2000, 115) : AUI::ControlEnable(p(1), 0) : CheckText(Order(), "Bcda", "gesperrt, während er gezogen wird") : AUI::ControlEnable(p(1), 1) : Mouse(view, #WM_LBUTTONUP, 2000, 115) : CheckAsked(0, 0, 0, "gesperrt")
Mouse(view, #WM_LBUTTONDOWN, x, 115) : Mouse(view, #WM_MOUSEMOVE, 2000, 115) : AUI::TabsSetMovable(tabs, 0) : Mouse(view, #WM_MOUSEMOVE, -2000, 115) : CheckText(Order(), "cdaB", "verboten, während er gezogen wird") : AUI::TabsSetMovable(tabs, 1) : Mouse(view, #WM_LBUTTONUP, 0, 115) : CheckAsked(0, 1, p(1), "verboten")
Mouse(view, #WM_LBUTTONDOWN, Grab(p(2)), 115) : Mouse(view, #WM_MOUSEMOVE, 2000, 115) : AUI::TabsMove(p(2), 0) : CheckText(Order(), "Cdab", "das Programm verschiebt ihn dabei") : Mouse(view, #WM_LBUTTONUP, 0, 115) : CheckAsked(0, 0, 0, "zurück am Anfang")
; Freigaben mitten darin
Mouse(view, #WM_LBUTTONDOWN, Grab(p(2)), 115) : Mouse(view, #WM_MOUSEMOVE, 2000, 115) : AUI::ObjectFree(p(0)) : AUI::ObjectFree(p(1)) : CheckText(Order(), "dC", "andere verschwinden") : ReleaseCapture_() : CheckText(Order(), "Cd", "der Abbruch passt noch")
Mouse(view, #WM_LBUTTONDOWN, Grab(p(2)), 115) : Mouse(view, #WM_MOUSEMOVE, 2000, 115) : AUI::ObjectFree(p(2)) : CheckText(Order(), "D", "der gezogene verschwindet") : Mouse(view, #WM_MOUSEMOVE, 0, 115) : Mouse(view, #WM_LBUTTONUP, 0, 115) : CheckAsked(0, 0, 0, "der gezogene verschwindet") : AUI::ObjectFree(tabs)
Four() : AUI::TabsSetMovable(tabs, 1) : Mouse(view, #WM_LBUTTONDOWN, Grab(p(0)), 115) : Mouse(view, #WM_MOUSEMOVE, 2000, 115) : AUI::ObjectFree(tabs) : Mouse(view, #WM_MOUSEMOVE, 0, 115) : Mouse(view, #WM_LBUTTONUP, 0, 115) : CheckAsked(0, 0, 0, "alle verschwinden")
Four() : AUI::TabsSetMovable(tabs, 1) : AUI::TabsSetClosable(tabs, 1) : Mouse(view, #WM_LBUTTONDOWN, Grab(p(0)), 115) : Mouse(view, #WM_MOUSEMOVE, 2000, 115) : AUI::ObjectFree(view) : Collect() : CheckQuad(AUI::TabsCount(tabs), 0, "die View verschwindet")
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)

; --- Tasten ---

Four() : AUI::TabsSetMovable(tabs, 1) : AUI::ControlFocus(tabs) : Press(#VK_RIGHT, shift, ctrl) : CheckText(Order(), "bAcd", "Strg+Umschalt+rechts") : CheckAsked(0, 1, p(0), "Strg+Umschalt+rechts") : CheckQuad(AUI::TestFocus(view), AUI::TestTab(p(0), 0), "der Fokus bleibt") : CheckQuad(Others, 0, "gewählt wird nichts")
Press(#VK_LEFT, shift, ctrl) : CheckText(Order(), "Abcd", "links") : Collect() : Press(#VK_LEFT, shift, ctrl) : CheckText(Order(), "Abcd", "am Rand ist Schluss") : CheckAsked(0, 0, 0, "am Rand")
AUI::ControlFocus(AUI::ButtonCreate(p(0), 10, 50, 50, 30, "x")) : Press(#VK_NEXT, shift, ctrl) : CheckText(Order(), "bAcd", "Strg+Umschalt+Bild ab im Inhalt") : CheckAsked(0, 1, p(0), "Bild ab") : Press(#VK_PRIOR, shift, ctrl) : CheckText(Order(), "Abcd", "Bild auf") : Press(#VK_PRIOR, shift, ctrl) : CheckText(Order(), "Abcd", "am Rand")
Press(#VK_RIGHT, shift, ctrl) : CheckText(Order(), "Abcd", "die Pfeile nur auf dem Reiter") : Press(#VK_NEXT, 0, ctrl) : CheckText(Order(), "aBcd", "ohne Umschalt wechselt die Seite") : Collect() : Press(#VK_RIGHT, shift) : CheckText(Order(), "abCd", "ohne Strg auch") : Collect()
AUI::ControlEnable(p(2), 0) : CheckText(Order(), "abCd", "sichtbar, aber gesperrt") : i = AUI::ButtonCreate(p(2), 10, 50, 50, 30, "x") : AUI::ControlFocus(i) : Press(#VK_NEXT, shift, ctrl) : CheckText(Order(), "abCd", "gesperrt bleibt er stehen") : CheckAsked(0, 0, 0, "gesperrt") : AUI::ObjectFree(tabs)

; --- Zufall gegen ein Modell ---

RandomSeed(2312) : ok = #True : detail$ = ""
For j = 1 To 30
  ClearList(Page()) : tabs = AUI::TabsCreate(view, 100, 100, 400, 200) : AUI::TabsSetMovable(tabs, 1) : AUI::TabsSetClosable(tabs, j & 1) : n = 0 : wantCloses = 0 : wantMoves = 0 : drag = 0
  For i = 1 To 40
    k = Random(9)
    If ListSize(Page()) < 2 Or (k = 0 And ListSize(Page()) < 7)
      LastElement(Page()) : AddElement(Page()) : Page()\name$ = Chr('a' + n) : n + 1 : Page()\handle = AUI::TabsAdd(tabs, Page()\name$ + Space(Random(9)) + "x") : Page()\closable = j & 1 : Page()\usable = #True
    Else
      x = Random(ListSize(Page()) - 1) : SelectElement(Page(), x) : victim = Page()\handle
      Select k
        Case 1 : If drag = 0 : AUI::ObjectFree(victim) : DeleteElement(Page()) : EndIf
        Case 2 : Page()\closable = 1 - Page()\closable : AUI::TabsSetClosable(victim, Page()\closable)
        Case 3 : y = Random(ListSize(Page()) - 1) : AUI::TabsMove(victim, y) : MoveElement(Page(), #PB_List_Last) : If y < ListSize(Page()) - 1 : field = @Page() : SelectElement(Page(), y) : If @Page() <> field : inner = @Page() : ChangeCurrentElement(Page(), field) : MoveElement(Page(), #PB_List_Before, inner) : EndIf : EndIf
        Case 4 : If Page()\closable And Wide(victim, 1) : Click(MiddleX(victim, 1), 115) : wantCloses + 1 : EndIf
        Case 5 : If Wide(victim) > 4 : Middle(#WM_MBUTTONDOWN, victim) : Middle(#WM_MBUTTONUP, victim) : wantCloses + Page()\closable : EndIf
        Case 6, 7, 8 ; ganz nach links oder rechts ziehen
          If Wide(victim) > 8
            AUI::TestBox(AUI::TestTab(victim, 0), @box) : Mouse(view, #WM_LBUTTONDOWN, box\left + 2, 115) : y = Random(1) * 4000 - 2000 : Mouse(view, #WM_MOUSEMOVE, y, 115)
            If k = 8 : ReleaseCapture_() : Else : Mouse(view, #WM_LBUTTONUP, y, 115)
              If y < 0 And x > 0 : wantMoves + 1 : MoveElement(Page(), #PB_List_First) : ElseIf y > 0 And x < ListSize(Page()) - 1 : wantMoves + 1 : MoveElement(Page(), #PB_List_Last) : EndIf
            EndIf
          EndIf
        Case 9 : Gather() : Shot()
      EndSelect
    EndIf
    expected$ = "" : ForEach Page() : expected$ + Page()\name$ : If AUI::TabsGetPage(tabs, ListIndex(Page())) <> Page()\handle Or Bool(AUI::TestTab(Page()\handle, 1)) <> Page()\closable : ok = #False : EndIf : Next
    If LCase(Order()) <> expected$ : ok = #False : EndIf
    If ok = #False : detail$ = ": " + Order() + " statt " + expected$ + " in Runde " + Str(j) + ", Schritt " + Str(i) + ", Art " + Str(k) : Break 2 : EndIf
  Next
  Collect() : If Closes <> wantCloses Or Moves <> wantMoves : ok = #False : detail$ = ": " + Str(Closes) + " und " + Str(Moves) + " Ereignisse statt " + Str(wantCloses) + " und " + Str(wantMoves) + " in Runde " + Str(j) : Break : EndIf
  AUI::ObjectFree(tabs)
Next : Check(ok, "1200 zufällige Schritte gleich Modell", detail$)

; --- Speichermangel und Lebensdauer ---

tabs = AUI::TabsCreate(view, 0, 0, 300, 200) : AUI::TabsAdd(tabs, "eins") : AUI::TabsAdd(tabs, "zwei") : Shot()
For k = 0 To 2
  i = 0 : ok = #True
  Repeat
    i + 1 : before = AUI::TestCounter(0) : AUI::TestFailAlloc(i)
    Select k
      Case 0 : n = AUI::TabsSetClosable(AUI::TabsGetPage(tabs, 0), 1)
      Case 1 : n = AUI::TabsSetClosable(tabs, 1)
      Case 2 : n = AUI::TabsAdd(tabs, "drei")
    EndSelect
    error = AUI::LastError() : AUI::TestFailAlloc(0) : If (n And error) Or (n = 0 And (error <> 6 Or (k <> 1 And AUI::TestCounter(0) <> before))) : ok = #False : EndIf
  Until n Or i > 30
  Check(Bool(ok And n And i > 1), "Speichermangel bei " + StringField("einer Seite,allen,TabsAdd", k + 1, ","), " (" + Str(i) + ")")
Next : CheckText(Order(), "Ezd", "die Reiter bleiben dabei heil")
before = AUI::TestCounter(0) : For i = 1 To 300 : AUI::TabsSetClosable(tabs, i & 1) : AUI::TabsSetMovable(tabs, i & 1) : n = AUI::TabsAdd(tabs, "x") : AUI::TabsMove(n, i & 3) : AUI::ObjectFree(n) : Next : AUI::TabsSetClosable(tabs, 1) : Shot() : i = AUI::TestCounter(0) : AUI::TabsSetClosable(tabs, 0) : AUI::TabsSetClosable(tabs, 1) : Shot() : CheckQuad(AUI::TestCounter(0), i, "Kreuze kommen und gehen ohne Rest")
AUI::TestSetDpi(view, 144) : Shot() : AUI::TestBox(AUI::TestTab(AUI::TabsGetPage(tabs, 0), 1), @box) : CheckQuad(box\right - box\left, 27, "150 %") : Click(MiddleX(AUI::TabsGetPage(tabs, 1), 1), MiddleY(AUI::TabsGetPage(tabs, 1), 1)) : CheckAsked(1, 0, AUI::TabsGetPage(tabs, 1), "auch dort trifft der Klick")
Mouse(view, #WM_LBUTTONDOWN, Grab(AUI::TabsGetPage(tabs, 0)), 20) : Mouse(view, #WM_MOUSEMOVE, 2000, 20)
CheckQuad(AUI::Shutdown(), 0, "Shutdown beim Ziehen: kein Leck")
For i = 1 To 6 : detail$ = StringField("TabsCount,TabsGetPage,TabsGetIndex,TabsMove,TabsSetClosable,TabsSetMovable", i, ",") : CheckMask(detail$, 0, detail$ + " hält die ABI ein") : Next
TestEnd()
