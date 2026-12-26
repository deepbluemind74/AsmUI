; OptionTests.pb - prüft das Optionsfeld: Gruppen, Maus, Pfeiltasten, Tab, Zeichnen
;
; Ein Modell in PureBasic rechnet bei zufälligen Änderungen mit, welches Feld gewählt ist und wo Tab
; hält. Hilfen stehen in Window.pbi und Control.pbi.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#Count = 12 ; Controls im Modell

Global ThreadResult, Dim Handle(#Count), Dim Group(#Count), Dim Value(#Count), Dim Usable(#Count)

Procedure Option(y, text$ = "Übernehmen", group = 0)
  ProcedureReturn AUI::OptionCreate(view, 100, y, 200, 30, text$, group)
EndProcedure

; Werte mehrerer Controls als Ziffern
Procedure.s Values(a, b = 0, c = 0, d = 0)
  Protected text$ = Str(AUI::ControlGetValue(a))
  If b : text$ + Str(AUI::ControlGetValue(b)) : EndIf
  If c : text$ + Str(AUI::ControlGetValue(c)) : EndIf
  If d : text$ + Str(AUI::ControlGetValue(d)) : EndIf
  ProcedureReturn text$
EndProcedure

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure Down(key)
  Send(#WM_KEYDOWN, key)
EndProcedure

Procedure ForeignThread(group)
  ThreadResult = AUI::OptionCreate(view, 0, 0, 1, 1, "", 0) + AUI::OptionCreate(view, 0, 0, 1, 1, "", group)
EndProcedure

; --- Modell: Group = 0 ist ein Button ---

Procedure IsStop(i, from)
  Protected k
  If Usable(i) = 0 : ProcedureReturn #False : EndIf
  If Group(i) = 0 : ProcedureReturn #True : EndIf
  If from >= 0 And Usable(from) And Group(from) = Group(i) : ProcedureReturn #False : EndIf
  If Value(i) : ProcedureReturn #True : EndIf
  For k = 0 To #Count - 1
    If k <> i And Group(k) = Group(i) And Value(k) And Usable(k) : ProcedureReturn #False : EndIf
  Next
  ProcedureReturn #True
EndProcedure

Procedure NextStop(from, back)
  Protected i, k, turn
  For turn = 0 To 1 ; beim zweiten Mal von vorn, dann ohne Ausgangspunkt
    For k = 0 To #Count - 1
      i = k : If back : i = #Count - 1 - k : EndIf
      If turn = 0 And ((back = 0 And i <= from) Or (back And i >= from)) : Continue : EndIf
      If turn = 0 And IsStop(i, from) : ProcedureReturn i : EndIf
      If turn = 1 And IsStop(i, -1) : ProcedureReturn i : EndIf
    Next
  Next
  ProcedureReturn from
EndProcedure

Procedure Choose(i)
  Protected k
  For k = 0 To #Count - 1 : If Group(k) = Group(i) : Value(k) = Bool(k = i) : EndIf : Next
EndProcedure

Define i, j, k, n, a, b, c, d, e, f, ok, before, error, focus, detail$, thread, second, value
Define box.RECT, other.RECT

; --- Fehler ---

OpenTestWindow(0, #W, #H)
CheckQuad(Option(0), 0, "Anlegen ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Anlegen ohne Init")
AUI::Init()
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
value = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(value), Green(value), Red(value))
a = Option(10) : Check(a, "OptionCreate")
CheckQuad(AUI::OptionCreate(4711, 0, 0, 1, 1, "", 0), 0, "View, die es nicht gibt") : CheckError(AUI::#ErrorCode_InvalidHandle, "View, die es nicht gibt")
CheckQuad(AUI::OptionCreate(4711, 0, 0, 1, 1, "", a), 0, "mit Gruppe auch") : CheckError(AUI::#ErrorCode_InvalidHandle, "mit Gruppe auch")
CheckQuad(Option(0, "", 4711), 0, "Gruppe, die es nicht gibt") : CheckError(AUI::#ErrorCode_InvalidHandle, "Gruppe, die es nicht gibt")
b = AUI::CheckboxCreate(view, 0, 0, 1, 1, "")
CheckQuad(Option(0, "", b), 0, "Checkbox als Gruppe") : CheckError(AUI::#ErrorCode_WrongType, "Checkbox als Gruppe")
CheckQuad(Option(0, "", view), 0, "View als Gruppe") : CheckError(AUI::#ErrorCode_WrongType, "View als Gruppe") : AUI::ObjectFree(b)
second = AUI::ViewCreate(WindowID(0), 0, #High, 100, 100)
CheckQuad(AUI::OptionCreate(second, 0, 0, 1, 1, "", a), 0, "Gruppe in einer anderen View") : CheckError(AUI::#ErrorCode_WrongView, "Gruppe in einer anderen View") : AUI::ObjectFree(second)
CheckQuad(AUI::ControlSetRange(a, 0, 5), 0, "kein Bereich") : CheckError(AUI::#ErrorCode_WrongType, "kein Bereich")
Check(Bool(AUI::ControlSetText(a, "Neu") And AUI::ControlGetText(a) = "Neu"), "Beschriftung ändern")
before = AUI::TestCounter(0) : thread = CreateThread(@ForeignThread(), a) : WaitThread(thread, 10000)
Check(Bool(ThreadResult = 0 And AUI::TestCounter(0) = before), "fremder Thread wird abgewiesen") : AUI::ObjectFree(a)

; --- Gruppen und Werte ---

a = Option(10, "A") : b = Option(50, "B", a) : c = Option(90, "C", b) : d = Option(130, "D") : e = Option(170, "E", d)
CheckText(Values(a, b, c, d), "0000", "am Anfang ist nichts gewählt")
CheckQuad(AUI::ControlSetValue(a, 1), 1, "ControlSetValue") : AUI::ControlSetValue(d, 1) : CheckText(Values(a, b, c, d), "1001", "je Gruppe eines")
AUI::ControlSetValue(c, 5) : CheckText(Values(a, b, c, d), "0011", "die Gruppe reicht über mehrere Handles, Wert begrenzt")
AUI::ControlSetValue(b, 0) : CheckText(Values(a, b, c, d), "0011", "ein anderes ausschalten ändert nichts")
AUI::ControlSetValue(c, 0) : CheckText(Values(a, b, c, d), "0001", "keines gewählt geht auch") : CheckEvents(0, 0, 0, "ControlSetValue meldet nichts")
Click(250, 65) : CheckEvents(1, AUI::#Event_Change, b, "Klick auf den Text") : CheckText(Values(a, b, c, d), "0101", "Klick wählt")
Click(110, 65) : CheckEvents(0, 0, 0, "noch einmal: kein Ereignis") : CheckText(Values(a, b, c, d), "0101", "und es bleibt gewählt")
Click(110, 25) : CheckEvents(1, AUI::#Event_Change, a, "nur das neu gewählte meldet sich") : CheckText(Values(a, b, c, d), "1001", "das alte geht aus")
Mouse(view, #WM_LBUTTONDOWN, 110, 65) : Mouse(view, #WM_LBUTTONUP, 110, 300) : CheckEvents(0, 0, 0, "außerhalb losgelassen")
AUI::ControlEnable(b, #False) : Click(110, 65) : CheckEvents(0, 0, 0, "gesperrt") : CheckText(Values(a, b, c, d), "1001", "gesperrt")
AUI::ControlSetValue(b, 1) : CheckText(Values(a, b, c, d), "0101", "das Programm darf ein gesperrtes wählen") : AUI::ControlEnable(b, #True)
; Die Gruppe überlebt ihr erstes Mitglied, auch wenn dessen Platz neu vergeben ist
AUI::ObjectFree(a) : a = Option(10, "A") : AUI::ControlSetValue(c, 1) : AUI::ControlSetValue(a, 1)
CheckText(Values(a, b, c, d), "1011", "neue Gruppe auf dem Platz des ersten Mitglieds") : AUI::ObjectFree(a)
a = Option(10, "A", c) : AUI::ControlSetValue(a, 1) : CheckText(Values(a, b, c, d), "1001", "später noch dazu")

; --- Tasten: Reihenfolge jetzt b, c, d, e, a ---

AUI::ControlFocus(b) : CheckQuad(AUI::TestFocus(view), b, "ControlFocus geht auch bei einem, das nicht gewählt ist") : CheckText(Values(a, b, c, d), "1001", "und wählt es nicht")
Send(#WM_KEYDOWN, #VK_SPACE) : CheckText(Values(b), "0", "Leertaste noch unten") : Send(#WM_KEYUP, #VK_SPACE) : CheckText(Values(a, b, c, d), "0101", "Leertaste wählt") : CheckEvents(1, AUI::#Event_Change, b, "Leertaste")
Send(#WM_KEYDOWN, #VK_SPACE) : Send(#WM_KEYUP, #VK_SPACE) : CheckEvents(0, 0, 0, "noch einmal") : CheckText(Values(b), "1", "schaltet nicht aus")
Down(#VK_RETURN) : CheckEvents(0, 0, 0, "Eingabetaste gehört dem Programm")
Down(#VK_DOWN) : CheckText(Values(a, b, c, d), "0011", "Pfeil runter") : CheckQuad(AUI::TestFocus(view), c, "der Fokus geht mit") : CheckEvents(1, AUI::#Event_Change, c, "Pfeil runter")
Down(#VK_RIGHT) : CheckText(Values(a, b, c, d), "1001", "Pfeil rechts überspringt die andere Gruppe") : CheckQuad(AUI::TestFocus(view), a, "Pfeil rechts")
Down(#VK_RIGHT) : CheckText(Values(a, b, c, d), "0101", "am Ende geht es vorn weiter") : Down(#VK_UP) : CheckText(Values(a, b, c, d), "1001", "Pfeil hoch, rückwärts auch")
Down(#VK_LEFT) : CheckText(Values(a, b, c, d), "0011", "Pfeil links") : CheckEvents(4, AUI::#Event_Change, c, "jeder Pfeil ein Ereignis")
AUI::ControlEnable(b, #False) : Down(#VK_LEFT) : CheckText(Values(a, b, c, d), "1001", "gesperrtes wird übersprungen") : AUI::ControlShow(c, #False) : Pump() : Clicks = 0
Down(#VK_LEFT) : CheckText(Values(a, b, c, d), "1001", "allein in der Gruppe") : CheckEvents(0, 0, 0, "allein in der Gruppe") : AUI::ControlEnable(b, #True) : AUI::ControlShow(c, #True)
Send(#WM_KEYDOWN, #VK_SPACE) : Down(#VK_LEFT) : CheckText(Values(a, b, c, d), "0011", "Pfeil bei gedrückter Leertaste") : Pump() : Clicks = 0
Send(#WM_KEYUP, #VK_SPACE) : CheckEvents(0, 0, 0, "das Loslassen zählt dann nicht")
AUI::ControlSetValue(c, 0) : AUI::ControlFocus(c) : Down(#VK_UP) : CheckText(Values(a, b, c, d), "0101", "Pfeil, wenn keines gewählt ist") : Pump() : Clicks = 0

; --- Tab ---

f = AUI::ButtonCreate(view, 400, 10, 100, 30, "F") ; Reihenfolge b, c, d, e, a, f; gewählt sind b und d
AUI::ControlFocus(b) : Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), d, "Tab verlässt die Gruppe") : Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), f, "nach d nicht a: dort ist b gewählt")
Key(#VK_TAB, #True) : CheckQuad(AUI::TestFocus(view), d, "rückwärts zum gewählten") : Key(#VK_TAB, #True) : CheckQuad(AUI::TestFocus(view), b, "rückwärts")
AUI::ControlSetValue(d, 0) : Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), d, "keines gewählt: vorwärts das erste") : CheckText(Values(d, e), "00", "Tab wählt nichts")
Key(#VK_TAB) : Key(#VK_TAB, #True) : CheckQuad(AUI::TestFocus(view), e, "rückwärts das letzte")
AUI::ControlSetValue(d, 1) : AUI::ControlEnable(d, #False) : AUI::ControlFocus(b) : Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), e, "das gewählte ist gesperrt: ein anderes")
AUI::ControlShow(e, #False) : AUI::ControlFocus(b) : Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), f, "ganze Gruppe nicht bedienbar") : AUI::ControlShow(e, #True) : AUI::ControlEnable(d, #True)
AUI::ControlFocus(b) : AUI::ControlShow(b, #False) : CheckQuad(AUI::TestFocus(view), c, "verstecktes gibt den Fokus an die Gruppe") : AUI::ControlShow(b, #True)
AUI::ObjectFree(d) : AUI::ObjectFree(e) : AUI::ObjectFree(f) : AUI::ObjectFree(a) : AUI::ControlFocus(c)
AUI::ObjectFree(c) : CheckQuad(AUI::TestFocus(view), b, "freigegebenes auch, sogar rückwärts") : Pump() : Clicks = 0
c = Option(90, "C", b) : Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), b, "Gruppe allein im Fenster: Tab bleibt")
StringGadget(1, 10, #High + 10, 100, 20, "") : Key(#VK_TAB) : Check(Bool(GetFocus_() = GadgetID(1)), "Tab springt aus der Gruppe zum Gadget") : AUI::ControlSetValue(c, 1)
Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), c, "vom Gadget aus zum gewählten") : FreeGadget(1)
AUI::ObjectFree(b) : AUI::ObjectFree(c)

; --- Zeichnen ---

a = Option(100) : b = Option(150, "Übernehmen", a) : AUI::ControlSetValue(b, 1) : ShotAway()
CheckPixel(113, 115, #Fill, "leer") : Check(Bool(Red(Pixel(113, 106)) < $80), "Kreis") : CheckPixel(105, 107, #Ground, "rund")
Ink(100, 100, 300, 130, Ground, @box) : Check(Bool(box\left = 104 And box\top = 106), "Lage", Edges(@box))
Ink(122, 100, 300, 130, Ground, @box) : Check(Bool(box\left >= 129 And box\left <= 133), "Text rechts daneben", Edges(@box))
CheckPixel(113, 157, #Accent, "gewählt: Kreis farbig") : CheckPixel(113, 165, #White, "Punkt") : CheckPixel(105, 157, #Ground, "auch rund")
Ink(107, 163, 119, 167, #Accent, @box) : Check(Bool(box\left = 109 And box\right = 117), "Punkt mittig", Edges(@box))
AUI::ControlSetValue(a, 1) : ShotAway() : CheckPixel(113, 160, #Fill, "das andere wird neu gezeichnet") : CheckPixel(113, 107, #Accent, "dieses auch")
AUI::ControlEnable(a, #False) : ShotAway() : CheckPixel(113, 107, #AccentDisabled, "gesperrt")
AUI::ControlEnable(a, #True) : AUI::ControlFocus(a) : Send(#WM_KEYUP, #VK_SHIFT) : ShotAway() : CheckPixel(101, 115, #Ink, "Fokusrahmen")
AUI::ThemeSet(AUI::#Theme_Dark) : AUI::ControlFocus(b) : ShotAway() : CheckPixel(113, 107, $60CDFF, "dunkel") : CheckPixel(113, 115, $1B1B1B, "dunkler Punkt") : AUI::ThemeSet(AUI::#Theme_Light)
For i = 120 To 240 Step 24 ; 125 bis 250 %
  AUI::TestSetDpi(view, i) : ShotAway() : n = MulDiv_(100, i, 96) : k = MulDiv_(100, i, 96) + MulDiv_(15, i, 96)
  Ink(n, MulDiv_(100, i, 96), n + MulDiv_(24, i, 96), MulDiv_(130, i, 96), Ground, @box) : j = (box\top + box\bottom) / 2
  Ink(box\left + MulDiv_(3, i, 96), j - 1, box\right - MulDiv_(3, i, 96), j + 1, #Accent, @other)
  Check(Bool(box\right And box\left + box\right = other\left + other\right), Str(i) + " DPI: Punkt mittig", Edges(@box) + Edges(@other))
Next
AUI::TestSetDpi(view, 96) : AUI::ObjectFree(a) : AUI::ObjectFree(b) : Pump() : Clicks = 0

; --- Zufällige Änderungen gegen das Modell ---

RandomSeed(20261224) : ok = #True : detail$ = ""
For j = 1 To 60
  For i = 0 To #Count - 1
    Group(i) = Random(3) : Value(i) = 0 : Usable(i) = #True : n = 0
    For k = 0 To i - 1 : If Group(i) And Group(k) = Group(i) : n = Handle(k) : EndIf : Next
    If Group(i) : Handle(i) = Option(i * 32, Str(i), n) : Else : Handle(i) = AUI::ButtonCreate(view, 100, i * 32, 200, 30, Str(i)) : EndIf
  Next
  focus = 0 : AUI::ControlFocus(Handle(0))
  For i = 1 To 60
    n = Random(#Count - 1)
    Select Random(6)
      Case 0 : If Group(n) : AUI::ControlSetValue(Handle(n), 1) : Choose(n) : EndIf
      Case 1 : If Group(n) : AUI::ControlSetValue(Handle(n), 0) : Value(n) = 0 : EndIf
      Case 2 : If n <> focus : Usable(n) = 1 - Usable(n) : AUI::ControlEnable(Handle(n), Usable(n)) : EndIf
      Case 3 : If Usable(n) : Click(110, n * 32 + 15) : focus = n : If Group(n) : Choose(n) : EndIf : EndIf
      Case 4
        If Group(focus)
          k = Random(1) : Down(#VK_DOWN - k * 2) : n = focus
          Repeat : n = (n + 1 - k * 2 + #Count) % #Count : Until n = focus Or (Usable(n) And Group(n) = Group(focus))
          If n <> focus : focus = n : Choose(n) : EndIf
        EndIf
      Default : k = Random(1) : Key(#VK_TAB, k) : focus = NextStop(focus, k)
    EndSelect
    For k = 0 To #Count - 1
      If Group(k) And AUI::ControlGetValue(Handle(k)) <> Value(k) : ok = #False : detail$ = ": Wert von " + Str(k) : EndIf
    Next
    If AUI::TestFocus(view) <> Handle(focus) : ok = #False : detail$ = ": Fokus nicht auf " + Str(focus) : EndIf
    If ok = #False : detail$ + ", Runde " + Str(j) + ", Schritt " + Str(i) : Break 2 : EndIf
  Next
  For i = 0 To #Count - 1 : AUI::ObjectFree(Handle(i)) : Next
Next
Check(ok, "3600 zufällige Änderungen gleich Modell", detail$) : Pump() : Clicks = 0

; --- Speichermangel und Lebensdauer ---

a = Option(10) : AUI::ControlSetValue(a, 1)
For d = 0 To 1
  i = 0 : ok = #True
  Repeat
    i + 1 : before = AUI::TestCounter(0) : If d : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
    b = Option(50, "x", a) : error = AUI::LastError() : AUI::TestFailCom(0) : AUI::TestFailAlloc(0)
    If b = 0 And (error <> 6 + d Or AUI::TestCounter(0) <> before) : ok = #False : EndIf
  Until b Or i > 30
  Check(Bool(ok And b And i > 2), StringField("Speichermangel,COM-Fehler", d + 1, ",") + " beim Anlegen", " (" + Str(i) + ")") : AUI::ObjectFree(b)
Next
CheckText(Values(a), "1", "die Gruppe bleibt dabei unberührt")
Shot() : before = AUI::TestCounter(0)
For i = 1 To 1000 : b = Option(50, Str(i), a) : AUI::ControlSetValue(b, 1) : AUI::ObjectFree(b) : Next
CheckQuad(AUI::TestCounter(0), before, "1000 angelegt und freigegeben")
b = Option(50, "b", a) : AUI::ControlFocus(b) : Shot() : CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")

CheckAllFunctions("Font,Animation,Drop,Drag,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,List,Combo,Menu,ScrollArea,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Version,Event,View,Label,Switch,Slider,Progress,Control,TextField,Theme,Table,Editor")
TestEnd()
