; TableTests.pb - prüft die Tabelle: Spalten, Zellen, Sortieren, Breite ziehen, waagerechtes Scrollen, Bild
;
; Ein Modell in PureBasic rechnet bei zufälligen Änderungen Zeilen, Reihenfolge, Auswahl und Stelle mit. Für das
; Bild baut es dieselbe Tabelle neu auf, ohne sie zu sortieren. Hilfen stehen in Window.pbi und Control.pbi.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 6
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261224
CompilerEndIf

#Row = 28 : #Bar = 14 : #Head = 30 : #Frame = 2 ; aus list.inc, bar.inc und table.inc
#Enabled = 2 : #Covered = 128 ; aus widget.inc
#Left = 50 : #Top = 40 ; Ecke der Tabelle
#Cells = 4 ; Spalten im Modell

Structure Row
  c.s[#Cells]
  id.i
  chosen.l
EndStructure

Global Other, ThreadResult, Wheels, Lines, Notch, Dpi = 96, Zoom = 100, Picture, *Copy = AllocateMemory(#Wide * #High * 4)
Global Dim M.Row(400), Dim W(#Cells - 1), Dim F(#Cells - 1), Count, Value, Top, Scroll, Width, Height, Multi, Sorted, Descending, Id

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure.s BoxOf(handle)
  ProcedureReturn Str(AUI::TestGet(handle, 1)) + "," + Str(AUI::TestGet(handle, 2)) + "," + Str(AUI::TestGet(handle, 3)) + "," + Str(AUI::TestGet(handle, 4))
EndProcedure

; Eine Spalte von oben nach unten
Procedure.s Down(table, column)
  Protected i, all$
  For i = 0 To AUI::ListCount(table) - 1 : all$ + AUI::TableGetText(table, i, column) + "|" : Next
  ProcedureReturn all$
EndProcedure

; Eine Zeile von links nach rechts
Procedure.s Across(table, row)
  Protected i, all$
  For i = 0 To AUI::TableColumnCount(table) - 1 : all$ + AUI::TableGetText(table, row, i) + "|" : Next
  ProcedureReturn all$
EndProcedure

; Füllt eine Tabelle mit einer Spalte aus einer Liste mit |
Procedure Fill(table, items$)
  Protected i
  AUI::ListClear(table)
  For i = 1 To CountString(items$, "|") : AUI::ListAdd(table, StringField(items$, i, "|")) : AUI::ListSetData(table, i - 1, i) : Next
EndProcedure

Procedure Turn(message, delta, keys, x, y)
  Protected point.POINT
  point\x = x : point\y = y : ClientToScreen_(window, @point)
  SendMessage_(window, message, (delta & $FFFF) << 16 | keys, (point\x & $FFFF) | (point\y & $FFFF) << 16)
EndProcedure

Procedure Callback(hwnd, message, wParam, lParam)
  If message = #WM_MOUSEWHEEL Or message = #WM_MOUSEHWHEEL : Wheels + 1 : EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

; Helligkeit des dunkelsten Pixels, 0 bis 765
Procedure Darkest(left, top, right, bottom)
  Protected x, y, c, result = 765
  For y = top To bottom - 1 : For x = left To right - 1 : c = Pixel(x, y) : c = c & 255 + c >> 8 & 255 + c >> 16 : If c < result : result = c : EndIf : Next : Next
  ProcedureReturn result
EndProcedure

; Ein Ausschnitt als Text
Procedure.s Dots(left, top, right, bottom)
  Protected x, y, a$
  For y = top To bottom - 1 : For x = left To right - 1 : If Pixel(x, y) = #White : a$ + "." : Else : a$ + "#" : EndIf : Next : Next
  ProcedureReturn a$
EndProcedure

Procedure CheckWheels(count, name$)
  Check(Bool(Wheels = count), name$, ": " + Str(Wheels) + " weitergegeben") : Wheels = 0
EndProcedure

Procedure ForeignThread(table)
  ThreadResult = AUI::TableCreate(view, 0, 0, 10, 10) + AUI::TableAddColumn(table, "x", 10, 0) + AUI::TableColumnCount(table) + AUI::TableSetColumnTitle(table, 0, "x") + AUI::TableSetColumnWidth(table, 0, 9) + AUI::TableGetColumnWidth(table, 0)
  ThreadResult + AUI::TableSetText(table, 0, 0, "x") + Len(AUI::TableGetText(table, 0, 0)) + AUI::TableSort(table, 0, 0) + AUI::TableSortedBy(table) + AUI::TableIsDescending(table) + AUI::ListSetData(table, 0, 1) + AUI::ListGetData(table, 0)
  If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -99 : EndIf
EndProcedure

Procedure.i Least(a, b) : If a < b : ProcedureReturn a : EndIf : ProcedureReturn b : EndProcedure
Procedure.i Most(a, b) : If a > b : ProcedureReturn a : EndIf : ProcedureReturn b : EndProcedure

Procedure Scaled(value)
  ProcedureReturn Round(value * Dpi * Zoom / 9600.0 + 0.5, #PB_Round_Down)
EndProcedure

; --- Modell ---

Procedure Total()
  Protected i, sum
  For i = 0 To #Cells - 1 : sum + W(i) : Next
  ProcedureReturn sum
EndProcedure

; Welche Leisten es gibt: 1 = senkrecht, 2 = waagerecht. So lange, bis sich nichts mehr ändert
Procedure Bars()
  Protected bars, last = -1
  While bars <> last
    last = bars
    If Count * #Row > Height - #Head - 2 * #Frame - Bool(bars & 2) * (#Bar - #Frame) : bars | 1 : EndIf
    If Total() > Width - 2 * #Frame - Bool(bars & 1) * (#Bar - #Frame) : bars | 2 : EndIf
  Wend
  ProcedureReturn bars
EndProcedure

Procedure Page()
  ProcedureReturn Most(0, Height - #Head - 2 * #Frame - Bool(Bars() & 2) * (#Bar - #Frame))
EndProcedure

Procedure Limit()
  Top = Most(0, Least(Top, Count * #Row - Page()))
  Scroll = Most(0, Least(Scroll, Total() - Width + 2 * #Frame + Bool(Bars() & 1) * (#Bar - #Frame)))
EndProcedure

Procedure Reveal()
  Limit()
  If Value >= 0 : Top = Least(Most(Top, (Value + 1) * #Row - Page()), Value * #Row) : EndIf
EndProcedure

; Linke Kante einer Spalte in Pixeln
Procedure Side(column)
  Protected i, x = #Frame - Scroll
  For i = 0 To column - 1 : x + W(i) : Next
  ProcedureReturn Scaled(#Left) + Scaled(x)
EndProcedure

Procedure Choose(row)
  Protected i
  Value = Most(-1, Least(row, Count - 1))
  For i = 0 To Count - 1 : M(i)\chosen = Bool(i = Value) : Next
  Reveal()
EndProcedure

; Texte sind ein Buchstabe und eine Zahl, Zahlen stehen mit Komma oder Punkt: Beides vergleicht das Modell leicht selbst
Procedure.d Weight(text$, number)
  Protected value.d
  If number
    If text$ = "" Or text$ = "keine" : ProcedureReturn -1e9 : EndIf
    ProcedureReturn ValD(ReplaceString(text$, ",", "."))
  EndIf
  If text$ = "" : ProcedureReturn -1 : EndIf
  value = Asc(UCase(text$)) * 1000 + Val(Mid(text$, 2))
  ProcedureReturn value
EndProcedure

Procedure.s NewCell(column)
  Protected text$
  If Random(9) = 0 : If F(column) & AUI::#Column_Number And Random(1) : ProcedureReturn "keine" : EndIf : ProcedureReturn "" : EndIf
  If F(column) & AUI::#Column_Number
    text$ = StrD((Random(400) - 200) / 10, 1) : If Random(1) : text$ = ReplaceString(text$, ".", ",") : EndIf
  Else
    text$ = Chr(Random('D', 'A')) + Str(Random(12)) : If Random(1) : text$ = LCase(text$) : EndIf
  EndIf
  ProcedureReturn text$
EndProcedure

; Einfügen von links: langsam, aber eindeutig stabil
Procedure SortModel(column, down)
  Protected i, j, number = F(column) & AUI::#Column_Number, a.d, b.d, row.Row, focus, i2
  If Value >= 0 : focus = M(Value)\id : EndIf
  For i = 1 To Count - 1
    CopyStructure(@M(i), @row, Row) : a = Weight(row\c[column], number) : j = i - 1
    While j >= 0
      b = Weight(M(j)\c[column], number)
      If (down And b >= a) Or (down = 0 And b <= a) : Break : EndIf
      CopyStructure(@M(j), @M(j + 1), Row) : j - 1
    Wend
    CopyStructure(@row, @M(j + 1), Row)
  Next
  If Value >= 0 : For i2 = 0 To Count - 1 : If M(i2)\id = focus : Value = i2 : EndIf : Next : EndIf
  Sorted = column : Descending = down
  If Count > 1 : Reveal() : EndIf
EndProcedure

Procedure.s Joined(*row.Row)
  Protected i, all$ = *row\c[0]
  For i = 1 To #Cells - 1 : all$ + #LF$ + *row\c[i] : Next
  ProcedureReturn all$
EndProcedure

; Baut die Tabelle des Modells an derselben Stelle neu
Procedure Rebuild()
  Protected i, table = AUI::TableCreate(view, #Left, #Top, Width, Height)
  For i = 0 To #Cells - 1 : AUI::TableAddColumn(table, "Spalte " + i, W(i), F(i)) : Next
  AUI::TableSort(table, Sorted, Descending) : AUI::ListSetMultiSelect(table, Multi)
  For i = 0 To Count - 1 : AUI::ListAdd(table, Joined(@M(i))) : If M(i)\id % 5 = 0 : AUI::ListSetPicture(table, i, Picture) : EndIf : Next
  AUI::ControlSetValue(table, Value)
  If Multi : For i = 0 To Count - 1 : AUI::ListSelect(table, i, M(i)\chosen) : Next : EndIf
  AUI::ControlSetScrollX(table, Scroll) : AUI::TestScroll(table, Top)
  ProcedureReturn table
EndProcedure

; Ist das Bild gleich dem der neu gebauten?
Procedure.s Compare(table)
  Protected i, *a.Long, *b.Long, fresh, detail$
  AUI::ControlFocus(Other) : ShotAway() : CopyMemory(*Image, *Copy, #Wide * #High * 4)
  AUI::ControlShow(table, #False) : fresh = Rebuild() : ShotAway() : *a = *Copy : *b = *Image
  For i = 0 To #Wide * #High - 1
    If *a\l <> *b\l : detail$ = "Bild bei " + Str(i % #Wide) + "," + Str(i / #Wide) : Break : EndIf
    *a + 4 : *b + 4
  Next
  AUI::ObjectFree(fresh) : AUI::ControlShow(table, #True) : AUI::ControlFocus(table)
  ProcedureReturn detail$
EndProcedure

; Vergleicht alles, was sich abfragen lässt
Procedure.s Differs(table)
  Protected i, k
  If AUI::ListCount(table) <> Count : ProcedureReturn "Zeilen " + Str(AUI::ListCount(table)) : EndIf
  If AUI::ControlGetValue(table) <> Value Or AUI::TestList(table, 0) <> Top Or AUI::ControlGetScrollX(table) <> Scroll
    ProcedureReturn "Auswahl " + Str(AUI::ControlGetValue(table)) + " bei " + Str(AUI::ControlGetScrollX(table)) + "," + Str(AUI::TestList(table, 0)) + " statt " + Str(Value) + " bei " + Str(Scroll) + "," + Str(Top)
  EndIf
  If Bool(AUI::TestBar(table)) | Bool(AUI::TestAcross(table)) << 1 <> Bars() : ProcedureReturn "Leisten, erwartet " + Str(Bars()) : EndIf
  If AUI::TableSortedBy(table) <> Sorted Or AUI::TableIsDescending(table) <> Descending : ProcedureReturn "Pfeil" : EndIf
  For k = 0 To #Cells
    If AUI::TestTable(table, 4, k) <> Side(k) : ProcedureReturn "Kante der Spalte " + Str(k) : EndIf
    If k < #Cells And AUI::TableGetColumnWidth(table, k) <> W(k) : ProcedureReturn "Breite " + Str(AUI::TableGetColumnWidth(table, k)) + " statt " + Str(W(k)) : EndIf
  Next
  For i = 0 To Count - 1
    If AUI::ListGetData(table, i) <> M(i)\id : ProcedureReturn "Zeile " + Str(i) + " ist " + Str(AUI::ListGetData(table, i)) + " statt " + Str(M(i)\id) : EndIf
    If AUI::ListIsSelected(table, i) <> M(i)\chosen : ProcedureReturn "Auswahl der Zeile " + Str(i) : EndIf
    For k = 0 To #Cells - 1
      If AUI::TableGetText(table, i, k) <> M(i)\c[k] : ProcedureReturn "Text " + Str(i) + "," + Str(k) + ": " + AUI::TableGetText(table, i, k) + " statt " + M(i)\c[k] : EndIf
    Next
  Next
EndProcedure

Define table, list, first, a, b, c, i, j, k, n, x, y, ok, error, before, thread, detail$, text$, area, bar, second, start.q, box.RECT, sums.q, *first
Lines = 3 : SystemParametersInfo_(#SPI_GETWHEELSCROLLLINES, 0, @Lines, 0)
AUI::Init() : OpenTestWindow(0, #W, #H) : SetWindowCallback(@Callback(), 0)
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view)
AUI::TestSetDpi(view, 96) : Pump()
Ground = AUI::ThemeBackground() : Ground = Red(Ground) << 16 | Green(Ground) << 8 | Blue(Ground)
Other = AUI::ButtonCreate(view, 500, 10, 80, 30, "Anderes") : list = AUI::ListCreate(view, 500, 50, 80, 60)
Picture = AUISvg::Parse("<svg viewBox='0 0 16 16'><circle cx='8' cy='8' r='7' fill='#d33'/></svg>") : Check(Picture, "Bild für Zeilen")

; --- Spalten und Zellen ---

table = AUI::TableCreate(view, #Left, #Top, 300, 200) : Check(table, "TableCreate") : CheckQuad(AUI::TableColumnCount(table), 0, "ohne Spalten") : CheckQuad(AUI::TableSortedBy(table), -1, "nicht sortiert") : Shot() : Click(100, 55) : Click(100, 100)
AUI::ListAdd(table, "Berlin" + #LF$ + "3,5") : CheckText(AUI::ListGetText(table, 0), "Berlin", "Zeile vor der ersten Spalte") : CheckText(AUI::TableGetText(table, 0, 0), "", "die Spalte gibt es noch nicht") : CheckError(AUI::#ErrorCode_InvalidIndex, "TableGetText ohne Spalte")
CheckQuad(AUI::TableAddColumn(table, "Ort", 120, AUI::#Column_Left), 1, "TableAddColumn") : CheckQuad(AUI::TableAddColumn(table, "Zahl", 80, AUI::#Column_Right | AUI::#Column_Number), 2, "zweite Spalte") : CheckQuad(AUI::TableAddColumn(table, "Rest", 60, 0), 3, "dritte Spalte") : CheckQuad(AUI::TableColumnCount(table), 3, "TableColumnCount")
CheckText(Across(table, 0), "Berlin|3,5||", "Zellen") : CheckError(0, "eine fehlende Zelle ist kein Fehler") : AUI::ListAdd(table, "a" + #LF$ + #LF$ + "c" + #LF$ + "zu viel") : CheckText(Across(table, 1), "a||c|", "leere und überzählige Zellen") : AUI::ListAdd(table, "") : CheckText(Across(table, 2), "|||", "leere Zeile")
CheckQuad(AUI::TableAddColumn(table, "Vierte", 50, 0), 4, "vierte Spalte") : CheckText(Across(table, 1), "a||c|zu viel|", "die überzählige Zelle war noch da")
CheckQuad(AUI::TableSetText(table, 1, 1, "neu"), 1, "TableSetText") : CheckText(Across(table, 1), "a|neu|c|zu viel|", "in der Mitte") : AUI::TableSetText(table, 2, 3, "hinten") : CheckText(Across(table, 2), "|||hinten|", "fehlende Zellen davor entstehen") : AUI::TableSetText(table, 2, 3, "") : CheckText(Across(table, 2), "||||", "wieder leer") : AUI::TableSetText(table, 0, 0, "Köln" + #LF$ + "Süd") : CheckText(Across(table, 0), "Köln Süd|3,5|||", "Chr(10) in einer Zelle wird zum Leerzeichen")
CheckQuad(AUI::ListSetText(table, 0, "x" + #LF$ + "y"), 1, "ListSetText ändert die ganze Zeile") : CheckText(Across(table, 0), "x|y|||", "ganze Zeile") : AUI::ControlSetValue(table, 1) : CheckText(AUI::ControlGetText(table), "a", "ControlGetText ist die erste Spalte") : CheckQuad(AUI::TableSetText(table, 1, 0, LSet("", 4000, "lang ")), 1, "langer Text") : CheckQuad(Len(AUI::TableGetText(table, 1, 0)), 4000, "langer Text") : CheckText(AUI::TableGetText(table, 1, 3), "zu viel", "die übrigen Zellen bleiben") : Shot()
CheckText(AUI::TableGetText(table, 3, 0), "", "Zeile zu groß") : CheckError(AUI::#ErrorCode_InvalidIndex, "Zeile zu groß") : CheckText(AUI::TableGetText(table, -1, 0), "", "Zeile -1") : CheckError(AUI::#ErrorCode_InvalidIndex, "Zeile -1") : CheckText(AUI::TableGetText(table, 0, 4), "", "Spalte zu groß") : CheckError(AUI::#ErrorCode_InvalidIndex, "Spalte zu groß") : CheckText(AUI::TableGetText(table, 0, -1), "", "Spalte -1") : CheckError(AUI::#ErrorCode_InvalidIndex, "Spalte -1")
CheckQuad(AUI::TableSetText(table, 3, 0, "x"), 0, "TableSetText Zeile") : CheckError(AUI::#ErrorCode_InvalidIndex, "TableSetText Zeile") : CheckQuad(AUI::TableSetText(table, 0, 4, "x"), 0, "TableSetText Spalte") : CheckError(AUI::#ErrorCode_InvalidIndex, "TableSetText Spalte")
CheckQuad(AUI::TableSetColumnTitle(table, 0, "Stadt"), 1, "TableSetColumnTitle") : CheckQuad(AUI::TableSetColumnTitle(table, 4, "x"), 0, "Spalte 4") : CheckError(AUI::#ErrorCode_InvalidIndex, "TableSetColumnTitle") : CheckQuad(AUI::TableSetColumnWidth(table, 4, 9), 0, "Breite der Spalte 4") : CheckError(AUI::#ErrorCode_InvalidIndex, "TableSetColumnWidth") : CheckQuad(AUI::TableGetColumnWidth(table, -1), 0, "Breite der Spalte -1") : CheckError(AUI::#ErrorCode_InvalidIndex, "TableGetColumnWidth")
CheckQuad(AUI::TableSetColumnWidth(table, 0, -5), 1, "negative Breite") : CheckQuad(AUI::TableGetColumnWidth(table, 0), 0, "ist versteckt") : CheckError(0, "versteckt ist kein Fehler") : AUI::TableSetColumnWidth(table, 0, 99999) : CheckQuad(AUI::TableGetColumnWidth(table, 0), 10000, "begrenzt") : AUI::TableSetColumnWidth(table, 0, 120)
CheckQuad(AUI::TableSort(table, 4, 0), 0, "TableSort Spalte 4") : CheckError(AUI::#ErrorCode_InvalidIndex, "TableSort Spalte 4") : CheckQuad(AUI::TableSort(table, -2, 0), 0, "TableSort Spalte -2") : CheckError(AUI::#ErrorCode_InvalidIndex, "TableSort Spalte -2")
CheckQuad(AUI::TableAddColumn(list, "x", 9, 0), 0, "eine Liste hat keine Spalten") : CheckError(AUI::#ErrorCode_WrongType, "Liste") : CheckQuad(AUI::TableSortedBy(list), -1, "TableSortedBy einer Liste") : CheckError(AUI::#ErrorCode_WrongType, "TableSortedBy einer Liste") : CheckQuad(AUI::TableCreate(Other, 0, 0, 9, 9), 0, "Button als View") : CheckError(AUI::#ErrorCode_WrongType, "Button als View")
n = AUI::TableAddColumn(4711, "x", 9, 0) + AUI::TableColumnCount(4711) + AUI::TableSetColumnTitle(4711, 0, "x") + AUI::TableSetColumnWidth(4711, 0, 9) + AUI::TableGetColumnWidth(4711, 0) + AUI::TableSetText(4711, 0, 0, "x") + Len(AUI::TableGetText(4711, 0, 0)) + AUI::TableSort(4711, 0, 0) + AUI::TableSort(4711, -1, 0) + AUI::TableIsDescending(4711) + AUI::ListSetData(4711, 0, 1) + AUI::ListGetData(4711, 0) + AUI::ControlSetScrollX(4711, 5) + AUI::ControlGetScrollX(4711)
CheckQuad(n, 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle") : CheckQuad(AUI::TableSortedBy(4711), -1, "TableSortedBy mit falschem Handle") : CheckQuad(AUI::ControlSetScrollX(list, 5), 0, "ControlSetScrollX einer Liste") : CheckError(AUI::#ErrorCode_WrongType, "ControlSetScrollX einer Liste")
CheckQuad(AUI::ControlSetText(table, "x"), 0, "ControlSetText") : CheckError(AUI::#ErrorCode_WrongType, "ControlSetText")
AUI::ListAdd(list, "a" + #LF$ + "b") : CheckText(AUI::ListGetText(list, 0), "a" + #LF$ + "b", "in einer Liste trennt Chr(10) nichts") : CheckQuad(AUI::ListGetData(list, 0), 0, "Datenwert am Anfang") : CheckQuad(AUI::ListSetData(list, 0, $123456789ABC), 1, "ListSetData") : AUI::ListInsert(list, 0, "davor") : AUI::ListSetText(list, 1, "neu") : CheckQuad(AUI::ListGetData(list, 1), $123456789ABC, "Datenwert bleibt beim Eintrag")
CheckQuad(AUI::ListSetData(list, 2, 1), 0, "ListSetData dahinter") : CheckError(AUI::#ErrorCode_InvalidIndex, "ListSetData dahinter") : CheckQuad(AUI::ListGetData(list, -1), 0, "ListGetData -1") : CheckError(AUI::#ErrorCode_InvalidIndex, "ListGetData -1")
before = AUI::TestCounter(0) : thread = CreateThread(@ForeignThread(), table) : WaitThread(thread, 10000) : Check(Bool(ThreadResult = -1 And AUI::TestCounter(0) = before), "fremder Thread wird abgewiesen", ": " + Str(ThreadResult))
Pump() : CheckEvents(0, 0, 0, "das Programm löst kein Ereignis aus") : AUI::ObjectFree(table)
table = AUI::TableCreate(view, #Left, #Top, 300, 200) : For i = 1 To 255 : n = AUI::TableAddColumn(table, "S" + i, 40, 0) : Next : CheckQuad(n, 255, "255 Spalten") : CheckQuad(AUI::TableAddColumn(table, "x", 40, 0), 0, "eine mehr") : CheckError(AUI::#ErrorCode_OutOfMemory, "eine mehr")
text$ = "0" : For i = 1 To 254 : text$ + #LF$ + Str(i) : Next : For i = 1 To 9 : AUI::ListAdd(table, text$) : Next : CheckText(AUI::TableGetText(table, 8, 254), "254", "die letzte Zelle") : AUI::ControlSetScrollX(table, 99999) : CheckQuad(AUI::ControlGetScrollX(table), 255 * 40 - 284, "ganz nach rechts") : ShotAway() : Check(Bool(AUI::TestTable(table, 3, 0) <= 8 * 6), "gesetzt sind nur sichtbare Zellen", ": " + Str(AUI::TestTable(table, 3, 0))) : AUI::ObjectFree(table)

; --- Sortieren: Regeln ---

table = AUI::TableCreate(view, #Left, #Top, 300, 200) : AUI::TableAddColumn(table, "Text", 120, 0) : AUI::TableAddColumn(table, "Fest", 60, AUI::#Column_Unsorted)
Fill(table, "Bild 10|bild 9|Äpfel|Zebra|apfel||Bild 9|ärger|100|20|") : CheckQuad(AUI::TableSort(table, 0, 0), 1, "TableSort") : CheckText(Down(table, 0), "|20|100|apfel|Äpfel|ärger|bild 9|Bild 9|Bild 10|Zebra|", "Text aufsteigend") : CheckQuad(AUI::TableSortedBy(table), 0, "TableSortedBy") : CheckQuad(AUI::TableIsDescending(table), 0, "aufsteigend")
CheckQuad(AUI::TableSort(table, 0, 5), 1, "TableSort absteigend") : CheckText(Down(table, 0), "Zebra|Bild 10|bild 9|Bild 9|ärger|Äpfel|apfel|100|20||", "Text absteigend, gleiche bleiben in ihrer Reihenfolge") : CheckQuad(AUI::TableIsDescending(table), 1, "absteigend")
n = AUI::ListGetData(table, 0) : AUI::ListAdd(table, "Zz") : CheckQuad(n, 4, "der Datenwert ist mitgegangen") : CheckText(AUI::ListGetText(table, 10), "Zz", "eine neue Zeile bleibt, wo sie ist") : CheckQuad(AUI::TableSortedBy(table), 0, "der Pfeil bleibt") : CheckQuad(AUI::TableSort(table, -1, 1), 1, "Pfeil entfernen") : CheckQuad(AUI::TableSortedBy(table), -1, "kein Pfeil") : CheckQuad(AUI::TableIsDescending(table), 0, "ohne Pfeil auch nicht absteigend") : CheckText(AUI::ListGetText(table, 0), "Zebra", "die Reihenfolge bleibt")
CheckText(Down(table, 1), "|||||||||||", "leere Spalte") : text$ = Down(table, 0) : AUI::TableSort(table, 1, 1) : CheckText(Down(table, 0), text$, "lauter Gleiche: nichts bewegt sich") : AUI::ObjectFree(table)
table = AUI::TableCreate(view, #Left, #Top, 300, 200) : AUI::TableAddColumn(table, "Zahl", 120, AUI::#Column_Number)
Fill(table, "12|3,5|-7|1.234.567,8|1,23|ohne||€ 4,99|-0,5|1.000.000|0|" + Chr($2212) + "8|3.5 kg|,25|1,234,567.9|Nr. 2|5.|-|999999999999|") : AUI::TableSort(table, 0, 0)
CheckText(Down(table, 0), "ohne||-|" + Chr($2212) + "8|-7|-0,5|0|,25|1,23|Nr. 2|3,5|3.5 kg|€ 4,99|5.|12|1.000.000|1.234.567,8|1,234,567.9|999999999999|", "Zahlen aufsteigend") : AUI::TableSort(table, 0, 1) : CheckText(Left(Down(table, 0), 13) + Right(Down(table, 0), 8), "999999999999|" + "ohne||-|", "Zahlen absteigend")
Fill(table, "5000|1.000.000|2.000|") : AUI::TableSort(table, 0, 0) : CheckText(Down(table, 0), "2.000|5000|1.000.000|", "zwei Punkte gliedern") : Fill(table, "-0|0|-0,0|") : AUI::TableSort(table, 0, 0) : CheckText(Down(table, 0), "-0|0|-0,0|", "minus null ist null") : Fill(table, ".5|0,3|.25|-.5|") : AUI::TableSort(table, 0, 0) : CheckText(Down(table, 0), "-.5|.25|0,3|.5|", "ohne Null vor dem Punkt") : Fill(table, "") : CheckQuad(AUI::TableSort(table, 0, 1), 1, "leere Tabelle") : CheckQuad(AUI::TableIsDescending(table), 1, "merkt sie sich trotzdem") : Fill(table, "1|") : CheckQuad(AUI::TableSort(table, 0, 0), 1, "eine Zeile")
; Mehrfachauswahl, Fokus und Anker bleiben bei ihren Zeilen
Fill(table, "5|3|9|1|7|2|") : AUI::ListSetMultiSelect(table, #True) : AUI::ControlSetValue(table, 2) : AUI::ListSelect(table, 0, #True) : AUI::ListSelect(table, 5, #True) : AUI::TableSort(table, 0, 0)
text$ = "" : i = AUI::ListNextSelected(table, -1) : While i >= 0 : text$ + AUI::ListGetText(table, i) + "|" : i = AUI::ListNextSelected(table, i) : Wend : CheckText(text$, "2|5|9|", "die Auswahl bleibt bei ihren Zeilen") : CheckText(AUI::ControlGetText(table), "9", "der Fokus auch") : CheckQuad(AUI::TestList(table, 5), 5, "der Anker auch") : AUI::TableSort(table, 0, 1) : CheckQuad(AUI::TestList(table, 5), 0, "auch umgekehrt") : AUI::TableSort(table, 0, 0) : CheckQuad(AUI::ListSelectedCount(table), 3, "ihre Zahl")
AUI::ListSelect(table, -1, #False) : CheckQuad(AUI::ListNextSelected(table, -1), -1, "alle abgewählt") : AUI::TableSort(table, 0, 1) : CheckQuad(AUI::ListSelectedCount(table), 0, "ohne Auswahl sortiert") : AUI::ObjectFree(table) : Pump() : Clicks = 0

; --- Lage, Bild und Maus. Die Tabelle reicht von 50,40 bis 350,240, ihre Kopfzeile bis 70 ---

table = AUI::TableCreate(view, #Left, #Top, 300, 200) : AUI::TableAddColumn(table, "Ort", 100, 0) : AUI::TableAddColumn(table, "Zahl", 80, AUI::#Column_Right | AUI::#Column_Number) : AUI::TableAddColumn(table, "Fest", 60, AUI::#Column_Center | AUI::#Column_Unsorted)
For i = 0 To 4 : AUI::ListAdd(table, "Ort " + Str(9 - i) + #LF$ + Str(i) + #LF$ + "x") : Next : CheckQuad(AUI::TestBar(table), 0, "fünf Zeilen passen") : CheckQuad(AUI::TestAcross(table), 0, "die Spalten auch") : AUI::ListAdd(table, "Ort 4" + #LF$ + "5" + #LF$ + "x") : bar = AUI::TestBar(table) : Check(bar, "sechs nicht") : CheckText(BoxOf(bar), "336,70,350,240", "die Leiste beginnt unter der Kopfzeile")
CheckText(Str(AUI::TestTable(table, 4, 0)) + "," + Str(AUI::TestTable(table, 4, 1)) + "," + Str(AUI::TestTable(table, 4, 2)) + "," + Str(AUI::TestTable(table, 4, 3)), "52,152,232,292", "Kanten der Spalten") : AUI::ControlSetValue(table, 0) : ShotAway()
CheckPixel(300, 74, #FillPressed, "gewählte Zeile") : CheckPixel(300, 105, #White, "andere Zeile") : CheckPixel(300, 69, #Line, "Strich unter der Kopfzeile") : CheckPixel(151, 55, #Line, "Strich zwischen den Spalten") : CheckPixel(151, 44, #White, "er ist kürzer als die Kopfzeile")
Ink(60, 45, 145, 66, #White, @box) : Check(Bool(box\left = 60 Or box\left = 61), "Überschrift links", Edges(@box)) : Ink(154, 45, 230, 66, #White, @box) : Check(Bool(box\right >= 222 And box\right <= 224), "Überschrift rechts", Edges(@box)) : Ink(234, 45, 290, 66, #White, @box) : Check(Bool(Abs(box\left + box\right - 524) <= 3), "Überschrift mittig", Edges(@box))
Ink(154, 102, 330, 124, #White, @box) : Ink(154, 102, 231, 124, #White, @box) : Check(Bool(box\right >= 222 And box\right <= 224 And box\left > 210), "Zelle rechts", Edges(@box)) : Ink(234, 102, 290, 124, #White, @box) : Check(Bool(Abs(box\left + box\right - 524) <= 2), "Zelle mittig", Edges(@box)) : Ink(54, 102, 150, 124, #White, @box) : Check(Bool(box\left = 60 Or box\left = 61), "Zelle links, ohne Bilder nicht eingerückt", Edges(@box))
Mouse(view, #WM_MOUSEMOVE, 100, 55) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckQuad(AUI::TestTable(table, 0, 0), 0, "Überschrift unter der Maus") : CheckPixel(140, 60, #FillHover, "sie ist hervorgehoben") : CheckPixel(200, 60, #White, "die daneben nicht") : CheckQuad(AUI::TestList(table, 1), -1, "und keine Zeile")
Mouse(view, #WM_MOUSEMOVE, 250, 55) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(240, 60, #White, "eine feste Überschrift leuchtet nicht auf") : Mouse(view, #WM_MOUSEMOVE, 100, 80) : CheckQuad(AUI::TestTable(table, 0, 0), -1, "Maus über einer Zeile") : CheckQuad(AUI::TestList(table, 1), 0, "erste Zeile") : Mouse(view, #WM_MOUSEMOVE, 100, 71) : CheckQuad(AUI::TestList(table, 1), -1, "Fuge über der ersten Zeile")
Click(100, 105) : CheckQuad(AUI::ControlGetValue(table), 1, "Klick auf die zweite Zeile") : CheckEvents(1, AUI::#Event_Change, table, "Klick auf eine Zeile") : Click(100, 55) : CheckEvents(1, AUI::#Event_Sort, table, "Klick auf die Überschrift") : CheckText(Down(table, 0), "Ort 4|Ort 5|Ort 6|Ort 7|Ort 8|Ort 9|", "aufsteigend") : CheckText(AUI::ControlGetText(table), "Ort 8", "die Auswahl bleibt") : CheckQuad(AUI::TestFocus(view), table, "sie nimmt den Fokus")
ShotAway() : Ink(125, 50, 146, 62, #White, @box) : Check(Bool(box\right), "Pfeil") : Click(100, 55) : CheckEvents(1, AUI::#Event_Sort, table, "zweiter Klick") : CheckText(Down(table, 0), "Ort 9|Ort 8|Ort 7|Ort 6|Ort 5|Ort 4|", "absteigend") : Click(200, 55) : CheckText(Down(table, 1), "0|1|2|3|4|5|", "eine andere Spalte beginnt aufsteigend") : CheckQuad(AUI::TableSortedBy(table), 1, "Spalte 1") : ShotAway() : Ink(125, 50, 146, 62, #White, @box) : Check(Bool(box\right = 0), "der alte Pfeil ist weg", Edges(@box)) : Pump() : Clicks = 0
Click(260, 55) : CheckEvents(0, 0, 0, "eine feste Spalte sortiert nicht") : CheckQuad(AUI::TableSortedBy(table), 1, "feste Spalte") : Click(320, 55) : CheckEvents(0, 0, 0, "neben der letzten Spalte") : Mouse(view, #WM_LBUTTONDOWN, 100, 55) : Mouse(view, #WM_MOUSEMOVE, 101, 55) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(140, 60, #FillPressed, "gedrückte Überschrift") : Mouse(view, #WM_MOUSEMOVE, 200, 55) : Mouse(view, #WM_LBUTTONUP, 200, 55) : CheckEvents(0, 0, 0, "auf einer anderen losgelassen")
Mouse(view, #WM_LBUTTONDOWN, 100, 55) : Mouse(view, #WM_MOUSEMOVE, 100, 150) : Mouse(view, #WM_LBUTTONUP, 100, 150) : CheckEvents(0, 0, 0, "auf einer Zeile losgelassen") : Mouse(view, #WM_LBUTTONDOWN, 100, 55) : Mouse(view, #WM_MOUSEMOVE, 400, 300) : Mouse(view, #WM_LBUTTONUP, 400, 300) : CheckEvents(0, 0, 0, "daneben losgelassen") : CheckQuad(AUI::TestTable(table, 0, 0), -1, "nichts bleibt hervorgehoben") : Mouse(view, #WM_LBUTTONDOWN, 100, 55) : Send(#WM_CAPTURECHANGED, 0, 0) : Mouse(view, #WM_LBUTTONUP, 100, 55) : CheckEvents(0, 0, 0, "abgebrochen")
AUI::TestScroll(table, 10) : text$ = AUI::ControlGetText(table) : Click(100, 60) : Click(300, 60) : CheckText(AUI::ControlGetText(table), text$, "unter der Kopfzeile liegt keine Zeile") : Pump() : Clicks = 0 : AUI::TestScroll(table, 0) : Click(100, 55) : Delay(GetDoubleClickTime_() + 50) : PostMessage_(window, #WM_NULL, 0, 0) : Pump() : Clicks = 0 : Click(100, 80) : Click(100, 55) : Click(100, 55) : Click(100, 80) : Pump() : Check(Bool(ClickType <> AUI::#Event_Click), "eine Überschrift dazwischen: kein Doppelklick") : Clicks = 0
AUI::ControlEnable(table, #False) : ShotAway() : Click(200, 55) : CheckEvents(0, 0, 0, "gesperrt") : x = Darkest(60, 45, 145, 66) : AUI::ControlEnable(table, #True) : ShotAway() : Check(Bool(Darkest(60, 45, 145, 66) < x - 200), "gesperrt ist die Überschrift blasser", ": " + Str(x))

; --- Breite ziehen ---

Mouse(view, #WM_MOUSEMOVE, 149, 55) : CheckQuad(AUI::TestTable(table, 1, 0), 0, "Rand unter der Maus, links davon") : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_SIZEWE)), "Mauszeiger am Rand") : Mouse(view, #WM_MOUSEMOVE, 156, 55) : CheckQuad(AUI::TestTable(table, 1, 0), 0, "vier daneben") : Mouse(view, #WM_MOUSEMOVE, 157, 55) : CheckQuad(AUI::TestTable(table, 1, 0), -1, "fünf nicht mehr") : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_ARROW)), "wieder der Pfeil") : Mouse(view, #WM_MOUSEMOVE, 152, 80) : CheckQuad(AUI::TestTable(table, 1, 0), -1, "nur in der Kopfzeile")
Mouse(view, #WM_LBUTTONDOWN, 150, 55) : Mouse(view, #WM_MOUSEMOVE, 150, 55) : CheckQuad(AUI::TableGetColumnWidth(table, 0), 100, "nur angeklickt") : Mouse(view, #WM_MOUSEMOVE, 175, 300) : CheckQuad(AUI::TableGetColumnWidth(table, 0), 125, "breiter, auch neben der Kopfzeile") : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_SIZEWE)), "der Mauszeiger bleibt") : Mouse(view, #WM_MOUSEMOVE, 60, 55) : CheckQuad(AUI::TableGetColumnWidth(table, 0), 24, "nicht schmaler als 24") : Mouse(view, #WM_MOUSEMOVE, 170, 55) : Mouse(view, #WM_LBUTTONUP, 170, 55) : CheckQuad(AUI::TableGetColumnWidth(table, 0), 120, "losgelassen") : Mouse(view, #WM_MOUSEMOVE, 100, 55) : CheckQuad(AUI::TableGetColumnWidth(table, 0), 120, "danach nicht mehr") : CheckEvents(0, 0, 0, "Ziehen ist kein Ereignis")
AUI::TableSetColumnWidth(table, 1, 0) : Mouse(view, #WM_LBUTTONDOWN, 172, 55) : Mouse(view, #WM_MOUSEMOVE, 152, 55) : Mouse(view, #WM_LBUTTONUP, 152, 55) : CheckText(Str(AUI::TableGetColumnWidth(table, 0)) + "," + Str(AUI::TableGetColumnWidth(table, 1)), "100,0", "neben einer versteckten Spalte") : AUI::TableSetColumnWidth(table, 1, 80) : AUI::TableSetColumnWidth(table, 0, 10) : Click(61, 55) : CheckQuad(AUI::TableGetColumnWidth(table, 0), 10, "ein Klick verbreitert keine sehr schmale") : AUI::TableSetColumnWidth(table, 0, 100)
Mouse(view, #WM_LBUTTONDOWN, 152, 55) : Mouse(view, #WM_MOUSEMOVE, 162, 55) : Send(#WM_CAPTURECHANGED, 0, 0) : Mouse(view, #WM_MOUSEMOVE, 200, 55) : CheckQuad(AUI::TableGetColumnWidth(table, 0), 110, "beim Ziehen abgebrochen") : AUI::TableSetColumnWidth(table, 0, 100) : Send(#WM_MOUSELEAVE, 0, 0) : Pump() : Clicks = 0

; Der Pfeil: Richtung, nach einem Klick, und wenn die Spalte zu schmal dafür ist
AUI::TableSort(table, 0, 0) : ShotAway() : text$ = Dots(125, 48, 146, 64) : AUI::TableSort(table, 0, 1) : ShotAway() : Check(Bool(Dots(125, 48, 146, 64) <> text$ And CountString(text$, "#")), "der Pfeil zeigt die Richtung") : Click(100, 55) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(115, 46, #FillHover, "nach dem Klick nur noch hervorgehoben") : Pump() : Clicks = 0
AUI::TableSort(table, 1, 0) : AUI::TableSetColumnWidth(table, 1, 20) : ShotAway() : Ink(130, 45, 150, 66, #White, @box) : CheckQuad(box\right, 0, "zu schmal: kein Pfeil in der Spalte davor") : AUI::TableSetColumnWidth(table, 1, 80) : AUI::TableSort(table, 0, 0) : AUI::TestScroll(table, 0) : Send(#WM_MOUSELEAVE, 0, 0) : Pump() : Clicks = 0 : first = table : AUI::ControlShow(first, #False)

; Was sonst noch mit der Maus geschieht
table = AUI::TableCreate(view, #Left, #Top, 300, 200) : AUI::TableAddColumn(table, "A", 90, 0) : AUI::TableAddColumn(table, "B", 90, 0) : For i = 1 To 20 : AUI::ListAdd(table, Str(100 - i) + #TAB$ + "x" + #LF$ + Str(i)) : Next : AUI::ControlFocus(AUI::ButtonCreate(view, 400, 300, 50, 20, "")) : Pump() : Clicks = 0
CheckText(AUI::TableGetText(table, 0, 0) + "," + AUI::TableGetText(table, 0, 1), "99" + #TAB$ + "x,1", "ein Tabulator trennt nicht")
Mouse(view, #WM_MOUSEMOVE, 100, 55) : AUI::ControlFocus(table) : CheckQuad(AUI::TestTable(table, 0, 0), 0, "der Fokus ändert nichts an der Überschrift unter der Maus") : Mouse(view, #WM_LBUTTONDOWN, 100, 55) : Mouse(view, #WM_MOUSEMOVE, 190, 55) : CheckQuad(AUI::TestTable(table, 0, 0), 1, "gedrückt über eine andere") : Send(#WM_CAPTURECHANGED, 0, 0) : CheckText(Str(AUI::TestTable(table, 0, 0)) + "," + Str(AUI::TestTable(table, 2, 0)), "-1,0", "abgebrochen") : Mouse(view, #WM_LBUTTONUP, 100, 55) : CheckEvents(0, 0, 0, "abgebrochen")
Mouse(view, #WM_LBUTTONDOWN, 100, 80) : Mouse(view, #WM_MOUSEMOVE, 100, 55) : CheckQuad(AUI::TestTable(table, 0, 0), -1, "aus den Zeilen gezogen hebt keine Überschrift hervor") : Mouse(view, #WM_LBUTTONUP, 100, 55) : AUI::ListSetMultiSelect(table, #True) : AUI::TestScroll(table, 0) : Mouse(view, #WM_LBUTTONDOWN, 100, 80) : Mouse(view, #WM_MOUSEMOVE, 100, 80 + 2 * #Row) : Mouse(view, #WM_LBUTTONUP, 100, 80 + 2 * #Row) : CheckQuad(AUI::ListSelectedCount(table), 3, "über drei Zeilen gezogen") : AUI::ListSetMultiSelect(table, #False)
Mouse(view, #WM_LBUTTONDOWN, 343, 75) : Mouse(view, #WM_MOUSEMOVE, 343, 9000) : Mouse(view, #WM_LBUTTONUP, 343, 9000) : CheckQuad(AUI::TestList(table, 0), 20 * #Row - 166, "senkrechte Leiste gezogen") : CheckQuad(AUI::ControlGetScrollX(table), 0, "waagerecht bleibt es")
AUI::TableSetColumnWidth(table, 0, 10) : Mouse(view, #WM_LBUTTONDOWN, 62, 55) : Mouse(view, #WM_MOUSEMOVE, 62, 55) : Mouse(view, #WM_LBUTTONUP, 62, 55) : CheckQuad(AUI::TableGetColumnWidth(table, 0), 10, "eine schmale Spalte nur angeklickt")
AUI::TableSetColumnWidth(table, 0, 400) : Pump() : Clicks = 0 : Mouse(view, #WM_LBUTTONDOWN, 100, 55) : Mouse(view, #WM_MOUSEMOVE, 380, 55) : Mouse(view, #WM_LBUTTONUP, 380, 55) : CheckEvents(0, 0, 0, "neben der Tabelle losgelassen, wo die Spalte weiterginge") : AUI::TestFailAlloc(1) : Click(100, 55) : AUI::TestFailAlloc(0) : CheckEvents(0, 0, 0, "ohne Speicher nicht sortiert") : CheckQuad(AUI::TableSortedBy(table), -1, "ohne Speicher nicht sortiert")
AUI::ListClear(table) : For i = 1 To 5 : AUI::ListAdd(table, "x") : Next : AUI::TableSetColumnWidth(table, 0, 0) : AUI::ControlResize(table, #Left, #Top, 300, #Head + 2 * #Frame + 5 * #Row) : CheckText(Str(Bool(AUI::TestBar(table))) + Str(Bool(AUI::TestAcross(table))), "00", "alles passt genau") : AUI::TableSetColumnWidth(table, 1, 297) : CheckText(Str(Bool(AUI::TestBar(table))) + Str(Bool(AUI::TestAcross(table))), "11", "die eine Leiste macht die andere nötig") : AUI::ListClear(table) : AUI::TableSetColumnWidth(table, 1, 0) : AUI::ControlResize(table, #Left, #Top, 2, 10) : CheckText(Str(Bool(AUI::TestBar(table))) + Str(Bool(AUI::TestAcross(table))), "00", "winzig und leer: keine Leiste")
AUI::TableSetColumnWidth(table, 1, 50) : AUI::ControlSetScrollX(table, 99) : CheckQuad(AUI::ControlGetScrollX(table), 50, "winzig: die sichtbare Breite ist nie negativ") : AUI::ObjectFree(table) : table = first : AUI::ControlShow(table, #True) : Pump() : Clicks = 0

; --- Waagerecht scrollen ---


AUI::TableSetColumnWidth(table, 2, 104) : CheckQuad(AUI::TestAcross(table), 0, "284 passen genau") : AUI::TableSetColumnWidth(table, 2, 105) : bar = AUI::TestAcross(table) : Check(bar, "285 nicht") : CheckText(BoxOf(bar) + " " + BoxOf(AUI::TestBar(table)), "50,226,336,240 336,70,350,226", "beide Leisten")
AUI::ControlSetScrollX(table, 99) : CheckQuad(AUI::ControlGetScrollX(table), 1, "begrenzt") : AUI::TableSetColumnWidth(table, 2, 204) : AUI::ControlSetScrollX(table, 50) : CheckQuad(AUI::TestTable(table, 4, 1), 102, "die Spalten rücken") : AUI::ControlSetScrollX(table, -9) : CheckQuad(AUI::ControlGetScrollX(table), 0, "nicht unter 0")
AUI::ControlFocus(table) : Send(#WM_KEYDOWN, #VK_RIGHT) : CheckQuad(AUI::ControlGetScrollX(table), 40, "Pfeil rechts") : Send(#WM_KEYDOWN, #VK_LEFT) : Send(#WM_KEYDOWN, #VK_LEFT) : CheckQuad(AUI::ControlGetScrollX(table), 0, "Pfeil links")
If Lines = -1 : Notch = 284 : Else : Notch = Lines * #Row : EndIf : Wheels = 0
Turn(#WM_MOUSEWHEEL, -120, #MK_SHIFT, 100, 100) : CheckQuad(AUI::ControlGetScrollX(table), Least(Notch, 100), "Umschalt und Mausrad") : Turn(#WM_MOUSEWHEEL, 120, #MK_SHIFT, 100, 100) : CheckQuad(AUI::ControlGetScrollX(table), 0, "zurück") : Turn(#WM_MOUSEHWHEEL, 120, 0, 100, 100) : CheckQuad(AUI::ControlGetScrollX(table), Least(Notch, 100), "waagerechtes Mausrad") : Turn(#WM_MOUSEHWHEEL, -120, 0, 343, 100) : CheckQuad(AUI::ControlGetScrollX(table), 0, "auch über der senkrechten Leiste") : CheckWheels(0, "benutzt") : CheckQuad(AUI::TestList(table, 0), 0, "senkrecht hat sich nichts bewegt")
Turn(#WM_MOUSEHWHEEL, -120, 0, 100, 100) : CheckWheels(1, "ganz links bekommt es das Fenster") : For i = 1 To 120 : Turn(#WM_MOUSEHWHEEL, 1, 0, 100, 100) : Next : CheckQuad(AUI::ControlGetScrollX(table), Least(Notch, 100), "Touchpad") : CheckWheels(0, "jeder Bruchteil bleibt hier") : Turn(#WM_MOUSEWHEEL, -120, 0, 100, 100) : Check(AUI::TestList(table, 0), "ohne Umschalt senkrecht") : AUI::TestScroll(table, 0) : Wheels = 0
AUI::ControlSetScrollX(table, 0) : Mouse(view, #WM_LBUTTONDOWN, 60, 233) : Mouse(view, #WM_MOUSEMOVE, 9000, 233) : Mouse(view, #WM_LBUTTONUP, 9000, 233) : CheckQuad(AUI::ControlGetScrollX(table), 100, "Leiste gezogen") : Click(55, 233) : CheckQuad(AUI::ControlGetScrollX(table), 0, "Klick auf die Bahn blättert") : CheckEvents(0, 0, 0, "Scrollen ist kein Ereignis")
Mouse(view, #WM_LBUTTONDOWN, 152, 55) : Mouse(view, #WM_MOUSEMOVE, 20000, 55) : Mouse(view, #WM_LBUTTONUP, 20000, 55) : CheckQuad(AUI::TableGetColumnWidth(table, 0), 10000, "höchstens 10000") : AUI::ControlSetScrollX(table, 9999) : AUI::TableSetColumnWidth(table, 0, 100) : CheckQuad(AUI::ControlGetScrollX(table), 100, "schmaler: die Stelle rückt nach")
AUI::ControlShow(table, #False) : Check(Bool(AUI::TestGet(bar, 0) & #Covered), "versteckt: auch die untere Leiste") : ShotAway() : CheckPixel(100, 233, #Ground, "nichts zu sehen") : AUI::ControlShow(table, #True) : Check(Bool(AUI::TestGet(bar, 0) & #Covered = 0), "wieder da") : AUI::ControlEnable(table, #False) : Check(Bool(AUI::TestGet(bar, 0) & #Enabled = 0), "gesperrt: auch sie") : AUI::ControlEnable(table, #True)
For i = 0 To 8 : AUI::ControlResize(table, #Left, #Top, i * 9, i * 9) : AUI::ControlSetScrollX(table, 5) : ShotAway() : Click(#Left + 3, #Top + 3) : Next : AUI::ObjectFree(table) : Pump() : Clicks = 0
; Im Scrollbereich: erst die Tabelle, dann er
area = AUI::ScrollAreaCreate(view, 50, 40, 200, 150) : AUI::ScrollAreaSetHorizontal(area, #True) : table = AUI::TableCreate(area, 0, 0, 180, 100) : AUI::TableAddColumn(table, "A", 200, 0) : AUI::LabelCreate(area, 400, 300, 10, 10, "", 0) : Turn(#WM_MOUSEHWHEEL, 120, 0, 60, 100) : CheckQuad(AUI::ControlGetScrollX(area), 0, "zuerst die Tabelle") : AUI::ControlSetScrollX(table, 99) : Turn(#WM_MOUSEHWHEEL, 120, 0, 60, 100) : Check(AUI::ControlGetScrollX(area), "dann der Bereich") : AUI::ObjectFree(area)
; Ein Bereich ohne waagerechtes Scrollen gibt es weiter, und senkrecht wird daraus nur mit Umschalt etwas
area = AUI::ScrollAreaCreate(view, 50, 40, 200, 150) : AUI::ScrollAreaSetHorizontal(area, 5) : AUI::ScrollAreaSetHorizontal(area, #True) : a = AUI::ScrollAreaCreate(area, 0, 0, 180, 100) : b = AUI::ButtonCreate(a, 10, 10, 50, 900, "B") : AUI::LabelCreate(area, 400, 100, 10, 10, "", 0) : Turn(#WM_MOUSEHWHEEL, 120, 0, 65, 60) : CheckQuad(AUI::ControlGetValue(a), 0, "der innere bleibt stehen") : Check(AUI::ControlGetScrollX(area), "der äußere scrollt") : AUI::ControlFocus(b) : i = AUI::ControlGetValue(a) : AUI::ControlSetScrollX(area, 0) : Send(#WM_KEYDOWN, #VK_RIGHT) : CheckQuad(AUI::ControlGetScrollX(area), 48, "Pfeil rechts geht nach außen") : Send(#WM_KEYDOWN, #VK_LEFT) : CheckQuad(AUI::ControlGetScrollX(area), 0, "Pfeil links auch") : CheckQuad(AUI::ControlGetValue(a), i, "der innere bleibt weiter stehen")
AUI::ScrollAreaSetHorizontal(area, #False) : AUI::ControlSetValue(a, 0) : Wheels = 0 : Turn(#WM_MOUSEWHEEL, -120, 0, 65, 60) : i = AUI::ControlGetValue(a) : Check(i, "Mausrad") : AUI::ControlSetValue(a, 0) : Turn(#WM_MOUSEWHEEL, -120, #MK_SHIFT, 65, 60) : CheckQuad(AUI::ControlGetValue(a), i, "Umschalt ohne waagerecht: genau einmal senkrecht") : CheckWheels(0, "beides benutzt") : Turn(#WM_MOUSEHWHEEL, 120, 0, 65, 60) : CheckQuad(AUI::ControlGetValue(a), i, "waagerecht wird nie senkrecht") : CheckWheels(1, "das bekommt das Fenster") : AUI::ObjectFree(area)

; --- Zufällige Änderungen gegen das Modell ---

RandomSeed(#SEED) : ok = #True
For j = 1 To #ROUNDS
  Width = 300 : Height = 200 : Top = 0 : Scroll = 0 : Count = 0 : Value = -1 : Sorted = -1 : Descending = 0 : Dpi = 96 : AUI::TestSetDpi(view, 96) : Zoom = 100 : AUI::ViewSetZoom(view, 100) : table = AUI::TableCreate(view, #Left, #Top, Width, Height) : Multi = j & 1 : AUI::ListSetMultiSelect(table, Multi)
  For i = 0 To #Cells - 1 : W(i) = Random(140, 30) : F(i) = Random(2) | Random(1) * AUI::#Column_Number : AUI::TableAddColumn(table, "Spalte " + i, W(i), F(i)) : Next
  For i = 1 To 120
    k = Random(20) : If Count < 8 : k = 0 : EndIf : If Count > 390 : k = 4 : EndIf : n = 0 : detail$ = "" : If Count : n = Random(Count - 1) : EndIf : c = Random(#Cells - 1) : AUI::ControlFocus(table) : Pump(1) : Clicks = 0
    Select k
      Case 0 To 3 ; einfügen
        n = Random(Count) : For x = Count To n + 1 Step -1 : CopyStructure(@M(x - 1), @M(x), Row) : Next : ClearStructure(@M(n), Row) : InitializeStructure(@M(n), Row) : For x = 0 To #Cells - 1 : M(n)\c[x] = NewCell(x) : Next : Id + 1 : M(n)\id = Id : Count + 1 : If Value >= n : Value + 1 : EndIf
        AUI::ListInsert(table, n, Joined(@M(n))) : AUI::ListSetData(table, n, Id) : If Id % 5 = 0 : AUI::ListSetPicture(table, n, Picture) : EndIf
      Case 4, 5 : AUI::ListRemove(table, n) : For x = n To Count - 2 : CopyStructure(@M(x + 1), @M(x), Row) : Next : Count - 1 : If Value = n : Value = -1 : ElseIf Value > n : Value - 1 : EndIf
      Case 6 : M(n)\c[c] = NewCell(c) : AUI::TableSetText(table, n, c, M(n)\c[c])
      Case 7 : For x = 0 To #Cells - 1 : M(n)\c[x] = NewCell(x) : Next : AUI::ListSetText(table, n, Joined(@M(n)))
      Case 8 : AUI::ControlSetValue(table, n) : Choose(n)
      Case 9 : Width = Random(400, 40) : Height = Random(300, 20) : AUI::ControlResize(table, #Left, #Top, Width, Height)
      Case 10 : If Random(1) : Dpi = 96 + Random(3) * 24 : AUI::TestSetDpi(view, Dpi) : Else : Zoom = Random(150, 60) : AUI::ViewSetZoom(view, Zoom) : EndIf
      Case 11 : x = Random(Count * #Row) : AUI::TestScroll(table, x) : Top = x
      Case 12 : x = Random(600) : AUI::ControlSetScrollX(table, x) : Scroll = x
      Case 13, 14 : x = Random(1) : AUI::TableSort(table, c, x) : SortModel(c, x)
      Case 15 : W(c) = Random(160) * Bool(Random(5) > 0) : AUI::TableSetColumnWidth(table, c, W(c))
      Case 16, 17 ; Überschrift, in sehr niedrigen Tabellen liegt die Leiste darüber
        x = (Side(c) + Side(c + 1)) / 2 : If Height >= 40 And W(c) >= 20 And x > Scaled(#Left) + 3 And x < Scaled(#Left + Width) - 3
          Click(x, Scaled(#Top) + Scaled(15)) : If Sorted = c : y = 1 - Descending : Else : y = 0 : EndIf : SortModel(c, y) : Pump() : If Clicks <> 1 Or ClickType <> AUI::#Event_Sort : detail$ = "kein Sort-Ereignis" : EndIf
        EndIf
      Case 18 ; Rand ziehen
        x = Side(c + 1) : If Height >= 40 And W(c) >= 10 And x > Scaled(#Left) + 5 And x < Scaled(#Left + Width) - 5 And (c = #Cells - 1 Or W(Least(c + 1, #Cells - 1)) >= 10)
          n = Random(200) - 100 : y = Scaled(#Top) + Scaled(15) : Mouse(view, #WM_LBUTTONDOWN, x, y) : Mouse(view, #WM_MOUSEMOVE, x + n, y) : Mouse(view, #WM_LBUTTONUP, x + n, y) : If n : W(c) = Most(24, W(c) + n * 9600 / (Dpi * Zoom)) : EndIf
        EndIf
      Case 19 ; Zeile anklicken
        If Page() > 5 : y = Scaled(#Top + #Head + #Frame) + Random(Scaled(#Top + #Head + #Frame + Page()) - Scaled(#Top + #Head + #Frame) - 1) : For n = 0 To Count : If Scaled(#Top) + Scaled((n + 1) * #Row - Top + #Head + #Frame) > y : Break : EndIf : Next
          If y >= Scaled(#Top) + Scaled(#Head + #Frame - Top) : Click(Scaled(#Left + 10), y) : If n < Count : Choose(n) : EndIf : EndIf
        EndIf
      Case 20 : If Multi : x = Random(1) : AUI::ListSelect(table, n, x) : M(n)\chosen = x : Else : Send(#WM_KEYDOWN, #VK_HOME) : Choose(0) : EndIf
    EndSelect
    Limit() : If detail$ = "" : detail$ = Differs(table) : EndIf : If detail$ = "" And (Random(2) = 0 Or i = 120) : detail$ = Compare(table) : Else : Shot() : EndIf
    If detail$ : detail$ = ": Runde " + Str(j) + ", Schritt " + Str(i) + ", Art " + Str(k) + ", " + detail$ : ok = #False : Break 2 : EndIf
  Next
  AUI::ObjectFree(table) : Pump() : Clicks = 0
Next
Check(ok, Str(#ROUNDS * 120) + " zufällige Änderungen gleich Modell", detail$) : If ok = 0 : AUI::ObjectFree(table) : EndIf : Dpi = 96 : AUI::TestSetDpi(view, 96) : Zoom = 100 : AUI::ViewSetZoom(view, 100) : Pump() : Clicks = 0

; --- Viele Zeilen ---

table = AUI::TableCreate(view, #Left, #Top, 400, 300) : AUI::TableAddColumn(table, "Text", 150, 0) : AUI::TableAddColumn(table, "Zahl", 150, AUI::#Column_Number)
start = ElapsedMilliseconds() : For i = 0 To 99999 : n = (i * 48271) % 100003 : AUI::ListAdd(table, "Zeile " + n + #LF$ + n) : Next : AUI::ListSetData(table, 99999, 7) : Check(Bool(ElapsedMilliseconds() - start < 4000), "100000 Zeilen", ": " + Str(ElapsedMilliseconds() - start) + " ms")
For k = 0 To 3
  start = ElapsedMilliseconds() : AUI::TableSort(table, k & 1, k >> 1) : start = ElapsedMilliseconds() - start : ok = #True : n = Val(AUI::TableGetText(table, 0, 1)) : sums = n
  For i = 1 To 99999 : x = Val(AUI::TableGetText(table, i, 1)) : If (k < 2 And x <= n) Or (k > 1 And x >= n) : ok = #False : EndIf : n = x : sums + x : Next
  Check(Bool(ok And start < 4000), "100000 Zeilen sortiert, Spalte " + Str(k & 1) + StringField(" aufsteigend, absteigend", k >> 1 + 1, ","), ": " + Str(start) + " ms") : If k = 0 : *first = sums : Else : Check(Bool(sums = *first), "keine fehlt") : EndIf
Next
AUI::ControlSetValue(table, 99999) : ShotAway() : Check(Bool(AUI::TestTable(table, 3, 0) <= 2 * 11), "nur sichtbare Zellen sind gesetzt", ": " + Str(AUI::TestTable(table, 3, 0))) : AUI::TableSort(table, 1, 0) : ShotAway() ; beide Pfeile bleiben jetzt für die View gesetzt
AUI::ObjectFree(table) : Pump() : Clicks = 0

; --- Speichermangel und Lebensdauer ---

For j = 0 To 1
  i = 0 : ok = #True : detail$ = ""
  Repeat
    i + 1 : before = AUI::TestCounter(0) : If j : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
    table = AUI::TableCreate(view, 0, 0, 200, 150) : error = AUI::LastError() : n = 0 : a = 0 : If table And error : ok = #False : detail$ + " halb angelegt " + Str(i) : EndIf
    If table
      For k = 1 To 3 : If AUI::TableAddColumn(table, "S" + k, 60, 0) : a + 1 : If AUI::LastError() : ok = #False : detail$ + " Spalte ohne Titel" : EndIf : Else : error = AUI::LastError() : EndIf : Next
      For k = 1 To 6 : If AUI::ListAdd(table, "x" + Str(9 - k) + #LF$ + k) : n + 1 : Else : error = AUI::LastError() : EndIf : Next
      text$ = Down(table, 0) : If AUI::TableSort(table, 0, 0) = 0 : error = AUI::LastError() : If Down(table, 0) <> text$ Or AUI::TableSortedBy(table) <> -1 : ok = #False : detail$ + " halb sortiert " + Str(i) : EndIf : EndIf
      If AUI::TableSetText(table, 0, 0, "anders") = 0 : error = AUI::LastError() : If AUI::TableGetText(table, 0, 0) = "anders" : ok = #False : EndIf : EndIf : If AUI::TableSetColumnTitle(table, 0, "Titel") = 0 : error = AUI::LastError() : ElseIf AUI::LastError() : ok = #False : detail$ + " Titel" : EndIf : ShotAway()
    EndIf
    AUI::TestFailCom(0) : AUI::TestFailAlloc(0)
    If table And (AUI::ListCount(table) <> n Or AUI::TableColumnCount(table) <> a) : ok = #False : detail$ + " Anzahl" : EndIf : If table = 0 And error <> 6 + j : ok = #False : detail$ + " Fehler " + Str(error) : EndIf
    If table : AUI::ListAdd(table, "x" + #LF$ + "y") : ShotAway() : AUI::ObjectFree(table) : EndIf : If AUI::TestCounter(0) <> before : ok = #False : detail$ + " Zähler " + Str(i) + ":" + Str(AUI::TestCounter(0) - before) : EndIf
  Until i >= 70
  Check(ok, StringField("Speichermangel,COM-Fehler", j + 1, ",") + " beim Anlegen, Füllen, Sortieren und Zeichnen", " (" + Str(i) + ")" + detail$)
Next
Pump() : Clicks = 0 : before = AUI::TestCounter(0) : For i = 1 To 200 : table = AUI::TableCreate(view, 0, 0, 100, 100) : For k = 1 To 5 : AUI::TableAddColumn(table, "S" + k, 50, 0) : AUI::ListAdd(table, "x" + k + #LF$ + "y") : Next : AUI::TableSort(table, 0, 1) : AUI::ObjectFree(table) : Next : CheckQuad(AUI::TestCounter(0), before, "200 angelegt und freigegeben")
table = AUI::TableCreate(view, #Left, #Top, 300, 200) : AUI::TableAddColumn(table, "A", 100, 0) : Mouse(view, #WM_LBUTTONDOWN, 152, 55) : Mouse(view, #WM_MOUSEMOVE, 160, 55) : AUI::ObjectFree(table) : Mouse(view, #WM_MOUSEMOVE, 170, 55) : Mouse(view, #WM_LBUTTONUP, 170, 55) : CheckQuad(AUI::TableColumnCount(table), 0, "beim Ziehen freigegeben") : CheckError(AUI::#ErrorCode_InvalidHandle, "beim Ziehen freigegeben")
second = AUI::ViewCreate(WindowID(0), 0, #High, 200, 200) : table = AUI::TableCreate(second, 0, 0, 100, 100) : AUI::TableAddColumn(table, "A", 200, 0) : For i = 0 To 9 : AUI::ListAdd(table, "x" + i) : Next : AUI::ObjectFree(second) : CheckQuad(AUI::ListCount(table), 0, "mit der View freigegeben")
; Shutdown räumt nach Platznummern auf, hier kommen dadurch beide Leisten vor ihrer Tabelle dran
Define Dim Slots(2) : For i = 0 To 2 : Slots(i) = AUI::LabelCreate(view, 0, 0, 1, 1, "", 0) : Next : SortArray(Slots(), #PB_Sort_Ascending) : For i = 0 To 2 : AUI::ObjectFree(Slots(i)) : Next
table = AUI::TableCreate(view, 0, 0, 100, 100) : AUI::TableAddColumn(table, "A", 200, 0) : For i = 0 To 9 : AUI::ListAdd(table, "x" + i) : AUI::ListSetPicture(table, i, Picture) : Next : ShotAway() : Check(Bool(AUI::TestAcross(table) And AUI::TestBar(table)), "beide Leisten sind da") : AUI::ObjectFree(Picture) : CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")

CheckAllFunctions("ControlGetX,ControlGetY,ControlGetWidth,ControlGetHeight,ControlGetVisible,ViewEnableZoom,Font,ControlSetFont,Animation,Drop,Drag,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,Option,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Version,Event,View,Label,Checkbox,Switch,Slider,Progress,ControlGetText,ControlSetRange,ControlSetPicture,ControlSetTooltip,ControlSetAcc,ControlReveal,TextField,Theme,Combo,Menu,ListEnableMenu,ListMenuRow,Editor")
TestEnd()
