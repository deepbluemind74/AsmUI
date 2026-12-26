; EditorModeTests.pb - prüft den Editor in festen Fällen: Fehler, Tasten, Maus, Leisten, Eingabemethode, Anhängen,
; Nur-Lesen, Zeichnen, DPI, Speichermangel und Lebensdauer. Zufällige Eingaben gegen ein Modell: EditorTests.pb

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Ime.pbi"
XIncludeFile "fixtures/DWriteReference.pbi"
XIncludeFile "EditorModel.pbi"

#Selected = $0067C0
#MaxText = 16777216

Global ThreadResult, Foreign

Procedure.s BoxOf(handle)
  ProcedureReturn Str(AUI::TestGet(handle, 1)) + "," + Str(AUI::TestGet(handle, 2)) + "," + Str(AUI::TestGet(handle, 3)) + "," + Str(AUI::TestGet(handle, 4))
EndProcedure

Procedure.s Quoted(text$) ; für Meldungen
  ProcedureReturn "'" + ReplaceString(ReplaceString(Left(text$, 60), #LF$, "|"), #TAB$, "»") + "'"
EndProcedure

Procedure CheckText(is$, should$, name$)
  Check(Bool(is$ = should$), name$, ": " + Quoted(is$) + " statt " + Quoted(should$))
EndProcedure

Procedure CheckEditor(text$, first, count, name$)
  Protected is$ = AUI::ControlGetText(editor), a = AUI::TextFieldSelectionStart(editor), b = AUI::TextFieldSelectionLength(editor)
  Check(Bool(is$ = text$ And a = first And b = count And AUI::TestEditor(editor, 9)), name$, ": " + Quoted(is$) + " " + Str(a) + "+" + Str(b) + " statt " + Quoted(text$) + " " + Str(first) + "+" + Str(count))
EndProcedure

; Steht der Cursor in dieser Reihe des Bilds, so viele Pixel vom Anfang des Texts?
Procedure CheckCaret(row, x, name$)
  Protected point.POINT
  GetCaretPos_(@point)
  Check(Bool(point\x = EX + Inset + x And point\y = EY + Above + row * RowHeight), name$, ": Cursor bei " + Str(point\x - EX - Inset) + "," + StrD((point\y - EY - Above) / RowHeight, 1) + " statt " + Str(x) + "," + Str(row))
EndProcedure

Procedure SpanOf(text$)
  Protected layout.HitLayout = RefLayoutCreate("Segoe UI", 12, 400, 0, text$, 10000, 30, 0), metrics.HitMetrics, x.f, y.f
  layout\HitTestTextPosition(Len(text$), 0, @x, @y, @metrics) : layout\Release()
  ProcedureReturn RoundEven(x)
EndProcedure

Procedure Fill(text$, first = 0, count = 0)
  AUI::ControlSetText(editor, text$) : AUI::TextFieldSelect(editor, first, count) : Pump(1) : Clicks = 0
EndProcedure

Procedure TapRow(row, x, shift = #False)
  Tap(EX + Inset + x, EY + Above + row * RowHeight + RowHeight / 2, shift)
EndProcedure

; Ein neuer Klick zählt nicht als Doppelklick, wenn dazwischen einer weit weg war
Procedure Away()
  Tap(EX + EW - 20, EY + 1) : Tap(EX + 1, EY + EH - 2)
EndProcedure

Procedure CountPixels(left, top, right, bottom, color)
  Protected x, y, count
  For y = top To bottom - 1 : For x = left To right - 1 : count + Bool(Pixel(x, y) = color) : Next : Next
  ProcedureReturn count
EndProcedure

Procedure ForeignThread(handle)
  ThreadResult = AUI::EditorCreate(view, 0, 0, 1, 1, "") + AUI::EditorAppend(handle, "x") + AUI::EditorSetWrap(handle, #False)
EndProcedure

Procedure.s Numbers(from, stop) ; Zeilen "Zeile 1", "Zeile 2" …
  Protected text$
  While from <= stop : text$ + "Zeile " + Str(from) : If from < stop : text$ + #LF$ : EndIf : from + 1 : Wend
  ProcedureReturn text$
EndProcedure

Procedure Timer() ; so, als wäre der Timer beim Ziehen abgelaufen
  SendMessage_(window, #WM_TIMER, 5, 0)
EndProcedure

Define a, b, c, d, i, k, n, x, ok, before, error, text$, text2$, detail$, thread, box.RECT, origin.POINT, tabs, button, area, menu, field, *copy = AllocateMemory(#Wide * #High * 4)

AddTokens() : RefStart()
OpenTestWindow(0, #W, #H)

; --- Fehler ---

CheckQuad(AUI::EditorCreate(0, 0, 0, 1, 1, ""), 0, "Anlegen ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Anlegen ohne Init")
AUI::Init()
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
b = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(b), Green(b), Red(b))
CheckQuad(AUI::EditorCreate(4711, 0, 0, 1, 1, ""), 0, "Anlegen in einer View, die es nicht gibt") : CheckError(AUI::#ErrorCode_InvalidHandle, "Anlegen in einer View, die es nicht gibt")
button = AUI::ButtonCreate(view, 10, 10, 60, 30, "Knopf") : field = AUI::TextFieldCreate(view, 10, 360, 100, 30, "")
MockIme()
Place(100, 100, 300, 150, #True) : Baseline = 13
Check(editor, "EditorCreate") : CheckEditor("", 0, 0, "leerer Editor") : CheckCaret(0, 0, "leerer Editor")
ok = #True
For i = 0 To 8
  c = AUI::#ErrorCode_WrongType : AUI::LastError()
  Select i
    Case 0 : a = AUI::EditorSetWrap(field, 0)
    Case 1 : a = AUI::EditorAppend(field, "x")
    Case 2 : a = AUI::TextFieldSetPassword(editor, #True)
    Case 3 : a = AUI::ControlSetValue(editor, 1)
    Case 4 : a = AUI::ControlSetRange(editor, 0, 1)
    Case 5 : a = AUI::EditorAppend(view, "x")
    Case 6 : a = AUI::EditorSetWrap(4711, 0) : c = AUI::#ErrorCode_InvalidHandle
    Case 7 : a = AUI::EditorAppend(4711, "x") : c = AUI::#ErrorCode_InvalidHandle
    Case 8 : a = AUI::NumberFieldSetDecimals(editor, 1)
  EndSelect
  If a Or AUI::LastError() <> c : ok = #False : detail$ = ": Funktion " + Str(i) + ", Fehlercode " + Str(AUI::LastError()) : EndIf
Next
Check(ok, "nur passende Funktionen", detail$)
thread = CreateThread(@ForeignThread(), editor) : WaitThread(thread, 10000) : CheckQuad(ThreadResult, 0, "fremder Thread wird abgewiesen") : CheckEditor("", 0, 0, "und ändert nichts")
text$ = Space(#MaxText) : CheckQuad(AUI::ControlSetText(editor, text$), 1, "16777216 Zeichen passen") : CheckQuad(Len(AUI::ControlGetText(editor)), #MaxText, "16777216 Zeichen")
CheckQuad(AUI::EditorAppend(editor, "x"), 0, "Anhängen an den vollen Text") : CheckError(AUI::#ErrorCode_TextTooLong, "Anhängen an den vollen Text") : CheckQuad(AUI::EditorAppend(editor, ""), 1, "nichts anhängen geht")
AUI::TextFieldSelect(editor, 5, 0) : Clicks = 0 : Type("x") : CheckEvents(0, 0, 0, "Tippen in den vollen Text")
AUI::TextFieldSelect(editor, 5, 1) : Type("x") : CheckEvents(1, AUI::#Event_Change, editor, "statt eines Zeichens passt es") : CheckText(Mid(AUI::ControlGetText(editor), 5, 3), " x ", "an der richtigen Stelle")
text$ + " " : CheckQuad(AUI::ControlSetText(editor, text$), 0, "eines mehr nicht") : CheckError(AUI::#ErrorCode_TextTooLong, "eines mehr nicht") : CheckQuad(Len(AUI::ControlGetText(editor)), #MaxText, "der alte Text bleibt")
CheckQuad(AUI::EditorCreate(view, 0, 0, 10, 10, text$), 0, "zu langer Anfangstext") : CheckError(AUI::#ErrorCode_TextTooLong, "zu langer Anfangstext")
AUI::TextFieldSelect(editor, 0, -1) : Press(#VK_DELETE) : CheckEditor("", 0, 0, "alles gelöscht") : Press('Z', #False, #True) : CheckQuad(Len(AUI::ControlGetText(editor)), #MaxText, "und zurück") : text$ = "" : Fill("")

; --- Text ---

AUI::ControlSetText(editor, "a" + #CRLF$ + "b" + #LF$ + "c" + #CR$ + "d" + #TAB$ + "e" + Chr(1) + "f" + Chr($7F) + "g" + Chr($85) + "h" + Chr($2028) + "i" + Chr($2029) + "j" + Chr($9F) + "k" + Chr(11) + "l" + Chr(12) + "m" + #CR$)
CheckEditor("a" + #LF$ + "b" + #LF$ + "c" + #LF$ + "d" + #TAB$ + "efg" + #LF$ + "h" + #LF$ + "i" + #LF$ + "jk" + #LF$ + "l" + #LF$ + "m" + #LF$, 0, 0, "jeder Umbruch wird ein Zeilenvorschub, andere Steuerzeichen fallen weg")
CheckQuad(AUI::TestEditor(editor, 1), 10, "zehn Reihen, die letzte ist leer")
Fill("ab" + #LF$ + "cd", 1, 3) : CheckEditor("ab" + #LF$ + "cd", 1, 3, "Auswahl über einen Umbruch") : AUI::TextFieldSelect(editor, 2, -1) : CheckEditor("ab" + #LF$ + "cd", 2, 3, "bis zum Ende") : CheckCaret(1, SpanOf("cd"), "Cursor hinter der Auswahl")
text$ = "x" + Token$(9) + "y" + #LF$ + Token$(10) : Fill(text$, 3, 1) : CheckEditor(text$, 1, Len(Token$(9)), "angeschnittenes Emoji kommt ganz dazu")
c = AUI::EditorCreate(view, 0, 0, 10, 10, "eins" + #CRLF$ + "zwei") : CheckText(AUI::ControlGetText(c), "eins" + #LF$ + "zwei", "Anfangstext") : AUI::ObjectFree(c)

; --- Tasten durch die Warteschlange von PureBasic ---

Fill("ab", 1) : Key(#VK_RETURN) : CheckEditor("a" + #LF$ + "b", 2, 0, "Eingabetaste") : CheckEvents(1, AUI::#Event_Change, editor, "Eingabetaste, einmal") : CheckCaret(1, 0, "Cursor am Anfang der neuen Zeile")
Key('X') : CheckEditor("a" + #LF$ + "xb", 3, 0, "tippen") : Key(#VK_TAB, #False, #True) : CheckEditor("a" + #LF$ + "x" + #TAB$ + "b", 4, 0, "Strg+Tab fügt einen Tabulator ein") : CheckEvents(2, AUI::#Event_Change, editor, "Strg+Tab")
CheckQuad(AUI::TestFocus(view), editor, "der Fokus bleibt") : Press('Z', #False, #True) : CheckEditor("a" + #LF$ + "b", 2, 0, "der Tabulator gehört beim Rückgängig zum Wort davor") : Fill("a" + #LF$ + "xb", 3)
Key(#VK_TAB) : Check(Bool(AUI::TestFocus(view) <> editor), "Tab verlässt den Editor") : Key(#VK_TAB, #True) : CheckQuad(AUI::TestFocus(view), editor, "Umschalt+Tab geht zurück") : CheckEditor("a" + #LF$ + "xb", 3, 0, "Tab in den Editor lässt den Cursor, wo er war") : Key(#VK_TAB, #True, #True) : CheckEditor("a" + #LF$ + "xb", 3, 0, "Strg+Umschalt+Tab gehört dem Programm")
Fill(Numbers(1, 40)) : Wheel(-120, 150, 150) : a = AUI::TestEditor(editor, 0) : Key(#VK_TAB) : Key(#VK_TAB, #True) : Check(Bool(a > 0 And AUI::TestEditor(editor, 0) = 0), "und holt ihn ins Bild", ": " + Str(a) + ", " + Str(AUI::TestEditor(editor, 0))) : Fill("a" + #LF$ + "xb", 3)
Key(#VK_UP) : CheckEditor("a" + #LF$ + "xb", 1, 0, "Pfeil auf") : Key(#VK_UP) : CheckEditor("a" + #LF$ + "xb", 1, 0, "höher geht es nicht") : Key(#VK_DOWN) : CheckEditor("a" + #LF$ + "xb", 3, 0, "Pfeil ab in dieselbe Spalte")
ok = #True : For i = 1 To 2 : If Press(Val(StringField("27,112", i, ","))) : ok = #False : EndIf : Next : Check(ok, "Esc und F1 gehören dem Programm")
ok = #True : For i = 1 To 5 : If Press(Val(StringField("13,38,40,33,34", i, ","))) : ok = #False : EndIf : Next : Check(ok, "die Tasten des Editors auch dem Programm gemeldet") ; Rückgabe von WM_KEYDOWN ist immer 0
Fill("Text", 0, -1) : Press('A', #False, #True, #True) : Press('X', #False, #True, #True) : Press(#VK_BACK, #False, #True, #True) : CheckEditor("Text", 0, 4, "AltGr ist kein Strg") : Hold(#False, #False)

AUI::ControlFocus(field) : Key(#VK_TAB, #False, #True) : CheckText(AUI::ControlGetText(field), "", "Strg+Tab im Textfeld ist kein Tabulator") : c = AUI::ViewCreate(WindowID(0), 0, 0, 50, 50) : SetFocus_(AUI::ViewWindow(c)) : Key(#VK_TAB, #False, #True) : CheckQuad(AUI::ObjectFree(c), 1, "Strg+Tab in einer leeren View") : SetFocus_(window) : AUI::ControlFocus(editor)

; In einem Reiter wechselt Strg+Tab die Seite
tabs = AUI::TabsCreate(view, 300, 260, 200, 120) : a = AUI::TabsAdd(tabs, "eins") : b = AUI::TabsAdd(tabs, "zwei") : c = AUI::EditorCreate(a, 5, 5, 100, 50, "") : AUI::ControlFocus(c)
Key(#VK_TAB, #False, #True) : CheckText(AUI::ControlGetText(c) + Str(AUI::ControlGetValue(tabs)), "1", "in einem Reiter wechselt Strg+Tab die Seite") : AUI::ObjectFree(tabs) : AUI::ControlFocus(editor)

; --- Maus ---

text$ = "eins, zwei" + #LF$ + #LF$ + "drei vier" : Fill(text$)
TapRow(2, SpanOf("dr")) : CheckEditor(text$, 14, 0, "Klick in die dritte Zeile") : Away() : TapRow(1, 50) : CheckEditor(text$, 11, 0, "Klick in die leere Zeile") : Away()
TapRow(0, 250) : CheckEditor(text$, 10, 0, "Klick hinter die Zeile") : Away() : TapRow(6, 0) : CheckEditor(text$, 12, 0, "Klick unter den Text: letzte Zeile, diese Spalte") : Away()
x = SpanOf("eins, z") : TapRow(0, x) : TapRow(0, x) : CheckEditor(text$, 6, 4, "Doppelklick wählt das Wort") : TapRow(0, x) : CheckEditor(text$, 0, 10, "Dreifachklick wählt die Zeile ohne den Umbruch") : TapRow(0, x) : CheckQuad(AUI::TextFieldSelectionLength(editor), 0, "der vierte Klick beginnt von vorn") : Away()
Tap(EX + Inset + SpanOf("ei"), EY + 3) : CheckEditor(text$, 2, 0, "Klick in den Rand über dem Text") : Away()
TapRow(1, 1) : TapRow(1, 1) : CheckEditor(text$, 11, 1, "Doppelklick in eine leere Zeile wählt sie") : Away()
TapRow(0, SpanOf("ei")) : TapRow(2, SpanOf("drei"), #True) : CheckEditor(text$, 2, 14, "Umschalt+Klick erweitert die Auswahl") : Away()
MouseAt(#WM_LBUTTONDOWN, EX + 8 + SpanOf("drei"), EY + 45) : MouseAt(#WM_MOUSEMOVE, EX + 8 + SpanOf("ei"), EY + 12) : CheckEditor(text$, 2, 14, "Ziehen wählt rückwärts aus")
MouseAt(#WM_MOUSEMOVE, EX + 1, EY + 50) : CheckEditor(text$, 12, 4, "Ziehen am linken Rand") : MouseAt(#WM_LBUTTONUP, EX + 1, EY + 50) : MouseAt(#WM_MOUSEMOVE, EX + 100, EY + 12) : CheckEditor(text$, 12, 4, "nach dem Loslassen nichts mehr") : Away()
MouseAt(#WM_MOUSEMOVE, 200, 115) : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_IBEAM)), "Mauszeiger im Text")
Fill(Numbers(1, 40)) : MouseAt(#WM_MOUSEMOVE, EX + EW - 5, 150) : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_ARROW)), "über der Leiste ein Pfeil")
; Ziehen über den Rand hinaus scrollt, solange die Maus dort steht
MouseAt(#WM_LBUTTONDOWN, EX + 8, EY + 10) : MouseAt(#WM_MOUSEMOVE, EX + 8, EY + EH + 5) : n = AUI::TestEditor(editor, 0) : Check(Bool(n = 1), "Ziehen nach unten scrollt", ": " + Str(n))
Timer() : CheckQuad(AUI::TestEditor(editor, 0), 2, "und mit dem Timer weiter") : MouseAt(#WM_MOUSEMOVE, EX + 8, EY + EH + 40) : a = AUI::TestEditor(editor, 0) : Timer() : CheckQuad(AUI::TestEditor(editor, 0) - a, 3, "weiter weg geht es schneller")
For i = 1 To 40 : Timer() : Next : CheckQuad(AUI::TestEditor(editor, 0), 40 - AUI::TestEditor(editor, 2), "bis zum Ende") : CheckQuad(AUI::TextFieldSelectionStart(editor), 0, "ausgewählt ist alles ab dem Klick")
a = AUI::TestEditor(editor, 0) : MouseAt(#WM_MOUSEMOVE, EX + 8, EY - 5) : CheckQuad(AUI::TestEditor(editor, 0), a - 1, "Ziehen nach oben scrollt sofort") : Timer() : CheckQuad(AUI::TestEditor(editor, 0), a - 2, "knapp daneben geht es langsam weiter") : MouseAt(#WM_MOUSEMOVE, EX + 8, EY + 40) : a = AUI::TestEditor(editor, 0) : Timer() : CheckQuad(AUI::TestEditor(editor, 0), a, "im Text scrollt nichts")
MouseAt(#WM_MOUSEMOVE, EX + 9, EY + 40) : CheckQuad(KillTimer_(window, 5), 0, "dort läuft auch kein Timer") : MouseAt(#WM_MOUSEMOVE, EX + 8, EY - 5) : CheckQuad(KillTimer_(window, 5), 1, "daneben schon")
MouseAt(#WM_MOUSEMOVE, EX + 8, EY - 5000) : a = AUI::TestEditor(editor, 0) : Timer() : CheckQuad(AUI::TestEditor(editor, 0), a - 8, "höchstens acht Reihen auf einmal") : MouseAt(#WM_MOUSEMOVE, EX + 8, EY - 20) : For i = 1 To 40 : Timer() : Next : CheckQuad(AUI::TestEditor(editor, 0), 0, "nach oben ebenso") : MouseAt(#WM_LBUTTONUP, EX + 8, EY - 20) : a = AUI::TextFieldSelectionStart(editor) : Timer() : CheckQuad(AUI::TextFieldSelectionStart(editor), a, "nach dem Loslassen nicht mehr") : Away()
Fill(Numbers(1, 40)) : TapRow(1, 10) : MouseAt(#WM_LBUTTONDOWN, EX + 18, EY + 30) : MouseAt(#WM_MOUSEMOVE, EX + 8, EY + EH + 5) : Timer() : CheckEditor(Numbers(1, 40), 8, 5, "nach einem Doppelklick zieht die Maus nichts") : CheckQuad(AUI::TestEditor(editor, 0), 0, "und scrollt nicht") : MouseAt(#WM_LBUTTONUP, EX + 8, EY + EH + 5) : Away()
; ein echter Timer
Fill(Numbers(1, 40)) : MouseAt(#WM_LBUTTONDOWN, EX + 8, EY + 10) : MouseAt(#WM_MOUSEMOVE, EX + 8, EY + EH + 5) : i = 0 : While AUI::TestEditor(editor, 0) < 5 And i < 200 : Delay(10) : Pump(1) : i + 1 : Wend
Check(Bool(AUI::TestEditor(editor, 0) >= 5), "der Timer läuft von selbst") : MouseAt(#WM_LBUTTONUP, EX + 8, EY + EH + 5) : a = AUI::TestEditor(editor, 0) : Delay(120) : Pump() : CheckQuad(AUI::TestEditor(editor, 0), a, "und hört mit dem Loslassen auf") : Away()

; --- Leisten ---

Fill(Numbers(1, 40)) : a = AUI::TestEditorBar(editor, 0) : Check(a, "langer Text: Leiste") : CheckText(BoxOf(a), "386,100,400,250", "Lage der Leiste") : CheckQuad(AUI::TestEditorBar(editor, 1), 0, "mit Umbruch keine waagerechte")
Tap(393, 240) : n = AUI::TestEditor(editor, 0) : Check(Bool(n > 0), "Klick auf die Leiste blättert", ": " + Str(n)) : CheckQuad(AUI::TextFieldSelectionStart(editor), 0, "der Cursor bleibt")
MouseAt(#WM_LBUTTONDOWN, 393, 105) : MouseAt(#WM_LBUTTONUP, 393, 105) : Press(#VK_LEFT) : CheckQuad(AUI::TestEditor(editor, 0), 0, "eine Taste holt den Cursor ins Bild")
MouseAt(#WM_LBUTTONDOWN, 393, 110) : MouseAt(#WM_MOUSEMOVE, 393, 400) : CheckQuad(AUI::TestEditor(editor, 0), 40 - AUI::TestEditor(editor, 2), "Daumen ziehen bis ans Ende") : MouseAt(#WM_LBUTTONUP, 393, 400)
AUI::ControlShow(editor, #False) : CheckQuad(AUI::TestGet(a, 0) & 128, 128, "die Leiste verschwindet mit") : AUI::ControlShow(editor, #True) : AUI::ControlFocus(editor)
AUI::ControlResize(editor, 120, 110, 200, 100) : CheckText(BoxOf(AUI::TestEditorBar(editor, 0)), "306,110,320,210", "die Leiste geht mit") : AUI::ControlResize(editor, EX, EY, EW, EH)
AUI::ControlFocus(button) : AUI::ControlResize(editor, EX + 7, EY + 5, EW, EH) : CheckText(BoxOf(AUI::TestEditorBar(editor, 0)), "393,105,407,255", "auch wenn er nur verschoben wird") : AUI::ControlResize(editor, EX, EY, EW, EH) : AUI::ControlFocus(editor)
Fill("kurz") : CheckQuad(AUI::TestEditorBar(editor, 0), 0, "kurzer Text: keine Leiste")
n = Wheel(-120, 150, 150) : Fill(Numbers(1, 40)) : Wheel(-120, 150, 150) : Check(Bool(AUI::TestEditor(editor, 0) > 0), "Mausrad") : a = AUI::TestEditor(editor, 0) : Wheel(120, 150, 150) : CheckQuad(AUI::TestEditor(editor, 0), 0, "und zurück")
Wheel(-40, 150, 150) : Wheel(-40, 150, 150) : Wheel(-40, 150, 150) : CheckQuad(AUI::TestEditor(editor, 0), a, "drei Drittel sind eine Raste") : AUI::ControlFocus(button) : Wheel(-120, 150, 150) : CheckQuad(AUI::TestEditor(editor, 0), 2 * a, "auch ohne Fokus") : AUI::ControlFocus(editor)
AUI::EditorSetWrap(editor, #False) : Fill("kurz" + #LF$ + ReplaceString(Space(80), " ", "W") + #LF$ + "Ende") : a = AUI::TestEditorBar(editor, 1) : Check(a, "ohne Umbruch: waagerechte Leiste") : CheckText(BoxOf(a), "100,236,386,250", "ihre Lage") : CheckQuad(AUI::TestEditorBar(editor, 0), 0, "drei Zeilen: keine senkrechte")
AUI::EditorAppend(editor, #LF$ + Numbers(1, 40)) : CheckText(BoxOf(AUI::TestEditorBar(editor, 0)), "386,100,400,236", "beide Leisten: die senkrechte endet über der anderen") : Press(#VK_RIGHT) : UpdateWindow_(window) : Press(#VK_RIGHT) : CheckQuad(GetUpdateRect_(window, @box, 0), 0, "ohne Umbruch zeichnet der Cursor allein auch nichts neu")
Fill("kurz" + #LF$ + ReplaceString(Space(80), " ", "W") + #LF$ + "Ende") : Wheel(-120, 150, 150, #WM_MOUSEHWHEEL) : CheckQuad(AUI::TestEditor(editor, 3), 0, "weiter nach links geht es nicht")
SystemParametersInfo_(#SPI_GETWHEELSCROLLLINES, 0, @n, 0) : Wheel(120, 150, 150, #WM_MOUSEHWHEEL) : CheckQuad(AUI::TestEditor(editor, 3), n * 2 * 16, "waagerechtes Mausrad: eine Zeile zählt wie zwei Reihenhöhen") : Press(#VK_RIGHT) : CheckQuad(AUI::TestEditor(editor, 3), SpanOf("k"), "scrollt nur, bis der Cursor zu sehen ist") : Press(#VK_LEFT) : CheckQuad(AUI::TestEditor(editor, 3), 0, "am Anfang der Zeile ganz zurück")
Press(#VK_DOWN) : Press(#VK_END) : CheckQuad(AUI::TestEditor(editor, 3), AUI::TestEditor(editor, 5) + 2 - 276, "am Ende der langen Zeile") : Press(#VK_DOWN) : CheckEditor(AUI::ControlGetText(editor), 90, 0, "darunter ist die Zeile kürzer") : CheckQuad(AUI::TestEditor(editor, 3), SpanOf("Ende"), "die kurze Zeile kommt ins Bild")
Press(#VK_UP) : CheckQuad(AUI::TextFieldSelectionStart(editor), 85, "die Spalte bleibt gemerkt") : Press(#VK_HOME) : MouseAt(#WM_LBUTTONDOWN, 110, 243) : MouseAt(#WM_MOUSEMOVE, 500, 243) : MouseAt(#WM_LBUTTONUP, 500, 243) : CheckQuad(AUI::TestEditor(editor, 3), AUI::TestEditor(editor, 5) + 2 - 276, "Daumen der waagerechten Leiste") : AUI::EditorSetWrap(editor, #True) : Away()

; Bei geschätzten Reihen führt die Leiste ganz unten trotzdem ans Ende. Das Ende bleibt zu sehen, wenn sich die Breite ändert
Fill(ReplaceString(Space(3000), " ", "WWWWW WWWWW WWWWW WWWWW WWWWW WWWWW WWWWW" + #LF$)) : MouseAt(#WM_LBUTTONDOWN, 393, 104) : MouseAt(#WM_MOUSEMOVE, 393, 400) : MouseAt(#WM_LBUTTONUP, 393, 400)
CheckQuad(AUI::TestEditor(editor, 0), AUI::TestEditor(editor, 1) - AUI::TestEditor(editor, 2), "die Leiste führt auch ans Ende von 3000 Zeilen") : k = AUI::TestEditor(editor, 7) : Check(Bool(k > 2900), "dafür wird nicht alles gesetzt", ": " + Str(3001 - k))
AUI::ControlResize(editor, EX, EY, 150, EH) : CheckQuad(AUI::TestEditor(editor, 0), AUI::TestEditor(editor, 1) - AUI::TestEditor(editor, 2), "schmaler bleibt das Ende zu sehen") : AUI::ControlResize(editor, EX, EY, EW, EH) : CheckQuad(AUI::TestEditor(editor, 0), AUI::TestEditor(editor, 1) - AUI::TestEditor(editor, 2), "breiter auch") : Away()

; Ein Editor in einem Scrollbereich: erst scrollt er, dann der Bereich. Der Cursor eines hohen Editors kommt ins Bild
area = AUI::ScrollAreaCreate(view, 300, 260, 250, 120) : c = AUI::EditorCreate(area, 10, 10, 200, 60, Numbers(1, 9)) : d = AUI::EditorCreate(area, 10, 100, 200, 800, Numbers(1, 50))
Wheel(-10, 330, 290) : CheckQuad(AUI::TestEditor(c, 0) + AUI::ControlGetValue(area), 0, "ein Bruchteil einer Raste gehört auch dem Editor")
k = Wheel(-120, 330, 290) : Check(Bool(AUI::TestEditor(c, 0) > 0 And AUI::ControlGetValue(area) = 0), "Mausrad im Scrollbereich: erst der Editor") : For i = 1 To 5 : Wheel(-120, 330, 290) : Next : Check(Bool(AUI::ControlGetValue(area) > 0), "dann der Bereich")
AUI::ControlFocus(c) : Press(#VK_HOME, #False, #True) : AUI::ControlFocus(editor) : AUI::ControlSetValue(area, 40) : AUI::ControlFocus(c) : CheckQuad(AUI::ControlGetValue(area), 10, "ein Editor, der hineinpasst, kommt ganz ins Bild") : AUI::ControlFocus(editor)
AUI::ControlFocus(d) : Check(Bool(AUI::ControlGetValue(area) <= 106 And AUI::ControlGetValue(area) >= 0), "ein hoher Editor mit dem Fokus zeigt die Reihe mit dem Cursor", ": " + Str(AUI::ControlGetValue(area)))
Press(#VK_LEFT) : GetCaretPos_(@box) : Check(Bool(box\top > 260 And box\top <= 380 - 16), "dort steht auch der Cursor", ": " + Str(box\top)) : AUI::ControlSetValue(area, AUI::ControlGetValue(area) - 7) : i = box\top : GetCaretPos_(@box) : CheckQuad(box\top, i + 7, "der Cursor scrollt mit dem Bereich")
Press(#VK_END, #False, #True) : n = AUI::ControlGetValue(area) : Check(Bool(n + 120 >= 100 + 6 + 48 * 16 And n <= 100 + 6 + 48 * 16), "und folgt ihm ans Ende", ": " + Str(n)) : Press(#VK_HOME, #False, #True) : Check(Bool(AUI::ControlGetValue(area) <= 106), "und zurück")
AUI::ControlFocus(editor) : AUI::ScrollAreaSetHorizontal(area, #True) : AUI::ControlResize(d, 10, 100, 400, 800) : AUI::ControlSetScrollX(area, 30) : AUI::TextFieldSelect(d, Len(Numbers(1, 30)), 0) : AUI::ControlFocus(d) : CheckQuad(AUI::ControlGetScrollX(area), 10, "zur Seite zählt nicht die Reihe, sondern der ganze Editor") : AUI::ObjectFree(area) : AUI::ControlFocus(editor)

; --- Nur lesen ---

Fill("eins" + #LF$ + "zwei", 2) : AUI::TextFieldSetReadOnly(editor, #True) : Type("x") : Press(#VK_RETURN) : Press(#VK_BACK) : Press(#VK_DELETE) : Key(#VK_TAB, #False, #True)
CheckEditor("eins" + #LF$ + "zwei", 2, 0, "nur lesen") : CheckEvents(0, 0, 0, "nur lesen meldet nichts") : AUI::ControlFocus(editor) : Press(#VK_DOWN, #True) : CheckEditor("eins" + #LF$ + "zwei", 2, 4, "Bewegen und Auswählen gehen")
CheckQuad(AUI::EditorAppend(editor, "!"), 1, "Anhängen geht auch") : CheckText(AUI::ControlGetText(editor), "eins" + #LF$ + "zwei!", "Anhängen beim Nur-Lesen") : AUI::TextFieldSetReadOnly(editor, #False) : Type("x") : CheckText(AUI::ControlGetText(editor), "eixwei!", "wieder änderbar") ; "ns", Umbruch und "z" waren ausgewählt
AUI::TextFieldSetReadOnly(editor, #True) : Press('Z', #False, #True) : CheckText(AUI::ControlGetText(editor), "eixwei!", "Rückgängig geht beim Nur-Lesen nicht") : AUI::TextFieldSetReadOnly(editor, #False) : Press('Z', #False, #True) : CheckText(AUI::ControlGetText(editor), "eins" + #LF$ + "zwei!", "danach schon")

; --- Anhängen ---

Fill("") : ok = #True : For i = 1 To 30 : If AUI::EditorAppend(editor, "Zeile " + Str(i) + #CRLF$) = 0 : ok = #False : EndIf : Next
Check(ok, "EditorAppend") : CheckEditor(Numbers(1, 30) + #LF$, 0, 0, "der Cursor bleibt am Anfang") : CheckEvents(0, 0, 0, "Anhängen meldet nichts") : CheckQuad(AUI::TestEditor(editor, 0), 31 - AUI::TestEditor(editor, 2), "das Ende ist zu sehen")
Wheel(120, 150, 150) : a = AUI::TestEditor(editor, 0) : AUI::EditorAppend(editor, "neu" + #LF$) : CheckQuad(AUI::TestEditor(editor, 0), a, "wer hochgescrollt hat, bleibt dort") : Press(#VK_END, #False, #True) : n = Len(AUI::ControlGetText(editor)) : AUI::EditorAppend(editor, "ende") : CheckQuad(AUI::TextFieldSelectionStart(editor), n, "auch ein Cursor am Ende bleibt stehen")
Fill("abc", 1, 1) : Type("x") : AUI::EditorAppend(editor, "def") : Press('Z', #False, #True) : CheckEditor("abcdef", 1, 1, "Rückgängig wirkt nur auf das Getippte") : Press('Y', #False, #True) : CheckEditor("axcdef", 2, 0, "Wiederholen auch")
Fill("ae", 2) : AUI::EditorAppend(editor, Chr($301) + "b") : CheckEditor("ae" + Chr($301) + "b", 1, 0, "ein Akzent kommt dazu: der Cursor steht nicht mitten im Zeichen") : CheckQuad(AUI::EditorAppend(editor, Chr(1)), 1, "nur ein Steuerzeichen")
Fill("ae", 1, 1) : AUI::EditorAppend(editor, Chr($301)) : CheckEditor("ae" + Chr($301), 1, 0, "Akzent bei Auswahl bis zum Ende") : Fill("ae", 2) : Press(#VK_HOME, #True) : AUI::EditorAppend(editor, Chr($301)) : CheckEditor("ae" + Chr($301), 0, 1, "Akzent bei Auswahl vom Ende her") : Fill("ae", 0, -1) : AUI::EditorAppend(editor, Chr($301)) : CheckEditor("ae" + Chr($301), 0, 1, "Akzent bei Auswahl von allem")
ok = #True : For i = 1 To 20 : Fill("ae", 2) : AUI::TestFailCom(i) : a = AUI::EditorAppend(editor, Chr($301)) : AUI::TestFailCom(0) : n = AUI::TextFieldSelectionStart(editor) : If a = 0 Or (n <> 1 And n <> 2) : ok = #False : EndIf : Next : Check(ok, "dabei darf DirectWrite scheitern")

; --- Lange Absätze ---

; Ein Absatz mit mehr als 4096 Zeichen wird geteilt, möglichst hinter einer Lücke und nie in einem Zeichen
AUI::EditorSetWrap(editor, #False) : detail$ = "" : n = 0 : Restore Cuts
Repeat
  Read.s text2$ : If text2$ = "" : Break : EndIf
  Read.l a : Read.l b ; hier steht text2$ zwischen lauter "a", und hier soll der zweite Abschnitt beginnen
  AUI::ControlSetText(editor, LSet("", a, "a") + U(text2$) + LSet("", 400, "a")) : Press(#VK_DOWN) : n + 1
  If AUI::TextFieldSelectionStart(editor) <> b : detail$ + ", " + text2$ + " bei " + Str(a) + ": " + Str(AUI::TextFieldSelectionStart(editor)) + " statt " + Str(b) : EndIf
ForEver
Check(Bool(detail$ = "" And n = 20), Str(n) + " Stellen zum Teilen", detail$) : AUI::EditorSetWrap(editor, #True)
DataSection
  Cuts:
  Data.s "61" : Data.l 4000, 4096                               ; nirgends eine Lücke
  Data.s "20" : Data.l 4000, 4001                               ; Leerzeichen
  Data.s "9" : Data.l 3900, 3901                                ; Tabulator
  Data.s "20" : Data.l 3840, 3841                               ; so weit zurück wird gesucht
  Data.s "20" : Data.l 3839, 4096                               ; weiter nicht
  Data.s "20" : Data.l 4095, 4096
  Data.s "20 301" : Data.l 4000, 4096                           ; der Akzent gehört zum Leerzeichen
  Data.s "D83D DE00" : Data.l 4095, 4095                        ; Emoji aus zwei Teilen
  Data.s "D83D DC69 200D D83D DCBB" : Data.l 4092, 4092         ; aus zwei Emoji zusammengesetzt
  Data.s "D83D DC69 200D 62" : Data.l 4093, 4093                ; nach dem Verbinder gehört alles dazu
  Data.s "61 301" : Data.l 4095, 4095                           ; Akzent
  Data.s "2764 FE0F" : Data.l 4095, 4095                        ; Form des Zeichens davor
  Data.s "1112 1161" : Data.l 4095, 4095                        ; Teile einer koreanischen Silbe
  Data.s "D83D DC4D D83C DFFB" : Data.l 4094, 4094              ; Hautfarbe
  Data.s "D83C DDE9 D83C DDEA" : Data.l 4094, 4093              ; Flagge, vorsichtshalber auch vor dem ersten
  Data.s "61 D83C DF0D" : Data.l 4095, 4096                     ; Weltkugel, sie steht für sich
  Data.s "D83C DFF4 DB40 DC67 DB40 DC7F" : Data.l 4094, 4094    ; Flagge mit unsichtbaren Zusätzen
  Data.s "62 4E2D" : Data.l 4095, 4096                          ; Chinesisch lässt sich überall teilen
  Data.s "A" : Data.l 4096, 4097                                ; genau 4096 Zeichen passen in einen
  Data.s "A" : Data.l 4095, 4096
  Data.s ""
EndDataSection
Fill(LSet("", 4090, "a") + LSet("", 300, Chr($301))) : CheckQuad(AUI::TestEditor(editor, 4), 2, "lauter Akzente: geteilt wird trotzdem")
; Reihen, die nie zu sehen waren, sind geschätzt
text$ = ReplaceString(Space(500), " ", Left(ReplaceString(Space(9), " ", "ab cd ef "), 79) + #LF$) : AUI::ControlResize(editor, EX, EY, 800, EH) : Fill(text$) : k = AUI::TestEditor(editor, 1) : Check(Bool(k >= 501 And k < 800), "500 Zeilen mit Umbruch, geschätzt", ": " + Str(k)) : k = AUI::TestEditor(editor, 7) : Check(Bool(k > 400), "gesetzt sind nur wenige", ": " + Str(501 - k))
Fill(ReplaceString(Space(600), " ", "ab" + #LF$)) : k = AUI::TestEditor(editor, 7) : Check(Bool(k > 500), "auch bei kurzem Text mit vielen Zeilen", ": " + Str(601 - k)) : Fill(ReplaceString(Space(200), " ", "ab" + #LF$)) : CheckQuad(AUI::TestEditor(editor, 7), 0, "kurzer Text ist ganz gesetzt") : Fill(ReplaceString(Space(100), " ", Left(ReplaceString(Space(67), " ", "ab "), 200) + #LF$)) : k = AUI::TestEditor(editor, 7) : Check(Bool(k > 70), "und bei langem mit wenigen Zeilen", ": " + Str(101 - k)) : Fill(text$)
AUI::ControlResize(editor, EX, EY, EW, EH) : AUI::EditorSetWrap(editor, #False) : CheckQuad(AUI::TestEditor(editor, 1), 501, "ohne Umbruch ist die Zahl der Reihen genau")
; Gesetztes bleibt im Speicher, bis es zu viel wird
Fill(Numbers(1, 9)) : CheckQuad(AUI::TestEditor(editor, 8), 9 * 7, "alles Sichtbare bleibt gesetzt") : Fill(Space(1000000)) : n = 0 : For i = 1 To 30 : Press(#VK_NEXT) : n = Upper(n, AUI::TestEditor(editor, 8)) : Next
Check(Bool(n <= 524288 And n > 500000 And AUI::TestEditor(editor, 9)), "höchstens 524288 Zeichen", ": " + Str(n)) : AUI::EditorSetWrap(editor, #True)
Fill("abc" + #LF$ + "d") : AUI::ControlResize(editor, EX, EY, 10, EH) : CheckQuad(AUI::TestEditor(editor, 1), 4, "schmaler als sein Rand: ein Zeichen je Reihe") : AUI::ControlResize(editor, EX, EY, EW, EH) : Fill("")
; Eine andere Höhe verschiebt nichts, solange es nicht sein muss
Fill(Numbers(1, 40)) : Wheel(-120, 150, 150) : a = AUI::TestEditor(editor, 0) : AUI::ControlResize(editor, EX, EY, EW, EH - 50) : CheckQuad(AUI::TestEditor(editor, 0), a, "niedriger: die oberste Reihe bleibt") : AUI::ControlResize(editor, EX, EY, EW, EH) : CheckQuad(AUI::TestEditor(editor, 0), a, "wieder höher auch")
Fill(Numbers(1, 7), 3 * 8) : AUI::ControlResize(editor, EX, EY, EW, 80) : CheckQuad(AUI::TestEditor(editor, 0), 0, "ein Text, der ganz zu sehen war, bleibt am Anfang") : AUI::ControlResize(editor, EX, EY, EW, EH)
; Ohne Umbruch kommt es auf den Maßstab an und nicht auf die Breite
AUI::EditorSetWrap(editor, #False) : Fill("eins" + #LF$ + "zwei") : a = AUI::TestEditor(editor, 5) : AUI::TestSetDpi(view, 192) : CheckQuad(AUI::TestEditor(editor, 6), 32, "192 DPI ohne Umbruch: doppelt so hohe Reihen") : k = AUI::TestEditor(editor, 5) : Check(Bool(Abs(k - 2 * a) <= 2), "und doppelt so breiter Text", ": " + Str(a) + ", " + Str(k)) : AUI::TestSetDpi(view, 96) : CheckQuad(AUI::TestEditor(editor, 5), a, "und zurück") : AUI::EditorSetWrap(editor, #True)
; Beim Shutdown verschwindet eine Leiste manchmal vor ihrem Editor
For i = 0 To 1
  c = AUI::EditorCreate(view, 420, 20, 60, 60, Numbers(1, 40)) : AUI::EditorSetWrap(c, #False) : a = AUI::TestEditorBar(c, i) : AUI::ObjectFree(a) : d = AUI::EditorCreate(view, 420, 100, 60, 60, Numbers(1, 40)) : AUI::EditorSetWrap(d, #False) : AUI::ControlSetText(c, Numbers(1, 50)) ; deren Leisten bekommen den frei gewordenen Speicher
  Check(Bool(a And AUI::TestEditorBar(c, i) = 0 And AUI::TestEditorBar(c, 1 - i)), StringField("senkrechte,waagerechte", i + 1, ",") + " Leiste ist weg", ": " + Str(AUI::TestEditorBar(c, 0)) + ", " + Str(AUI::TestEditorBar(c, 1))) : AUI::ControlResize(c, 420, 20, 50, 70) : AUI::ObjectFree(c) : Check(Bool(AUI::TestEditorBar(d, 0) And AUI::TestEditorBar(d, 1)), "der andere Editor hat seine noch") : AUI::ObjectFree(d)
Next : Fill("")

; --- Verlauf ---

Fill("") : Type("eins zwei") : Press(#VK_RETURN) : Type("drei") : Press('Z', #False, #True) : CheckEditor("eins zwei" + #LF$, 10, 0, "Rückgängig nimmt ein Wort zurück") : Press('Z', #False, #True) : CheckEditor("eins ", 5, 0, "der Umbruch gehört zum Wort davor")
Fill("Grüße an alle", 2) : For i = 1 To 4 : Press(#VK_DELETE) : Next : CheckEditor("Gran alle", 2, 0, "viermal Entf") : Press('Z', #False, #True) : CheckEditor("Grüße an alle", 2, 0, "ist ein Schritt")
Fill("Grüße an alle", 6) : For i = 1 To 4 : Press(#VK_BACK) : Next : CheckEditor("Gran alle", 2, 0, "viermal Rücktaste") : Press('Z', #False, #True) : CheckEditor("Grüße an alle", 6, 0, "auch")
Fill(Chr($301) + "x") : Type("e") : CheckEditor("e" + Chr($301) + "x", 2, 0, "der Cursor bleibt nicht mitten im Zeichen stehen")
Fill("") : For i = 1 To 1100 : Type("a") : Press(#VK_HOME) : Next : For i = 1 To 1200 : Press('Z', #False, #True) : Next : CheckQuad(Len(AUI::ControlGetText(editor)), 100, "Rückgängig geht 1000 Schritte zurück")
Fill(Space(7000000)) : For i = 1 To 3 : Press('A', #False, #True) : ImeResult$ = Space(6000000 + i) : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR) : Next : ImeResult$ = "" : k = 0
Repeat : n = Len(AUI::ControlGetText(editor)) : Press('Z', #False, #True) : k + 1 : Until Len(AUI::ControlGetText(editor)) = n Or k > 5 : Check(Bool(k = 3), "der Verlauf merkt sich höchstens 16777216 Zeichen", ": " + Str(k - 1) + " Schritte") : Fill("")

; --- Fokus ---

Fill("Text", 2) : AUI::ControlFocus(button) : CheckQuad(ImeOn, 0, "ohne Fokus ist die Eingabemethode aus") : AUI::ControlFocus(editor) : CheckCaret(0, SpanOf("Te"), "mit Fokus wieder an alter Stelle") : CheckQuad(ImeOn, 1, "Eingabemethode an")
Fill(Numbers(1, 40)) : Wheel(-120, 150, 150) : a = AUI::TestEditor(editor, 0) : AUI::ControlFocus(button) : AUI::ControlFocus(editor) : CheckQuad(AUI::TestEditor(editor, 0), a, "der Fokus scrollt nicht")
AUI::ControlEnable(editor, #False) : TapRow(3, 10) : CheckQuad(AUI::TextFieldSelectionStart(editor), 0, "gesperrt: kein Klick") : AUI::ControlEnable(editor, #True) : AUI::ControlFocus(editor)
menu = GetFocus_() : PostMessage_(window, #WM_CONTEXTMENU, window, -1) : Pump() : CheckQuad(AUI::TestMenu(0, 0), 1, "Kontextmenü") : Key(#VK_ESCAPE) : CheckQuad(AUI::TestMenu(0, 0), 0, "Escape schließt es") : AUI::ControlFocus(editor)

; --- Zeichnen ---

Fill("Grüße") : AUI::ControlSetText(field, "Grüße") : AUI::ControlFocus(button) : AUI::ControlResize(field, 100, 300, 300, 30) : Look() : ok = #True
For k = 0 To 15 : For i = 0 To 100 : If Pixel(108 + i, 106 + k) <> Pixel(108 + i, 307 + k) : ok = #False : EndIf : Next : Next : Check(ok, "der Text sieht aus wie im Textfeld") : AUI::ControlResize(field, 10, 360, 100, 30) : AUI::ControlFocus(editor)
CheckPixel(100, 175, #Mark, "Rahmen ohne Fokus") : Look() : CheckPixel(101, 175, #Accent, "Rahmen mit Fokus") : CheckPixel(200, 200, #White, "Fläche") : CheckPixel(100, 100, #Ground, "runde Ecke")
text$ = "ab" + #LF$ + #LF$ + "cd" : Fill(text$, 1, 4) : Look() : x = EX + Inset + SpanOf("a")
CheckPixel(x, 106, #Selected, "Auswahl beginnt am Zeichen") : CheckPixel(x - 1, 106, #White, "davor nichts") : x = EX + Inset + SpanOf("ab") : CheckPixel(x + 3, 106, #Selected, "der Umbruch ist ein schmaler Streifen") : CheckPixel(x + 4, 106, #White, "dahinter nichts")
CheckQuad(CountPixels(108, 122, 380, 138, #Selected), 4 * 16, "leere Zeile: nur der Streifen") : CheckPixel(108, 138, #Selected, "dritte Zeile") : CheckPixel(EX + Inset + SpanOf("c"), 138, #White, "bis zum Ende der Auswahl") : CheckPixel(108, 121, #White, "die erste beginnt erst beim zweiten Zeichen")
AUI::ControlFocus(button) : Look() : CheckQuad(CountPixels(102, 102, 398, 248, #Selected), 0, "Auswahl ist ohne Fokus nicht zu sehen") : AUI::ControlEnable(editor, #False) : Look() : CheckPixel(200, 200, #FillDisabled, "gesperrt") : AUI::ControlEnable(editor, #True) : AUI::ControlFocus(editor)
Fill(ReplaceString(Space(400), " ", "Wg" + #LF$)) : AUI::ControlResize(editor, EX, EY, EW, 144) : Press(#VK_END, #False, #True) : Press(#VK_PRIOR) : Press('A', #False, #True) : Look()
CheckQuad(CountPixels(108, 242, 384, 244, #Accent), 2 * (384 - 108), "eine angeschnittene Reihe malt nicht über den Rahmen") : Ink(106, 102, 384, 106, #White, @box) : CheckQuad(box\right, 0, "über der ersten ist Platz")
; Wo ein langer Absatz geteilt ist, steht kein Streifen: Dort ist kein Umbruch
Fill(LSet("", 4300, "a"), 4096) : GetCaretPos_(@origin) : Press(#VK_UP) : Press(#VK_HOME) : x = EX + Inset + SpanOf(LSet("", 4096 - AUI::TextFieldSelectionStart(editor), "a")) : Press('A', #False, #True) : Look()
CheckPixel(x - 1, origin\y - RowHeight, #Selected, "ausgewählt bis zur Naht") : CheckPixel(x + 2, origin\y - RowHeight, #White, "dahinter kein Streifen")
Fill(ReplaceString(Space(400), " ", "Wg ")) : Press(#VK_END, #False, #True) : Press('A', #False, #True) : Look() : k = AUI::TestEditor(editor, 0) : Ink(106, 102, 384, 106, #White, @box) : Check(Bool(k > 0 And box\right = 0), "auch mitten in einem Absatz", ": " + Str(k) + ", " + Str(box\right)) : AUI::ControlResize(editor, EX, EY, EW, EH)
Fill("a" + U("634 645 633") + "b" + #LF$ + "x", 1, 2) : Look() : Check(Bool(CountPixels(108, 106, 384, 122, #Selected)), "gemischte Leserichtung") : CheckQuad(CountPixels(108, 122, 384, 138, #Selected), 0, "nur in ihrer Zeile")
Fill("Text") : UpdateWindow_(window) : Press(#VK_RIGHT) : CheckQuad(GetUpdateRect_(window, @box, 0), 0, "der Cursor allein zeichnet nichts neu") : Type("x") : GetUpdateRect_(window, @box, 0) : Check(Bool(box\left >= 100 And box\right <= 400 And box\top >= 100 And box\bottom <= 250 And box\right), "Tippen zeichnet höchstens den Editor neu", Edges(@box)) : Pump()

; Unter der waagerechten Leiste ist kein Text zu sehen
AUI::EditorSetWrap(editor, #False) : text$ = LSet("", 80, "W") + #LF$ : Fill(text$ + Numbers(1, 5)) : Look() : CopyMemory(*Image, *copy, #Wide * #High * 4) : Fill(text$ + ReplaceString(Space(5), " ", "Wg" + #LF$) + "Wg" + #LF$ + "Wg" + #LF$ + "Wg" + #LF$ + "Wg") : Look()
Check(Bool(CountPixels(108, 220, 380, 234, #White) < 272 * 14 And CompareMemory(*Image + (236 * #Wide + 102) * 4, *copy + (236 * #Wide + 102) * 4, 280 * 4) And CompareMemory(*Image + (246 * #Wide + 102) * 4, *copy + (246 * #Wide + 102) * 4, 280 * 4)), "Text endet über der waagerechten Leiste") : AUI::EditorSetWrap(editor, #True)

; --- 192 DPI ---

Fill("Grüße" + #LF$ + "zwei", 8) : AUI::TestSetDpi(view, 192) : CheckQuad(AUI::TestEditor(editor, 6), 32, "192 DPI: doppelt so hohe Reihen") : Type("x") : CheckEditor("Grüße" + #LF$ + "zwxei", 9, 0, "192 DPI: Tippen")
Tap(216, 212 + 40) : CheckEditor("Grüße" + #LF$ + "zwxei", 6, 0, "192 DPI: Klick in die zweite Zeile") : AUI::TestSetDpi(view, 96) : CheckCaret(1, 0, "zurück auf 96 DPI") : Pump() : Clicks = 0

; --- Eingabemethode ---

text$ = U("306B 307B 3093") : Fill("ab" + #LF$ + "cd", 4) : SendMessage_(window, #WM_IME_STARTCOMPOSITION, 0, 0) : Check(Bool(ImeX = EX + Inset + SpanOf("c") And ImeY = EY + Above + RowHeight), "Fenster der Eingabemethode steht am Cursor", ": " + Str(ImeX) + "," + Str(ImeY))
Compose(text$, 2) : CheckEditor("ab" + #LF$ + "cd", 4, 0, "laufende Eingabe ändert den Text noch nicht") : CheckCaret(1, SpanOf("c" + Left(text$, 2)), "Cursor in der laufenden Eingabe") : Look() : x = EX + Inset + SpanOf("c")
CheckQuad(CountPixels(108, 137, 384, 138, #Ink), SpanOf("c" + text$) - SpanOf("c"), "sie ist unterstrichen") : ImeResult$ = Chr($65E5) : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR) : SendMessage_(window, #WM_IME_ENDCOMPOSITION, 0, 0)
CheckEditor("ab" + #LF$ + "c" + ImeResult$ + "d", 5, 0, "Ergebnis kommt in den Text") : CheckEvents(1, AUI::#Event_Change, editor, "ein Ereignis") : Press('Z', #False, #True) : CheckEditor("ab" + #LF$ + "cd", 4, 0, "Rückgängig nimmt es zurück")
Fill("ab", 1) : Look() : CopyMemory(*Image, *copy, #Wide * #High * 4) : Compose("WWWW", 4) : Look() : ok = Bool(CompareMemory(*Image, *copy, #Wide * #High * 4) = 0) : Compose("", 0) : Look() : Check(Bool(ok And CompareMemory(*Image, *copy, #Wide * #High * 4)), "nach einem Abbruch sieht es aus wie vorher")
; Sie sieht aus wie im Textfeld, auch der Teil, der gerade umgewandelt wird
AUI::ControlResize(field, 100, 300, 300, 30) : Fill("ab", 1) : Compose("WWWW", 4, "0130") : Look() : CopyMemory(*Image, *copy, #Wide * #High * 4) : Compose("", 0) : AUI::ControlSetText(field, "ab") : AUI::ControlFocus(field) : AUI::TextFieldSelect(field, 1, 0) : Compose("WWWW", 4, "0130") : Look() : ok = #True
For k = 0 To 15 : For i = 0 To 100 : If PeekL(*copy + ((106 + k) * #Wide + 108 + i) * 4) <> PeekL(*Image + ((307 + k) * #Wide + 108 + i) * 4) : ok = #False : EndIf : Next : Next
Check(ok, "die laufende Eingabe sieht aus wie im Textfeld") : Compose("", 0) : AUI::ControlSetText(field, "") : AUI::ControlResize(field, 10, 360, 100, 30) : AUI::ControlFocus(editor)
; Die laufende Eingabe steht überall so da, als wäre sie schon Text, auch wenn die Zeile dadurch umbricht
RandomSeed(20261225) : detail$ = "" : MReset("") : AUI::ControlSetText(editor, "")
For i = 1 To 300
  M$ = "" : For k = 1 To Random(120) : M$ + Mid("ABCDEEEFGHIJKLMNOPQRRRTUU", Random(25, 1), 1) : Next : n = Random(Len(M$)) : Measure() : text$ = Real(M$) : Fill(text$, At(n)) : text2$ = Left("LLLLLLLL", Random(8, 1)) : k = Random(Len(text2$))
  If i % 5 = 0 : Wheel(-120, 150, 150) : EndIf
  Compose(Real(text2$), k) : M$ = Left(M$, n) + text2$ + Mid(M$, n + 1) : MCaret = n + k : MTail = 0 : Measure() : GetCaretPos_(@box) : d = AUI::TestEditor(editor, 0)
  If box\left <> EX + Inset + CaretPlace() Or box\top <> EY + Above + (CaretRow() - d) * RowHeight : detail$ = ": Cursor bei " + Str(box\left - EX - Inset) + "," + Str((box\top - EY - Above) / RowHeight + d) + " statt " + Str(CaretPlace()) + "," + Str(CaretRow()) + " in " + M$ + " bei " + Str(n) : EndIf
  If AUI::TestEditor(editor, 1) <> Rows : detail$ = ": " + Str(AUI::TestEditor(editor, 1)) + " Reihen statt " + Str(Rows) : EndIf
  If i % 3 = 0 : TapRow(1, Random(200)) : If AUI::ControlGetText(editor) <> Real(M$) : detail$ = ": ein Klick übernimmt sie nicht" : EndIf : Away() : ElseIf i % 3 = 1 : Compose("", 0) : If AUI::ControlGetText(editor) <> text$ Or AUI::TestEditor(editor, 9) = 0 : detail$ = ": Abbruch" : EndIf : EndIf
  If detail$ : Break : EndIf
Next
Check(Bool(detail$ = ""), "300 laufende Eingaben an zufälligen Stellen", detail$ + ", Schritt " + Str(i)) : CheckQuad(ImeOpen, 0, "jeder Kontext wurde zurückgegeben") : text$ = U("306B 307B 3093")
Fill("ab" + #LF$ + "cd" + #LF$ + "ef", 1) : Compose("LLL", 3) : AUI::ControlResize(editor, EX, EY, EW - 50, EH) : Look() : ok = Bool(CountPixels(102, 122, 330, 170, #Ink)) : CopyMemory(*Image, *copy, #Wide * #High * 4) : Fill("aLLLb" + #LF$ + "cd" + #LF$ + "ef", 4) : Look() : FillMemory(*copy + 121 * #Wide * 4, #Wide * 4) : FillMemory(*Image + 121 * #Wide * 4, #Wide * 4)
Check(Bool(ok And CompareMemory(*Image, *copy, #Wide * #High * 4)), "andere Größe während der Eingabe: sie steht nur in ihrer Zeile") : AUI::ControlResize(editor, EX, EY, EW, EH)
Fill("a" + #LF$ + #LF$ + "b", 2) : Compose(LSet("", 60, "W"), 60) : k = AUI::TestEditor(editor, 1) : Fill("a" + #LF$ + LSet("", 60, "W") + #LF$ + "b") : CheckQuad(k, AUI::TestEditor(editor, 1), "eine lange Eingabe in einer leeren Zeile bricht um") : Check(Bool(k > 4), "in mehrere Reihen")
Fill("abcd", 1, 2) : Compose(text$, 1) : CheckEditor("ad", 1, 0, "die Eingabe ersetzt die Auswahl") : AUI::EditorAppend(editor, "e") : CheckText(AUI::ControlGetText(editor), "a" + text$ + "de", "Anhängen übernimmt sie") : Fill("ab", 1) : Compose(text$, 1) : AUI::EditorSetWrap(editor, #False) : CheckText(AUI::ControlGetText(editor), "a" + text$ + "b", "EditorSetWrap auch") : AUI::EditorSetWrap(editor, #True) : Pump() : Clicks = 0

; --- Speichermangel und COM-Fehler an jeder Stelle ---

For d = 0 To 1
  detail$ = "" : ok = #True : i = 0
  Repeat ; die neue View hat noch keine Schrift
    i + 1 : c = view : view = AUI::ViewCreate(WindowID(0), 0, 0, 100, 100) : before = AUI::TestCounter(0)
    If d : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
    a = AUI::EditorCreate(view, 0, 0, 100, 60, "Text" + #LF$ + "zwei") : error = AUI::LastError() : AUI::TestFailCom(0) : AUI::TestFailAlloc(0)
    If a = 0
      If error <> 6 + d : ok = #False : detail$ = ": Fehlercode " + Str(error) : EndIf
      If AUI::TestCounter(0) > before + 3 : ok = #False : detail$ = ": Reste" : EndIf ; die Schrift darf bleiben
    ElseIf error
      ok = #False : detail$ = ": angelegt trotz Fehlercode " + Str(error)
    EndIf
    AUI::ObjectFree(view) : view = c
  Until a Or i > 60
  Check(Bool(ok And i > 2 And i < 60), StringField("Speichermangel,COM-Fehler", d + 1, ",") + " beim Anlegen", detail$ + " (" + Str(i) + ")")
  AUI::ControlFocus(editor)
  For k = 0 To 15
    detail$ = "" : i = 0 : n = 0
    Repeat
      i + 1 : Fill("eins zwei" + #LF$ + ReplaceString(Space(60), " ", "Wort ") + #LF$ + "drei", 14) : AUI::EditorSetWrap(editor, #True)
      If k = 5 : Type("x") : ElseIf k >= 6 And k <= 7 : Compose("la", 1) : EndIf
      Pump(1) : Clicks = 0 : text$ = AUI::ControlGetText(editor) : error = -1
      If d : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
      Select k
        Case 0 : Type("x")
        Case 1 : Press(#VK_RETURN)
        Case 2 : Press(#VK_BACK, #False, #True)
        Case 3 : AUI::LastError() : a = AUI::ControlSetText(editor, "neu") : error = AUI::LastError() : If a : error = 0 : EndIf
        Case 4 : Compose("la", 1, "11")
        Case 5 : Press('Z', #False, #True)
        Case 6 : ImeResult$ = "lo" : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR)
        Case 7 : TapRow(3, 100)
        Case 8 : AUI::LastError() : a = AUI::EditorAppend(editor, "neu") : error = AUI::LastError() : If a : error = 0 : EndIf
        Case 9 : Press(#VK_DOWN) : Press(#VK_UP) : Press(#VK_END) : Press(#VK_HOME) : Press(#VK_NEXT) : Press(#VK_PRIOR)
        Case 10 : a = AUI::EditorSetWrap(editor, #False) : error = AUI::LastError()
        Case 11 : a = AUI::ControlResize(editor, EX, EY, 150, 100) : error = AUI::LastError() : AUI::ControlResize(editor, EX, EY, EW, EH) : error + AUI::LastError()
        Case 12 : Wheel(-120, 150, 150) : Wheel(120, 150, 150)
        Case 13 : TapRow(2, 50) : TapRow(2, 50) : TapRow(2, 50)
        Case 14 : a = AUI::TextFieldSelect(editor, 20, 30) : error = AUI::LastError()
        Case 15 : AUI::TestSetDpi(view, 120) : AUI::TestSetDpi(view, 96)
      EndSelect
      If d : AUI::TestFailCom(0) : Else : AUI::TestFailAlloc(0) : EndIf
      If (k = 10 Or k = 11 Or k = 14) And (Bool(a) = Bool(error) Or (a = 0 And k <> 14)) : detail$ = ": Ergebnis " + Str(a) + " mit Fehlercode " + Str(error) + " bei " + Str(i) : EndIf
      Pump(1) : a = Clicks : Clicks = 0 : AUI::LastError()
      If AUI::ControlGetText(editor) = text$
        If a : detail$ = ": Ereignis ohne Änderung bei " + Str(i) : EndIf
        If (k = 3 Or k = 8) And error <> 6 + d : detail$ = ": Fehlercode " + Str(error) + " bei " + Str(i) : EndIf
        n + 1
      Else
        If k = 3 Or k = 8 : If a Or error : detail$ = ": Fehlercode " + Str(error) + " trotz Erfolg, bei " + Str(i) : EndIf
        ElseIf a <> 1 : detail$ = ": " + Str(a) + " Ereignisse bei " + Str(i) : EndIf
        If k >= 9 : detail$ = ": der Text hat sich geändert" : EndIf
      EndIf
      If AUI::TestEditor(editor, 9) = 0 : detail$ = ": Abschnitte falsch, bei " + Str(i) : EndIf
      Away() : Type("ok") : If FindString(AUI::ControlGetText(editor), "ok") = 0 : detail$ = ": danach geht nichts mehr, bei " + Str(i) : EndIf
      ; danach muss alles aussehen wie bei neuem Text
      AUI::EditorSetWrap(editor, #True) : text$ = AUI::ControlGetText(editor) : Press(#VK_HOME, #False, #True)
      If i % 5 = 0 : Look() : CopyMemory(*Image, *copy, #Wide * #High * 4) : Fill(text$) : Look() : If CompareMemory(*Image, *copy, #Wide * #High * 4) = 0 : detail$ = ": danach sieht es anders aus, bei " + Str(i) : EndIf : EndIf
    Until i = 25 Or detail$
    Check(Bool(detail$ = "" And (n Or d Or k = 4)), StringField("Speichermangel,COM-Fehler", d + 1, ",") + ": " + StringField("Tippen,Eingabetaste,Wort löschen,ControlSetText,laufende Eingabe,Rückgängig,Ergebnis,Klick während der Eingabe,Anhängen,Tasten,Umbruch,Größe,Mausrad,Klicks,Auswählen,DPI", k + 1, ","), detail$ + " (" + Str(n) + ")")
  Next
Next
For d = 0 To 1
  Fill(Numbers(1, 20), 0, 40) : UpdateWindow_(window) : before = AUI::TestCounter(0) : ok = #True : Look() : CopyMemory(*Image, *copy, #Wide * #High * 4)
  For i = 1 To 30 ; Text oder Auswahl können dabei fehlen, beim nächsten Mal sind sie wieder da
    AUI::ControlResize(editor, EX, EY, EW - i, EH) : AUI::ControlResize(editor, EX, EY, EW, EH) : If d : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
    InvalidateRect_(window, 0, 0) : UpdateWindow_(window) : AUI::TestFailCom(0) : AUI::TestFailAlloc(0)
  Next
  InvalidateRect_(window, 0, 0) : Look() : Check(Bool(CompareMemory(*Image, *copy, #Wide * #High * 4)), StringField("Speichermangel,COM-Fehler", d + 1, ",") + " beim Zeichnen")
Next

text$ = ReplaceString(Space(200), " ", #LF$) : ok = #True : n = 0
For i = 1 To 8 ; dafür müssen Text und Aufteilung in größere Blöcke umziehen
  Fill("a") : AUI::TestFailAlloc(i) : a = AUI::EditorAppend(editor, text$) : error = AUI::LastError() : AUI::TestFailAlloc(0)
  If a : If error Or AUI::ControlGetText(editor) <> "a" + text$ : ok = #False : EndIf : Else : n + 1 : If error <> 6 Or AUI::ControlGetText(editor) <> "a" : ok = #False : EndIf : EndIf
  If AUI::TestEditor(editor, 9) = 0 : ok = #False : EndIf
Next
Check(Bool(ok And n = 3), "Speichermangel beim Wachsen", ": " + Str(n)) : Fill("")

; --- Vom Programm ersetzen ---

AUI::ControlSetText(editor, "eins zwei drei") : AUI::TextFieldSelect(editor, 5, 4) : Pump() : Clicks = 0
CheckQuad(AUI::TextFieldReplace(editor, "Köln 🙂"), 1, "ersetzen") : CheckQuad(AUI::LastError(), 0, "ohne Fehlercode") : CheckEditor("eins Köln 🙂 drei", 12, 0, "Auswahl ersetzt, Cursor dahinter") : CheckEvents(0, 0, 0, "kein Ereignis")
AUI::TextFieldReplace(editor, "!") : AUI::TextFieldReplace(editor, "?") : CheckEditor("eins Köln 🙂!? drei", 14, 0, "am Cursor eingefügt")
Press('Z', #False, #True) : CheckEditor("eins Köln 🙂! drei", 13, 0, "jeder Aufruf ist ein Schritt") : Press('Z', #False, #True) : Press('Z', #False, #True) : CheckEditor("eins zwei drei", 5, 4, "alles zurück, auch die Auswahl")
Press('Y', #False, #True) : CheckEditor("eins Köln 🙂 drei", 12, 0, "wiederholen") : Type("a") : Type("b") : AUI::TextFieldReplace(editor, "c") : Type("d") : Press('Z', #False, #True) : CheckEditor("eins Köln 🙂abc drei", 15, 0, "Getipptes danach ist ein eigener Schritt")
Press('Z', #False, #True) : CheckEditor("eins Köln 🙂ab drei", 14, 0, "und davor auch")
AUI::TextFieldSelect(editor, 0, 5) : CheckQuad(AUI::TextFieldReplace(editor, ""), 1, "leerer Text") : CheckEditor("Köln 🙂ab drei", 0, 0, "löscht die Auswahl") : CheckQuad(AUI::TextFieldReplace(editor, ""), 1, "nichts durch nichts") : CheckQuad(AUI::LastError(), 0, "ist kein Fehler") : Press('Z', #False, #True) : CheckEditor("eins Köln 🙂ab drei", 0, 5, "und kein Schritt")
AUI::ControlSetText(editor, Chr($301) + "x") : AUI::TextFieldReplace(editor, "e") : CheckEditor("e" + Chr($301) + "x", 2, 0, "der Cursor steht nicht mitten im Zeichen")
AUI::ControlSetText(editor, "ab") : AUI::TextFieldSelect(editor, 1, 0) : AUI::TextFieldReplace(editor, "1" + #CRLF$ + "2" + #TAB$ + "3" + Chr(7)) : CheckEditor("a1" + #LF$ + "2" + #TAB$ + "3b", 6, 0, "bereinigt wie bei ControlSetText")
AUI::ControlSetText(editor, "ab") : AUI::TextFieldSelect(editor, 1, 1) : AUI::TextFieldSetReadOnly(editor, #True) : CheckQuad(AUI::TextFieldReplace(editor, "c"), 1, "geht auch beim Nur-Lesen") : Pump() : Type("x") : CheckEditor("ac", 2, 0, "der Schutz bleibt") : AUI::TextFieldSetReadOnly(editor, #False)
AUI::ControlSetText(editor, Space(#MaxText)) : AUI::TextFieldSelect(editor, 1, 1) : CheckQuad(AUI::TextFieldReplace(editor, "xy"), 0, "ein Zeichen zu viel") : CheckQuad(AUI::LastError(), AUI::#ErrorCode_TextTooLong, "Fehlercode dazu") : CheckQuad(Len(AUI::ControlGetText(editor)) + AUI::TextFieldSelectionLength(editor), #MaxText + 1, "alles bleibt")
CheckQuad(AUI::TextFieldReplace(editor, "x"), 1, "genau voll") : AUI::TextFieldSelect(editor, 0, -1) : CheckQuad(AUI::TextFieldReplace(editor, Space(#MaxText + 1)), 0, "Text allein zu lang") : CheckQuad(AUI::TextFieldReplace(editor, Space(#MaxText)), 1, "alles durch die größte Länge ersetzt")
AUI::ControlSetText(editor, "ab") : AUI::TextFieldSelect(editor, 1, 0) : Compose("la", 1) : CheckQuad(AUI::TextFieldReplace(editor, "!"), 1, "während einer Eingabe") : CheckEditor("ala!b", 4, 0, "sie wird vorher übernommen")
i = 0 : n = 1 ; Speichermangel an jeder Stelle: ganz oder gar nicht
Repeat
  i + 1 : AUI::ControlSetText(editor, "abc") : AUI::TextFieldSelect(editor, 1, 1) : AUI::TestFailAlloc(i) : k = AUI::TextFieldReplace(editor, "xyz") : c = AUI::LastError() : AUI::TestFailAlloc(0)
  If (k And (AUI::ControlGetText(editor) <> "axyzc" Or c)) Or (k = 0 And (AUI::ControlGetText(editor) <> "abc" Or c <> AUI::#ErrorCode_OutOfMemory)) : n = 0 : EndIf
Until k Or i > 30
Check(Bool(n And k And i > 2), "Speichermangel beim Ersetzen", ": " + Str(i)) : AUI::ControlSetText(editor, "") : Pump() : Clicks = 0

; --- Lebensdauer ---

AUI::ObjectFree(editor) : Pump() : before = AUI::TestCounter(0) : ok = #True
For i = 1 To 300
  Place(100, 100, 300, 100, i & 1) : AUI::ControlSetText(editor, Numbers(1, i % 40)) : Press(#VK_END, #False, #True) : Type("ab c") : Press(#VK_RETURN) : Press('Z', #False, #True) : If i % 3 = 0 : Compose("la", 1) : EndIf
  If i % 10 = 0 : UpdateWindow_(window) : Pump() : EndIf
  If i % 5 = 0 : AUI::ControlShow(editor, #False) : ElseIf i % 5 = 1 : MouseAt(#WM_LBUTTONDOWN, 120, 120) : MouseAt(#WM_MOUSEMOVE, 120, 300) : EndIf ; beim Ziehen
  If AUI::ObjectFree(editor) = 0 : ok = #False : EndIf
  If i % 5 = 1 : Timer() : MouseAt(#WM_LBUTTONUP, 120, 300) : EndIf
Next
Pump() : Clicks = 0 : Check(ok, "300 Editoren angelegt, benutzt und freigegeben") : CheckQuad(AUI::TestCounter(0), before, "Zähler unverändert")
c = AUI::ViewCreate(WindowID(0), 0, 0, 100, 100) : AUI::ControlFocus(AUI::EditorCreate(c, 0, 0, 90, 30, Numbers(1, 9))) : SendMessage_(AUI::ViewWindow(c), #WM_CHAR, 'x', 1) : AUI::ObjectFree(c) : SetFocus_(window) : CheckQuad(AUI::TestCounter(0), before, "View mit Editor, Fokus und Verlauf freigegeben")
Place(100, 100, 300, 100, #True) : Type("x") : Compose("la", 1) : Look() : MouseAt(#WM_LBUTTONDOWN, 120, 120) : MouseAt(#WM_MOUSEMOVE, 120, 300)
CheckQuad(AUI::Shutdown(), 0, "Shutdown mit Editor, Verlauf, laufender Eingabe und gedrückter Maus: kein Leck")

CheckAllFunctions("Font,Animation,Drop,Drag,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,List,Combo,Menu,ScrollArea,TextFieldSet,Option,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Theme,Version,Event,View,Label,Checkbox,Switch,Slider,Progress,Control,Table")
TestEnd()
