; FieldTests.pb - prüft das Textfeld: Tippen, Cursor, Auswahl, Verlauf, Zwischenablage, Eingabemethode
;
; Ein Modell in PureBasic rechnet bei zufälligen Eingaben mit. Sein Text besteht aus Zeichen einer
; festen Liste, ein Buchstabe je Zeichen: So zählt es ganze Emoji, ohne DirectWrite zu fragen. Wo der
; Cursor stehen muss, sagt DWriteReference.pbi.
;
; Die Zwischenablage des Benutzers bleibt unberührt, der Test hat eine eigene. Die Funktionen der
; Eingabemethode ersetzt er durch eigene, denn ein echtes IME lässt sich nicht fernsteuern.
;
; Für einen Dauerlauf mit anderen Zufallszahlen: pbcompiler /CONSTANT ROUNDS=5 (nach 60 Sekunden bricht Window.pbi ab)

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Ime.pbi"
XIncludeFile "fixtures/DWriteReference.pbi"

#Selected = $0067C0 ; Auswahl
#Typing = 1 : #Backwards = 2 : #Deleting = 3 ; Art einer Änderung wie in field.inc
#MaxText = 32767
CompilerIf Defined(ROUNDS, #PB_Constant) = #False
  #ROUNDS = 1
CompilerEndIf

#WM_IME_SETCONTEXT = $281

Import "imm32.lib"
  ImmGetContext.i(window.i)
  ImmReleaseContext.l(window.i, context.i)
  ImmGetDefaultIMEWnd.i(window.i)
EndImport
Import "user32.lib"
  CreateWindowStationW.i(name.i, flags.l, access.l, security.i)
EndImport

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

Global Edge = 108, Room = 284 ; linke Kante des Texts in einem Feld bei x = 100, Platz für ihn bei 300 Breite; ohne Rahmen 100 und 298
Global field, ThreadResult, KeysDown = -1, Dim Token$(20), Kinds$, Tokens
Global M$, MCaret, MAnchor, MGroup, MEvents, MClip$, NewList MUndo.Snapshot(), NewList MRedo.Snapshot()
Global Asked, FreeOnAsk, ImeShow, OldImeWindow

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

Procedure Tap(x, shift = #False, y = 115)
  MouseAt(#WM_LBUTTONDOWN, x, y, shift) : MouseAt(#WM_LBUTTONUP, x, y, shift)
EndProcedure

; Ein neuer Klick zählt nicht als Doppelklick, wenn dazwischen einer weit weg war
Procedure Away()
  Tap(395, #False, 103) : Tap(105, #False, 128)
EndProcedure

; --- Referenz ---

Procedure RoundEven(value.f)
  Protected low = Round(value, #PB_Round_Down), rest.f = value - low
  If rest > 0.5 Or (rest = 0.5 And low & 1) : low + 1 : EndIf
  ProcedureReturn low
EndProcedure

; Abstand des Cursors vom Anfang des Texts, dazu die Zeile
Procedure RefCaret(text$, position, *box.RECT = 0, size.f = 12)
  Protected layout.HitLayout = RefLayoutCreate("Segoe UI", size, 400, 0, text$, Room, 30, 8), metrics.HitMetrics, x.f, y.f
  layout\HitTestTextPosition(position, 0, @x, @y, @metrics) : layout\Release()
  If *box
    *box\top = RoundEven(metrics\top) : *box\bottom = RoundEven(metrics\top + metrics\height)
  EndIf
  ProcedureReturn RoundEven(x)
EndProcedure

; Höhe des Cursors, 0 wenn er unsichtbar ist. Er blinkt, deshalb ein paar Versuche
Procedure CaretHeight()
  Protected info.GUITHREADINFO, i
  info\cbSize = SizeOf(GUITHREADINFO)
  For i = 1 To 150
    GetGUIThreadInfo_(GetCurrentThreadId_(), @info)
    If info\flags & 1 : ProcedureReturn info\rcCaret\bottom - info\rcCaret\top : EndIf ; GUI_CARETBLINKING
    Delay(10)
  Next
EndProcedure

Procedure.s CaretBox()
  Protected info.GUITHREADINFO
  info\cbSize = SizeOf(GUITHREADINFO) : GetGUIThreadInfo_(GetCurrentThreadId_(), @info)
  If info\hwndCaret <> window : ProcedureReturn "kein Cursor" : EndIf
  ProcedureReturn Str(info\rcCaret\left) + "," + Str(info\rcCaret\top) + "," + Str(info\rcCaret\bottom)
EndProcedure

Procedure CaretX()
  Protected point.POINT
  GetCaretPos_(@point)
  ProcedureReturn point\x
EndProcedure

; --- Modell ---

Procedure AddToken(text$, kind)
  Token$(Tokens) = text$ : Kinds$ + Str(kind) : Tokens + 1
EndProcedure

Procedure.s Real(model$)
  Protected i, text$
  For i = 1 To Len(model$) : text$ + Token$(Asc(Mid(model$, i, 1)) - 'A') : Next
  ProcedureReturn text$
EndProcedure

Procedure Kind(position) ; des Zeichens hinter position, 0 am Ende
  If position >= Len(M$) : ProcedureReturn 0 : EndIf
  ProcedureReturn Val(Mid(Kinds$, Asc(Mid(M$, position + 1, 1)) - 'A' + 1, 1))
EndProcedure

Procedure Lower(a, b)
  If a < b : ProcedureReturn a : EndIf
  ProcedureReturn b
EndProcedure

Procedure MReset(model$)
  M$ = model$ : MCaret = 0 : MAnchor = 0 : MGroup = 0 : ClearList(MUndo()) : ClearList(MRedo())
EndProcedure

Procedure MMove(position, extend)
  MCaret = position : MGroup = 0
  If extend = #False : MAnchor = position : EndIf
EndProcedure

Procedure MEdit(first, last, insert$, group)
  If first = last And insert$ = "" : ProcedureReturn : EndIf
  If group = 0 Or group <> MGroup
    LastElement(MUndo()) : AddElement(MUndo())
    MUndo()\text$ = M$ : MUndo()\caret = MCaret : MUndo()\anchor = MAnchor
    If ListSize(MUndo()) > 100 : FirstElement(MUndo()) : DeleteElement(MUndo()) : EndIf
  EndIf
  ClearList(MRedo())
  M$ = Left(M$, first) + insert$ + Mid(M$, last + 1)
  MCaret = first + Len(insert$) : MAnchor = MCaret : MGroup = group : MEvents + 1
EndProcedure

Procedure MInsert(insert$, group)
  Protected first = Lower(MCaret, MAnchor), last = MCaret + MAnchor - first
  If group = #Typing And first And Mid(M$, first, 1) = "E" And Left(insert$, 1) <> "E" : MGroup = 0 : EndIf
  MEdit(first, last, insert$, group)
EndProcedure

Procedure MStep(position, backwards, word)
  Protected kind
  If backwards
    If word
      While position And Kind(position - 1) = 1 : position - 1 : Wend
      If position : kind = Kind(position - 1) : EndIf
      While position And Kind(position - 1) = kind : position - 1 : Wend
    ElseIf position
      position - 1
    EndIf
  ElseIf word
    kind = Kind(position)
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
    DeleteElement(source()) : MGroup = 0 : MEvents + 1
  EndIf
EndProcedure

; Leer, wenn Feld und Modell übereinstimmen, sonst der Unterschied
Procedure.s Compare()
  Protected text$ = Real(M$), first = Len(Real(Left(M$, Lower(MCaret, MAnchor)))), last = Len(Real(Left(M$, MCaret + MAnchor - Lower(MCaret, MAnchor))))
  Protected x, scroll, width
  If AUI::ControlGetText(field) <> text$ : ProcedureReturn ": Text " + Show(AUI::ControlGetText(field)) + " statt " + Show(text$) : EndIf
  If AUI::TextFieldSelectionStart(field) <> first Or AUI::TextFieldSelectionLength(field) <> last - first
    ProcedureReturn ": Auswahl " + Str(AUI::TextFieldSelectionStart(field)) + "+" + Str(AUI::TextFieldSelectionLength(field)) + " statt " + Str(first) + "+" + Str(last - first)
  EndIf
  If MEvents % 7 = 0 ; der Vergleich mit DirectWrite dauert am längsten
    width = RefCaret(text$, Len(text$)) : scroll = Edge + RefCaret(text$, Len(Real(Left(M$, MCaret)))) - CaretX()
    If scroll < 0 Or (width <= Room And scroll) Or (width > Room And scroll > width - Room) Or CaretX() < Edge Or CaretX() > Edge + Room
      ProcedureReturn ": Cursor bei " + Str(CaretX()) + ", Text ist " + Str(width) + " breit und um " + Str(scroll) + " verschoben"
    EndIf
  EndIf
EndProcedure

; Zufällige Eingaben, Feld und Modell müssen nach jeder gleich sein
Procedure Randomly(count, clipboard, name$)
  Protected i, k, n, position, shift, control, insert$, scroll, x, detail$, last$, row = 105
  AUI::ControlSetText(field, "") : MReset("") : Pump() : Clicks = 0 : MEvents = 0
  For i = 1 To count
    k = Random(99) : shift = Bool(Random(3) = 0) : control = Bool(Random(3) = 0) : last$ = Str(k) + "/" + Str(shift) + Str(control)
    If k < 45 And (Len(M$) < 60 Or k < 10) ; tippen
      n = Random(Tokens - 1) : insert$ = Chr('A' + n)
      If Len(Token$(n)) > 2 ; wird erst durch mehrere Teile zu einem Zeichen, kommt deshalb am Stück
        ImeResult$ = Token$(n) : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR)
      Else
        Type(Token$(n)) : If n = 10 : MEvents + 1 : EndIf ; e und Akzent sind zwei Änderungen
      EndIf
      MInsert(insert$, #Typing)
    ElseIf k < 52
      Press(#VK_BACK, #False, control) : MErase(#True, control, #Backwards)
    ElseIf k < 57
      Press(#VK_DELETE, #False, control) : MErase(#False, control, #Deleting)
    ElseIf k < 72
      n = Bool(k < 65) : Press(#VK_RIGHT - n * 2, shift, control)
      If shift = #False And control = #False And MCaret <> MAnchor
        position = Lower(MCaret, MAnchor) : If n = 0 : position = MCaret + MAnchor - position : EndIf
      Else
        position = MStep(MCaret, n, control)
      EndIf
      MMove(position, shift)
    ElseIf k < 75
      Press(#VK_HOME, shift, control) : MMove(0, shift)
    ElseIf k < 78
      Press(#VK_END, shift, control) : MMove(Len(M$), shift)
    ElseIf k < 79
      Press('A', #False, #True) : MAnchor = 0 : MCaret = Len(M$) : MGroup = 0
    ElseIf k < 85
      Press('Z', #False, #True) : MRevert(MUndo(), MRedo())
    ElseIf k < 89
      If Random(1) : Press('Y', #False, #True) : Else : Press('Z', #True, #True) : EndIf
      MRevert(MRedo(), MUndo())
    ElseIf k < 92 ; Klick auf eine Grenze zwischen zwei Zeichen, die gerade zu sehen ist
      scroll = Edge + RefCaret(Real(M$), Len(Real(Left(M$, MCaret)))) - CaretX()
      position = Random(Len(M$)) : x = Edge + RefCaret(Real(M$), Len(Real(Left(M$, position)))) - scroll
      If x >= Edge And x <= Edge + Room
        row = 230 - row : Tap(x, shift, row) : MMove(position, shift) ; abwechselnd oben und unten, sonst wird es ein Doppelklick
      EndIf
    ElseIf k < 93
      position = Random(Len(M$)) : n = Random(Len(M$) - position)
      AUI::TextFieldSelect(field, Len(Real(Left(M$, position))), Len(Real(Mid(M$, position + 1, n))))
      MAnchor = position : MCaret = position + n : MGroup = 0
    ElseIf k < 94
      Press(#VK_UP) : Press(#VK_RETURN) : Press(#VK_ESCAPE) : Press('B', #False, #True) : Press('A') : Type(Chr(13) + Chr(27) + Chr(8)) ; ändert nichts
    ElseIf clipboard
      Select Random(2)
        Case 0
          If Random(1) : Press('C', #False, #True) : Else : Press(#VK_INSERT, #False, #True) : EndIf
          If MCaret <> MAnchor : MClip$ = Mid(M$, Lower(MCaret, MAnchor) + 1, Abs(MCaret - MAnchor)) : EndIf
        Case 1
          If Random(1) : Press('X', #False, #True) : Else : Press(#VK_DELETE, #True) : EndIf
          If MCaret <> MAnchor : MClip$ = Mid(M$, Lower(MCaret, MAnchor) + 1, Abs(MCaret - MAnchor)) : MErase(#False, #False, 0) : EndIf
        Case 2
          If Len(M$) < 80
            If Random(1) : Press('V', #False, #True) : Else : Press(#VK_INSERT, #True) : EndIf
            If MClip$ : MInsert(MClip$, 0) : EndIf
          EndIf
      EndSelect
    EndIf
    detail$ = Compare()
    If detail$ : detail$ + ", Schritt " + Str(i) + ", Eingabe " + last$ : Break : EndIf
    If i % 100 = 0 : UpdateWindow_(window) : Pump() : EndIf
  Next
  Hold(#False, #False) : Pump()
  If detail$ = "" And Clicks <> MEvents : detail$ = ": " + Str(Clicks) + " Ereignisse statt " + Str(MEvents) : EndIf
  Check(Bool(detail$ = ""), name$, detail$) : Clicks = 0
EndProcedure

; Steht vor dem Fenster, das Windows für die Eingabemethode anlegt, und merkt sich, was es anzeigen soll
Procedure ImeWindow(window, message, wParam, lParam)
  If message = #WM_IME_SETCONTEXT : ImeShow = lParam & $FFFFFFFF : EndIf
  ProcedureReturn CallWindowProc_(OldImeWindow, window, message, wParam, lParam)
EndProcedure

; --- Prüfungen ---

Procedure CheckField(text$, first, count, name$)
  Protected is$ = AUI::ControlGetText(field), a = AUI::TextFieldSelectionStart(field), b = AUI::TextFieldSelectionLength(field)
  Check(Bool(is$ = text$ And a = first And b = count), name$, ": '" + Left(is$, 50) + "' " + Str(a) + "+" + Str(b) + " statt '" + Left(text$, 50) + "' " + Str(first) + "+" + Str(count))
EndProcedure

Procedure CheckCaret(text$, position, scroll, name$)
  Protected box.RECT, x = Edge - scroll + RefCaret(text$, position, @box), expected$ = Str(x) + "," + Str(100 + box\top) + "," + Str(100 + box\bottom)
  Check(Bool(CaretBox() = expected$), name$, ": " + CaretBox() + " statt " + expected$)
EndProcedure

Procedure Fill(text$, first = 0, count = 0)
  AUI::ControlSetText(field, text$) : AUI::TextFieldSelect(field, first, count) : Pump(1) : Clicks = 0
EndProcedure

Procedure Dirty() ; muss etwas neu gezeichnet werden?
  Protected box.RECT
  ProcedureReturn Bool(GetUpdateRect_(window, @box, 0))
EndProcedure

; Bild ohne Maus und ohne den blinkenden Cursor
Procedure Look()
  SendMessage_(window, #WM_MOUSELEAVE, 0, 0) : Pump() : HideCaret_(window) : Capture(window, #Wide, #High) : ShowCaret_(window)
EndProcedure

; Anzahl der Pixel einer Farbe
Procedure CountPixels(left, top, right, bottom, color)
  Protected x, y, count
  For y = top To bottom - 1 : For x = left To right - 1 : count + Bool(Pixel(x, y) = color) : Next : Next
  ProcedureReturn count
EndProcedure

Procedure ForeignThread(handle)
  ThreadResult = AUI::TextFieldCreate(view, 0, 0, 1, 1, "") + AUI::TextFieldSelect(handle, 0, 1) + AUI::TextFieldSelectionStart(handle) + AUI::TextFieldSelectionLength(handle) + Len(AUI::ControlGetText(handle))
EndProcedure

Define i, k, n, x, a, b, c, d, ok, before, error, detail$, text$, thread, station, oldStation, mutex, wide, high, memory, *memory
Define box.RECT, other.RECT, *copy = AllocateMemory(#Wide * #High * 4), family$, accent$, smile$, text2$

AddToken("a", 2) : AddToken("ä", 2) : AddToken("Ö", 2) : AddToken("ß", 2) : AddToken(" ", 1) : AddToken("7", 2) : AddToken(".", 3)
AddToken("-", 3) : AddToken(U("D83D DE00"), 3) : AddToken(U("D83D DC68 200D D83D DC69 200D D83D DC67"), 3) : AddToken("e" + Chr($301), 2)
AddToken(Chr($6F22), 2) : AddToken("_", 2) : AddToken(U("D83D DC4B D83C DFFD"), 3) : AddToken(Chr($A0), 1) : AddToken(Chr($3000), 1) : AddToken("W", 2)
smile$ = Token$(8) : family$ = Token$(9) : accent$ = Token$(10)
RefStart()

; Das Programm besitzt die Zwischenablage und gibt das Feld frei, sobald Windows es nach dem Text fragt
; oder die Zwischenablage leert
Procedure OwnerCallback(window, message, wParam, lParam)
  Protected memory
  If message = #WM_RENDERFORMAT Or message = #WM_DESTROYCLIPBOARD
    Asked + 1 : AUI::ObjectFree(FreeOnAsk)
    If message = #WM_RENDERFORMAT
      memory = GlobalAlloc_(#GMEM_MOVEABLE, 8) : PokeS(GlobalLock_(memory), "neu") : GlobalUnlock_(memory) : SetClipboardData_(#CF_UNICODETEXT, memory)
    EndIf
  EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

; --- Fehler ---

OpenTestWindow(0, #W, #H)
CheckQuad(AUI::TextFieldCreate(0, 0, 0, 1, 1, ""), 0, "Anlegen ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Anlegen ohne Init")
AUI::Init()
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
b = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(b), Green(b), Red(b))
CheckQuad(AUI::TextFieldCreate(4711, 0, 0, 1, 1, ""), 0, "Anlegen in einer View, die es nicht gibt") : CheckError(AUI::#ErrorCode_InvalidHandle, "Anlegen in einer View, die es nicht gibt")
b = AUI::ButtonCreate(view, 100, 200, 100, 30, "Knopf") : AUI::ControlFocus(b)
c = ImmGetContext(window) : Check(Bool(c = 0), "ein Button schaltet die Eingabemethode aus") : ImmReleaseContext(window, c)
field = AUI::TextFieldCreate(view, 100, 100, 300, 30, "Grüße")
Check(field, "TextFieldCreate") : CheckField("Grüße", 0, 0, "Anfangstext")
ok = #True
For i = 0 To 6
  Select i
    Case 0 : a = AUI::TextFieldSelect(b, 0, 0) : c = AUI::#ErrorCode_WrongType
    Case 1 : a = AUI::TextFieldSelectionStart(b)
    Case 2 : a = AUI::TextFieldSelectionLength(b)
    Case 3 : a = AUI::ControlSetValue(field, 1)
    Case 4 : a = AUI::ControlGetValue(field)
    Case 5 : a = AUI::ControlSetRange(field, 0, 1)
    Case 6 : a = AUI::TextFieldSelect(view, 0, 0)
  EndSelect
  If a Or AUI::LastError() <> c : ok = #False : detail$ = ": Funktion " + Str(i) + ", Fehlercode " + Str(AUI::LastError()) : EndIf
Next
Check(ok, "nur passende Funktionen", detail$) : ok = #True
For i = 0 To 3
  Select i
    Case 0 : a = AUI::TextFieldSelect(4711, 0, 0)
    Case 1 : a = AUI::TextFieldSelectionStart(4711)
    Case 2 : a = AUI::TextFieldSelectionLength(4711)
    Case 3 : a = Len(AUI::ControlGetText(4711))
  EndSelect
  If a Or AUI::LastError() <> AUI::#ErrorCode_InvalidHandle : ok = #False : EndIf
Next
Check(ok, "falsches Handle in jeder Funktion")
Check(Bool(AUI::ControlGetText(b) = "Knopf"), "ControlGetText bei einem Button")
Check(Bool(AUI::ControlGetText(view) = "" And AUI::LastError() = AUI::#ErrorCode_WrongType), "ControlGetText bei einer View")
c = AUI::SliderCreate(view, 0, 0, 10, 10, 0, 1)
Check(Bool(AUI::ControlGetText(c) = "" And AUI::LastError() = AUI::#ErrorCode_WrongType), "ControlGetText bei einem Slider") : AUI::ObjectFree(c)
AUI::TextFieldSelect(field, 1, 1) : thread = CreateThread(@ForeignThread(), field) : WaitThread(thread, 10000)
CheckQuad(ThreadResult, 0, "fremder Thread wird abgewiesen")
CheckQuad(AUI::ControlFocus(field), 1, "ControlFocus")
Check(Bool(GetFocus_() = window And AUI::TestFocus(view) = field), "Textfeld hat den Fokus")
c = ImmGetContext(window) : Check(c, "ein Textfeld schaltet die Eingabemethode ein") : ImmReleaseContext(window, c)
MockIme()

; --- Text setzen und auswählen ---

AUI::ControlSetText(field, "a" + Chr(13) + Chr(10) + "b" + Chr(10) + "c" + Chr(13) + "d" + Chr(9) + "e" + Chr(1) + "f" + Chr($7F) + "g" + Chr($85) + "h" + Chr($2028) + "i" + Chr($2029) + "j" + Chr($9F) + "k" + Chr(13))
CheckField("a b c d efg h i jk ", 0, 0, "Umbrüche werden Leerzeichen, andere Steuerzeichen fallen weg")
AUI::ControlSetText(field, "") : CheckField("", 0, 0, "leerer Text") : CheckCaret("", 0, 0, "leerer Text")
CheckQuad(AUI::ControlSetText(field, Space(#MaxText)), 1, "32767 Zeichen passen") : CheckQuad(Len(AUI::ControlGetText(field)), #MaxText, "32767 Zeichen")
CheckQuad(AUI::ControlSetText(field, Space(#MaxText + 1)), 0, "eines mehr nicht") : CheckError(AUI::#ErrorCode_TextTooLong, "eines mehr nicht")
CheckQuad(Len(AUI::ControlGetText(field)), #MaxText, "der alte Text bleibt")
CheckQuad(AUI::TextFieldCreate(view, 0, 0, 10, 10, Space(#MaxText + 1)), 0, "zu langer Anfangstext") : CheckError(AUI::#ErrorCode_TextTooLong, "zu langer Anfangstext")
AUI::ControlSetText(field, "Grüße") : AUI::TextFieldSelect(field, 1, 3) : CheckField("Grüße", 1, 3, "TextFieldSelect")
AUI::TextFieldSelect(field, 2, 0) : CheckField("Grüße", 2, 0, "nur der Cursor") : CheckCaret("Grüße", 2, 0, "nur der Cursor")
AUI::TextFieldSelect(field, 3, -1) : CheckField("Grüße", 3, 2, "bis zum Ende") : CheckCaret("Grüße", 5, 0, "Cursor hinter der Auswahl")
AUI::TextFieldSelect(field, -7, 2) : CheckField("Grüße", 0, 2, "Anfang begrenzt")
AUI::TextFieldSelect(field, 4, 2147483647) : CheckField("Grüße", 4, 1, "Ende begrenzt")
AUI::TextFieldSelect(field, 2147483647, 2147483647) : CheckField("Grüße", 5, 0, "beides begrenzt")
AUI::ControlSetText(field, "x" + family$ + "y" + accent$ + "z") : n = Len(family$)
AUI::TextFieldSelect(field, 3, 0) : CheckField("x" + family$ + "y" + accent$ + "z", 1, 0, "mitten im Emoji: davor")
AUI::TextFieldSelect(field, 3, 1) : CheckField("x" + family$ + "y" + accent$ + "z", 1, n, "angeschnittenes Emoji kommt ganz dazu")
AUI::TextFieldSelect(field, 0, 2) : CheckField("x" + family$ + "y" + accent$ + "z", 0, n + 1, "am Ende angeschnitten")
AUI::TextFieldSelect(field, n + 3, 1) : CheckField("x" + family$ + "y" + accent$ + "z", n + 2, 2, "Akzent gehört zum Buchstaben")
AUI::TextFieldSelect(field, 1, n) : CheckField("x" + family$ + "y" + accent$ + "z", 1, n, "genau das Emoji")
Fill("") : CheckEvents(0, 0, 0, "Funktionsaufrufe melden nichts")

; --- Tippen ---

Type("Grüße " + smile$) : CheckField("Grüße " + smile$, 8, 0, "Umlaute und Emoji tippen") : CheckEvents(7, AUI::#Event_Change, field, "Tippen meldet Änderungen")
CheckCaret("Grüße " + smile$, 8, 0, "Cursor hinter dem Emoji")
Press(#VK_LEFT) : CheckField("Grüße " + smile$, 6, 0, "Pfeil links springt über das ganze Emoji")
Press(#VK_RIGHT) : Press(#VK_BACK) : CheckField("Grüße ", 6, 0, "Rücktaste löscht das ganze Emoji") : CheckEvents(1, AUI::#Event_Change, field, "ein Ereignis")
Type(U("DE00")) : Type(U("D83D") + "x") : CheckField("Grüße x", 7, 0, "halbe Zeichen fallen weg")
Type(U("D83D")) : SetFocus_(WindowID(0)) : SetFocus_(window) : Type(U("DE00")) : CheckField("Grüße x", 7, 0, "auch nach einem Fokuswechsel")
Type(Chr(9) + Chr(127) + Chr(1) + Chr($85) + Chr($90)) : CheckField("Grüße x ", 8, 0, "Steuerzeichen beim Tippen")
Fill("ae") : Press(#VK_RIGHT) : Type("b") : Press(#VK_RIGHT) : Type(Chr($301)) : CheckField("ab" + accent$, 4, 0, "Akzent verbindet sich mit dem Buchstaben davor")
Fill("a" + Chr($301), 0) : Type("e") : CheckField("ea" + Chr($301), 1, 0, "vor einem Buchstaben mit Akzent")
Fill("ax" + Chr($301) + "b", 0) : AUI::ControlSetText(field, Chr($301) + "b") : Type("e") : CheckField(accent$ + "b", 2, 0, "neuer Text verschmilzt mit dem dahinter: Cursor hinter das Zeichen")
Fill("") : Key('H', #True) : Key('A') : CheckField("Ha", 2, 0, "Tasten kommen durch WaitWindowEvent") : CheckEvents(2, AUI::#Event_Change, field, "Tasten kommen durch WaitWindowEvent")
Fill("Text", 0, -1) : Press('A', #False, #True, #True) : Press('X', #False, #True, #True) : Press(#VK_BACK, #False, #True, #True) : CheckField("Text", 0, 4, "AltGr ist kein Strg")
SendMessage_(window, #WM_CHAR, '@', 1) : CheckField("@", 1, 0, "Zeichen mit AltGr")
Hold(#False, #False) : Fill("abc", 1)
ok = #True : For i = 1 To 5 : If Press(Val(StringField("13,27,38,40,112", i, ","))) : ok = #False : EndIf : Next
Check(ok, "Eingabe, Esc, hoch und runter gehören dem Programm") : CheckField("abc", 1, 0, "sie ändern nichts") : CheckEvents(0, 0, 0, "und melden nichts")
Fill(Space(#MaxText - 1), #MaxText - 1) : Type("abc") : CheckQuad(Len(AUI::ControlGetText(field)), #MaxText, "Tippen am Ende des Platzes") : CheckEvents(1, AUI::#Event_Change, field, "nur ein Zeichen passte")
Fill(Space(#MaxText - 1), #MaxText - 1) : Type(smile$) : CheckQuad(Len(AUI::ControlGetText(field)), #MaxText - 1, "ein halbes Emoji passt nicht") : CheckEvents(0, 0, 0, "ein halbes Emoji")
Fill(Space(#MaxText), 5, 2) : Type(smile$) : Check(Bool(Mid(AUI::ControlGetText(field), 5, 4) = " " + smile$ + " " And Len(AUI::ControlGetText(field)) = #MaxText), "statt der Auswahl passt es") : Fill("")

; --- Verlauf ---

Type("eins zwei") : Press('Z', #False, #True) : CheckField("eins ", 5, 0, "Rückgängig nimmt ein Wort zurück")
Press('Z', #False, #True) : CheckField("", 0, 0, "dann das erste") : Press('Z', #False, #True) : CheckField("", 0, 0, "weiter geht es nicht")
Press('Y', #False, #True) : Press('Z', #True, #True) : CheckField("eins zwei", 9, 0, "Wiederholen mit Strg+Y und Strg+Umschalt+Z") : Press('Y', #False, #True) : CheckField("eins zwei", 9, 0, "mehr gibt es nicht")
Press('Z', #False, #True) : Type("x") : Press('Y', #False, #True) : CheckField("eins x", 6, 0, "eine neue Eingabe verwirft Wiederholen")
Fill("abcdef", 6) : Press(#VK_BACK) : Press(#VK_BACK) : Press(#VK_LEFT) : Press(#VK_BACK) : CheckField("abd", 2, 0, "Rücktaste")
Press('Z', #False, #True) : CheckField("abcd", 3, 0, "nach einer Cursorbewegung ein eigener Schritt") : Press('Z', #False, #True) : CheckField("abcdef", 6, 0, "zweimal Rücktaste ist ein Schritt")
Fill("") : Type("ab") : AUI::ControlFocus(b) : AUI::ControlFocus(field) : Type("c") : Press('Z', #False, #True) : CheckField("ab", 2, 0, "nach einem Fokuswechsel auch")
Fill("abc", 0, 2) : Type("x") : Press('Z', #False, #True) : CheckField("abc", 0, 2, "Rückgängig stellt die Auswahl wieder her")
Fill("") : For i = 1 To 150 : Type("a") : Press(#VK_HOME) : Next : For i = 1 To 200 : Press('Z', #False, #True) : Next
CheckQuad(Len(AUI::ControlGetText(field)), 50, "Rückgängig geht 100 Schritte zurück") : Pump() : Clicks = 0
AUI::ControlSetText(field, "neu") : Press('Z', #False, #True) : Press('Y', #False, #True) : CheckField("neu", 0, 0, "ControlSetText vergisst den Verlauf") : CheckEvents(0, 0, 0, "Rückgängig ohne Verlauf meldet nichts")

; --- Maus ---

text$ = "eins, zwei  drei" : Fill(text$)
Tap(Edge + RefCaret(text$, 3)) : CheckField(text$, 3, 0, "Klick setzt den Cursor") : Away()
Tap(Edge + RefCaret(text$, 7) + 1) : CheckField(text$, 7, 0, "Klick auf die linke Hälfte eines Zeichens") : Away()
Tap(Edge + RefCaret(text$, 8) - 1) : CheckField(text$, 8, 0, "Klick auf die rechte Hälfte") : Away()
Tap(390) : CheckField(text$, 16, 0, "Klick hinter den Text") : Away() : Tap(101) : CheckField(text$, 0, 0, "Klick davor") : Away()
Tap(Edge + RefCaret(text$, 2)) : Tap(Edge + RefCaret(text$, 8), #True) : CheckField(text$, 2, 6, "Umschalt+Klick erweitert die Auswahl") : Away()
MouseAt(#WM_LBUTTONDOWN, Edge + RefCaret(text$, 8), 115) : MouseAt(#WM_MOUSEMOVE, Edge + RefCaret(text$, 2), 115) : CheckField(text$, 2, 6, "Ziehen wählt rückwärts aus")
MouseAt(#WM_MOUSEMOVE, 590, 390) : CheckField(text$, 8, 8, "Ziehen aus dem Feld hinaus") : MouseAt(#WM_LBUTTONUP, 590, 390) : MouseAt(#WM_MOUSEMOVE, Edge, 115) : CheckField(text$, 8, 8, "nach dem Loslassen nichts mehr") : Away()
x = Edge + RefCaret(text$, 8) + 2 : Tap(x) : Tap(x) : CheckField(text$, 6, 4, "Doppelklick wählt das Wort")
Tap(x) : CheckField(text$, 0, 16, "Dreifachklick wählt alles") : Tap(x) : CheckField(text$, 8, 0, "der vierte Klick beginnt von vorn")
MouseAt(#WM_LBUTTONDOWN, x, 115) : MouseAt(#WM_LBUTTONUP, x, 115) : Away() : Tap(x) : Tap(x) : Tap(x) : MouseAt(#WM_LBUTTONDOWN, x, 115) : MouseAt(#WM_MOUSEMOVE, Edge, 115) : MouseAt(#WM_LBUTTONUP, Edge, 115)
CheckField(text$, 0, 8, "und kann wieder ziehen") : Away()
Tap(x) : MouseAt(#WM_LBUTTONDOWN, x, 115) : MouseAt(#WM_MOUSEMOVE, x + 60, 115) : MouseAt(#WM_LBUTTONUP, x + 60, 115) : CheckField(text$, 6, 4, "Ziehen nach einem Doppelklick ändert nichts") : Away()
x = Edge + RefCaret(text$, 4) + 1 : Tap(x) : Tap(x) : CheckField(text$, 4, 1, "Doppelklick auf ein Komma") : Away()
x = Edge + RefCaret(text$, 11) : Tap(x) : Tap(x) : CheckField(text$, 10, 2, "Doppelklick auf Leerzeichen") : Away()
Tap(390) : Tap(390) : CheckField(text$, 12, 4, "Doppelklick hinter dem Text wählt das letzte Wort") : Away()
text2$ = U("306B 307B 3093 3001 6587") : Fill(text2$) : x = Edge + RefCaret(text2$, 1) + 2 : Tap(x) : Tap(x) : CheckField(text2$, 0, 3, "Doppelklick auf Japanisch endet am Satzzeichen") : Away() : Fill(text$)
x = Edge + RefCaret(text$, 8) + 2 : Tap(x) : Tap(x + GetSystemMetrics_(#SM_CXDOUBLECLK)) : CheckQuad(AUI::TextFieldSelectionLength(field), 0, "zwei Klicks nebeneinander sind kein Doppelklick") : Away()
Tap(x) : Tap(x, #False, 115 - GetSystemMetrics_(#SM_CYDOUBLECLK)) : CheckQuad(AUI::TextFieldSelectionLength(field), 0, "zwei Klicks übereinander auch nicht") : Away()
Tap(x) : Delay(GetDoubleClickTime_() + 60) : PostMessage_(window, #WM_NULL, 0, 0) : Pump() : Tap(x) : CheckField(text$, 8, 0, "zwei langsame Klicks auch nicht")
Fill("") : Tap(200) : Tap(200) : Tap(200) : CheckField("", 0, 0, "Klicks in ein leeres Feld") : Away()
Fill(text$, 5) : Clicks = 0 : AUI::ControlEnable(field, #False) : Tap(Edge + RefCaret(text$, 3)) : CheckField(text$, 5, 0, "gesperrt: kein Klick") : AUI::ControlEnable(field, #True) : AUI::ControlFocus(field)
CheckEvents(0, 0, 0, "die Maus ändert den Text nicht")
MouseAt(#WM_MOUSEMOVE, 200, 115) : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_IBEAM)), "Mauszeiger im Feld")
SendMessage_(window, #WM_SETCURSOR, window, #HTCLIENT | #WM_MOUSEMOVE << 16) : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_IBEAM)), "auch wenn Windows fragt")
SendMessage_(window, #WM_SETCURSOR, window, #HTERROR & $FFFF) : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_ARROW)), "außerhalb der Fläche entscheidet Windows") : MouseAt(#WM_MOUSEMOVE, 200, 115)
SetCursor_(LoadCursor_(0, #IDC_WAIT)) : SendMessage_(window, #WM_SETCURSOR, WindowID(0), #HTCLIENT) : Check(Bool(GetCursor_() <> LoadCursor_(0, #IDC_IBEAM)), "für ein anderes Fenster auch")
MouseAt(#WM_MOUSEMOVE, 150, 215) : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_ARROW)), "über einem Button wieder der Pfeil")
MouseAt(#WM_LBUTTONDOWN, 200, 115) : MouseAt(#WM_MOUSEMOVE, 150, 215) : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_IBEAM)), "beim Ziehen bleibt er") : MouseAt(#WM_LBUTTONUP, 150, 215)
MouseAt(#WM_MOUSEMOVE, 10, 10) : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_ARROW)), "daneben auch")

; --- Verschieben ---

text$ = "Ein Text, der viel zu lang für dieses Feld ist und deshalb verschoben wird, sobald der Cursor ans Ende geht"
Fill(text$) : n = Len(text$) : wide = RefCaret(text$, n) : CheckCaret(text$, 0, 0, "Anfang")
Press(#VK_LEFT) : UpdateWindow_(window) : Press(#VK_END) : CheckCaret(text$, n, wide - Room, "Ende: der Text endet am Rand") : CheckQuad(Dirty(), 1, "Verschieben zeichnet neu")
Press(#VK_LEFT) : CheckCaret(text$, n - 1, wide - Room, "nichts verschiebt sich, solange der Cursor zu sehen ist")
Press(#VK_RIGHT) : Press(#VK_BACK) : CheckCaret(Left(text$, n - 1), n - 1, RefCaret(Left(text$, n - 1), n - 1) - Room, "Löschen lässt keine Lücke") : Type("t")
Press(#VK_HOME) : CheckCaret(text$, 0, 0, "Pos1 zeigt wieder den Anfang")
Press(#VK_END) : MouseAt(#WM_LBUTTONDOWN, 101, 115) : a = AUI::TextFieldSelectionStart(field) : MouseAt(#WM_MOUSEMOVE, 101, 115) : MouseAt(#WM_LBUTTONUP, 101, 115)
Check(Bool(a > 0 And a < n - 20 And AUI::TextFieldSelectionLength(field) = 0), "Klick auf den Rand wählt nichts aus", ": " + Str(a) + "+" + Str(AUI::TextFieldSelectionLength(field)))
CheckCaret(text$, a, RefCaret(text$, a), "der Rand schiebt den Text heran") : Away()
Press(#VK_END) : AUI::ControlResize(field, 100, 100, wide + 50, 30) : CheckCaret(text$, n, 0, "in einem breiteren Feld ist alles zu sehen") : AUI::ControlResize(field, 100, 100, 300, 30)
CheckCaret(text$, n, wide - Room, "wieder schmal") : AUI::ControlResize(field, 150, 160, 300, 30)
x = CaretX() : AUI::ControlResize(field, 100, 100, 300, 30) : CheckQuad(x - CaretX(), 50, "der Cursor folgt dem Feld")
AUI::ControlResize(field, 100, 100, 10, 30) : Press(#VK_LEFT) : Look() : Check(#True, "ein Feld ohne Platz für Text stürzt nicht ab") : AUI::ControlResize(field, 100, 100, 300, 30)
AUI::ControlFocus(b) : AUI::ControlResize(field, 100, 100, 200, 30) : AUI::ControlResize(field, 100, 100, 300, 30) : Pump() : AUI::ControlFocus(field)
CheckCaret(text$, n - 1, wide - Room, "auch nach einer Änderung ohne Fokus") : Pump() : Clicks = 0

; --- Fokus ---

Fill("Text", 2) : AUI::ControlFocus(b) : Check(Bool(CaretBox() = "kein Cursor"), "ohne Fokus kein Cursor", ": " + CaretBox()) : CheckQuad(ImeOn, 0, "Eingabemethode aus")
AUI::ControlFocus(field) : CheckCaret("Text", 2, 0, "mit Fokus wieder an alter Stelle") : Check(CaretHeight(), "und er ist zu sehen") : CheckQuad(ImeOn, 1, "Eingabemethode an")
SetFocus_(WindowID(0)) : Check(Bool(CaretBox() = "kein Cursor"), "Fenster ohne Fokus: kein Cursor") : SetFocus_(window) : CheckCaret("Text", 2, 0, "Fenster wieder mit Fokus")
KeysDown = -1 : Key(#VK_TAB, #True) : CheckQuad(AUI::TestFocus(view), b, "Umschalt+Tab verlässt das Feld") : Key(#VK_TAB) : CheckField("Text", 0, 4, "Tab in das Feld wählt alles aus")
AUI::ControlShow(field, #False) : Check(Bool(CaretBox() = "kein Cursor"), "verstecktes Feld: kein Cursor") : AUI::ControlShow(field, #True) : AUI::ControlFocus(field)
StringGadget(1, 10, #High + 10, 100, 20, "Gadget") : SetFocus_(GadgetID(1)) : SetFocus_(window) : CheckCaret("Text", 4, 0, "nach einem StringGadget") : FreeGadget(1)
c = AUI::TextFieldCreate(view, 100, 300, 300, 30, "zweites") : AUI::ControlFocus(c) : x = CaretX() : AUI::ControlFocus(field)
CheckCaret("Text", 4, 0, "Wechsel zwischen zwei Feldern") : CheckQuad(x, Edge, "Cursor im zweiten Feld") : AUI::ControlFocus(c) : AUI::ObjectFree(c)
Check(Bool(AUI::TestFocus(view) <> c), "freigegebenes Feld verliert den Fokus") : AUI::ControlFocus(field) : Pump() : Clicks = 0

; --- Zeichnen ---

Fill("Text") : MouseAt(#WM_MOUSEMOVE, 5, 5) : Look()
CheckPixel(101, 115, #Accent, "Rahmen mit Fokus") : CheckPixel(103, 104, #White, "Fläche") : CheckPixel(100, 100, #Ground, "runde Ecke")
Ink(104, 104, 396, 126, #White, @box) : Check(Bool(box\left >= Edge And box\left <= Edge + 2 And Abs(box\top + box\bottom - 230) <= 4), "Text links und mittig", Edges(@box)) : a = box\right
Press(#VK_RIGHT) : CheckQuad(Dirty(), 0, "der Cursor allein zeichnet nichts neu") : Press(#VK_RIGHT, #True) : CheckQuad(Dirty(), 1, "eine Auswahl schon") : Look()
RefCaret("Text", 1, @box) : box\left = Edge + RefCaret("Text", 1) : box\right = Edge + RefCaret("Text", 2)
n = CountPixels(box\left, 100 + box\top, box\right, 100 + box\bottom, #Selected) : c = (box\right - box\left) * (box\bottom - box\top)
Check(Bool(n > c / 2 And n < c), "Auswahl ist blau mit Text", ": " + Str(n) + " von " + Str(c))
CheckPixel(box\left, 100 + box\top, #Selected, "Auswahl beginnt am Zeichen") : CheckPixel(box\right - 1, 99 + box\bottom, #Selected, "und endet dort")
Ink(box\left, 104, box\right, 100 + box\top, #White, @other) : CheckQuad(other\right, 0, "nichts darüber") : CheckPixel(box\left - 1, 100 + box\top, #White, "links daneben") : CheckPixel(box\right, 99 + box\bottom, #White, "rechts daneben")
Ink(box\right + 1, 104, 396, 126, #White, @other) : Check(Bool(other\right = a And CountPixels(box\right + 1, 104, 396, 126, #Ink)), "der Rest vom Text bleibt schwarz")
Press(#VK_RIGHT) : CheckQuad(Dirty(), 1, "Auswahl aufheben zeichnet neu") : Press(#VK_LEFT, #True) : SetFocus_(WindowID(0)) : Look()
CheckQuad(CountPixels(104, 104, 396, 126, #Selected), 0, "Auswahl ist ohne Fokus nicht zu sehen") : CheckPixel(100, 115, #Mark, "Rahmen ohne Fokus") : CheckPixel(101, 115, #White, "ohne Fokus ein Pixel breit")
SetFocus_(window) : Fill(ReplaceString(Space(30), " ", "W"), 30) : AUI::ControlFocus(b) : AUI::ControlResize(field, 100, 100, 450, 30) : Look()
Ink(104, 104, 546, 126, #White, @other) : Check(Bool(other\left >= Edge), "ohne Fokus größer: der Text rückt nach", Edges(@other)) : AUI::ControlResize(field, 100, 100, 300, 30) : AUI::ControlFocus(field)
Press(#VK_END) : AUI::ControlSetText(field, ReplaceString(Space(60), " ", "W")) : Look()
Ink(102, 104, 106, 126, #White, @box) : Ink(394, 104, 398, 126, #White, @other) : Check(Bool(box\right = 0 And other\right = 0), "langer Text ragt nicht in den Rand", Edges(@box) + Edges(@other))
Ink(388, 104, 394, 126, #White, @other) : Check(other\right, "geht aber bis dorthin") : Press('A', #False, #True) : Look() : CheckPixel(200, 108, #Selected, "lange Auswahl")
Ink(102, 104, 106, 126, #White, @box) : Ink(394, 104, 398, 126, #White, @other) : Check(Bool(box\right = 0 And other\right = 0), "auch die Auswahl nicht", Edges(@box) + Edges(@other))
AUI::ControlEnable(field, #False) : Look() : CheckPixel(103, 104, #FillDisabled, "gesperrt") : AUI::ControlEnable(field, #True) : AUI::ControlFocus(field)
; Links nach rechts und rechts nach links gemischt: Die Auswahl besteht aus zwei Teilen
text$ = "ab" + U("634 645 633") + "cd" : Fill(text$, 1, 3) : Look() : x = Edge + RefCaret(text$, 1)
CheckPixel(x, 108, #Selected, "gemischte Leserichtung: erster Teil") : CheckPixel(Edge + RefCaret(text$, 2) - 2, 108, #Selected, "zweiter Teil") : CheckPixel(Edge + RefCaret(text$, 4) - 10, 108, #White, "dazwischen nichts")

; --- 192 DPI ---

Fill("Grüße", 3) : Look() : AUI::TestSetDpi(view, 192)
RefCaret("Grüße", 3, @box, 24) : x = 216 + RefCaret("Grüße", 3, 0, 24)
Check(Bool(CaretX() = x), "192 DPI: Cursor folgt", ": " + Str(CaretX()) + " statt " + Str(x)) : CheckQuad(CaretHeight(), box\bottom - box\top, "192 DPI: Cursor wächst mit") : Type("x") : CheckField("Grüxße", 4, 0, "192 DPI: Tippen")
Tap(216 + RefCaret("Grüxße", 1, 0, 24), #False, 230) : CheckField("Grüxße", 1, 0, "192 DPI: Klick") : AUI::TestSetDpi(view, 96) : CheckCaret("Grüxße", 1, 0, "zurück auf 96 DPI") : Pump() : Clicks = 0

; --- Eingabemethode ---

text$ = Chr($306B) + Chr($307B) + Chr($3093) ; "にほん"
Fill("ab", 1) : CheckQuad(SendMessage_(window, #WM_IME_STARTCOMPOSITION, 0, 0), 0, "Eingabe beginnt")
Check(Bool(ImeX = CaretX() And ImeY = 100 + 7), "Fenster der Eingabemethode steht am Cursor", ": " + Str(ImeX) + "," + Str(ImeY))
Compose(text$, 2) : CheckField("ab", 1, 0, "laufende Eingabe ändert den Text noch nicht") : CheckCaret("a" + text$ + "b", 3, 0, "Cursor in der laufenden Eingabe") : CheckQuad(ImeX, CaretX(), "das Fenster folgt")
Look() : RefCaret("a" + text$ + "b", 1, @box) : a = Edge + RefCaret("a" + text$ + "b", 1) : b = Edge + RefCaret("a" + text$ + "b", 4)
CheckQuad(CountPixels(Edge, 99 + box\bottom, 390, 100 + box\bottom, #Ink), b - a, "sie ist unterstrichen") : CheckPixel(a, 99 + box\bottom, #Ink, "am Anfang") : CheckPixel(b - 1, 99 + box\bottom, #Ink, "bis zum Ende")
CheckQuad(CountPixels(a, 98 + box\bottom, b, 99 + box\bottom, #Ink), 0, "einfach unterstrichen")
Compose(text$, 3, "233") : Look() : c = Edge + RefCaret("a" + text$ + "b", 2)
Check(Bool(CountPixels(a, 98 + box\bottom, b, 99 + box\bottom, #Ink) = b - c And Pixel(c, 98 + box\bottom) = #Ink), "der umgewandelte Teil dicker") : Compose(text$, 3, "121") : Look()
CheckPixel(a, 98 + box\bottom, #Ink, "umgewandelter Teil am Anfang") : Compose(text$, 3) : Look() : CheckQuad(CountPixels(a, 98 + box\bottom, b, 99 + box\bottom, #Ink), 0, "danach wieder einfach")
Compose(text$, 99) : CheckCaret("a" + text$ + "b", 4, 0, "Cursor wird begrenzt") : Compose("", 0) : CheckField("ab", 1, 0, "leere Eingabe") : CheckCaret("ab", 1, 0, "leere Eingabe")
Compose(text$, 3) : CheckQuad(SendMessage_(window, #WM_IME_COMPOSITION, 0, 0), 0, "Abbruch") : CheckField("ab", 1, 0, "Abbruch lässt den Text") : CheckCaret("ab", 1, 0, "Abbruch")
Compose(text$, 3) : SendMessage_(window, #WM_IME_ENDCOMPOSITION, 0, 0) : CheckCaret("ab", 1, 0, "Ende ohne Ergebnis") : CheckEvents(0, 0, 0, "bis hier keine Änderung")
Compose(text$, 3) : ImeResult$ = Chr($65E5) + Chr($672C) : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR) : CheckCaret("a" + ImeResult$ + "b", 3, 0, "Ergebnis ersetzt die Anzeige") : SendMessage_(window, #WM_IME_ENDCOMPOSITION, 0, 0)
CheckField("a" + ImeResult$ + "b", 3, 0, "Ergebnis kommt in den Text") : CheckEvents(1, AUI::#Event_Change, field, "ein Ereignis") : CheckCaret("a" + ImeResult$ + "b", 3, 0, "Ergebnis")
Press('Z', #False, #True) : CheckField("ab", 1, 0, "Rückgängig nimmt es zurück")
ImeResult$ = Chr($AC00) : Compose(Chr($3134), 1, "", #GCS_RESULTSTR) : CheckField("a" + Chr($AC00) + "b", 2, 0, "Ergebnis und neue Eingabe zusammen") : CheckCaret("a" + Chr($AC00) + Chr($3134) + "b", 3, 0, "wie beim Koreanischen")
SendMessage_(window, #WM_IME_COMPOSITION, 0, 0) : Fill("abcd", 1, 2) : Compose(text$, 1) : CheckField("ad", 1, 0, "die Eingabe ersetzt die Auswahl") : Compose("", 0) : Press('Z', #False, #True) : CheckField("abcd", 1, 2, "Rückgängig")
For i = 0 To 6 ; laufende Eingabe übernehmen, einmal antwortet die Eingabemethode sofort
  Away() : Fill("ab", 1) : ImeCancels = 0 : ImeEcho = i & 1 : Compose(text$, 1) : n = 1 : x = 4 : detail$ = "a" + text$ + "b"
  Select i
    Case 0, 1 : Tap(390) : x = 5 ; Klick
    Case 2 : AUI::ControlFocus(AUI::ButtonCreate(view, 300, 200, 10, 10, ""))
    Case 3 : Press(#VK_HOME) : x = 0
    Case 4 : AUI::TextFieldSelect(field, 0, 2) : x = 0
    Case 5 : Type("x") : detail$ = "a" + text$ + "xb" : x = 5 : n = 2
    Case 6 : AUI::ControlSetText(field, "neu") : detail$ = "neu" : x = 0 : n = 0
  EndSelect
  CheckField(detail$, x, Bool(i = 4) * 2, StringField("Klick,Klick mit Antwort,Fokuswechsel,Taste,TextFieldSelect,Tippen,ControlSetText", i + 1, ",") + " während der Eingabe") : CheckQuad(ImeCancels, 1, "sie wird dabei beendet")
  CheckEvents(n, AUI::#Event_Change, field, "Ereignisse dabei") : If i = 2 : AUI::ObjectFree(AUI::TestFocus(view)) : AUI::ControlFocus(field) : EndIf
Next
ImeEcho = 0 : Fill("ab", 1) : Compose(text$, 1) : SetFocus_(WindowID(0)) : CheckField("a" + text$ + "b", 4, 0, "Fenster verliert den Fokus während der Eingabe")
ImeResult$ = "zu spät" : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR) : CheckField("a" + text$ + "b", 4, 0, "ein verspätetes Ergebnis zählt nicht") : SetFocus_(window)
Fill("ab", 1) : Compose(text$, 1) : Press($E5) : Press(#VK_SHIFT) : CheckCaret("a" + text$ + "b", 2, 0, "Tasten der Eingabemethode beenden sie nicht") : Compose("", 0)
AUI::ControlFocus(AUI::ButtonCreate(view, 300, 200, 10, 10, "")) : ImeResult$ = "x" : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR) : AUI::ObjectFree(AUI::TestFocus(view)) : AUI::ControlFocus(field) : CheckField("ab", 1, 0, "ein Button benutzt sie nicht")
Fill(Space(#MaxText - 1), 0) : Compose(text$, 1) : ImeResult$ = text$ : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR) : CheckQuad(Len(AUI::ControlGetText(field)), #MaxText, "Ergebnis wird auf den Platz gekürzt")
Fill("ab", 1) : before = AUI::TestCounter(0) : ImeShort = 2 : Compose(text$, 1) : ImeShort = 0 : CheckCaret("ab", 1, 0, "unvollständige Antwort der Eingabemethode") : CheckQuad(AUI::TestCounter(0), before, "unvollständige Antwort: kein Leck")
c = ImmGetDefaultIMEWnd(window)
If c
  OldImeWindow = SetWindowLongPtr_(c, #GWLP_WNDPROC, @ImeWindow()) : ImeShow = -1 : SendMessage_(window, #WM_IME_SETCONTEXT, 1, $C000000F) : SetWindowLongPtr_(c, #GWLP_WNDPROC, OldImeWindow)
  CheckQuad(ImeShow, $4000000F, "Windows zeigt die laufende Eingabe nicht noch einmal an")
Else
  PrintN("NOT TESTED  Fenster der Eingabemethode, Windows hat hier keines")
EndIf
CheckQuad(ImeOpen, 0, "jeder Kontext wurde zurückgegeben") : Fill("")

; --- Zufällige Eingaben ---

RandomSeed(20261222 + #ROUNDS) : Randomly(5000 * #ROUNDS, #False, Str(5000 * #ROUNDS) + " zufällige Eingaben gleich Modell")
AUI::TextFieldSetFrame(field, 0) : Edge = 100 : Room = 298 : Randomly(3000 * #ROUNDS, #False, Str(3000 * #ROUNDS) + " ohne Rahmen") : AUI::TextFieldSetFrame(field, 1) : Edge = 108 : Room = 284

; --- Zwischenablage ---

; Alle Testläufe eines Benutzers bekommen dieselbe eigene Zwischenablage, deshalb nacheinander. Hat ein
; abgebrochener Lauf die Sperre behalten, liefert das Warten #WAIT_ABANDONED, auch dann gehört sie uns
mutex = CreateMutex_(0, 0, "AsmUI-Test-Clipboard") : oldStation = GetProcessWindowStation_()
If WaitForSingleObject_(mutex, 15000) <> #WAIT_TIMEOUT : station = CreateWindowStationW(0, 0, $2000000, 0) : EndIf
If station And SetProcessWindowStation_(station)
  Fill("Grüße " + smile$, 2, -1) : Press('C', #False, #True) : CheckField("Grüße " + smile$, 2, 6, "Kopieren ändert nichts") : CheckEvents(0, 0, 0, "Kopieren ändert nichts")
  Check(Bool(GetClipboardText() = "üße " + smile$), "Text liegt in der Zwischenablage", ": " + GetClipboardText())
  Press(#VK_END) : Press('V', #False, #True) : CheckField("Grüße " + smile$ + "üße " + smile$, 14, 0, "Einfügen") : CheckEvents(1, AUI::#Event_Change, field, "Einfügen")
  Fill("abc", 1) : Press('C', #False, #True) : Press('X', #False, #True) : CheckField("abc", 1, 0, "ohne Auswahl kein Ausschneiden") : Check(Bool(GetClipboardText() = "üße " + smile$), "ohne Auswahl bleibt die Zwischenablage")
  Fill("abc", 1, 1) : Press(#VK_INSERT, #True, #True) : Check(Bool(GetClipboardText() = "üße " + smile$ And AUI::ControlGetText(field) = "abc"), "Strg+Umschalt+Einfg tut nichts")
  AUI::TextFieldSelect(field, 1, 1) : Press('X', #False, #True) : CheckField("ac", 1, 0, "Ausschneiden") : Press('Z', #False, #True) : CheckField("abc", 1, 1, "Ausschneiden rückgängig")
  SetClipboardText("eins" + Chr(13) + Chr(10) + "zwei" + Chr(9) + "drei") : Fill("") : Press('V', #False, #True) : CheckField("eins zwei drei", 14, 0, "Einfügen macht daraus eine Zeile")
  Press('Z', #False, #True) : CheckField("", 0, 0, "Einfügen ist ein Schritt")
  SetClipboardText("abc" + smile$ + "de") : Fill(Space(#MaxText - 4), 0) : Press('V', #False, #True) : CheckQuad(Len(AUI::ControlGetText(field)), #MaxText - 1, "Einfügen füllt den Platz ohne halbes Emoji")
  Check(Bool(Left(AUI::ControlGetText(field), 4) = "abc "), "der Rest fehlt") : Fill(Space(#MaxText), 0) : Press('V', #False, #True) : CheckEvents(0, 0, 0, "kein Platz, keine Änderung")
  SetClipboardText(Chr(13) + Chr(10)) : Fill("abc", 1, 1) : Press('V', #False, #True) : CheckField("a c", 2, 0, "nur ein Umbruch") : SetClipboardText(Chr(1)) : Fill("abc", 1, 1) : Press('V', #False, #True) : CheckField("abc", 1, 1, "nur ein Steuerzeichen")
  ClearClipboard() : Press('V', #False, #True) : CheckField("abc", 1, 1, "leere Zwischenablage")
  memory = GlobalAlloc_(#GMEM_MOVEABLE, 8) : *memory = GlobalLock_(memory) : n = GlobalSize_(memory) / 2 : For i = 0 To n - 1 : PokeU(*memory + i * 2, 'x') : Next : GlobalUnlock_(memory)
  OpenClipboard_(window) : EmptyClipboard_() : SetClipboardData_(#CF_UNICODETEXT, memory) : CloseClipboard_() : Fill("") : Press('V', #False, #True)
  c = Len(AUI::ControlGetText(field)) : Check(Bool(c >= 3 And c <= 16), "Text ohne Ende in der Zwischenablage", ": " + Str(c) + " Zeichen") ; Windows setzt selbst eine Null ans Ende
  Compose(text$, 1) : Press('A', #False, #True) : Press('C', #False, #True) : Check(Bool(Right(GetClipboardText(), 3) = text$), "Kopieren während einer Eingabe")
  MClip$ = "" : ClearClipboard() : RandomSeed(4710 + #ROUNDS) : Randomly(2000 * #ROUNDS, #True, Str(2000 * #ROUNDS) + " zufällige Eingaben mit Zwischenablage gleich Modell")
  ; Speichermangel an jeder Stelle: Der Text bleibt, ausgeschnitten wird nichts, was nicht kopiert ist
  SetClipboardText("neu") : ok = #True : i = 0
  Repeat
    i + 1 : Fill("abc", 1, 1) : before = AUI::TestCounter(0) : AUI::TestFailAlloc(i) : Press('V', #False, #True) : AUI::TestFailAlloc(0)
    If AUI::ControlGetText(field) = "abc" : If AUI::TestCounter(0) <> before : ok = #False : EndIf : EndIf
  Until AUI::ControlGetText(field) <> "abc" Or i > 20
  Check(Bool(ok And i > 4 And AUI::ControlGetText(field) = "aneuc"), "Speichermangel beim Einfügen", " (" + Str(i) + ")")
  ; Das Programm gibt Feld oder View mitten im Einfügen und Ausschneiden frei
  SetWindowCallback(@OwnerCallback(), 0)
  For i = 0 To 3
    c = AUI::ViewCreate(WindowID(0), 0, 0, 100, 100) : a = AUI::TextFieldCreate(c, 0, 0, 90, 30, "abc") : AUI::ControlFocus(a) : AUI::TextFieldSelect(a, 0, 2)
    OpenClipboard_(WindowID(0)) : EmptyClipboard_() : SetClipboardData_(#CF_UNICODETEXT, 0) : CloseClipboard_() : Asked = 0 : FreeOnAsk = a : If i & 1 : FreeOnAsk = c : EndIf
    Hold(#False, #True) : SendMessage_(AUI::ViewWindow(c), #WM_KEYDOWN, 86 + (i & 2), 1)
    Check(Bool(Asked = 1 And AUI::LastError() = 0 And AUI::ObjectFree(a) = 0), StringField("Feld,View", (i & 1) + 1, ",") + " beim " + StringField("Einfügen,Ausschneiden", i / 2 + 1, ",") + " freigegeben", ": " + Str(Asked)) : AUI::ObjectFree(c)
  Next
  SetWindowCallback(0, 0) : SetFocus_(window) : Hold(#False, #False)
  SetProcessWindowStation_(oldStation) : CloseWindowStation_(station)
Else
  Check(#False, "eigene Zwischenablage für den Test")
EndIf
ReleaseMutex_(mutex) : CloseHandle_(mutex) : Pump() : Clicks = 0

; --- Speichermangel und COM-Fehler an jeder Stelle ---

For d = 0 To 1
  detail$ = "" : ok = #True : i = 0
  Repeat ; die neue View hat noch keine Schrift
    i + 1 : c = view : view = AUI::ViewCreate(WindowID(0), 0, 0, 100, 100) : before = AUI::TestCounter(0)
    If d : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
    a = AUI::TextFieldCreate(view, 0, 0, 100, 30, "Text") : error = AUI::LastError() : AUI::TestFailCom(0) : AUI::TestFailAlloc(0)
    If a = 0
      If error <> 6 + d : ok = #False : detail$ = ": Fehlercode " + Str(error) : EndIf
      If AUI::TestCounter(0) > before + 3 : ok = #False : detail$ = ": Reste" : EndIf ; die Schrift darf bleiben
    EndIf
    AUI::ObjectFree(view) : view = c
  Until a Or i > 50
  Check(Bool(ok And i > 4 And i < 50), StringField("Speichermangel,COM-Fehler", d + 1, ",") + " beim Anlegen", detail$ + " (" + Str(i) + ")")
  For k = 0 To 7
    detail$ = "" : ok = #True : i = 0 : n = 0
    Repeat
      i + 1 : Fill("eins zwei", 5) : If k = 5 : Type("x") : ElseIf k >= 6 : Compose("la", 1) : EndIf
      Pump(1) : Clicks = 0 : text$ = AUI::ControlGetText(field) : before = AUI::TestCounter(0)
      If d : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
      Select k
        Case 0 : Type("x")
        Case 1 : Press(#VK_BACK)
        Case 2 : Press(#VK_DELETE, #False, #True)
        Case 3 : AUI::ControlSetText(field, "neu") : error = AUI::LastError()
        Case 4 : Compose("la", 1, "11")
        Case 5 : Press('Z', #False, #True)
        Case 6 : ImeResult$ = "lo" : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR)
        Case 7 : Tap(390)
      EndSelect
      If d : AUI::TestFailCom(0) : Else : AUI::TestFailAlloc(0) : EndIf
      Pump(1) : a = Clicks : Clicks = 0
      If AUI::ControlGetText(field) = text$
        If a : ok = #False : detail$ = ": Ereignis ohne Änderung bei " + Str(i) : EndIf
        If k = 3 And error <> 6 + d : ok = #False : detail$ = ": Fehlercode " + Str(error) : EndIf
        n + 1
      Else
        If k = 3 : If a Or error : ok = #False : detail$ = ": Fehlercode " + Str(error) + " trotz Erfolg" : EndIf
        ElseIf a <> 1 : ok = #False : detail$ = ": " + Str(a) + " Ereignisse bei " + Str(i) : EndIf
      EndIf
      If CaretBox() = "kein Cursor" : ok = #False : detail$ = ": Cursor weg" : EndIf
      Type("ok") : If FindString(AUI::ControlGetText(field), "ok") = 0 : ok = #False : detail$ = ": danach geht nichts mehr, bei " + Str(i) : EndIf
    Until i = 25
    Check(Bool(ok And (n Or k = 4)), StringField("Speichermangel,COM-Fehler", d + 1, ",") + ": " + StringField("Tippen,Rücktaste,Entfernen,ControlSetText,laufende Eingabe,Rückgängig,Ergebnis,Klick während der Eingabe", k + 1, ","), detail$ + " (" + Str(n) + ")")
  Next
Next
For d = 0 To 1
  Fill("eins zwei", 0, 4) : UpdateWindow_(window) : before = AUI::TestCounter(0) : ok = #True
  For i = 1 To 8 ; die Auswahl kann dabei fehlen, beim nächsten Mal ist sie wieder da
    If d : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
    InvalidateRect_(window, 0, 0) : UpdateWindow_(window) : AUI::TestFailCom(0) : AUI::TestFailAlloc(0)
    If AUI::TestCounter(0) <> before : ok = #False : EndIf
  Next
  InvalidateRect_(window, 0, 0) : Look() : Check(Bool(ok And CountPixels(104, 104, 396, 126, #Selected)), StringField("Speichermangel,COM-Fehler", d + 1, ",") + " beim Zeichnen der Auswahl")
Next

; Das Programm ersetzt Text, während eine Eingabe läuft
AUI::ControlSetText(field, "ab") : AUI::TextFieldSelect(field, 1, 0) : Compose("la", 1) : CheckQuad(AUI::TextFieldReplace(field, "!"), 1, "während einer Eingabe") : CheckField("ala!b", 4, 0, "sie wird vorher übernommen")

; --- Lebensdauer ---

AUI::ObjectFree(field) : Pump() : before = AUI::TestCounter(0) : ok = #True
For i = 1 To 500 * #ROUNDS
  field = AUI::TextFieldCreate(view, 100, 100, 300, 30, "Text " + Str(i)) : AUI::ControlFocus(field)
  Type("ab c") : Press(#VK_BACK) : Press('Z', #False, #True) : If i % 3 = 0 : Compose("la", 1) : EndIf
  If i % 10 = 0 : UpdateWindow_(window) : Pump() : EndIf
  If i % 5 = 0 : AUI::ControlShow(field, #False) : EndIf
  If AUI::ObjectFree(field) = 0 : ok = #False : EndIf
Next
Pump() : Clicks = 0
Check(ok, Str(500 * #ROUNDS) + " Felder angelegt, benutzt und freigegeben") : CheckQuad(AUI::TestCounter(0), before, "Zähler unverändert")
c = AUI::ViewCreate(WindowID(0), 0, 0, 100, 100) : AUI::ControlFocus(AUI::TextFieldCreate(c, 0, 0, 90, 30, "a")) : SendMessage_(AUI::ViewWindow(c), #WM_CHAR, 'x', 1) : AUI::ObjectFree(c) : SetFocus_(window)
CheckQuad(AUI::TestCounter(0), before, "View mit Feld, Fokus und Verlauf freigegeben")
field = AUI::TextFieldCreate(view, 100, 100, 300, 30, "ab") : AUI::ControlFocus(field) : Pump() : Clicks = 0 : Compose("la", 1) : AUI::ObjectFree(field)
CheckEvents(0, 0, 0, "ein Feld, das es nicht mehr gibt, meldet nichts") : CheckQuad(AUI::TestCounter(0), before, "während der Eingabe freigegeben")
OpenTestWindow(1, 200, 200) : c = AUI::ViewCreate(WindowID(1), 0, 0, 100, 100) : AUI::ControlFocus(AUI::TextFieldCreate(c, 0, 0, 90, 30, "a")) : CloseWindow(1) : Pump() : SetFocus_(window)
CheckQuad(AUI::TestCounter(0), before, "Fenster mit Feld und Fokus geschlossen")
field = AUI::TextFieldCreate(view, 100, 100, 300, 30, "Ende") : AUI::ControlFocus(field) : Type("x") : Compose("la", 1) : Look()
CheckQuad(AUI::Shutdown(), 0, "Shutdown mit Feld, Verlauf und laufender Eingabe: kein Leck")

CheckAllFunctions("Font,Animation,Drop,Drag,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,List,Combo,Menu,ScrollArea,TextFieldSet,Option,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Theme,Version,Event,View,Label,Checkbox,Switch,Slider,Progress,Control,Table,Editor")
TestEnd()
