; LayoutTests.pb - prüft Zeilen, Spalten und die beiden Designs
;
; Ein Modell in PureBasic rechnet bei zufälligen Änderungen mit. Hilfen stehen in Window.pbi und
; Control.pbi. Die View wird auf 96 DPI gestellt, ein Pixel ist dann eine logische Einheit.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 1
CompilerEndIf

Global ThreadResult

Procedure.s BoxOf(handle)
  ProcedureReturn Str(AUI::TestGet(handle, 1)) + "," + Str(AUI::TestGet(handle, 2)) + "," + Str(AUI::TestGet(handle, 3)) + "," + Str(AUI::TestGet(handle, 4))
EndProcedure

Procedure CheckBox(handle, expected$, name$)
  Protected box$ = BoxOf(handle)
  Check(Bool(box$ = expected$), name$, ": " + box$ + " statt " + expected$)
EndProcedure

Procedure CheckConflict(value, name$)
  Check(Bool(value = 0 And AUI::LastError() = AUI::#ErrorCode_LayoutConflict), name$, ": " + Str(value) + ", Fehlercode " + Str(AUI::LastError()))
EndProcedure

Procedure Button()
  ProcedureReturn AUI::ButtonCreate(view, 0, 0, 0, 0, "x")
EndProcedure

Procedure ForeignThread(handle)
  ThreadResult = AUI::RowCreate(view, 0) + AUI::LayoutFill(handle, 0) + AUI::LayoutSpace(handle, 1, 1) + AUI::ThemeSet(1) + AUI::ThemeBackground()
  If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

; --- Modell ---

Structure ITEM
  node.i ; Index oder -1 für einen Zwischenraum
  size.q
  grow.q
EndStructure

Structure NODE
  handle.i
  kind.i ; 0 = Control, 1 = Zeile, 2 = Spalte
  holder.i ; Index oder -1
  shown.i
  fills.i
  margin.q
  gap.q
  x.q : y.q : w.q : h.q
  List items.ITEM()
EndStructure

Global Dim nodes.NODE(399), NodeCount, ViewW.q, ViewH.q, Zoom = 100

Procedure.q Limit(value.q)
  If value < 0 : ProcedureReturn 0 : EndIf
  If value > 65535 : ProcedureReturn 65535 : EndIf
  ProcedureReturn value
EndProcedure

Procedure ModelShown(n)
  Protected result, NewList copy.ITEM()
  If n < 0 : ProcedureReturn #True : EndIf
  If nodes(n)\kind = 0 : ProcedureReturn nodes(n)\shown : EndIf
  CopyList(nodes(n)\items(), copy())
  ForEach copy()
    If copy()\node >= 0 And ModelShown(copy()\node) : result = #True : EndIf
  Next
  ProcedureReturn result
EndProcedure

Procedure ModelArrange(n)
  Protected NewList copy.ITEM(), rest.q, total.q, sum.q, count, position.q, before.q, after.q, k
  CopyList(nodes(n)\items(), copy())
  ForEach copy()
    If ModelShown(copy()\node) : count + 1 : rest - copy()\size : total + copy()\grow : Else : DeleteElement(copy()) : EndIf
  Next
  If nodes(n)\kind = 1 : rest + nodes(n)\w : position = nodes(n)\x : Else : rest + nodes(n)\h : position = nodes(n)\y : EndIf
  rest - (count - 1) * nodes(n)\gap
  If rest < 0 : rest = 0 : EndIf
  ForEach copy()
    before = 0 : after = 0
    If total : before = rest * sum / total : sum + copy()\grow : after = rest * sum / total : EndIf
    k = copy()\node
    If k >= 0
      nodes(k)\x = nodes(n)\x : nodes(k)\y = nodes(n)\y : nodes(k)\w = nodes(n)\w : nodes(k)\h = nodes(n)\h
      If nodes(n)\kind = 1
        nodes(k)\x = position : nodes(k)\w = copy()\size + after - before
      Else
        nodes(k)\y = position : nodes(k)\h = copy()\size + after - before
      EndIf
      If nodes(k)\kind : ModelArrange(k) : EndIf
    EndIf
    position + copy()\size + after - before + nodes(n)\gap
  Next
EndProcedure

Procedure ModelUpdate(n)
  If n < 0 : ProcedureReturn : EndIf
  While nodes(n)\holder >= 0 : n = nodes(n)\holder : Wend
  If nodes(n)\w Or nodes(n)\h : ModelArrange(n) : EndIf
EndProcedure

Procedure ModelPlace(n, x.q, y.q, w.q, h.q)
  If w < 0 : w = 0 : EndIf
  If h < 0 : h = 0 : EndIf
  nodes(n)\x = x : nodes(n)\y = y : nodes(n)\w = w : nodes(n)\h = h
  If nodes(n)\kind : ModelArrange(n) : EndIf
EndProcedure

Procedure ModelFill(n)
  ModelPlace(n, nodes(n)\margin, nodes(n)\margin, ViewW * 100 / Zoom - 2 * nodes(n)\margin, ViewH * 100 / Zoom - 2 * nodes(n)\margin)
EndProcedure

Procedure ModelHeight(n)
  Protected NewList copy.ITEM(), best, k
  CopyList(nodes(n)\items(), copy())
  ForEach copy()
    If copy()\node >= 0 And nodes(copy()\node)\kind : k = ModelHeight(copy()\node) : If k > best : best = k : EndIf : EndIf
  Next
  ProcedureReturn best + 1
EndProcedure

Procedure.q Scaled(value.q, dpi)
  ProcedureReturn Round(value * dpi * Zoom / 9600.0 + 0.5, #PB_Round_Down)
EndProcedure

; Vergleicht alle Controls mit dem Modell, Ergebnis: Beschreibung des ersten Unterschieds
Procedure.s ModelCompare(dpi)
  Protected i, expected$
  For i = 0 To NodeCount - 1
    If nodes(i)\handle
      expected$ = Str(Scaled(nodes(i)\x, dpi)) + "," + Str(Scaled(nodes(i)\y, dpi)) + "," + Str(Scaled(nodes(i)\x + nodes(i)\w, dpi)) + "," + Str(Scaled(nodes(i)\y + nodes(i)\h, dpi))
      If BoxOf(nodes(i)\handle) <> expected$ : ProcedureReturn "Eintrag " + Str(i) + " ist " + BoxOf(nodes(i)\handle) + " statt " + expected$ : EndIf
    EndIf
  Next
EndProcedure

Procedure.s RandomTree(seed, steps)
  Protected i, a, b, k, up, result, expected, size, grow, dpi = 96, problem$
  Protected x, y, w, h
  RandomSeed(seed) : NodeCount = 0 : ViewW = 500 : ViewH = 300 : Zoom = 100
  Dim nodes.NODE(399)
  view = AUI::ViewCreate(WindowID(0), 0, 0, 500, 300) : AUI::TestSetDpi(view, 96)
  For i = 1 To steps
    a = Random(NodeCount) : b = Random(NodeCount) ; NodeCount selbst gibt es nicht
    size = Random(80) - 5 : grow = Random(4) - 1
    Select Random(19)
      Case 0 To 4
        If NodeCount < 399
          k = Random(4) : If k > 2 : k = 0 : EndIf
          nodes(NodeCount)\kind = k : nodes(NodeCount)\holder = -1 : nodes(NodeCount)\shown = #True
          nodes(NodeCount)\gap = Limit(size)
          Select k
            Case 0 : nodes(NodeCount)\handle = Button()
            Case 1 : nodes(NodeCount)\handle = AUI::RowCreate(view, size)
            Case 2 : nodes(NodeCount)\handle = AUI::ColumnCreate(view, size)
          EndSelect
          NodeCount + 1
        EndIf
      Case 5 To 10
        expected = Bool(nodes(a)\handle And nodes(b)\handle And nodes(a)\kind)
        If expected
          If nodes(b)\holder >= 0 : expected = #False : EndIf
          k = 1 : up = a
          While up >= 0 : If up = b : expected = #False : EndIf : up = nodes(up)\holder : k + 1 : Wend
          If nodes(b)\kind And k - 1 + ModelHeight(b) > 32 : expected = #False : EndIf
        EndIf
        result = AUI::LayoutAdd(nodes(a)\handle, nodes(b)\handle, size, grow)
        If result <> expected : problem$ = "LayoutAdd liefert " + Str(result) : EndIf
        If expected
          AddElement(nodes(a)\items()) : nodes(a)\items()\node = b : nodes(a)\items()\size = Limit(size) : nodes(a)\items()\grow = Limit(grow)
          nodes(b)\holder = a : nodes(b)\fills = #False
          ModelUpdate(a)
        EndIf
      Case 11
        If nodes(a)\kind And nodes(a)\handle
          AUI::LayoutSpace(nodes(a)\handle, size, grow)
          AddElement(nodes(a)\items()) : nodes(a)\items()\node = -1 : nodes(a)\items()\size = Limit(size) : nodes(a)\items()\grow = Limit(grow)
          ModelUpdate(a)
        EndIf
      Case 12, 13
        If nodes(a)\kind = 0 And nodes(a)\handle
          nodes(a)\shown = Random(1) : AUI::ControlShow(nodes(a)\handle, nodes(a)\shown)
          ModelUpdate(nodes(a)\holder)
        EndIf
      Case 14
        If nodes(a)\handle And Random(2) = 0
          AUI::ObjectFree(nodes(a)\handle) : nodes(a)\handle = 0
          ForEach nodes(a)\items() : If nodes(a)\items()\node >= 0 : nodes(nodes(a)\items()\node)\holder = -1 : EndIf : Next
          ClearList(nodes(a)\items())
          up = nodes(a)\holder : nodes(a)\holder = -1
          If up >= 0
            ForEach nodes(up)\items() : If nodes(up)\items()\node = a : DeleteElement(nodes(up)\items()) : EndIf : Next
            ModelUpdate(up)
          EndIf
        EndIf
      Case 15
        ViewW = Random(700) - 20 : ViewH = Random(500) - 20 : AUI::ViewResize(view, 0, 0, ViewW, ViewH)
        If ViewW < 0 : ViewW = 0 : EndIf
        If ViewH < 0 : ViewH = 0 : EndIf
        For k = 0 To NodeCount - 1 : If nodes(k)\fills And nodes(k)\handle : ModelFill(k) : EndIf : Next
      Case 16, 17
        If nodes(a)\kind And nodes(a)\handle
          result = AUI::LayoutFill(nodes(a)\handle, size)
          If result <> Bool(nodes(a)\holder < 0) : problem$ = "LayoutFill liefert " + Str(result) : EndIf
          If nodes(a)\holder < 0 : nodes(a)\fills = #True : nodes(a)\margin = Limit(size) : ModelFill(a) : EndIf
        EndIf
      Case 18
        If nodes(a)\handle
          x = Random(200) - 50 : y = Random(200) - 50 : w = Random(400) - 20 : h = Random(400) - 20
          AUI::ControlResize(nodes(a)\handle, x, y, w, h) : nodes(a)\fills = #False : ModelPlace(a, x, y, w, h)
        EndIf
      Case 19
        If Random(1)
          dpi = 96 + Random(8) * 24 : AUI::TestSetDpi(view, dpi)
        Else ; füllt neu
          Zoom = Random(400, 25) : AUI::ViewSetZoom(view, Zoom)
          For k = 0 To NodeCount - 1 : If nodes(k)\fills And nodes(k)\handle : ModelFill(k) : EndIf : Next
        EndIf
    EndSelect
    If problem$ = "" : problem$ = ModelCompare(dpi) : EndIf
    If problem$ : ProcedureReturn "Folge " + Str(seed) + ", Schritt " + Str(i) + ": " + problem$ : EndIf
  Next
  If seed & 1 : Pump() : EndIf ; einmal zeichnen
  AUI::ObjectFree(view)
EndProcedure

; Ruft ThemeSet auf, während ViewCreate noch läuft
Procedure ThemeDuringCreate(window, message, wParam, lParam)
  If message = #WM_PARENTNOTIFY And wParam & $FFFF = #WM_CREATE : ThreadResult = AUI::ThemeSet(1) : EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Define a, b, c, d, i, k, n, ok, row, column, inner, other, before, error, value, detail$, thread, foreign
Define *light = AllocateMemory(#Wide * #High * 4), *dark = AllocateMemory(#Wide * #High * 4)

; --- Fehler ---

OpenTestWindow(0, #W, #H)
Check(Bool(AUI::RowCreate(1, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_NotInitialized), "RowCreate ohne Init")
Check(Bool(AUI::ThemeSet(1) = 0 And AUI::LastError() = AUI::#ErrorCode_NotInitialized), "ThemeSet ohne Init")
Check(Bool(AUI::ThemeGet() = 0 And AUI::LastError() = AUI::#ErrorCode_NotInitialized), "ThemeGet ohne Init")
Check(Bool(AUI::ThemeBackground() = 0 And AUI::LastError() = AUI::#ErrorCode_NotInitialized), "ThemeBackground ohne Init")
AUI::Init()
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
other = AUI::ViewCreate(WindowID(0), 0, 420, 100, 100)
row = AUI::RowCreate(view, 10) : column = AUI::ColumnCreate(view, 5) : a = Button()
Check(Bool(row And column And AUI::LastError() = 0), "RowCreate und ColumnCreate")

Check(Bool(AUI::RowCreate(0, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_InvalidHandle), "RowCreate mit falschem Handle")
Check(Bool(AUI::ColumnCreate(a, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "ColumnCreate mit einem Control statt der View")
Check(Bool(AUI::LayoutAdd(a, a, 0, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "LayoutAdd: kein Layout")
Check(Bool(AUI::LayoutAdd(row, 0, 0, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_InvalidHandle), "LayoutAdd: falsches Control")
Check(Bool(AUI::LayoutAdd(row, view, 0, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "LayoutAdd: View als Control")
Check(Bool(AUI::LayoutAdd(0, a, 0, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_InvalidHandle), "LayoutAdd: falsches Layout")
Check(Bool(AUI::LayoutSpace(a, 0, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "LayoutSpace: kein Layout")
Check(Bool(AUI::LayoutFill(a, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "LayoutFill: kein Layout")
Check(Bool(AUI::ControlShow(row, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "ControlShow für ein Layout")
Check(Bool(AUI::ControlEnable(row, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "ControlEnable für ein Layout")
Check(Bool(AUI::ControlFocus(row) = 0 And AUI::LastError() = AUI::#ErrorCode_NotFocusable), "ControlFocus für ein Layout")
Check(Bool(AUI::ControlSetText(row, "x") = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "ControlSetText für ein Layout")
Check(Bool(AUI::ControlSetValue(row, 1) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "ControlSetValue für ein Layout")
Check(Bool(AUI::TextFieldSelect(row, 0, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "TextFieldSelect für ein Layout")
CheckConflict(AUI::LayoutAdd(row, row, 0, 0), "LayoutAdd: Layout in sich selbst")
foreign = AUI::ButtonCreate(other, 0, 0, 10, 10, "")
CheckConflict(AUI::LayoutAdd(row, foreign, 0, 0), "LayoutAdd: Control einer anderen View")
CheckQuad(AUI::LayoutAdd(row, a, 0, 0), 1, "LayoutAdd")
CheckConflict(AUI::LayoutAdd(row, a, 0, 0), "LayoutAdd: zweimal dasselbe Control")
CheckConflict(AUI::LayoutAdd(column, a, 0, 0), "LayoutAdd: Control in zwei Layouts")
CheckQuad(AUI::LayoutAdd(column, row, 0, 0), 1, "LayoutAdd: Zeile in Spalte")
CheckConflict(AUI::LayoutAdd(row, column, 0, 0), "LayoutAdd: Kreis")
CheckConflict(AUI::LayoutFill(row, 0), "LayoutFill: Layout in einem Layout")
thread = CreateThread(@ForeignThread(), column) : WaitThread(thread)
CheckQuad(ThreadResult, 0, "Aufrufe aus einem fremden Thread")
AUI::ObjectFree(row) : AUI::ObjectFree(column)

; 32 Ebenen, von innen und von außen gebaut
For k = 0 To 1
  ok = #True : n = AUI::RowCreate(view, 0) : inner = n
  For i = 2 To 32
    row = AUI::ColumnCreate(view, 0)
    If k : value = AUI::LayoutAdd(row, n, 0, 1) : n = row : Else : value = AUI::LayoutAdd(inner, row, 0, 1) : inner = row : EndIf
    If value = 0 : ok = #False : EndIf
  Next
  Check(ok, "32 Ebenen, " + StringField("von außen,von innen", k + 1, ",") + " gebaut")
  row = AUI::RowCreate(view, 0)
  CheckConflict(AUI::LayoutAdd(row, n, 0, 1), "33. Ebene außen")
  CheckConflict(AUI::LayoutAdd(inner, row, 0, 1), "33. Ebene innen")
  a = Button() : AUI::LayoutAdd(inner, a, 0, 1) : AUI::LayoutFill(n, 7)
  CheckBox(a, "7,7,593,393", "Control in der 32. Ebene")
  AUI::ObjectFree(view) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
Next

; Eine tiefe und danach eine flache Verschachtelung: Es zählt die tiefste
row = AUI::RowCreate(view, 0) : n = row
For i = 2 To 32 : inner = AUI::RowCreate(view, 0) : If i = 32 : a = inner : Else : AUI::LayoutAdd(n, inner, 0, 1) : n = inner : EndIf : Next
AUI::LayoutAdd(row, a, 0, 1) : column = AUI::ColumnCreate(view, 0) : inner = AUI::ColumnCreate(view, 0)
CheckQuad(AUI::LayoutAdd(column, row, 0, 1), 1, "32. Ebene neben einer flachen")
CheckConflict(AUI::LayoutAdd(inner, column, 0, 1), "33. Ebene neben einer flachen")
AUI::ObjectFree(view) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)

; --- Anordnen ---

row = AUI::RowCreate(view, 10) : a = Button() : b = Button() : c = Button()
AUI::ControlResize(a, 1, 2, 3, 4)
AUI::LayoutAdd(row, a, 100, 0) : AUI::LayoutAdd(row, b, 0, 1) : AUI::LayoutAdd(row, c, 50, 2)
CheckBox(a, "1,2,4,6", "ohne Platz ordnet das Layout noch nichts an")
CheckQuad(AUI::LayoutFill(row, 20), 1, "LayoutFill")
CheckBox(row, "20,20,580,380", "LayoutFill mit Rand")
CheckBox(a, "20,20,120,380", "feste Breite") ; frei: 560 - 20 - 150 = 390
CheckBox(b, "130,20,260,380", "ein Anteil von drei")
CheckBox(c, "270,20,580,380", "Mindestbreite und zwei Anteile von drei")
AUI::ViewResize(view, 0, 0, 500, 300)
CheckBox(c, "236,20,480,280", "ViewResize ordnet neu an")
AUI::ControlShow(b, #False)
CheckBox(c, "130,20,480,280", "ein verstecktes Control belegt keinen Platz")
AUI::ControlShow(b, #True)
CheckBox(c, "236,20,480,280", "wieder sichtbar")
AUI::ObjectFree(a)
CheckBox(b, "20,20,153,280", "nach ObjectFree rücken die anderen nach")
AUI::ViewResize(view, 0, 0, 60, 30)
CheckBox(c, "30,20,80,20", "zu wenig Platz: Mindestgröße bleibt, Rest ragt hinaus")
AUI::ViewResize(view, 0, 0, #Wide, #High)
AUI::ControlResize(row, 5, 6, 200, 30)
CheckBox(c, "61,6,205,36", "ControlResize verschiebt das Layout mit Inhalt")
AUI::ViewResize(view, 0, 0, 500, 300)
CheckBox(row, "5,6,205,36", "danach folgt es der View nicht mehr")
AUI::ObjectFree(row)
CheckBox(c, "61,6,205,36", "ObjectFree des Layouts lässt die Controls stehen")
row = AUI::RowCreate(view, 0) : CheckQuad(AUI::LayoutAdd(row, c, 0, 1), 1, "danach passen sie in ein neues")
AUI::LayoutSpace(row, 2147483647, 0) : AUI::ControlResize(row, 2147483647, 0, 2147483647, 10)
AUI::LayoutAdd(row, b, 2147483647, 2147483647)
Check(Bool(AUI::TestGet(b, 1) = 1 << 26 And AUI::TestGet(b, 3) = 1 << 26), "Grenzwerte laufen nicht über", BoxOf(b))
AUI::ObjectFree(row) : AUI::ObjectFree(b) : AUI::ObjectFree(c)

row = AUI::RowCreate(view, 100000) : a = Button() : b = Button() : c = Button()
AUI::LayoutAdd(row, a, 100000, 65535) : AUI::LayoutAdd(row, b, 0, 100000) : AUI::LayoutAdd(row, c, 0, 0) : AUI::ControlResize(row, 0, 0, 3 * 65535 + 200, 10)
CheckBox(a, "0,0,65635,10", "Größe und Anteil enden bei 65535")
CheckBox(b, "131170,0,131270,10", "der Abstand auch")
AUI::ObjectFree(row) : AUI::ObjectFree(a) : AUI::ObjectFree(b) : AUI::ObjectFree(c)

; Leere Layouts fallen samt Abstand weg, Zwischenräume zählen dabei nicht
column = AUI::ColumnCreate(view, 10) : row = AUI::RowCreate(view, 0) : a = Button() : b = Button()
AUI::LayoutAdd(column, row, 30, 0) : AUI::LayoutAdd(column, a, 0, 1) : AUI::LayoutSpace(row, 5, 0) : AUI::LayoutFill(column, 0)
CheckBox(a, "0,0,500,300", "eine Zeile nur mit Zwischenraum fällt weg")
AUI::LayoutAdd(row, b, 20, 0)
CheckBox(a, "0,40,500,300", "mit einem Control belegt sie Platz")
CheckBox(b, "5,0,25,30", "Zwischenraum davor")
AUI::ControlShow(b, #False) : CheckBox(a, "0,0,500,300", "ist es versteckt, fällt sie wieder weg")
AUI::ObjectFree(column) : AUI::ObjectFree(row) : AUI::ObjectFree(a) : AUI::ObjectFree(b)

; Maus und Tastatur gehen durch das Layout hindurch, auch wenn es zuletzt entstand
AUI::ViewResize(view, 0, 0, #Wide, #High)
a = Button() : b = Button() : row = AUI::RowCreate(view, 10)
AUI::LayoutAdd(row, a, 100, 0) : AUI::LayoutAdd(row, b, 100, 0) : AUI::ControlResize(row, 0, 0, 400, 40)
Clicks = 0 : Click(150, 20) : CheckEvents(1, AUI::#Event_Click, b, "Klick auf ein Control im Layout")
Click(300, 20) : CheckEvents(0, 0, 0, "Klick in die leere Fläche")
Shot() : AUI::TestGet(a, 5)
AUI::LayoutSpace(row, 10, 0) : CheckQuad(GetUpdateRect_(window, 0, 0), 0, "Ändert sich keine Lage, wird nichts neu gezeichnet")
AUI::ObjectFree(view)

ok = #True : detail$ = ""
For i = 1 To 40 * #ROUNDS
  detail$ = RandomTree(i, 150) : If detail$ : ok = #False : Break : EndIf
Next
Check(ok, Str(6000 * #ROUNDS) + " zufällige Änderungen gleich dem Modell", ": " + detail$)

; --- Speichermangel ---

view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
AUI::TestFailAlloc(1) : a = AUI::RowCreate(view, 0) : error = AUI::LastError() : AUI::TestFailAlloc(0)
Check(Bool(a = 0 And error = AUI::#ErrorCode_OutOfMemory), "Speichermangel bei RowCreate")
row = AUI::RowCreate(view, 0) : a = Button() : before = AUI::TestCounter(0)
AUI::TestFailAlloc(1) : k = AUI::LayoutAdd(row, a, 0, 1) : error = AUI::LastError() : AUI::TestFailAlloc(0)
Check(Bool(k = 0 And error = AUI::#ErrorCode_OutOfMemory And AUI::TestCounter(0) = before), "Speichermangel bei LayoutAdd")
AUI::TestFailAlloc(1) : k = AUI::LayoutSpace(row, 0, 1) : error = AUI::LastError() : AUI::TestFailAlloc(0)
Check(Bool(k = 0 And error = AUI::#ErrorCode_OutOfMemory And AUI::TestCounter(0) = before), "Speichermangel bei LayoutSpace")
CheckQuad(AUI::LayoutAdd(row, a, 0, 1), 1, "danach klappt es")
AUI::LayoutSpace(row, 1, 1) : AUI::ObjectFree(row) : CheckQuad(AUI::TestCounter(0), before - 1, "ObjectFree gibt alle Einträge frei")
CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")

; --- Design ---

AUI::Init()
value = GetSysColor_(#COLOR_BTNFACE)
Check(Bool(AUI::ThemeGet() = AUI::#Theme_Light And AUI::LastError() = 0 And AUI::ThemeBackground() = value), "nach Init gilt das helle Design")
CheckQuad(AUI::ThemeSet(AUI::#Theme_Dark), 1, "ThemeSet vor der ersten View")
CheckQuad(AUI::ThemeGet(), AUI::#Theme_Dark, "ThemeGet")
CheckQuad(AUI::ThemeBackground(), RGB($20, $20, $20), "ThemeBackground")
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
other = AUI::ViewCreate(WindowID(0), 610, 0, 100, 100)
AUI::ButtonCreate(view, 10, 10, 100, 30, "") : AUI::ControlEnable(AUI::ButtonCreate(view, 120, 10, 100, 30, ""), 0)
a = AUI::CheckboxCreate(view, 10, 50, 100, 30, "") : AUI::ControlSetValue(a, 1) : AUI::CheckboxCreate(view, 120, 50, 100, 30, "")
b = AUI::SwitchCreate(view, 10, 90, 100, 30, "") : AUI::ControlSetValue(b, 1) : AUI::SwitchCreate(view, 120, 90, 100, 30, "")
AUI::SliderCreate(view, 10, 130, 100, 30, 0, 10) : c = AUI::ProgressCreate(view, 10, 170, 100, 10, 0, 10) : AUI::ControlSetValue(c, 5)
d = AUI::TextFieldCreate(view, 10, 190, 200, 30, "Text mm") : AUI::LabelCreate(view, 10, 230, 200, 30, "Beschriftung", 0)
Ground = $202020 : ShotAway() : CopyMemory(*Image, *dark, #Wide * #High * 4)
CheckPixel(300, 300, #Ground, "dunkler Hintergrund")
CheckPixel(20, 25, $343434, "Button") : CheckPixel(60, 10, $555555, "Rahmen des Buttons") : CheckPixel(130, 25, $2A2A2A, "gesperrter Button")
CheckPixel(16, 60, $60CDFF, "Checkbox an") : CheckPixel(133, 65, $343434, "Checkbox aus") : CheckPixel(133, 56, $9E9E9E, "Rahmen der Checkbox")
CheckPixel(25, 105, $60CDFF, "Schalter an") : CheckPixel(44, 105, $1B1B1B, "Knopf darin") : CheckPixel(134, 105, $9E9E9E, "Knopf im ausgeschalteten Schalter")
CheckPixel(20, 145, $60CDFF, "Kern des Sliders") : CheckPixel(80, 145, $5C5C5C, "Schiene") : CheckPixel(30, 175, $60CDFF, "Fortschritt") : CheckPixel(90, 175, $5C5C5C, "Rest")
CheckPixel(150, 205, $2B2B2B, "Textfeld") : CheckPixel(100, 190, $9E9E9E, "Rahmen des Textfelds")
For k = 0 To 1 ; der hellste Punkt der Schrift
  n = 0 : value = 0
  For i = 0 To 199 * 26 : value = Pixel(12 + i % 190, 193 + k * 40 + i / 200) & $FF : If value > n : n = value : EndIf : Next
  Check(Bool(n > $D0), StringField("Text im Textfeld,Label", k + 1, ",") + ": helle Schrift", ": " + Hex(n))
Next
Mouse(view, #WM_MOUSEMOVE, 20, 25) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(20, 25, $2F4250, "Maus über dem Button")
Mouse(view, #WM_LBUTTONDOWN, 20, 25) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(20, 25, $27506B, "Button gedrückt") : Mouse(view, #WM_LBUTTONUP, 20, 25)
AUI::ControlFocus(d) : AUI::TextFieldSelect(d, 0, 7) : ShotAway() : HideCaret_(0)
n = 0 : k = 0 : For i = 12 To 60 : If Pixel(i, 200) = $60CDFF : n + 1 : EndIf : If Pixel(i, 205) & $FF < $50 : k + 1 : EndIf : Next
Check(Bool(n > 10), "Auswahl im Textfeld", ": " + Str(n)) : Check(Bool(k > 2), "dunkle Schrift in der Auswahl", ": " + Str(k))
CheckPixel(100, 190, $60CDFF, "Fokusrahmen des Textfelds")
AUI::ControlFocus(a) : ShotAway()

UpdateWindow_(AUI::ViewWindow(other)) : AUI::ThemeSet(AUI::#Theme_Light)
Check(Bool(GetUpdateRect_(window, 0, 0) And GetUpdateRect_(AUI::ViewWindow(other), 0, 0)), "ThemeSet zeichnet alle Views neu")
CheckQuad(AUI::ThemeGet(), AUI::#Theme_Light, "wieder hell")
value = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(value), Green(value), Red(value)) : ShotAway()
CheckPixel(300, 300, #Ground, "heller Hintergrund") : CheckPixel(20, 25, #Fill, "Button hell") : CheckPixel(16, 60, #Accent, "Checkbox hell") : CheckPixel(150, 205, #White, "Textfeld hell")
n = 0 : For i = 0 To 12 * 12 - 1 : If Pixel(17 + i % 12, 59 + i / 12) >> 16 > $B0 : n + 1 : EndIf : Next : Check(Bool(n > 3), "heller Haken in der hellen Checkbox", ": " + Str(n))
CopyMemory(*Image, *light, #Wide * #High * 4)
AUI::ThemeSet(-5) : CheckQuad(AUI::ThemeGet(), AUI::#Theme_Dark, "jeder andere Wert zählt wie dunkel") : AUI::ThemeSet(0) : ShotAway()
Check(CompareMemory(*Image, *light, #Wide * #High * 4), "hin und zurück ergibt dasselbe Bild")
AUI::ThemeSet(1) : AUI::ObjectFree(other) : AUI::ObjectFree(view) : CheckQuad(AUI::ThemeGet(), 1, "das Design bleibt ohne View bestehen")
CheckQuad(AUI::Shutdown(), 0, "Shutdown im dunklen Design: kein Leck")
AUI::Init() : CheckQuad(AUI::ThemeGet(), 0, "nach Shutdown und Init wieder hell")
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
AUI::ButtonCreate(view, 10, 10, 100, 30, "") : ShotAway() : CheckPixel(20, 25, #Fill, "auch die Farben") : CheckPixel(300, 300, #Ground, "und der Hintergrund")
OpenTestWindow(1, 200, 100) : Pump() : ThreadResult = 0
SetWindowCallback(@ThemeDuringCreate(), 0) : a = AUI::ViewCreate(WindowID(0), 0, 0, 10, 10) : SetWindowCallback(0, 0)
CheckQuad(ThreadResult, 1, "ThemeSet, während ViewCreate läuft") : CheckQuad(GetUpdateRect_(WindowID(1), 0, 0), 0, "fremde Fenster bleiben dabei unberührt")
AUI::Shutdown()

CheckAllFunctions("Font,Animation,Drop,Drag,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,ThemeHighContrast,ThemeIsDark,ThemeSetColor,ThemeGetColor,ThemeContrast,ThemeTitleBar,List,Combo,Menu,ScrollArea,Option,Board,Image,Picture,ErrorSet,Test,Version,Event,View,Label,Checkbox,Switch,Slider,Progress,Control,TextField,Table,Editor")
TestEnd()
