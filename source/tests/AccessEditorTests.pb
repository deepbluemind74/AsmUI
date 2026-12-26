; AccessEditorTests.pb - prüft den Editor für UI Automation von innen: Textbereiche mit Zeile und Absatz gegen eine
; Referenz, ihre Lage im Bild, Scrollen und Ersetzen des Texts. Was davon ein Screenreader mitbekommt, prüft
; AccessTests.pb von außen.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Uia.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "TextRanges.pbi"
XIncludeFile "Ime.pbi"
XIncludeFile "fixtures/DWriteReference.pbi"
XIncludeFile "EditorModel.pbi"

#Selected = $0067C0

; Beginnt an einer Stelle eine Einheit? M$ hat denselben Text wie Content$
Procedure Border(position, unit)
  Protected i, kind
  Measure() : While At(i) < position : i + 1 : Wend
  If position = 0 Or position = Len(Content$) : ProcedureReturn #True : EndIf
  If At(i) <> position : ProcedureReturn #False : EndIf ; mitten in einem Zeichen
  Select unit
    Case #TextUnit_Character : ProcedureReturn #True
    Case #TextUnit_Word : kind = Kind(i) : ProcedureReturn Bool(kind = 4 Or Kind(i - 1) = 4 Or (kind <> 1 And kind <> Kind(i - 1)))
    Case #TextUnit_Line : ProcedureReturn Bool(RowOf(i) <> RowOf(i - 1))
    Case #TextUnit_Paragraph : ProcedureReturn Bool(Mid(M$, i, 1) = "T")
  EndSelect
EndProcedure

Procedure.s RandomText()
  Protected i : M$ = ""
  For i = 1 To Random(45) : M$ + Mid("ABCDEEEEFGHIJKLMNOPQRRSTTTU", Random(27, 1), 1) : Next
  ProcedureReturn Real(M$)
EndProcedure

; Umriss in Pixeln der View als Text, leer = nichts
Procedure.s BoxText(*box.RECT, open)
  If *box\right <= *box\left Or *box\bottom <= *box\top : ProcedureReturn "nichts" : EndIf
  If open : *box\right = 0 : EndIf
  ProcedureReturn Str(*box\left) + "," + Str(*box\top) + "," + Str(*box\right) + "," + Str(*box\bottom)
EndProcedure

; Was sieht ausgewählt aus? open = 1: ohne die rechte Kante, dort steht der Streifen für einen Zeilenvorschub
Procedure.s Marked(open)
  Protected x, y, box.RECT
  box\left = 9999 : box\top = 9999
  For y = EY + 2 To EY + EH - 3 : For x = EX + Inset To EX + EW - #Right - 1
    If Pixel(x, y) = #Selected
      box\left = Lower(box\left, x) : box\top = Lower(box\top, y) : box\right = Upper(box\right, x + 1) : box\bottom = Upper(box\bottom, y + 1)
    EndIf
  Next : Next
  ProcedureReturn BoxText(@box, open)
EndProcedure

; Ebenso der Teil der Rechtecke eines Bereichs, der im Editor liegt
Procedure.s Outline(range.ITextRangeProvider, open)
  Protected array, all$, i, box.RECT, one.RECT, inside.RECT, origin.POINT
  SetRect_(@inside, EX + Inset, EY + 2, EX + EW - #Right, EY + EH - 2)
  ClientToScreen_(window, @origin) : range\GetBoundingRectangles(@array) : all$ = Doubles(array) : If all$ = "" : ProcedureReturn "nichts" : EndIf
  For i = 1 To CountString(all$, " ") + 1 Step 4
    one\left = Val(StringField(all$, i, " ")) - origin\x : one\top = Val(StringField(all$, i + 1, " ")) - origin\y
    one\right = one\left + Val(StringField(all$, i + 2, " ")) : one\bottom = one\top + Val(StringField(all$, i + 3, " "))
    If one\top >= EY + EH Or one\bottom <= EY + Above Or one\right <= one\left : ProcedureReturn "unsichtbares Rechteck " + BoxText(@one, #False) : EndIf
    If IntersectRect_(@one, @one, @inside) : UnionRect_(@box, @box, @one) : EndIf
  Next
  ProcedureReturn BoxText(@box, open)
EndProcedure

Procedure.s SeenText()
  Protected array, range.ITextRangeProvider, text$
  TextProvider\GetVisibleRanges(@array) : range = Only(array) : text$ = Words(range) : Release(range)
  ProcedureReturn text$
EndProcedure

Define range.ITextRangeProvider, copy.ITextRangeProvider, all.ITextRangeProvider, moved.l, i, n, k, a$, b$, text, result.l, ok, detail$, writer.IValueProvider, Dim Spot.d(1), origin.POINT, before, position, x

AddTokens() : RefStart() : AUI::Init() : OpenTestWindow(0, #W, #H)
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view) : SetFocus_(window) : MockIme()
AUI::LabelCreate(view, 10, 10, 100, 20, "Notiz", 0) : Place(100, 100, 120, 110, #True) : Baseline = 13 : field = editor : RowUnits = #True
TextProvider = Pattern(editor, #UIA_TextPatternId, ?Guid_ITextProvider) : Check(TextProvider, "der Editor bietet seinen Text an")

; --- Bereiche ---

RandomSeed(20261225) : RandomRanges(4000, "0,0,2,2,3,3,3,4,4,1,5,6") : AUI::EditorSetWrap(editor, #False) : Wrap = 0 : Steps = 0 : RandomRanges(1500, "0,2,3,3,4,4,6") : AUI::EditorSetWrap(editor, #True) : Wrap = 1

SetText("erste Zeile ist so lang, dass sie umbricht" + #LF$ + #LF$ + "zweite") : TextProvider\get_DocumentRange(@all) : all\Clone(@range) : range\ExpandToEnclosingUnit(#TextUnit_Line)
a$ = Words(range) : Check(Bool(Left(Content$, Len(a$)) = a$ And Len(a$) > 5 And Len(a$) < 20), "Zeile: was in der ersten Reihe steht", ": " + a$) : range\ExpandToEnclosingUnit(#TextUnit_Paragraph) : CheckText(Words(range), "erste Zeile ist so lang, dass sie umbricht" + #LF$, "Absatz")
range\Move(#TextUnit_Paragraph, 1, @moved) : CheckText(Words(range), #LF$, "der leere Absatz") : range\Move(#TextUnit_Paragraph, 1, @moved) : CheckText(Words(range) + Str(moved), "zweite1", "der letzte") : range\Move(#TextUnit_Paragraph, 1, @moved) : CheckQuad(moved, 0, "weiter geht es nicht")

; Rechtecke liegen dort, wo die Auswahl zu sehen ist, auch halb weggescrollt
AUI::ControlFocus(editor) : detail$ = ""
For i = 1 To 150
  If i % 3 = 0 : Wrap = i / 3 & 1 : AUI::EditorSetWrap(editor, Wrap) : EndIf : If i = 101 : SetFrame(0) : EndIf ; die letzten ohne Rahmen
  M$ = "" : n = 25 + Random(60) : For k = 1 To n : M$ + Mid("AABDEEFGIJLQRTUUU", Random(17, 1), 1) : Next : While FindString(M$, "TT") : M$ = ReplaceString(M$, "TT", "TA") : Wend ; ohne leere Zeilen, von ihnen wäre nur der Streifen zu sehen
  SetText(Real(M$)) : Measure() : Release(range) : TextProvider\get_DocumentRange(@range)
  k = Random(Len(M$) - 2) : n = k + 1 + Random(Lower(20, Len(M$) - k - 1))
  If Mid(M$, k + 1, 1) = "T" : k + 1 : EndIf : If n <= k + 1 Or Mid(M$, n, 1) = "T" : n = k + 1 : EndIf
  range\MoveEndpointByUnit(1, 0, -1000, @moved) : range\Move(0, k, @moved) : range\MoveEndpointByUnit(1, 0, n - k, @moved) : range\Select() : Wheel((Random(4) - 2) * 120, EX + 20, EY + 20)
  If Words(range) <> Mid(Content$, At(k) + 1, At(n) - At(k)) : detail$ = ": Text" : EndIf
  Look() : ok = Bool(FindString(Mid(M$, k + 1, n - k), "T")) : a$ = Marked(ok) : b$ = Outline(range, ok)
  If a$ <> b$ : detail$ = ": zu sehen " + a$ + ", gemeldet " + b$ + " bei '" + Words(range) + "' in " + M$ + ", Umbruch " + Str(Wrap) : EndIf
  If detail$ : Break : EndIf
Next
Check(Bool(detail$ = ""), "150 Bereiche: Rechtecke und Bild gleich", detail$ + ", Versuch " + Str(i)) : SetFrame(1) : AUI::EditorSetWrap(editor, #True) : Wrap = 1

; Während einer laufenden Eingabe zählen die Stellen weiter im Text, zu sehen ist aber alles dahinter verschoben: Es muss
; dasselbe herauskommen, als wäre die Eingabe schon Text
For i = 1 To 60
  M$ = "" : n = 30 + Random(150) : For k = 1 To n : M$ + Mid("AABDEEFGIJLQRTUUU", Random(17, 1), 1) : Next : While FindString(M$, "TT") : M$ = ReplaceString(M$, "TT", "TA") : Wend : Measure()
  position = Random(Len(M$)) : k = Random(Len(M$) - 1) : n = Random(Len(M$), k + 1) : If k < position And n > position : n = position : EndIf : If Mid(M$, k + 1, n - k) = "T" : k = 0 : n = 1 : EndIf
  b$ = LSet("", Random(40, 1), "w") : a$ = Real(M$) : detail$ = "" : result = 0
  For text = 0 To 1
    If text : SetText(Left(a$, At(position)) + b$ + Mid(a$, At(position) + 1)) : AUI::TextFieldSelect(editor, At(position) + Len(b$), 0) : If k >= position : result = Len(b$) : EndIf
    Else : SetText(a$) : AUI::TextFieldSelect(editor, At(position), 0) : EndIf
    Release(range) : TextProvider\get_DocumentRange(@range) : range\MoveEndpointByUnit(1, 0, -1000, @moved) : range\Move(0, k + result, @moved) : range\MoveEndpointByUnit(1, 0, n - k, @moved)
    If text = 0 : Compose(b$, Len(b$)) : EndIf
    If Words(range) <> Mid(a$, At(k) + 1, At(n) - At(k)) : detail$ = "Text " + Words(range) : EndIf
    ClientToScreen_(window, @origin) : Spot(0) = origin\x + EX + Inset + i : Spot(1) = origin\y + EY + Above + i : origin\x = 0 : origin\y = 0 : TextProvider\RangeFromPoint(@Spot(), @copy) : x = Val(Where(copy)) : Release(copy)
    If text And x > At(position) : x = Upper(At(position), x - Len(b$)) : EndIf : detail$ + "|" + Str(x)
    detail$ + "|" + Outline(range, Bool(FindString(Mid(M$, k + 1, n - k), "T"))) + "|" + ReplaceString(SeenText(), "w", "") + "|" + Str(AUI::TestEditor(editor, 0)) : range\ScrollIntoView(#True) : detail$ + "|" + Str(AUI::TestEditor(editor, 0))
    If text = 0 : before = Len(detail$) : Compose("", 0) : EndIf
  Next
  If Left(detail$, before) <> Mid(detail$, before + 1) : Break : EndIf : detail$ = ""
Next
Check(Bool(detail$ = ""), "60 laufende Eingaben: Rechtecke und sichtbarer Text", ": " + detail$ + ", Versuch " + Str(i))
SetText(LSet("", 150, "a")) : AUI::TextFieldSelect(editor, 140, 0) : Compose(LSet("", 60, "w"), 60) : Release(range) : TextProvider\get_DocumentRange(@range) : n = AUI::TestEditor(editor, 0) : range\ScrollIntoView(#True)
Check(Bool(n > 0 And AUI::TestEditor(editor, 0) = 0), "hinscrollen vor der laufenden Eingabe", ": " + Str(n) + ", " + Str(AUI::TestEditor(editor, 0))) : Compose("", 0)

; Was ist zu sehen, und welche Stelle liegt unter einem Punkt?
a$ = "" : For i = 1 To 30 : a$ + "Zeile " + Str(i) + #LF$ : Next : SetText(a$) : CheckText(SeenText(), "Zeile 1" + #LF$ + "Zeile 2" + #LF$ + "Zeile 3" + #LF$ + "Zeile 4" + #LF$ + "Zeile 5" + #LF$ + "Zeile 6" + #LF$, "sichtbarer Text")
Wheel(-120, 120, 120) : n = AUI::TestEditor(editor, 0) : CheckText(Left(SeenText(), 8), "Zeile " + Str(n + 1) + Left(#LF$, Bool(n < 9)), "nach dem Scrollen") : ClientToScreen_(window, @origin)
Spot(0) = origin\x + EX + Inset : Spot(1) = origin\y + EY + Above + 20 : TextProvider\RangeFromPoint(@Spot(), @copy) : copy\ExpandToEnclosingUnit(#TextUnit_Paragraph) : CheckText(Words(copy), "Zeile " + Str(n + 2) + #LF$, "Punkt in der zweiten Reihe")
copy\Move(#TextUnit_Paragraph, 15, @moved) : CheckText(Outline(copy, #False), "nichts", "nicht zu sehen: kein Rechteck") : k = AUI::TextFieldSelectionStart(editor) : copy\ScrollIntoView(#True) : CheckQuad(AUI::TestEditor(editor, 0), n + 16, "hinscrollen, oben") : CheckQuad(AUI::TextFieldSelectionStart(editor), k, "der Cursor bleibt")
copy\ScrollIntoView(#False) : CheckQuad(AUI::TestEditor(editor, 0), n + 16, "schon zu sehen: bleibt") : copy\Move(#TextUnit_Paragraph, 8, @moved) : copy\ScrollIntoView(#False) : CheckQuad(AUI::TestEditor(editor, 0), n + 24 - AUI::TestEditor(editor, 2) + 1, "hinscrollen, unten") : copy\Move(#TextUnit_Paragraph, -20, @moved) : copy\ScrollIntoView(#False) : CheckQuad(AUI::TestEditor(editor, 0), n + 4, "nach oben kommt es an den oberen Rand") : Release(copy)

; Langer Text: Zeile für Zeile bis ans Ende, das kann ein Client jederzeit verlangen
a$ = "" : For i = 1 To 3000 : a$ + "Zeile Nummer " + Str(i) + " mit etwas mehr Text" + #LF$ : Next : SetText(a$) : Release(range) : TextProvider\get_DocumentRange(@range) : range\MoveEndpointByUnit(1, 0, -1000000, @moved)
n = ElapsedMilliseconds() : range\Move(#TextUnit_Line, 1000000, @moved) : n = ElapsedMilliseconds() - n : Check(Bool(moved >= 3000 And moved = AUI::TestEditor(editor, 1) - 1), "alle Zeilen abgezählt", ": " + Str(moved) + " von " + Str(AUI::TestEditor(editor, 1))) : PrintN("info  " + Str(moved) + " Zeilen weit in " + Str(n) + " ms")

; --- Scrollstand ---

; Stelle und sichtbarer Teil in Prozent, erst quer, dann längs
Procedure.s Position(scroller.IScrollProvider)
  Protected x.d, y.d, wide.d, high.d, across.l, down.l
  scroller\get_HorizontalScrollPercent(@x) : scroller\get_VerticalScrollPercent(@y) : scroller\get_HorizontalViewSize(@wide) : scroller\get_VerticalViewSize(@high) : scroller\get_HorizontallyScrollable(@across) : scroller\get_VerticallyScrollable(@down)
  ProcedureReturn Str(across) + " " + StrD(x, 2) + " " + StrD(wide, 2) + ", " + Str(down) + " " + StrD(y, 2) + " " + StrD(high, 2)
EndProcedure
; So muss es nach dem sein, was der Editor zeigt
Procedure.s Truth()
  Protected rows = AUI::TestEditor(editor, 1), page = AUI::TestEditor(editor, 2), top = AUI::TestEditor(editor, 0) : If rows <= page : ProcedureReturn "0 -1.00 100.00, 0 -1.00 100.00" : EndIf
  ProcedureReturn "0 -1.00 100.00, 1 " + StrD(top * 100 / (rows - page), 2) + " " + StrD(page * 100 / rows, 2)
EndProcedure
; Wo beginnt der sichtbare Text? Jede Stelle von Numbered() ist an ihren ersten Zeichen zu erkennen
Procedure Begins() : ProcedureReturn FindString(Content$, Left(SeenText(), 40)) : EndProcedure
Procedure.s Numbered(lines, words)
  Protected i, k, text$, *text = AllocateMemory(lines * words * 16 + 100), *next = *text
  For i = 1 To lines : For k = 1 To words : *next + PokeS(*next, "w" + Str(i * words + k) + " ", -1, #PB_String_NoZero) : Next : *next + PokeS(*next, #LF$, -1, #PB_String_NoZero) : Next
  text$ = PeekS(*text, (*next - *text) / 2) : FreeMemory(*text) : ProcedureReturn text$
EndProcedure

Define scroller.IScrollProvider = Pattern(editor, #UIA_ScrollPatternId, ?Guid_IScrollProvider), page, top, last, exact.d
Check(scroller, "der Editor bietet das Scrollen an") : SetText("kurz") : Pump() : Clicks = 0 : CheckText(Position(scroller), "0 -1.00 100.00, 0 -1.00 100.00", "alles zu sehen") : CheckResult(scroller\Scroll(#ScrollAmount_NoAmount, #ScrollAmount_SmallIncrement), #Refused, "dann scrollt nichts") : CheckResult(scroller\SetScrollPercent(-1, 50), #Refused, "auch nicht in Prozent")
a$ = "" : For i = 1 To 30 : a$ + "Zeile " + Str(i) + #LF$ : Next : SetText(a$) : AUI::TextFieldSelect(editor, 3, 2) : AUI::TextFieldSetReadOnly(editor, #True)
For before = 0 To 1
If before : AUI::ControlSetText(editor, Numbered(6, 20)) : Content$ = AUI::ControlGetText(editor) : AUI::TextFieldSelect(editor, 3, 2) : Pump() : Clicks = 0 : EndIf ; Absätze aus vielen Reihen
page = AUI::TestEditor(editor, 2) : last = AUI::TestEditor(editor, 1) - page : ok = #True : detail$ = ""
For i = 1 To 300
  k = Random(4) : n = AUI::TestEditor(editor, 0)
  Select k
    Case #ScrollAmount_LargeDecrement : n - page : Case #ScrollAmount_SmallDecrement : n - 1 : Case #ScrollAmount_LargeIncrement : n + page : Case #ScrollAmount_SmallIncrement : n + 1
  EndSelect
  If Random(3) = 0 : exact = Random(1000) / 10 : n = Round(exact * last / 100, #PB_Round_Nearest) : If Abs(exact * last / 100 - n) = 0.5 : Continue : EndIf : result = scroller\SetScrollPercent(-1, exact) : Else : result = scroller\Scroll(#ScrollAmount_NoAmount, k) : EndIf
  If n < 0 : n = 0 : ElseIf n > last : n = last : EndIf
  If result Or AUI::TestEditor(editor, 0) <> n Or Position(scroller) <> Truth() : ok = #False : detail$ = ": " + Str(AUI::TestEditor(editor, 0)) + " statt " + Str(n) + ", " + Position(scroller) + " statt " + Truth() : Break : EndIf
Next : Check(ok, "300-mal gescrollt: Reihe und Prozent stimmen", detail$) : CheckEvents(0, 0, 0, "das ändert nichts am Text") : CheckText(Str(AUI::TextFieldSelectionStart(editor)) + " " + Str(AUI::TextFieldSelectionLength(editor)), "3 2", "und nichts an der Auswahl")
Next
SetText(a$) : AUI::TextFieldSetReadOnly(editor, #False)
scroller\SetScrollPercent(-1, 0) : CheckResult(scroller\SetScrollPercent(-1, 100.5), #Invalid, "mehr als alles") : CheckResult(scroller\SetScrollPercent(-1, -0.5), #Invalid, "weniger als nichts") : CheckResult(scroller\SetScrollPercent(-1, NaN()), #Invalid, "keine Zahl") : CheckResult(scroller\SetScrollPercent(10, 50), #Refused, "mit Umbruch nicht zur Seite") : CheckResult(scroller\Scroll(#ScrollAmount_SmallIncrement, #ScrollAmount_SmallIncrement), #Refused, "auch nicht mit") : CheckResult(scroller\Scroll(#ScrollAmount_NoAmount, 5), #Invalid, "falscher Schritt") : CheckQuad(AUI::TestEditor(editor, 0), 0, "nichts davon bewegt etwas")

; Ohne Umbruch auch zur Seite
AUI::EditorSetWrap(editor, #False) : SetText(LSet("", 80, "m") + #LF$ + a$) : Pump() : n = AUI::TestEditor(editor, 5) + 1 - (EW - Inset - #Right) : CheckResult(scroller\SetScrollPercent(100, -1), 0, "ganz nach rechts") : k = AUI::TestEditor(editor, 3) : Check(Bool(k > 100 And Abs(k - n) <= 2), "ganz nach rechts", " " + Str(k) + " statt " + Str(n)) : scroller\get_HorizontalScrollPercent(@exact) : Check(Bool(exact = 100), "das sind 100 Prozent")
CheckResult(scroller\SetScrollPercent(50, 100), 0, "beide Richtungen") : Check(Bool(Abs(AUI::TestEditor(editor, 3) - k / 2) <= 1 And AUI::TestEditor(editor, 0) = AUI::TestEditor(editor, 1) - AUI::TestEditor(editor, 2)), "beide Richtungen") : n = AUI::TestEditor(editor, 3) : scroller\Scroll(#ScrollAmount_SmallIncrement, #ScrollAmount_NoAmount) : CheckQuad(AUI::TestEditor(editor, 3) - n, 2 * AUI::TestEditor(editor, 6), "ein Schritt zur Seite") : scroller\Scroll(#ScrollAmount_SmallDecrement, #ScrollAmount_NoAmount) : CheckQuad(AUI::TestEditor(editor, 3), n, "und zurück") : For i = 1 To 20 : scroller\Scroll(#ScrollAmount_LargeDecrement, #ScrollAmount_NoAmount) : Next : CheckQuad(AUI::TestEditor(editor, 3), 0, "Seite um Seite bis zum Anfang")
AUI::EditorSetWrap(editor, #True)

; Langer Text mit Umbruch: Die meisten Reihen sind nur geschätzt. Trotzdem zählt jeder Schritt genau, und 100 Prozent heißt Ende
SetText(Numbered(4000, 12)) : Pump() : Check(Bool(AUI::TestEditor(editor, 7) > 1000), "die meisten Abschnitte sind noch nicht gesetzt", " " + Str(AUI::TestEditor(editor, 7))) : ok = #True : detail$ = "" : top = 1
For i = 1 To 60 : a$ = SeenText() : scroller\Scroll(#ScrollAmount_NoAmount, #ScrollAmount_LargeIncrement) : n = Begins() : If n <= top Or n > top + Len(a$) : ok = #False : detail$ = ": von " + Str(top) + " nach " + Str(n) + ", zu sehen waren " + Str(Len(a$)) : Break : EndIf : top = n : Next : Check(ok, "Seite um Seite fehlt nichts dazwischen", detail$)
CheckResult(scroller\SetScrollPercent(-1, 100), 0, "ans Ende") : Check(Bool(FindString(SeenText(), "w48012")), "dort steht das letzte Wort") : scroller\get_VerticalScrollPercent(@exact) : Check(Bool(exact = 100), "100 Prozent") : top = Begins() : ok = #True : detail$ = ""
For i = 1 To 60 : scroller\Scroll(#ScrollAmount_NoAmount, #ScrollAmount_SmallDecrement) : n = Begins() : scroller\get_VerticalScrollPercent(@exact) : If n >= top Or n < top - 24 Or exact >= 100 : ok = #False : detail$ = ": von " + Str(top) + " nach " + Str(n) + ", " + StrD(exact, 3) : Break : EndIf : top = n : Next : Check(ok, "eine Reihe nach der anderen zurück", detail$)
; Auch dicht am Anfang zählt die Schätzung nicht: Tabulatoren brauchen mehr Reihen, als der Editor vorher annimmt
a$ = ReplaceString(Space(24), " ", "x" + #TAB$) + #LF$ : SetText(a$ + ReplaceString(Space(9000), " ", "kurz" + #LF$)) : AUI::TextFieldSelect(editor, Len(Content$), 0) : scroller\SetScrollPercent(-1, 50) : AUI::EditorSetWrap(editor, #False) : AUI::EditorSetWrap(editor, #True) : Pump()
n = AUI::TestEditor(editor, 1) : page = AUI::TestEditor(editor, 2) : scroller\SetScrollPercent(-1, 0.2) : For i = 1 To 100 : If AUI::TestEditor(editor, 0) > page : scroller\Scroll(#ScrollAmount_NoAmount, #ScrollAmount_SmallDecrement) : EndIf : Next : k = AUI::TestEditor(editor, 0) : Check(Bool(k > 0 And k <= page And AUI::TestEditor(editor, 1) = n), "der Anfang ist nah, aber noch geschätzt", " " + Str(k) + " " + Str(n) + " " + Str(AUI::TestEditor(editor, 1)))
CheckResult(scroller\SetScrollPercent(-1, 0), 0, "zum Anfang") : CheckQuad(AUI::TestEditor(editor, 0), 0, "genau dorthin") : Check(Bool(AUI::TestEditor(editor, 1) >= n + 4), "die breite Zeile war zu knapp geschätzt", " " + Str(n) + " " + Str(AUI::TestEditor(editor, 1)))
SetText(Numbered(4000, 12)) : Pump() : ok = #True : detail$ = "" : For i = 1 To 40 : exact = Random(100000) / 1000 : scroller\SetScrollPercent(-1, exact) : n = Begins() : scroller\get_VerticalScrollPercent(@exact) : If Bool(exact >= 100) <> Bool(FindString(SeenText(), "w48012") > 0) Or Abs(n * 100.0 / Len(Content$) - exact) > 6 : ok = #False : detail$ + " " + StrD(exact, 2) + "/" + StrD(n * 100.0 / Len(Content$), 2) : EndIf : Next : Check(ok, "irgendwohin: Prozent und Text passen zusammen", detail$)
scroller\SetScrollPercent(-1, 0) : CheckQuad(Begins(), 1, "ganz an den Anfang") : AUI::ControlEnable(editor, #False) : result = scroller\SetScrollPercent(-1, 50) : k = AUI::TestEditor(editor, 0) : AUI::ControlEnable(editor, #True) : Check(Bool(Bool(result = 0) = Bool(k > 0)), "gesperrt: was gemeldet wird, stimmt") : PrintN("info  gesperrter Editor: $" + Hex(result, #PB_Long))

; --- Text ersetzen: mehr als in ein Textfeld passt ---

writer = Pattern(editor, #UIA_ValuePatternId, ?Guid_IValueProvider) : a$ = ReplaceString(Space(10000), " ", "ab" + #CRLF$) : text = SysAllocString_(@a$) : Pump() : Clicks = 0 : result = writer\SetValue(text) : CheckResult(result, 0, "40000 Zeichen setzen") : SysFreeString_(text)
CheckQuad(Len(AUI::ControlGetText(editor)), 30000, "jeder Umbruch ist ein Zeichen") : CheckEvents(1, AUI::#Event_Change, editor, "wie vom Benutzer") : AUI::TextFieldSetReadOnly(editor, #True) : text = SysAllocString_(@"x") : CheckResult(writer\SetValue(text), #Refused, "nur lesen") : SysFreeString_(text) : AUI::TextFieldSetReadOnly(editor, #False)
writer\get_Value(@text) : CheckQuad(Len(Bstr(text)), 30000, "Wert lesen") : writer\Release()

; Kein Speicher, kein Layout: ein Fehler, aber kein Absturz und kein Leck
SetText("eins zwei drei" + #LF$ + "vier fünf sechs" + #LF$ + "sieben") : Release(all) : TextProvider\get_DocumentRange(@all) : ok = #True : before = AUI::TestCounter(0)
For k = 0 To 1 : For i = 1 To 12 : For n = 0 To 7
  AUI::EditorSetWrap(editor, #False) : AUI::EditorSetWrap(editor, #True) : all\Clone(@copy) : copy\MoveEndpointByUnit(1, #TextUnit_Word, -4, @moved) : text = 0
  If k : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
  Select n
    Case 0 : copy\Move(#TextUnit_Line, 1, @moved)
    Case 1 : copy\ExpandToEnclosingUnit(#TextUnit_Line)
    Case 2 : copy\GetBoundingRectangles(@text) : If text : SafeArrayDestroy_(text) : EndIf
    Case 3 : copy\ScrollIntoView(1)
    Case 4 : TextProvider\GetVisibleRanges(@text) : If text : SafeArrayDestroy_(text) : EndIf
    Case 5 : range = 0 : TextProvider\RangeFromPoint(@Spot(), @range) : Release(range)
    Case 6 : scroller\SetScrollPercent(-1, 100)
    Case 7 : scroller\Scroll(#ScrollAmount_NoAmount, #ScrollAmount_SmallIncrement)
  EndSelect
  AUI::TestFailCom(0) : AUI::TestFailAlloc(0) : If copy\Release() : ok = #False : EndIf : If Words(all) <> Content$ : ok = #False : EndIf
Next : Next : Next
AUI::EditorSetWrap(editor, #False) : AUI::EditorSetWrap(editor, #True) : Check(ok, "ohne Speicher oder Layout bleibt der Text") : Check(Bool(AUI::TestCounter(0) <= before + 5), "und nichts übrig", ": " + Str(AUI::TestCounter(0) - before)) ; gesetzte Abschnitte dürfen bleiben

For i = 0 To #Ranges - 1 : Release(Range(i)) : Next : Release(all) : Release(TextProvider) : Release(scroller)
CheckQuad(AUI::Shutdown(), 0, "kein Leck")
CheckAllFunctions("Font,Animation,Drop,Drag,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,List,Combo,Menu,ScrollArea,TextField,EditorAppend,ObjectFree,Option,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Theme,Version,Event,View,Label,Checkbox,Switch,Slider,Progress,Button,LastError,Control,Table")
TestEnd()
