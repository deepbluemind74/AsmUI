; EditorModel.pbi - rechnet in PureBasic mit, was ein Editor tun muss, für EditorTests.pb und EditorTextTests.pb
;
; Der Text besteht aus Zeichen einer festen Liste, ein Buchstabe je Zeichen: So zählt das Modell ganze Emoji, ohne
; DirectWrite zu fragen. Wo die Reihen umbrechen und wo jedes Zeichen steht, liest es an einem eigenen Layout ab, das
; den ganzen Text auf einmal setzt. AsmUI setzt dagegen jeden Absatz für sich.
; Vorher Test.pbi, AsmUI.pbi mit dem Prüfkörper, Window.pbi, Control.pbi, Ime.pbi und DWriteReference.pbi einbinden.

#Right = 16 ; Abstand des Texts nach rechts im Editor, dort ist Platz für die Leiste
#Typing = 1 : #Backwards = 2 : #Deleting = 3 ; Art einer Änderung wie in field.inc
#Gaps = "EST" ; Leerzeichen, Tabulator und Zeilenvorschub

Interface HitLayout Extends RefLayout
  P61() : P62() : P63() : P64()
  HitTestTextPosition.l(position.l, trailing.l, *x, *y, *metrics)
EndInterface

Structure HitMetrics ; DWRITE_HIT_TEST_METRICS
  position.l
  length.l
  left.f
  top.f
  width.f
  height.f
  bidi.l
  isText.l
  trimmed.l
EndStructure

Structure Snapshot
  text$
  caret.l
  anchor.l
EndStructure

Global Inset = 8, Above = 6, Foot = 11 ; Abstand links und oben, was die waagerechte Leiste von der Höhe nimmt; ohne Rahmen 0, 0, 14
Global editor, KeysDown = -1, Dim Token$(25), Kinds$, Tokens
Global EX, EY, EW, EH, Wrap, RowHeight, Baseline ; der Editor und seine Schrift
Global FontHandle, FontName$ = "Segoe UI", FontSize.f = 12, FontWeight = 400, FontItalic, FontSpace.f, FontFigures
Global M$, MCaret, MAnchor, MTail, MGoal, MGroup, MEvents, MClip$, MTop, MScroll, NewList MUndo.Snapshot(), NewList MRedo.Snapshot()
Global Set$, SetRoom, SetWrap = -1, Rows, Widest, Dim At(0), Dim RowOf(0), Dim XOf.f(0), Dim XTail.f(0) ; Reihe und Platz vor jedem Zeichen

; Zeichenkette aus Hexadezimalzahlen, denn Chr() nimmt keine halben Zeichen
Procedure.s U(hex$)
  Protected i, text$ = Space(CountString(hex$, " ") + 1)
  For i = 1 To Len(text$) : PokeU(@text$ + i * 2 - 2, Val("$" + StringField(hex$, i, " "))) : Next
  ProcedureReturn text$
EndProcedure

Procedure.s Show(text$)
  Protected i, result$
  For i = 0 To Len(text$) - 1
    If i = 60 : ProcedureReturn result$ + "…" : EndIf
    result$ + Hex(PeekU(@text$ + i * 2)) + " "
  Next
  ProcedureReturn result$
EndProcedure

; Wo unterscheiden sich zwei Texte?
Procedure.s Differ(is$, should$)
  Protected i = 1
  While i <= Len(is$) And Mid(is$, i, 1) = Mid(should$, i, 1) : i + 1 : Wend
  ProcedureReturn ": Text ab " + Str(i - 1) + " " + Show(Mid(is$, i, 12)) + "statt " + Show(Mid(should$, i, 12)) + "(" + Str(Len(is$)) + " statt " + Str(Len(should$)) + ")"
EndProcedure

; --- Eingaben direkt an das Fenster, ohne Umweg über die Warteschlange ---

Procedure Hold(shift, control, alt = #False)
  Protected Dim state.a(255), keys = shift | control << 1 | alt << 2
  If keys = KeysDown : ProcedureReturn : EndIf
  KeysDown = keys
  state(#VK_SHIFT) = shift * $80 : state(#VK_CONTROL) = control * $80 : state(#VK_MENU) = alt * $80
  SetKeyboardState_(@state(0))
EndProcedure

Procedure Press(key, shift = #False, control = #False, alt = #False)
  Hold(shift, control, alt)
  ProcedureReturn SendMessage_(window, #WM_KEYDOWN, key, 1)
EndProcedure

Procedure Type(text$)
  Protected i
  Hold(#False, #False)
  For i = 0 To Len(text$) - 1 : SendMessage_(window, #WM_CHAR, PeekU(@text$ + i * 2), 1) : Next
EndProcedure

Procedure MouseAt(message, x, y, shift = #False)
  Hold(shift, #False) : Mouse(view, message, x, y)
EndProcedure

Procedure Tap(x, y, shift = #False)
  MouseAt(#WM_LBUTTONDOWN, x, y, shift) : MouseAt(#WM_LBUTTONUP, x, y, shift)
EndProcedure

Procedure Wheel(delta, x, y, message = #WM_MOUSEWHEEL)
  Protected point.POINT
  point\x = x : point\y = y : ClientToScreen_(window, @point)
  ProcedureReturn SendMessage_(window, message, (delta & $FFFF) << 16, (point\x & $FFFF) | (point\y & $FFFF) << 16)
EndProcedure

; --- Lage ---

Procedure RoundEven(value.f)
  Protected low = Round(value, #PB_Round_Down), rest.f = value - low
  If rest > 0.5 Or (rest = 0.5 And low & 1) : low + 1 : EndIf
  ProcedureReturn low
EndProcedure

Procedure Lower(a, b)
  If a < b : ProcedureReturn a : EndIf
  ProcedureReturn b
EndProcedure

Procedure Upper(a, b)
  If a > b : ProcedureReturn a : EndIf
  ProcedureReturn b
EndProcedure

Procedure AddToken(text$, kind)
  Token$(Tokens) = text$ : Kinds$ + Str(kind) : Tokens + 1
EndProcedure

; Zeichen wie in FieldTests.pb, dazu Tabulator und Zeilenvorschub
Procedure AddTokens()
  AddToken("a", 2) : AddToken("ä", 2) : AddToken("Ö", 2) : AddToken("ß", 2) : AddToken(" ", 1) : AddToken("7", 2) : AddToken(".", 3)
  AddToken("-", 3) : AddToken(U("D83D DE00"), 3) : AddToken(U("D83D DC68 200D D83D DC69 200D D83D DC67"), 3) : AddToken("e" + Chr($301), 2)
  AddToken(Chr($6F22), 2) : AddToken("_", 2) : AddToken(U("D83D DC4B D83C DFFD"), 3) : AddToken(Chr($A0), 1) : AddToken(Chr($3000), 1) : AddToken("W", 2)
  AddToken("n", 2) : AddToken(Chr(9), 1) : AddToken(Chr(10), 4) : AddToken("i", 2)
EndProcedure

Procedure.s Real(model$)
  Protected i, text$
  For i = 1 To Len(model$) : text$ + Token$(Asc(Mid(model$, i, 1)) - 'A') : Next
  ProcedureReturn text$
EndProcedure

Procedure Room() ; Breite für den Text
  ProcedureReturn Upper(1, EW - Inset - #Right)
EndProcedure

; Setzt M$ und merkt sich, wo jedes Zeichen steht
Procedure Measure()
  Protected layout.HitLayout, metrics.HitMetrics, i, y.f, n = Len(M$), text$
  If Set$ = M$ And SetRoom = Room() And SetWrap = Wrap : ProcedureReturn : EndIf
  Set$ = M$ : SetRoom = Room() : SetWrap = Wrap : Widest = 0 : text$ = Real(M$)
  If ArraySize(At()) < n : ReDim At(n + 100) : ReDim RowOf(n + 100) : ReDim XOf(n + 100) : ReDim XTail(n + 100) : EndIf
  layout = RefLayoutCreate(FontName$, FontSize, FontWeight, FontItalic, text$, Room(), 0, Wrap * 16) : RefStyle(layout, FontSpace, FontFigures)
  RefCheck(layout\SetLineSpacing(1, RowHeight, Baseline), #PB_Compiler_Line)
  At(0) = 0
  For i = 0 To n
    If i : At(i) = At(i - 1) + Len(Token$(Asc(Mid(M$, i, 1)) - 'A')) : EndIf
    layout\HitTestTextPosition(At(i), 0, @XOf(i), @y, @metrics) : RowOf(i) = Round(metrics\top / RowHeight, #PB_Round_Nearest)
    XTail(i) = XOf(i)
    If i And RowOf(i) <> RowOf(i - 1) : layout\HitTestTextPosition(At(i) - 1, 1, @XTail(i), @y, @metrics) : EndIf ; am Ende der Reihe davor
    If XTail(i) > Widest : Widest = Round(XTail(i), #PB_Round_Up) : EndIf
  Next
  layout\Release() : Rows = RowOf(n) + 1
EndProcedure

Procedure IsWide() ; braucht der Text die waagerechte Leiste?
  Measure() : ProcedureReturn Bool(Wrap = 0 And Widest + 2 > Room())
EndProcedure

Procedure Page() ; Reihen, die ganz ins Bild passen
  ProcedureReturn Upper(1, (EH - 2 * Above - IsWide() * Foot) / RowHeight)
EndProcedure

Procedure CaretRow()
  Measure()
  If MTail : ProcedureReturn RowOf(MCaret - 1) : EndIf
  ProcedureReturn RowOf(MCaret)
EndProcedure

Procedure CaretPlace() ; Pixel ab der linken Kante des Texts
  Protected x
  Measure()
  If MTail : x = RoundEven(XTail(MCaret)) : Else : x = RoundEven(XOf(MCaret)) : EndIf
  If Wrap : x = Lower(x, Room()) : EndIf ; Leerzeichen am Ende einer Reihe ragen hinaus
  ProcedureReturn x
EndProcedure

; Welche Stelle liegt in einer Reihe am nächsten bei x? *tail\i = 1: ihr Ende ist gemeint, obwohl der Absatz weitergeht
Procedure HitRow(row, x.f, *tail.Integer)
  Protected i, stop.f
  Measure() : *tail\i = 0
  While RowOf(i) < row : i + 1 : Wend
  While i < Len(M$) And RowOf(i + 1) = row
    stop = XOf(i + 1)
    If x < (XOf(i) + stop) / 2 : ProcedureReturn i : EndIf
    i + 1
  Wend
  If i = Len(M$) Or Mid(M$, i + 1, 1) = "T" : ProcedureReturn i : EndIf
  If x < (XOf(i) + XTail(i + 1)) / 2 : ProcedureReturn i : EndIf ; das letzte Zeichen vor dem Umbruch
  *tail\i = 1
  ProcedureReturn i + 1
EndProcedure

; --- Modell ---

Procedure Kind(position) ; des Zeichens hinter position, 0 am Ende
  If position >= Len(M$) : ProcedureReturn 0 : EndIf
  ProcedureReturn Val(Mid(Kinds$, Asc(Mid(M$, position + 1, 1)) - 'A' + 1, 1))
EndProcedure

Procedure MReset(model$)
  M$ = model$ : MCaret = 0 : MAnchor = 0 : MTail = 0 : MGoal = -1 : MGroup = 0 : MTop = 0 : MScroll = 0 : ClearList(MUndo()) : ClearList(MRedo())
EndProcedure

Procedure MReveal() ; scrollt so wenig wie möglich
  Protected row = CaretRow(), x = CaretPlace(), page = Page()
  If row < MTop : MTop = row : EndIf
  If row > MTop + page - 1 : MTop = row - page + 1 : EndIf
  MTop = Upper(0, Lower(MTop, Rows - page))
  If Wrap : MScroll = 0 : ProcedureReturn : EndIf
  MScroll = Lower(Upper(MScroll, x + 2 - Room()), x)
  MScroll = Upper(0, Lower(MScroll, Widest + 2 - Room()))
EndProcedure

Procedure MMove(position, extend, tail = 0, goal = -1)
  MCaret = position : MGroup = 0 : MTail = tail : MGoal = goal
  If extend = #False : MAnchor = position : EndIf
  MReveal()
EndProcedure

Procedure MEdit(first, last, insert$, group)
  If first = last And insert$ = "" : ProcedureReturn : EndIf
  If group = 0 Or group <> MGroup
    LastElement(MUndo()) : AddElement(MUndo())
    MUndo()\text$ = M$ : MUndo()\caret = MCaret : MUndo()\anchor = MAnchor
  EndIf
  ClearList(MRedo())
  M$ = Left(M$, first) + insert$ + Mid(M$, last + 1)
  MCaret = first + Len(insert$) : MAnchor = MCaret : MGroup = group : MEvents + 1 : MTail = 0 : MGoal = -1
  MReveal()
EndProcedure

Procedure MInsert(insert$, group)
  Protected first = Lower(MCaret, MAnchor), last = MCaret + MAnchor - first
  If group = #Typing And first And FindString(#Gaps, Mid(M$, first, 1)) And FindString(#Gaps, Left(insert$, 1)) = 0 : MGroup = 0 : EndIf
  MEdit(first, last, insert$, group)
EndProcedure

; Ein Zeichen oder Wort weiter. Ein Zeilenvorschub ist ein Wort für sich, dahinter und davor wird gehalten
Procedure MStep(position, backwards, word)
  Protected kind, from = position
  If backwards
    If word = #False : ProcedureReturn Upper(0, position - 1) : EndIf
    While position And Kind(position - 1) = 1 : position - 1 : Wend
    If position : kind = Kind(position - 1) : EndIf
    If kind = 4 : ProcedureReturn position - Bool(position = from) : EndIf
    While position And Kind(position - 1) = kind : position - 1 : Wend
  ElseIf word
    kind = Kind(position)
    If kind = 4 : ProcedureReturn position + 1 : EndIf
    While position < Len(M$) And Kind(position) = kind : position + 1 : Wend
    While Kind(position) = 1 : position + 1 : Wend
  ElseIf position < Len(M$)
    position + 1
  EndIf
  ProcedureReturn position
EndProcedure

Procedure MErase(backwards, word, group)
  Protected first = Lower(MCaret, MAnchor), last = MCaret + MAnchor - first, position
  If first < last
    MEdit(first, last, "", 0)
  Else
    position = MStep(MCaret, backwards, word)
    MEdit(Lower(position, MCaret), MCaret + position - Lower(position, MCaret), "", group)
  EndIf
EndProcedure

Procedure MRevert(List source.Snapshot(), List target.Snapshot())
  If LastElement(source())
    LastElement(target()) : AddElement(target())
    target()\text$ = M$ : target()\caret = MCaret : target()\anchor = MAnchor
    M$ = source()\text$ : MCaret = source()\caret : MAnchor = source()\anchor
    DeleteElement(source()) : MGroup = 0 : MEvents + 1 : MTail = 0 : MGoal = -1
    MReveal()
  EndIf
EndProcedure

Procedure MVertical(delta, extend)
  Protected row = CaretRow(), goal = MGoal, tail, position
  If goal < 0 : goal = CaretPlace() : EndIf
  position = HitRow(Upper(0, Lower(row + delta, Rows - 1)), goal, @tail)
  MMove(position, extend, tail, goal)
EndProcedure

Procedure InView() ; ist der Cursor zu sehen?
  Protected row = CaretRow(), x = CaretPlace() - MScroll
  ProcedureReturn Bool(row >= MTop And row < MTop + Page() And x >= 0 And (Wrap Or x + 2 <= Room()))
EndProcedure

Procedure MTurn(direction, extend) ; Bild auf und ab
  Protected page = Page(), amount = direction * Upper(1, page - 1)
  If InView()
    MTop = Upper(0, Lower(MTop + amount, Rows - page))
  EndIf
  MVertical(amount, extend)
EndProcedure

Procedure MEdge(stop, extend) ; Anfang oder Ende der Reihe
  Protected row = CaretRow(), i, tail
  If stop
    i = HitRow(row, 1000000, @tail)
  Else
    While RowOf(i) < row : i + 1 : Wend
  EndIf
  MMove(i, extend, tail)
EndProcedure

Procedure MParagraph(down, extend)
  Protected i
  If down
    i = FindString(M$, "T", MCaret + 1) : If i = 0 : i = Len(M$) : EndIf
  Else
    i = Upper(0, MCaret - 1) : While i And Mid(M$, i, 1) <> "T" : i - 1 : Wend
  EndIf
  MMove(i, extend)
EndProcedure

; Leer, wenn Editor und Modell übereinstimmen, sonst der Unterschied
; edited = 1 nach einer Änderung am Text: Der Cursor muss zu sehen sein, 2 nach einer anderen Größe: nicht unbedingt
Procedure.s Compare(edited = 0)
  Protected text$ = Real(M$), first, last, row, x, page, point.POINT, top = AUI::TestEditor(editor, 0), scroll = AUI::TestEditor(editor, 3)
  Measure() : first = At(Lower(MCaret, MAnchor)) : last = At(Upper(MCaret, MAnchor))
  If AUI::ControlGetText(editor) <> text$ : ProcedureReturn Differ(AUI::ControlGetText(editor), text$) : EndIf
  If AUI::TextFieldSelectionStart(editor) <> first Or AUI::TextFieldSelectionLength(editor) <> last - first
    ProcedureReturn ": Auswahl " + Str(AUI::TextFieldSelectionStart(editor)) + "+" + Str(AUI::TextFieldSelectionLength(editor)) + " statt " + Str(first) + "+" + Str(last - first)
  EndIf
  If AUI::TestEditor(editor, 1) <> Rows : ProcedureReturn ": " + Str(AUI::TestEditor(editor, 1)) + " Reihen statt " + Str(Rows) : EndIf
  If AUI::TestEditor(editor, 9) = 0 : ProcedureReturn ": Abschnitte liegen anders als bei neuem Text" : EndIf
  If Wrap = 0 And AUI::TestEditor(editor, 5) <> Widest : ProcedureReturn ": Breite " + Str(AUI::TestEditor(editor, 5)) + " statt " + Str(Widest) : EndIf
  page = Page() : If AUI::TestEditor(editor, 2) <> page : ProcedureReturn ": Seite hat " + Str(AUI::TestEditor(editor, 2)) + " Reihen statt " + Str(page) : EndIf
  row = CaretRow() : x = CaretPlace()
  If edited And (top <> MTop Or scroll <> MScroll) ; was oben steht, darf nach einer Änderung um so viel wandern, wie der Text darüber wuchs
    If top < 0 Or top > Upper(0, Rows - page) Or (edited = 1 And (row < top Or row >= top + page)) : ProcedureReturn ": oben steht Reihe " + Str(top) + " von " + Str(Rows) + ", Cursor in " + Str(row) : EndIf
    MTop = top
    If edited = 2 And scroll >= 0 And scroll <= Upper(0, Widest + 2 - Room()) : MScroll = scroll : EndIf
  EndIf
  If top <> MTop Or scroll <> MScroll : ProcedureReturn ": verschoben um " + Str(scroll) + "," + Str(top) + " statt " + Str(MScroll) + "," + Str(MTop) : EndIf
  GetCaretPos_(@point)
  If row < top Or row >= top + page Or x < scroll Or (Wrap = 0 And x + 2 > scroll + Room())
    If point\y > -1000 : ProcedureReturn ": Cursor ist zu sehen" : EndIf
  ElseIf point\x <> EX + Inset + x - scroll Or point\y <> EY + Above + (row - top) * RowHeight
    ProcedureReturn ": Cursor bei " + Str(point\x) + "," + Str(point\y) + " statt " + Str(EX + Inset + x - scroll) + "," + Str(EY + Above + (row - top) * RowHeight)
  EndIf
EndProcedure

; --- Der Editor im Test ---

Procedure Place(x, y, w, h, wrapped) ; ein neuer Editor
  EX = x : EY = y : EW = w : EH = h : Wrap = wrapped
  editor = AUI::EditorCreate(view, x, y, w, h, "") : AUI::ControlFocus(editor)
  If wrapped = 0 : AUI::EditorSetWrap(editor, #False) : EndIf
  RowHeight = AUI::TestEditor(editor, 6) : MReset("") : Pump() : Clicks = 0 : MEvents = 0
EndProcedure

; Editor mit oder ohne Rahmen
Procedure SetFrame(on)
  Protected result = AUI::TextFieldSetFrame(editor, on)
  If on : Inset = 8 : Above = 6 : Foot = 11 : Else : Inset = 0 : Above = 0 : Foot = 14 : EndIf
  ProcedureReturn result
EndProcedure

; Gibt dem Editor eine von mehreren Schriften, 0 = die übliche. Leer, wenn die Höhe einer Reihe stimmt
Procedure.s ChooseFont(number)
  Protected layout.RefLayout, line.RefLine, count.l, old = FontHandle
  FontName$ = StringField("Segoe UI,Segoe UI,Consolas,Segoe UI,Times New Roman,Segoe UI", number + 1, ",") : FontSize = ValF(StringField("12,20,14,10.5,17,13", number + 1, ","))
  FontWeight = Val(StringField("400,400,400,700,300,600", number + 1, ",")) : FontItalic = Bool(number = 3) : FontSpace = ValF(StringField("0,0,0,1.5,-0.5,0", number + 1, ",")) : FontFigures = Bool(number = 5)
  FontHandle = 0 : If number > 1 : FontHandle = AUI::FontCreate(FontName$, FontWeight, FontSpace, FontItalic | (FontFigures * 2)) : EndIf
  If AUI::ControlSetFont(editor, FontHandle, FontSize) = 0 : ProcedureReturn ": ControlSetFont" : EndIf
  If old : AUI::ObjectFree(old) : EndIf
  layout = RefLayoutCreate(FontName$, FontSize, FontWeight, FontItalic, "", 0, 0, 0) : layout\GetLineMetrics(@line, 1, @count) : layout\Release()
  RowHeight = Round(line\height, #PB_Round_Up) : Baseline = RoundEven(line\baseline) : SetWrap = -1
  If AUI::TestEditor(editor, 6) <> RowHeight : ProcedureReturn ": Reihe ist " + Str(AUI::TestEditor(editor, 6)) + " hoch statt " + Str(RowHeight) : EndIf
EndProcedure

; Bild ohne Maus und ohne den blinkenden Cursor
Procedure Look()
  SendMessage_(window, #WM_MOUSELEAVE, 0, 0) : Pump() : HideCaret_(window) : Capture(window, #Wide, #High) : ShowCaret_(window)
EndProcedure
