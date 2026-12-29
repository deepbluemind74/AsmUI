; TabTests.pb - prüft Reiter und Gruppenrahmen: Seiten, Maus, Tasten, Fokus, Zeichnen
;
; Ein Modell in PureBasic rechnet bei zufälligen Eingaben mit, welche Seite zu sehen ist und wo der Fokus
; steht. Hilfen stehen in Window.pbi und Control.pbi.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#Strip = 36 ; Höhe der Reiter
#Most = 8   ; Seiten im Modell

Structure Page
  handle.i
  head.i     ; Handle des Reiters, nach außen gibt es das nicht
  usable.l
  first.i    ; Handles der beiden Controls darauf
  second.i
EndStructure

Global tabs, ThreadResult, HeadWidth, Shown, Front, Rear, NewList Page.Page(), NewList Stop.i()

Procedure.s Show(handle)
  ProcedureReturn Str(handle & $FFFFFFFF)
EndProcedure

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

; Handle des Reiters einer Seite, die gerade zu sehen ist
Procedure Head()
  Protected focus = AUI::TestFocus(view), result
  AUI::ControlFocus(tabs) : result = AUI::TestFocus(view)
  If focus : AUI::ControlFocus(focus) : EndIf
  ProcedureReturn result
EndProcedure

; Linke und rechte Kante des Strichs unter dem gewählten Reiter
Procedure Underline(*box.RECT, y = 100 + #Strip - 2)
  Protected x
  *box\left = 0 : *box\right = 0
  For x = 0 To #Wide - 1
    If Pixel(x, y) = #Accent : *box\right = x + 1 : If *box\left = 0 : *box\left = x : EndIf : EndIf
  Next
EndProcedure

Procedure ForeignThread(page)
  ThreadResult = AUI::TabsCreate(view, 0, 0, 1, 1) + AUI::TabsAdd(tabs, "x") + AUI::GroupCreate(view, 0, 0, 1, 1, "x")
EndProcedure

; --- Modell ---

Procedure Append(text$)
  Protected keep = AUI::ControlGetValue(tabs), focus = AUI::TestFocus(view)
  LastElement(Page()) : AddElement(Page())
  Page()\handle = AUI::TabsAdd(tabs, text$) : Page()\usable = #True
  Page()\first = AUI::ButtonCreate(Page()\handle, 0, 0, 100, 30, "1") : Page()\second = AUI::CheckboxCreate(Page()\handle, 0, 40, 100, 30, "2")
  AUI::ControlSetValue(tabs, ListSize(Page()) - 1) : AUI::ControlFocus(tabs) : Page()\head = AUI::TestFocus(view)
  If keep >= 0 : AUI::ControlSetValue(tabs, keep) : EndIf
  If focus : AUI::ControlFocus(focus) : EndIf
EndProcedure

; Alle Controls, bei denen Tab halten kann, in ihrer Reihenfolge. Innerhalb der Reiter hält er nur bei einem
Procedure Stops(focus, back)
  Protected chosen, inside, handle
  ClearList(Stop()) : AddElement(Stop()) : Stop() = Front
  ForEach Page()
    If Page()\head = focus : inside = #True : EndIf
    If ListIndex(Page()) = Shown And Page()\usable : chosen = Page()\head : EndIf
  Next
  If inside : chosen = focus : EndIf
  If chosen = 0 ; die sichtbare Seite ist gesperrt: vorwärts der erste, rückwärts der letzte
    ForEach Page()
      If Page()\usable And (chosen = 0 Or back) : chosen = Page()\head : EndIf
    Next
  EndIf
  If chosen : AddElement(Stop()) : Stop() = chosen : EndIf
  If SelectElement(Page(), Shown)
    AddElement(Stop()) : Stop() = Page()\first : AddElement(Stop()) : Stop() = Page()\second
  EndIf
  AddElement(Stop()) : Stop() = Rear
EndProcedure

Procedure NextStop(focus, back)
  Stops(focus, back)
  ForEach Stop() : If Stop() = focus : Break : EndIf : Next
  If back
    If PreviousElement(Stop()) = 0 : LastElement(Stop()) : EndIf
  Else
    If NextElement(Stop()) = 0 : FirstElement(Stop()) : EndIf
  EndIf
  ProcedureReturn Stop()
EndProcedure

; Der nächste bedienbare Reiter ab einer Stelle, am Ende geht es vorn weiter
Procedure Around(index, direction)
  Protected i = index
  Repeat
    i = (i + direction + ListSize(Page())) % ListSize(Page()) : SelectElement(Page(), i)
  Until Page()\usable Or i = index
  ProcedureReturn i
EndProcedure

Define a, b, c, d, i, j, k, n, ok, before, error, focus, events, detail$, thread, second, value, group, inner, state
Define box.RECT, other.RECT

; --- Fehler ---

OpenTestWindow(0, #W, #H)
CheckQuad(AUI::TabsCreate(0, 0, 0, 1, 1), 0, "Anlegen ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Anlegen ohne Init")
CheckQuad(AUI::TabsAdd(0, "x"), 0, "TabsAdd ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "TabsAdd ohne Init")
CheckQuad(AUI::GroupCreate(0, 0, 0, 1, 1, ""), 0, "Rahmen ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Rahmen ohne Init")
AUI::Init()
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
value = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(value), Green(value), Red(value))
CheckQuad(AUI::TabsCreate(4711, 0, 0, 1, 1), 0, "View, die es nicht gibt") : CheckError(AUI::#ErrorCode_InvalidHandle, "View, die es nicht gibt")
CheckQuad(AUI::GroupCreate(4711, 0, 0, 1, 1, "x"), 0, "Rahmen auch") : CheckError(AUI::#ErrorCode_InvalidHandle, "Rahmen auch")
CheckQuad(AUI::TabsAdd(4711, "x"), 0, "Reiter, die es nicht gibt") : CheckError(AUI::#ErrorCode_InvalidHandle, "Reiter, die es nicht gibt")
CheckQuad(AUI::TabsAdd(view, "x"), 0, "TabsAdd mit einer View") : CheckError(AUI::#ErrorCode_WrongType, "TabsAdd mit einer View")
tabs = AUI::TabsCreate(view, 100, 100, 400, 200) : Check(tabs, "TabsCreate")
CheckQuad(AUI::ControlGetValue(tabs), -1, "ohne Seiten") : CheckError(AUI::#ErrorCode_None, "ohne Seiten")
CheckQuad(AUI::ControlSetValue(tabs, 3), 1, "Wert ohne Seiten") : CheckQuad(AUI::ControlGetValue(tabs), -1, "bleibt")
CheckQuad(AUI::ControlFocus(tabs), 0, "Fokus ohne Seiten") : CheckError(AUI::#ErrorCode_NotFocusable, "Fokus ohne Seiten")
Shot()
CheckQuad(AUI::ButtonCreate(tabs, 0, 0, 1, 1, ""), 0, "Control neben den Seiten") : CheckError(AUI::#ErrorCode_WrongType, "Control neben den Seiten")
CheckQuad(AUI::ControlSetText(tabs, "x"), 0, "Reiter ohne eigenen Text") : CheckError(AUI::#ErrorCode_WrongType, "Reiter ohne eigenen Text")
CheckQuad(AUI::ControlSetRange(tabs, 0, 5), 0, "kein Bereich") : CheckError(AUI::#ErrorCode_WrongType, "kein Bereich")
CheckQuad(AUI::ControlEnable(tabs, 0), 0, "alle zugleich sperren geht nicht") : CheckError(AUI::#ErrorCode_WrongType, "alle zugleich sperren geht nicht")
a = AUI::TabsAdd(tabs, "Eins") : Check(a, "TabsAdd") : CheckQuad(AUI::ControlGetValue(tabs), 0, "die erste Seite ist gleich zu sehen")
CheckQuad(AUI::TabsAdd(a, "x"), 0, "TabsAdd mit einer Seite") : CheckError(AUI::#ErrorCode_WrongType, "TabsAdd mit einer Seite")
CheckQuad(AUI::ControlResize(a, 0, 0, 5, 5), 0, "Größe einer Seite") : CheckError(AUI::#ErrorCode_WrongType, "Größe einer Seite")
CheckQuad(AUI::ControlShow(a, 0), 0, "eine Seite verstecken") : CheckError(AUI::#ErrorCode_WrongType, "eine Seite verstecken")
CheckQuad(AUI::ControlSetRange(a, 0, 5), 0, "Bereich einer Seite") : CheckError(AUI::#ErrorCode_WrongType, "Bereich einer Seite")
i = AUI::RowCreate(view, 5) : CheckQuad(AUI::LayoutAdd(i, a, 10, 0), 0, "Seite in einem Layout") : AUI::ObjectFree(i)
Check(Bool(AUI::ControlSetText(a, "Größe") And AUI::ControlGetText(a) = "Größe"), "Text einer Seite ist der ihres Reiters")
group = AUI::GroupCreate(view, 0, 0, 50, 50, "Titel") : Check(group, "GroupCreate")
Check(Bool(AUI::ControlSetText(group, "Straße") And AUI::ControlGetText(group) = "Straße"), "Titel ändern")
CheckQuad(AUI::ControlSetValue(group, 1), 0, "Rahmen ohne Wert") : CheckError(AUI::#ErrorCode_WrongType, "Rahmen ohne Wert")
CheckQuad(AUI::ControlEnable(group, 0), 0, "Rahmen sperren") : CheckError(AUI::#ErrorCode_WrongType, "Rahmen sperren")
CheckQuad(AUI::ControlFocus(group), 0, "Fokus auf dem Rahmen") : CheckError(AUI::#ErrorCode_NotFocusable, "Fokus auf dem Rahmen")
CheckQuad(AUI::TabsAdd(group, "x"), 0, "TabsAdd mit einem Rahmen") : CheckError(AUI::#ErrorCode_WrongType, "TabsAdd mit einem Rahmen")
before = AUI::TestCounter(0) : thread = CreateThread(@ForeignThread(), a) : WaitThread(thread, 10000)
Check(Bool(ThreadResult = 0 And AUI::TestCounter(0) = before), "fremder Thread wird abgewiesen")
inner = view : For i = 1 To 32 : inner = AUI::GroupCreate(inner, 1, 1, 10, 10, "") : Next : Check(inner, "32 Rahmen ineinander")
CheckQuad(AUI::GroupCreate(inner, 0, 0, 1, 1, ""), 0, "33") : CheckError(AUI::#ErrorCode_LayoutConflict, "33 Rahmen ineinander")
inner = view : For i = 1 To 31 : inner = AUI::GroupCreate(inner, 1, 1, 10, 10, "") : Next : inner = AUI::TabsCreate(inner, 0, 0, 1, 1)
CheckQuad(AUI::TabsAdd(inner, "x"), 0, "Seite zu tief") : CheckError(AUI::#ErrorCode_LayoutConflict, "Seite zu tief")
AUI::ObjectFree(view) : CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")

; --- Seiten und Werte ---

AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
tabs = AUI::TabsCreate(view, 100, 100, 400, 200)
a = AUI::TabsAdd(tabs, "Eins") : b = AUI::TabsAdd(tabs, "Zwei") : c = AUI::TabsAdd(tabs, "Drei")
Define a1 = AUI::ButtonCreate(a, 0, 0, 100, 30, "a1"), a2 = AUI::ButtonCreate(a, 0, 300, 100, 30, "a2")
Define b1 = AUI::ButtonCreate(b, 0, 0, 100, 30, "b1"), b2 = AUI::TextFieldCreate(b, 0, 40, 100, 30, "b2"), c1 = AUI::ButtonCreate(c, 0, 0, 100, 30, "c1")
CheckQuad(AUI::ControlGetValue(tabs), 0, "weitere Seiten ändern nichts") : Shot() : Click(150, 150) : CheckEvents(1, AUI::#Event_Click, a1, "Klick trifft die sichtbare Seite")
CheckQuad(AUI::ControlSetValue(tabs, 1), 1, "ControlSetValue") : CheckQuad(AUI::ControlGetValue(tabs), 1, "ControlGetValue") : Click(150, 150) : CheckEvents(1, AUI::#Event_Click, b1, "jetzt die zweite")
AUI::ControlSetValue(tabs, 99) : CheckQuad(AUI::ControlGetValue(tabs), 2, "zu groß") : AUI::ControlSetValue(tabs, -5) : CheckQuad(AUI::ControlGetValue(tabs), 0, "negativ") : CheckEvents(0, 0, 0, "ControlSetValue meldet nichts")
ShotAway() : Underline(@box) : AUI::ControlSetValue(tabs, 2) : ShotAway() : Underline(@other)
Click((other\left + other\right) / 2, 118) : CheckEvents(0, 0, 0, "Klick auf den gewählten Reiter")
Click((box\left + box\right) / 2, 118) : CheckEvents(1, AUI::#Event_Change, tabs, "Klick auf einen anderen") : CheckQuad(AUI::ControlGetValue(tabs), 0, "Klick auf einen anderen")
Mouse(view, #WM_LBUTTONDOWN, (other\left + other\right) / 2, 118) : CheckQuad(AUI::ControlGetValue(tabs), 2, "schon beim Drücken") : Mouse(view, #WM_LBUTTONUP, 10, 390) : CheckEvents(1, AUI::#Event_Change, tabs, "Loslassen woanders")
Click(480, 118) : CheckEvents(0, 0, 0, "rechts neben den Reitern") : CheckQuad(AUI::ControlGetValue(tabs), 2, "rechts neben den Reitern")
AUI::ControlEnable(a, 0) : Click((box\left + box\right) / 2, 118) : CheckEvents(0, 0, 0, "gesperrter Reiter") : CheckQuad(AUI::ControlGetValue(tabs), 2, "gesperrter Reiter")
AUI::ControlSetValue(tabs, 0) : CheckQuad(AUI::ControlGetValue(tabs), 0, "das Programm darf auch einen gesperrten zeigen") : Click(150, 150) : CheckEvents(1, AUI::#Event_Click, a1, "der Inhalt bleibt bedienbar") : AUI::ControlEnable(a, 1)

; --- Verborgene Seiten bekommen weder Fokus noch Maus ---

CheckQuad(AUI::ControlFocus(b1), 0, "Fokus auf einer verborgenen Seite") : CheckError(AUI::#ErrorCode_NotFocusable, "Fokus auf einer verborgenen Seite")
AUI::ControlFocus(a1) : AUI::ControlSetValue(tabs, 1) : CheckQuad(AUI::TestFocus(view), Head(), "der Fokus geht aus der alten Seite auf den Reiter") : Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), b1, "und mit Tab in die neue")
Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), b2, "Tab") : Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), Head(), "Tab überspringt die verborgenen Seiten")
Key(#VK_TAB, #True) : CheckQuad(AUI::TestFocus(view), b2, "rückwärts auch")
AUI::ControlSetValue(tabs, 2) : Click(150, 190) : CheckEvents(0, 0, 0, "Klick, wo auf der zweiten das Textfeld liegt") : Check(Bool(AUI::TestFocus(view) <> b2), "es bekommt keinen Fokus")
SendMessage_(window, #WM_CHAR, 'x', 1) : Check(Bool(AUI::ControlGetText(b2) = "b2"), "auch keine Zeichen")
CheckQuad(AUI::ControlReveal(b1), 1, "ControlReveal") : CheckQuad(AUI::ControlGetValue(tabs), 2, "wechselt die Seite nicht")
Check(Bool(AUI::ControlSetText(b2, "neu") And AUI::ControlGetText(b2) = "neu" And AUI::ControlSetValue(b, 0)), "das Programm kommt trotzdem heran") : Pump() : Clicks = 0

; --- Tasten ---

AUI::ControlSetValue(tabs, 0) : AUI::ControlFocus(tabs) : Send(#WM_KEYDOWN, #VK_RIGHT) : CheckEvents(1, AUI::#Event_Change, tabs, "Pfeil rechts") : CheckQuad(AUI::ControlGetValue(tabs), 1, "Pfeil rechts") : CheckQuad(AUI::TestFocus(view), Head(), "Fokus auf dem neuen Reiter")
Send(#WM_KEYDOWN, #VK_LEFT) : Send(#WM_KEYDOWN, #VK_LEFT) : CheckQuad(AUI::ControlGetValue(tabs), 2, "links über den Anfang hinaus") : Send(#WM_KEYDOWN, #VK_HOME) : CheckQuad(AUI::ControlGetValue(tabs), 0, "Pos1") : Send(#WM_KEYDOWN, #VK_END) : CheckQuad(AUI::ControlGetValue(tabs), 2, "Ende")
CheckEvents(4, AUI::#Event_Change, tabs, "jede Taste ein Ereignis") : Send(#WM_KEYDOWN, #VK_END) : CheckEvents(0, 0, 0, "noch einmal Ende")
Send(#WM_KEYDOWN, #VK_DOWN) : Send(#WM_KEYDOWN, #VK_UP) : CheckQuad(AUI::ControlGetValue(tabs), 2, "hoch und runter wechseln nicht")
AUI::ControlEnable(b, 0) : Send(#WM_KEYDOWN, #VK_LEFT) : CheckQuad(AUI::ControlGetValue(tabs), 0, "gesperrte werden übersprungen") : AUI::ControlEnable(b, 1)
AUI::ControlEnable(a, 0) : Pump() : Send(#WM_KEYDOWN, #VK_END) : Send(#WM_KEYDOWN, #VK_HOME) : CheckQuad(AUI::ControlGetValue(tabs), 1, "Pos1 geht zum ersten bedienbaren") : AUI::ControlEnable(a, 1) : Pump() : Clicks = 0
AUI::ControlFocus(b2) : Key(#VK_TAB, #False, #True) : CheckQuad(AUI::ControlGetValue(tabs), 2, "Strg+Tab aus der Seite heraus") : CheckEvents(1, AUI::#Event_Change, tabs, "Strg+Tab") : CheckQuad(AUI::TestFocus(view), Head(), "Strg+Tab, Fokus")
Key(#VK_TAB, #True, #True) : CheckQuad(AUI::ControlGetValue(tabs), 1, "Strg+Umschalt+Tab") : Key(#VK_NEXT, #False, #True) : CheckQuad(AUI::ControlGetValue(tabs), 2, "Strg+Bild ab") : Key(#VK_PRIOR, #False, #True) : CheckQuad(AUI::ControlGetValue(tabs), 1, "Strg+Bild auf") : CheckEvents(3, AUI::#Event_Change, tabs, "Strg+Bild")
d = AUI::ButtonCreate(view, 0, 0, 50, 30, "draußen") : AUI::ControlFocus(d) : Key(#VK_TAB, #False, #True) : CheckQuad(AUI::ControlGetValue(tabs), 1, "Strg+Tab außerhalb gehört dem Programm") : Key(#VK_NEXT, #False, #True) : CheckQuad(AUI::ControlGetValue(tabs), 1, "Strg+Bild auch") : CheckEvents(0, 0, 0, "außerhalb") : AUI::ObjectFree(d)

; --- Eine Seite scrollt ---

AUI::ControlSetValue(tabs, 0) : AUI::ControlFocus(a2) : CheckQuad(AUI::ControlGetValue(a), 330 - (200 - #Strip), "der Fokus scrollt die Seite") : ShotAway() : Click(150, 285) : CheckEvents(1, AUI::#Event_Click, a2, "und dort liegt der Button")
AUI::ControlSetValue(tabs, 1) : AUI::ControlSetValue(tabs, 0) : CheckQuad(AUI::ControlGetValue(a), 330 - (200 - #Strip), "die Stelle bleibt beim Wechseln") : AUI::ControlSetValue(a, 0) : CheckQuad(AUI::ControlGetValue(a), 0, "ControlSetValue scrollt die Seite")
Define point.POINT : point\x = 150 : point\y = 200 : ClientToScreen_(window, @point)
SendMessage_(window, #WM_MOUSEWHEEL, (-120 & $FFFF) << 16, (point\x & $FFFF) | (point\y & $FFFF) << 16) : Check(AUI::ControlGetValue(a), "Mausrad scrollt die Seite") : CheckEvents(1, AUI::#Event_Change, a, "Mausrad")
AUI::ControlSetValue(a, 0) : AUI::ObjectFree(a2) : ShotAway() : CheckQuad(AUI::ControlSetValue(a, 50), 1, "nichts mehr zu scrollen") : CheckQuad(AUI::ControlGetValue(a), 0, "nichts mehr zu scrollen")

; --- Freigeben ---

AUI::ControlFocus(tabs) : AUI::ObjectFree(a) : CheckQuad(AUI::ControlGetValue(tabs), 0, "nach der sichtbaren kommt die nächste") : ShotAway() : Click(150, 150) : CheckEvents(1, AUI::#Event_Click, b1, "die zweite ist da")
AUI::ControlSetValue(tabs, 1) : AUI::ControlFocus(tabs) : AUI::ObjectFree(c) : CheckQuad(AUI::ControlGetValue(tabs), 0, "nach der letzten die vorige") : CheckQuad(AUI::TestFocus(view), Head(), "der Fokus geht mit") : CheckQuad(AUI::ControlFocus(c1), 0, "der Inhalt ist mit weg") : CheckError(AUI::#ErrorCode_InvalidHandle, "der Inhalt ist mit weg")
c = AUI::TabsAdd(tabs, "Neu") : AUI::ObjectFree(c) : CheckQuad(AUI::ControlGetValue(tabs), 0, "eine verborgene freigeben") : before = AUI::TestCounter(0)
c = AUI::TabsAdd(tabs, "Neu") : AUI::ButtonCreate(c, 0, 0, 1, 1, "") : AUI::ObjectFree(c) : CheckQuad(AUI::TestCounter(0), before, "Reiter und Inhalt sind weg") : AUI::ObjectFree(b) : CheckQuad(AUI::ControlGetValue(tabs), -1, "ohne Seiten")
Check(Bool(AUI::TestFocus(view) = 0), "niemand hat mehr den Fokus") : a = AUI::TabsAdd(tabs, "Wieder") : CheckQuad(AUI::ControlGetValue(tabs), 0, "wieder eine") : CheckEvents(0, 0, 0, "Freigeben meldet nichts")
AUI::ObjectFree(tabs) : Check(Bool(AUI::ControlGetText(a) = ""), "Reiter freigeben") : CheckError(AUI::#ErrorCode_InvalidHandle, "die Seite ist mit weg")

; --- Zeichnen ---

tabs = AUI::TabsCreate(view, 100, 100, 400, 200) : a = AUI::TabsAdd(tabs, "Eins") : b = AUI::TabsAdd(tabs, "Zwei") : ShotAway()
CheckPixel(104, 134, #Ground, "Strich beginnt neben dem Rand") : CheckPixel(108, 134, #Accent, "Strich unter dem gewählten") : CheckPixel(300, 135, #Line, "Linie unter allen") : CheckPixel(300, 134, #Ground, "eine Einheit hoch") : CheckPixel(99, 135, #Ground, "links ist Schluss") : CheckPixel(500, 135, #Ground, "rechts auch") : CheckPixel(499, 135, #Line, "aber erst dort")
Underline(@box) : Ink(100, 102, box\right + 4, 130, Ground, @other) : Check(Bool(Abs((box\left + box\right) - (other\left + other\right)) <= 2), "Text mittig über dem Strich", Edges(@box) + Edges(@other))
Mouse(view, #WM_MOUSEMOVE, box\right + 30, 105) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(box\right + 30, 104, #FillHover, "Maus über dem anderen") : CheckPixel(110, 104, #Ground, "der gewählte bleibt")
Mouse(view, #WM_MOUSEMOVE, 112, 105) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(110, 104, #Ground, "auch unter der Maus") : CheckPixel(box\right + 30, 104, #Ground, "ohne Maus keine Fläche")
AUI::ControlSetValue(tabs, 1) : ShotAway() : CheckPixel(108, 134, #Ground, "Strich wandert") : Underline(@other) : Check(Bool(other\left > box\right), "nach rechts", Edges(@other))
AUI::ControlSetText(a, "Ein viel längerer Text") : ShotAway() : Underline(@box) : Check(Bool(box\left > other\left + 50 And box\right - box\left = other\right - other\left), "längerer Text schiebt die anderen", Edges(@box))
For i = 1 To 6 : AUI::TabsAdd(tabs, "Ein viel längerer Text") : Next : AUI::ControlSetValue(tabs, 7) : ShotAway() : Underline(@box) : Check(Bool(box\right <= 500 - 7 And box\right > 485), "zu viele werden schmaler und enden am Rand", Edges(@box))
AUI::ControlResize(tabs, 100, 100, 200, 100) : ShotAway() : Underline(@box) : Check(Bool(box\right <= 300 And box\right > 285), "auch nach dem Verkleinern", Edges(@box)) : CheckPixel(300, 135, #Ground, "Linie endet dort") : CheckPixel(296, 135, #Line, "Linie")
AUI::ControlResize(tabs, 100, 100, 5, 5) : ShotAway() : AUI::ControlResize(tabs, 100, 100, 0, 0) : ShotAway() : Ink(0, 0, #Wide, #High, Ground, @box) : CheckQuad(box\right, 0, "ohne Größe ist nichts zu sehen") : AUI::ControlResize(tabs, 100, 100, 400, 200)
AUI::ControlShow(tabs, 0) : ShotAway() : Ink(0, 0, #Wide, #High, Ground, @box) : CheckQuad(box\right, 0, "versteckt") : AUI::ControlShow(tabs, 1) : ShotAway() : CheckPixel(300, 135, #Line, "wieder da")
AUI::ObjectFree(tabs) : tabs = AUI::TabsCreate(view, 100, 100, 400, 200) : a = AUI::TabsAdd(tabs, "Eins") : AUI::ControlFocus(tabs) : Send(#WM_KEYUP, #VK_SHIFT) : ShotAway() : CheckPixel(120, 101, #Ink, "Fokusrahmen")
AUI::TabsAdd(tabs, "Zwei") : AUI::ControlFocus(tabs) : Send(#WM_CHAR, '#') : Send(#WM_CHAR, '$') : Send(#WM_KEYUP, #VK_END) : CheckQuad(AUI::ControlGetValue(tabs), 0, "Zeichen und Loslassen wählen nichts")
AUI::ObjectFree(tabs)
For i = 120 To 240 Step 24 ; 125 bis 250 %
  AUI::TestSetDpi(view, i) : tabs = AUI::TabsCreate(view, 10, 10, 200, 100) : a = AUI::TabsAdd(tabs, "Eins") : AUI::TabsAdd(tabs, "Zwei") : b = AUI::ButtonCreate(a, 0, 0, 50, 20, "") : ShotAway()
  Underline(@box, MulDiv_(10 + #Strip, i, 96) - 2) : Ink(box\left, MulDiv_(12, i, 96), box\right, MulDiv_(40, i, 96), Ground, @other) : Check(Bool(Abs(box\left - MulDiv_(10, i, 96) - MulDiv_(7, i, 96)) <= 1 And other\right And Abs(box\left + box\right - other\left - other\right) <= 2), Str(i) + " DPI", Edges(@box) + Edges(@other))
  k = MulDiv_(10, i, 96) + 10 : Ink(k, MulDiv_(10, i, 96) + MulDiv_(#Strip, i, 96), k + 1, MulDiv_(60, i, 96), Ground, @box) : Check(Bool(box\top = MulDiv_(10, i, 96) + MulDiv_(#Strip, i, 96)), Str(i) + " DPI: die Seite beginnt genau darunter", Edges(@box))
  AUI::ObjectFree(tabs)
Next
AUI::TestSetDpi(view, 96)
; Neue DPI bei vorhandenen Reitern: ihre Breite folgt
tabs = AUI::TabsCreate(view, 10, 10, 300, 100) : a = AUI::TabsAdd(tabs, "Eins") : b = AUI::TabsAdd(tabs, "Zwei") : AUI::ControlSetValue(tabs, 1) : ShotAway() : Underline(@box, 10 + #Strip - 2) : AUI::TestSetDpi(view, 192) : ShotAway() : Underline(@other, 2 * (10 + #Strip) - 2)
Check(Bool(Abs(other\left - 2 * box\left) <= 6 And Abs(other\right - 2 * box\right) <= 6), "doppelte DPI", Edges(@box) + Edges(@other)) : AUI::TestSetDpi(view, 96) : AUI::ObjectFree(tabs)

; --- Eine Spalte füllt die Seite ---

tabs = AUI::TabsCreate(view, 100, 100, 200, 200) : a = AUI::TabsAdd(tabs, "Eins") : b = AUI::TabsAdd(tabs, "Zwei") : c = AUI::ColumnCreate(b, 5) : AUI::LayoutFill(c, 10) : d = AUI::ButtonCreate(b, 0, 0, 0, 0, "füllt") : AUI::LayoutAdd(c, d, 30, 1) : AUI::ControlSetValue(tabs, 1) : ShotAway()
Ink(100, 137, 300, 310, Ground, @box) : Check(Bool(box\left = 110 And box\top = 146 And box\right = 290 And box\bottom = 290), "Spalte füllt die Seite", Edges(@box)) : AUI::ControlResize(tabs, 100, 100, 300, 150) : ShotAway()
Ink(100, 137, 420, 310, Ground, @box) : Check(Bool(box\left = 110 And box\top = 146 And box\right = 390 And box\bottom = 240), "und folgt ihr", Edges(@box))
AUI::ControlSetValue(tabs, 0) : AUI::ControlResize(tabs, 100, 100, 200, 200) : AUI::ControlSetValue(tabs, 1) : ShotAway() : Ink(100, 137, 420, 310, Ground, @box) : Check(Bool(box\right = 290 And box\bottom = 290), "auch wenn sie dabei verborgen war", Edges(@box))
k = AUI::RowCreate(view, 0) : AUI::LayoutFill(k, 20) : CheckQuad(AUI::LayoutAdd(k, tabs, 0, 1), 1, "Reiter in einem Layout") : AUI::ViewResize(view, 0, 0, 500, 300) : ShotAway() : CheckPixel(479, 55, #Line, "Reiter füllen das Fenster") : CheckPixel(480, 55, #Ground, "bis zum Rand") : AUI::ViewResize(view, 0, 0, #Wide, #High) : AUI::ObjectFree(tabs) : AUI::ObjectFree(k) : Pump() : Clicks = 0

; --- Gruppenrahmen ---

group = AUI::GroupCreate(view, 100, 100, 200, 150, "") : ShotAway() : Ink(0, 0, #Wide, #High, Ground, @box) : Check(Bool(box\left = 100 And box\top = 100 And box\right = 300 And box\bottom = 250), "ohne Titel liegt der Rahmen am Rand", Edges(@box)) : CheckPixel(200, 100, #Line, "Rahmen") : CheckPixel(200, 175, #Ground, "durchsichtig")
AUI::ControlSetText(group, "Titel") : ShotAway() : CheckPixel(200, 124, #Line, "mit Titel beginnt er darunter") : CheckPixel(200, 100, #Ground, "mit Titel beginnt er darunter") : Ink(100, 100, 300, 124, Ground, @box) : Check(Bool(box\left <= 102 And box\right > 115 And box\top > 101 And box\bottom < 122), "Titel darüber", Edges(@box))
a = AUI::ButtonCreate(group, 10, 40, 100, 30, "x") : ShotAway() : CheckPixel(110, 155, #Line, "Lage zählt ab der Ecke des Rahmens") : Click(150, 155) : CheckEvents(1, AUI::#Event_Click, a, "Klick hinein") : Click(250, 220) : CheckEvents(0, 0, 0, "Klick auf den Rahmen")
b = AUI::ButtonCreate(group, 150, 130, 100, 100, "x") : ShotAway() : Click(299, 249) : CheckEvents(1, AUI::#Event_Click, b, "am Rand abgeschnitten") : Click(301, 249) : Click(299, 251) : CheckEvents(0, 0, 0, "außerhalb des Rahmens") : CheckQuad(AUI::ControlReveal(b), 1, "er scrollt nicht") : Click(150, 155) : CheckEvents(1, AUI::#Event_Click, a, "er scrollt nicht") : AUI::ObjectFree(b)
AUI::ControlFocus(a) : AUI::ControlShow(group, 0) : CheckQuad(AUI::TestFocus(view), 0, "versteckt: der Inhalt verliert den Fokus") : ShotAway() : Ink(0, 0, #Wide, #High, Ground, @box) : CheckQuad(box\right, 0, "nichts zu sehen") : AUI::ControlShow(group, 1) : Pump() : Clicks = 0
AUI::ObjectFree(a) : c = AUI::ColumnCreate(group, 0) : AUI::LayoutFill(c, 10) : a = AUI::ButtonCreate(group, 0, 0, 0, 0, "") : AUI::LayoutAdd(c, a, 10, 1) : ShotAway() : Ink(105, 130, 295, 245, Ground, @box) : Check(Bool(box\left = 110 And box\top = 134 And box\right = 290 And box\bottom = 240), "eine Spalte beginnt unter dem Titel", Edges(@box))
AUI::ControlSetText(group, "") : ShotAway() : Ink(105, 105, 295, 245, Ground, @box) : Check(Bool(box\top = 110 And box\bottom = 240), "ohne Titel ganz oben", Edges(@box)) : AUI::ControlSetText(group, "Titel") : AUI::ControlResize(group, 50, 100, 250, 100) : ShotAway() : Ink(55, 130, 295, 195, Ground, @box) : Check(Bool(box\left = 60 And box\top = 134 And box\right = 290 And box\bottom = 190), "neue Größe", Edges(@box))
AUI::ControlResize(group, 50, 100, 200, 10) : ShotAway() : Ink(0, 110, #Wide, #High, Ground, @box) : CheckQuad(box\right, 0, "niedriger als sein Titel") : AUI::ControlSetText(group, "Ein Titel, der bestimmt nicht in den Rahmen passt") : AUI::ControlResize(group, 50, 100, 100, 100) : ShotAway() : Ink(0, 95, #Wide, 122, Ground, @box) : Check(Bool(box\right <= 150 And box\right > 130), "langer Titel wird gekürzt", Edges(@box))
AUI::ObjectFree(group) : CheckQuad(AUI::ControlShow(a, 1), 0, "der Rahmen nimmt den Inhalt mit") : Pump() : Clicks = 0

; --- Zufällige Eingaben gegen das Modell ---

RandomSeed(20261224) : ok = #True : detail$ = ""
For j = 1 To 25
  ClearList(Page()) : Front = AUI::ButtonCreate(view, 0, 0, 80, 30, "davor") : tabs = AUI::TabsCreate(view, 100, 100, 480, 200)
  n = Random(4, 2) : For i = 1 To n : Append("Seite") : Next : Rear = AUI::ButtonCreate(view, 0, 350, 80, 30, "danach") : Shown = 0 : AUI::ControlFocus(Front) : focus = Front
  AUI::ControlSetValue(tabs, 1) : ShotAway() : Underline(@box) : AUI::ControlSetValue(tabs, 0) : HeadWidth = box\right - box\left + 14
  Pump() : Clicks = 0 : events = 0
  For i = 1 To 80
    n = Random(ListSize(Page()) - 1) : value = -1 : state = Random(9)
    ForEach Page() : If Page()\head = focus : value = ListIndex(Page()) : EndIf : Next ; value = Reiter mit dem Fokus
    Select state
      Case 0
        SelectElement(Page(), Shown) : ok = Bool(focus = Page()\first Or focus = Page()\second) : AUI::ControlSetValue(tabs, n)
        If ok And n <> Shown
          SelectElement(Page(), n) : If Page()\usable : focus = Page()\head : Else : focus = AUI::TestFocus(view) : EndIf ; sonst zählt nur, dass es bedienbar ist
        EndIf
        Shown = n
      Case 1
        SelectElement(Page(), n) : If Page()\head <> focus : Page()\usable = 1 - Page()\usable : AUI::ControlEnable(Page()\handle, Page()\usable) : EndIf
      Case 2, 3
        SelectElement(Page(), n) : Pump() : Click(100 + n * HeadWidth + HeadWidth / 2, 115)
        If Page()\usable : focus = Page()\head : If n <> Shown : events + 1 : EndIf : Shown = n : EndIf
      Case 4
        k = Random(1) * 2 - 1
        If value >= 0
          Send(#WM_KEYDOWN, #VK_LEFT + k + 1) : n = Around(value, k) : If n <> Shown And n <> value : events + 1 : EndIf
          If n <> value : Shown = n : SelectElement(Page(), n) : focus = Page()\head : EndIf
        EndIf
      Case 5
        k = Random(1) * 2 - 1 : Key(#VK_PRIOR + (k + 1) / 2, #False, #True) ; Strg+Bild auf oder ab
        SelectElement(Page(), Shown)
        If value >= 0 Or focus = Page()\first Or focus = Page()\second
          n = Around(Shown, k) : If n <> Shown : Shown = n : events + 1 : SelectElement(Page(), n) : focus = Page()\head : EndIf
        EndIf
      Case 6 : Click(110, 100 + #Strip + 10) : SelectElement(Page(), Shown) : focus = Page()\first : events + 1
      Case 7
        If Random(2) = 0 And ListSize(Page()) < #Most And ListSize(Page()) * HeadWidth + HeadWidth < 480
          AUI::ObjectFree(Rear) : If focus = Rear : focus = AUI::TestFocus(view) : EndIf : Append("Seite") : Rear = AUI::ButtonCreate(view, 0, 350, 80, 30, "danach")
        ElseIf ListSize(Page()) > 2
          SelectElement(Page(), n) : ok = Bool(focus = Page()\head Or focus = Page()\first Or focus = Page()\second) : AUI::ObjectFree(Page()\handle) : DeleteElement(Page())
          If n < Shown Or Shown = ListSize(Page()) : Shown - 1 : EndIf
          If ok : focus = AUI::TestFocus(view) : EndIf
        EndIf
      Default : k = Random(1) : Key(#VK_TAB, k) : focus = NextStop(focus, k)
    EndSelect
    ok = #True : Pump(1)
    If AUI::ControlGetValue(tabs) <> Shown : ok = #False : detail$ = ": sichtbar ist " + Str(AUI::ControlGetValue(tabs)) + " statt " + Str(Shown) : EndIf
    If AUI::TestFocus(view) <> focus : ok = #False : detail$ = ": Fokus " + Show(AUI::TestFocus(view)) + " statt " + Show(focus) : EndIf
    ForEach Page()
      If ListIndex(Page()) <> Shown And (AUI::TestFocus(view) = Page()\first Or AUI::TestFocus(view) = Page()\second) : ok = #False : detail$ = ": Fokus auf einer verborgenen Seite" : EndIf
      If Page()\usable = 0 And focus = Page()\head : ok = #False : detail$ = ": Fokus auf einem gesperrten Reiter" : EndIf
    Next
    If ok = #False : detail$ + ", Runde " + Str(j) + ", Schritt " + Str(i) + ", Art " + Str(state) : Break 2 : EndIf
  Next
  Pump() : If Clicks <> events : ok = #False : detail$ = ": " + Str(Clicks) + " Ereignisse statt " + Str(events) + " in Runde " + Str(j) : Break : EndIf
  AUI::ObjectFree(tabs) : AUI::ObjectFree(Front) : AUI::ObjectFree(Rear)
Next
Check(ok, "2000 zufällige Eingaben gleich Modell", detail$) : Pump() : Clicks = 0
AUI::ObjectFree(view) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)

; --- Speichermangel und Lebensdauer ---

tabs = AUI::TabsCreate(view, 0, 0, 300, 200) : a = AUI::TabsAdd(tabs, "Eins")
For d = 0 To 1
  For k = 0 To 2
    i = 0 : ok = #True
    Repeat
      i + 1 : before = AUI::TestCounter(0) : If d : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
      Select k
        Case 0 : b = AUI::TabsAdd(tabs, "Zwei")
        Case 1 : b = AUI::TabsCreate(view, 0, 0, 10, 10)
        Case 2 : b = AUI::GroupCreate(view, 0, 0, 10, 10, "Titel")
      EndSelect
      error = AUI::LastError() : AUI::TestFailCom(0) : AUI::TestFailAlloc(0)
      If (b And error) Or (b = 0 And (error <> 6 + d Or AUI::TestCounter(0) <> before)) : ok = #False : EndIf
    Until b Or i > 30
    Check(Bool(ok And b And (d Or i > 1)), StringField("Speichermangel,COM-Fehler", d + 1, ",") + " bei " + StringField("TabsAdd,TabsCreate,GroupCreate", k + 1, ","), " (" + Str(i) + ")") : AUI::ObjectFree(b)
  Next
Next
CheckQuad(AUI::ControlGetValue(tabs), 0, "die Reiter bleiben dabei heil") : Shot() : before = AUI::TestCounter(0)
For i = 1 To 500 : b = AUI::TabsAdd(tabs, Str(i)) : AUI::ButtonCreate(b, 0, 0, 1, 1, "") : AUI::ControlSetValue(tabs, 1) : AUI::ObjectFree(b) : Next : CheckQuad(AUI::TestCounter(0), before, "500 Seiten angelegt und freigegeben")
b = AUI::TabsAdd(tabs, "Zwei") : inner = AUI::GroupCreate(b, 0, 0, 200, 100, "innen") : c = AUI::TabsCreate(inner, 0, 30, 100, 60) : AUI::ButtonCreate(AUI::TabsAdd(c, "tief"), 0, 0, 20, 20, "x") : AUI::ControlSetValue(tabs, 1) : AUI::ControlFocus(c) : ShotAway()
Check(AUI::TestFocus(view), "Reiter in einem Rahmen in einer Seite") : AUI::ControlSetValue(tabs, 0) : CheckQuad(AUI::ControlFocus(c), 0, "mit ihr verborgen")
AUI::ControlSetValue(tabs, 1) : AUI::ControlFocus(c) : CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")

CheckAllFunctions("Font,Animation,Drop,Drag,TabsCount,TabsGet,TabsMove,TabsSet,TabsEnable,Custom,Paint,Path,Outline,NumberField,Knob,List,Combo,Menu,ScrollArea,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Version,Event,View,Label,Option,Button,Checkbox,Switch,Slider,Progress,Control,TextField,Theme,Table,Editor")
TestEnd()
