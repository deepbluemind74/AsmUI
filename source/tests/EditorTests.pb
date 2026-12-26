; EditorTests.pb - prüft den Editor: Text, Cursor, Auswahl, Verlauf und Scrollen gegen ein Modell
;
; EditorModel.pbi rechnet bei zufälligen Eingaben mit. Danach muss der Editor Pixel für Pixel so aussehen wie einer, der
; denselben Text gerade erst bekommen hat.
; Für einen Dauerlauf mit anderen Zufallszahlen: pbcompiler /CONSTANT SEED=2

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Ime.pbi"
XIncludeFile "fixtures/DWriteReference.pbi"
XIncludeFile "EditorModel.pbi"

CompilerIf Defined(SEED, #PB_Constant) = #False
  #SEED = 1
CompilerEndIf
#Letters = "ABCDEEEFGHIJKLMNOPQRRRRSTTU" ; häufige Zeichen öfter
#Paste = 77 ; so viele zufällige Eingaben von 100 sind Bewegungen, dahinter kommen Wörter

Global Lines, *Before = AllocateMemory(#Wide * #High * 4 * 8)

; Vergleicht den Editor mit einem neuen, der denselben Text und dieselbe Auswahl hat
Procedure.s SameAsNew()
  Protected old = editor, first, last, i, k, detail$
  Measure() : first = At(Lower(MCaret, MAnchor)) : last = At(Upper(MCaret, MAnchor)) : MGroup = 0
  editor = AUI::EditorCreate(view, EX, EY, EW, EH, Real(M$)) : AUI::ControlSetFont(editor, FontHandle, FontSize) : SetFrame(Bool(Inset)) : If Wrap = 0 : AUI::EditorSetWrap(editor, #False) : EndIf
  For k = 0 To 2 ; am Anfang, am Ende und mit der Auswahl
    For i = 0 To 1
      Swap editor, old : AUI::ControlShow(old, #False) : AUI::ControlShow(editor, #True) : AUI::ControlFocus(editor)
      Press(#VK_HOME, #False, #True)
      If k = 1 : Press(#VK_END, #False, #True) : ElseIf k = 2 : AUI::TextFieldSelect(editor, first, last - first) : EndIf
      Look()
      If i = 0 : CopyMemory(*Image, *Before, #Wide * #High * 4)
      ElseIf CompareMemory(*Image, *Before, #Wide * #High * 4) = 0 : detail$ = ": Bild " + Str(k) + " sieht anders aus als bei neuem Text " + Show(Real(M$)) : EndIf
    Next
  Next
  AUI::ObjectFree(editor) : editor = old : AUI::ControlShow(editor, #True) : AUI::ControlFocus(editor)
  MMove(0, #False) : MMove(Len(M$), #False) : MMove(0, #False) : AUI::TextFieldSelect(editor, first, last - first) : Press(#VK_HOME, #False, #True)
  ProcedureReturn detail$
EndProcedure

; Zufällige Eingaben, Editor und Modell müssen nach jeder gleich sein
Procedure Randomly(count, limit, clipboard, name$, resize = #False, fonts = #False)
  Protected i, visible, topmost, k, n, position, shift, control, insert$, x, y, row, tail, detail$, last$, edited, lastX, lastY, now$
  For i = 1 To count
    k = Random(99) : If resize And Random(15) = 0 : k = 100 : EndIf : shift = Bool(Random(3) = 0) : control = Bool(Random(3) = 0) : last$ = Str(k) + "/" + Str(shift) + Str(control) : edited = MEvents : now$ = M$ + " " + Str(MCaret) + "," + Str(MAnchor) + "," + Str(MTail) + "," + Str(MGoal) + " oben " + Str(MTop) + "," + Str(MScroll) + ", " + Str(EW) + "x" + Str(EH) + ", Umbruch " + Str(Wrap)
    If k < 34 And (Len(M$) < limit Or k < 5) ; tippen
      insert$ = Mid(#Letters, Random(Len(#Letters) - 1, 1), 1) : n = Asc(insert$) - 'A'
      If n = 19
        Press(#VK_RETURN) : SendMessage_(window, #WM_CHAR, 13, 1)
      ElseIf Len(Token$(n)) > 2 Or n = 18 Or n = 10 ; erst mehrere Teile sind ein Zeichen, und Tab wechselt das Control
        ImeResult$ = Token$(n) : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR)
      Else
        Type(Token$(n))
      EndIf
      MInsert(insert$, #Typing)
    ElseIf k < 40
      Press(#VK_BACK, #False, control) : MErase(#True, control, #Backwards)
    ElseIf k < 43
      Press(#VK_DELETE, #False, control) : MErase(#False, control, #Deleting)
    ElseIf k < 50
      n = Random(1) : Press(#VK_RIGHT - n * 2, shift, control)
      If shift = #False And control = #False And MCaret <> MAnchor
        position = Lower(MCaret, MAnchor) : If n = 0 : position = MCaret + MAnchor - position : EndIf
      Else
        position = MStep(MCaret, n, control)
      EndIf
      MMove(position, shift)
    ElseIf k < 62
      n = Random(1) : Press(#VK_UP + n * 2, shift, control)
      If control : MParagraph(n, shift) : Else : MVertical(n * 2 - 1, shift) : EndIf
    ElseIf k < 66
      n = Random(1) : Press(#VK_PRIOR + n, shift) : MTurn(n * 2 - 1, shift)
    ElseIf k < 72
      n = Random(1) : control = Bool(control And Random(1)) : Press(#VK_HOME - n, shift, control)
      If control : MMove(n * Len(M$), shift) : Else : MEdge(n, shift) : EndIf
    ElseIf k < 73
      Press('A', #False, #True) : MAnchor = 0 : MCaret = Len(M$) : MGroup = 0 : MTail = 0 : MGoal = -1 ; und nichts scrollt
    ElseIf k < 79
      Press('Z', #False, #True) : MRevert(MUndo(), MRedo())
    ElseIf k < 82
      If Random(1) : Press('Y', #False, #True) : Else : Press('Z', #True, #True) : EndIf
      MRevert(MRedo(), MUndo())
    ElseIf k < 88 ; Klick auf eine Grenze zwischen zwei Zeichen, die gerade zu sehen ist
      Measure() : position = Random(Len(M$)) : row = RowOf(position) - MTop : x = EX + Inset + RoundEven(XOf(position)) - MScroll
      If row < 0 Or row >= Page() ; dann in eine, die zu sehen ist
        row = Random(Lower(Page(), Rows - MTop) - 1) : position = HitRow(row + MTop, 0, @tail) : x = EX + Inset - MScroll
      EndIf
      If x >= EX + Inset And x <= EX + Inset + Room()
        y = Lower(EY + EH - 1 - IsWide() * 14, EY + Above + row * RowHeight + Random(RowHeight - 1)) : tail = 0
        If Random(4) = 0 : x = EX + EW - #Right - 1 : EndIf ; rechts neben dem Text
        position = HitRow(row + MTop, x - EX - Inset + MScroll, @tail)
        If Abs(x - lastX) > 4 Or Abs(y - lastY) > 4 : Tap(x, y, shift) : MMove(position, shift, tail) : lastX = x : lastY = y : EndIf ; sonst ein Doppelklick
      EndIf
    ElseIf k < 90
      n = 120 * (Random(4) - 2) : Wheel(n, EX + 5, EY + 5) : If n And Lines > 0 : MTop = Upper(0, Lower(MTop - n / 120 * Lines, Rows - Page())) : EndIf
    ElseIf k < 91
      position = Random(Len(M$)) : n = Random(Len(M$) - position) : Measure()
      AUI::TextFieldSelect(editor, At(position), At(position + n) - At(position))
      MAnchor = position : MCaret = position + n : MGroup = 0 : MTail = 0 : MGoal = -1 : MReveal()
    ElseIf k = 100 ; andere Größe, manchmal auch anderer Umbruch
      visible = InView() : topmost = Bool(MTop = 0) : x = Room()
      EW = Random(320, 30) : If Random(1) : EH = Random(200, 20) : EndIf
      AUI::ControlResize(editor, EX, EY, EW, EH) : If Room() <> x And Wrap : MTail = 0 : MGoal = -1 : EndIf
      detail$ = Compare(2) : If detail$ = "" And visible And InView() = 0 : detail$ = ": Cursor nicht mehr im Bild" : EndIf
      If detail$ = "" And topmost And visible = 0 And MTop : detail$ = ": oben blieb nicht oben" : EndIf
      If detail$ = "" And Random(1)
        visible = InView() : Wrap ! 1 : MTail = 0 : MGoal = -1 : MScroll = 0 : AUI::EditorSetWrap(editor, Wrap)
        detail$ = Compare(2) : If detail$ = "" And visible And InView() = 0 : detail$ = ": Cursor nach anderem Umbruch nicht mehr im Bild" : EndIf
      EndIf
      If detail$ = "" And fonts And Random(1)
        visible = InView() : n = Random(5) : detail$ = ChooseFont(n) : MTail = 0 : MGoal = -1 : now$ + ", Schrift " + Str(n)
        If detail$ = "" : detail$ = Compare(2) : EndIf
        If detail$ = "" And visible And InView() = 0 : detail$ = ": Cursor nach anderer Schrift nicht mehr im Bild" : EndIf
      EndIf
      If detail$ = "" And fonts And Random(2) = 0
        visible = InView() : topmost = Bool(MTop = 0) : MTail = 0 : MGoal = -1 : SetFrame(Bool(Inset = 0)) : now$ + ", Rahmen " + Str(Bool(Inset)) : detail$ = Compare(2)
        If detail$ = "" And visible And InView() = 0 : detail$ = ": Cursor nach anderem Rahmen nicht mehr im Bild" : EndIf
        If detail$ = "" And topmost And visible = 0 And MTop : detail$ = ": oben blieb nach anderem Rahmen nicht oben" : EndIf
      EndIf
      now$ + ", jetzt " + Str(EW) + "x" + Str(EH) + ", Umbruch " + Str(Wrap)
    ElseIf clipboard = 0 Or k < 95 ; ein paar Zeichen auf einmal
      If Len(M$) < limit * 2
        n = Random(12, 1) : insert$ = "" : While n : insert$ + Mid(#Letters, Random(Len(#Letters) - 1, 1), 1) : n - 1 : Wend
        ImeResult$ = Real(insert$) : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR) : MInsert(insert$, #Typing)
      EndIf
    Else
      Select Random(2)
        Case 0
          Press('C', #False, #True) : If MCaret <> MAnchor : MClip$ = Mid(M$, Lower(MCaret, MAnchor) + 1, Abs(MCaret - MAnchor)) : EndIf
        Case 1
          Press('X', #False, #True) : If MCaret <> MAnchor : MClip$ = Mid(M$, Lower(MCaret, MAnchor) + 1, Abs(MCaret - MAnchor)) : MErase(#False, #False, 0) : EndIf
        Case 2
          If Len(M$) < limit * 2 : Press('V', #False, #True) : If MClip$ : MInsert(MClip$, 0) : EndIf : EndIf
      EndSelect
    EndIf
    If k < 100 : detail$ = Compare(Bool(MEvents <> edited)) : EndIf
    If detail$ = "" And i % 200 = 0 : UpdateWindow_(window) : Pump(1) : detail$ = SameAsNew() : EndIf
    If detail$ = "" And i % 200 = 0 : detail$ = Compare() : EndIf
    If detail$ : detail$ + ", Schritt " + Str(i) + ", Eingabe " + last$ + " bei " + now$ : Break : EndIf
  Next
  Hold(#False, #False) : Pump()
  If detail$ = "" And Clicks <> MEvents : detail$ = ": " + Str(Clicks) + " Ereignisse statt " + Str(MEvents) : EndIf
  Check(Bool(detail$ = ""), name$, detail$) : Clicks = 0
EndProcedure

; --- Lange Texte ---

Structure Stand
  text$
  first.l
  count.l
EndStructure

Procedure.s Words(length, breaks) ; Text mit genau dieser Länge, selten mit Umbrüchen
  Protected text$ = Space(length), i = 1, n
  While i <= length
    n = Random(14, 1)
    Select Random(40)
      Case 0 : PokeS(@text$ + i * 2 - 2, Left(Token$(9), length - i + 1), -1, #PB_String_NoZero) : i + 8
      Case 1 To breaks : PokeU(@text$ + i * 2 - 2, 10) : i + 1
      Case 39 : n * 40 ; ein sehr langes Wort
    EndSelect
    While n And i <= length : PokeU(@text$ + i * 2 - 2, Asc(Mid("aeinrstüWm.,", Random(12, 1), 1))) : i + 1 : n - 1 : Wend
    i + 1
  Wend
  ProcedureReturn text$
EndProcedure

; Blendet die Leisten aus dem Bild aus, bei langen Texten steckt in ihnen eine Schätzung
Procedure HideBars()
  Protected x, y
  For y = EY To EY + EH - 1 : For x = EX + EW - 15 To EX + EW - 1 : PokeL(*Image + (y * #Wide + x) * 4, 0) : Next : Next
  If Wrap = 0 : FillMemory(*Image + (EY + EH - 15) * #Wide * 4, 15 * #Wide * 4) : EndIf
EndProcedure

; Zufällige Änderungen an einem langen Text. Danach muss alles wie bei einem neuen Editor sein: Aufteilung, Bild und wohin
; die Tasten führen
Procedure Longer(count, size, breaks, name$)
  Protected i, k, n, first, length, insert$, text$ = Words(size, breaks), detail$, old, fresh, position, Dim path$(1), NewList undo.Stand(), NewList redo.Stand()
  AUI::ControlSetText(editor, text$)
  For i = 1 To count
    k = Random(9)
    If k < 6
      AUI::TextFieldSelect(editor, Random(Len(text$)), Random(2) * Random(20)) : If k = 5 : AUI::TextFieldSelect(editor, Random(Len(text$)), Random(9000)) : EndIf
      first = AUI::TextFieldSelectionStart(editor) : length = AUI::TextFieldSelectionLength(editor)
      Select k
        Case 0, 1 : insert$ = Words(Random(12, 1), breaks)
        Case 2 : insert$ = Chr(10)
        Case 3 : insert$ = "" : If length = 0 : Continue : EndIf
        Case 4 : insert$ = Words(Random(9000, 1), breaks)
        Case 5 : insert$ = Words(Random(5, 1), 0)
      EndSelect
      LastElement(undo()) : AddElement(undo()) : undo()\text$ = text$ : undo()\first = first : undo()\count = length : ClearList(redo())
      If insert$ : ImeResult$ = insert$ : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR) : Else : Press(#VK_DELETE) : EndIf
      text$ = Left(text$, first) + insert$ + Mid(text$, first + length + 1)
      AUI::TextFieldSelect(editor, 0, 0)
    ElseIf k < 8
      If LastElement(undo())
        Press('Z', #False, #True) : LastElement(redo()) : AddElement(redo()) : redo()\text$ = text$
        text$ = undo()\text$ : first = undo()\first : length = undo()\count : DeleteElement(undo())
        If AUI::TextFieldSelectionStart(editor) <> first Or AUI::TextFieldSelectionLength(editor) <> length : detail$ = ": Auswahl nach Rückgängig" : EndIf
      EndIf
    ElseIf k < 9
      If LastElement(redo())
        first = AUI::TextFieldSelectionStart(editor) : length = AUI::TextFieldSelectionLength(editor)
        Press('Y', #False, #True) : LastElement(undo()) : AddElement(undo()) : undo()\text$ = text$ : undo()\first = first : undo()\count = length : text$ = redo()\text$ : DeleteElement(redo())
        AUI::TextFieldSelect(editor, 0, 0) ; der nächste Schritt soll wissen, wo der Cursor stand
      EndIf
    Else ; Anhängen ändert den Verlauf nicht
      insert$ = Words(Random(30), breaks) : If AUI::EditorAppend(editor, insert$) = 0 : detail$ = ": Anhängen" : EndIf
      text$ + insert$ : ForEach undo() : undo()\text$ + insert$ : Next : ForEach redo() : redo()\text$ + insert$ : Next
    EndIf
    If detail$ = "" And AUI::ControlGetText(editor) <> text$ : detail$ = Differ(AUI::ControlGetText(editor), text$) : EndIf
    If detail$ = "" And AUI::TestEditor(editor, 9) = 0 : detail$ = ": Abschnitte liegen anders als bei neuem Text" : EndIf
    If detail$ = "" And i % 20 = 0
      old = editor : fresh = AUI::EditorCreate(view, EX, EY, EW, EH, text$) : AUI::EditorSetWrap(fresh, Wrap) : position = Random(Len(text$))
      For n = 0 To 1
        editor = old : If n : editor = fresh : EndIf
        AUI::ControlShow(old, n ! 1) : AUI::ControlShow(fresh, n) : AUI::ControlFocus(editor) : path$(n) = ""
        For k = 0 To 7
          Select k
            Case 0 : Press(#VK_HOME, #False, #True)
            Case 1 : AUI::TextFieldSelect(editor, position, 0)
            Case 2 : Press(#VK_DOWN)
            Case 3 : Press(#VK_NEXT)
            Case 4 : Press(#VK_END)
            Case 5 : Press(#VK_PRIOR, #True)
            Case 6 : Press(#VK_UP, #False, #True)
            Case 7 : Press(#VK_END, #False, #True)
          EndSelect
          path$(n) + " " + Str(AUI::TextFieldSelectionStart(editor)) + "+" + Str(AUI::TextFieldSelectionLength(editor))
          If k = 0 Or k = 5 Or k = 7
            Look() : HideBars()
            If n = 0 : CopyMemory(*Image, *Before + k * #Wide * #High * 4, #Wide * #High * 4)
            ElseIf CompareMemory(*Image, *Before + k * #Wide * #High * 4, #Wide * #High * 4) = 0 : detail$ = ": Bild " + Str(k) + " sieht anders aus als bei neuem Text" : EndIf
          EndIf
        Next
      Next
      If path$(0) <> path$(1) : detail$ = ": Tasten führen nach" + path$(0) + " statt" + path$(1) : EndIf
      editor = old : AUI::ObjectFree(fresh) : AUI::ControlShow(editor, #True) : AUI::ControlFocus(editor) : AUI::TextFieldSelect(editor, 0, 0)
    EndIf
    If detail$ : detail$ + ", Schritt " + Str(i) + " mit " + Str(Len(text$)) + " Zeichen" : Break : EndIf
  Next
  Pump() : Clicks = 0
  Check(Bool(detail$ = ""), name$, detail$)
EndProcedure

; Text aus der Zwischenablage, GetClipboardText() von PureBasic würde #CRLF$ unverändert lassen
Procedure CheckClipboard(text$, name$)
  Check(Bool(GetClipboardText() = text$), name$, ": " + Show(GetClipboardText()) + "statt " + Show(text$))
EndProcedure

Procedure CheckContent(text$, first, count, name$)
  Protected is$ = AUI::ControlGetText(editor), a = AUI::TextFieldSelectionStart(editor), b = AUI::TextFieldSelectionLength(editor)
  Check(Bool(is$ = text$ And a = first And b = count), name$, ": " + Show(is$) + Str(a) + "+" + Str(b) + " statt " + Show(text$) + Str(first) + "+" + Str(count))
EndProcedure

Import "user32.lib"
  CreateWindowStationW.i(name.i, flags.l, access.l, security.i)
EndImport

Define i, b, mutex, oldStation, station, text$, before, ok

AddTokens() : RefStart()
SystemParametersInfo_(#SPI_GETWHEELSCROLLLINES, 0, @Lines, 0)
OpenTestWindow(0, #W, #H)
AUI::Init()
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
b = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(b), Green(b), Red(b))
MockIme()
Place(100, 100, 300, 150, #True) : Baseline = 13
CheckQuad(RowHeight, 16, "eine Reihe ist so hoch wie der Cursor im Textfeld")
RandomSeed(20261225 + #SEED) : i = 1500
Randomly(i, 80, #False, Str(i) + " zufällige Eingaben mit Umbruch gleich Modell") : AUI::ObjectFree(editor)
Place(100, 100, 300, 150, #False) : Randomly(i, 80, #False, Str(i) + " ohne Umbruch") : AUI::ObjectFree(editor)
Place(90, 80, 121, 71, #True) : Randomly(i, 120, #False, Str(i) + " mit drei schmalen Reihen") : AUI::ObjectFree(editor)
Place(90, 80, 121, 71, #False) : Randomly(i, 120, #False, Str(i) + " mit zwei schmalen Reihen ohne Umbruch") : AUI::ObjectFree(editor)
Place(90, 80, 40, 20, #True) : Randomly(i, 40, #False, Str(i) + " in einem winzigen Editor") : AUI::ObjectFree(editor)
Place(50, 40, 500, 320, #True) : Randomly(i, 600, #False, Str(i) + " mit langem Text") : AUI::ObjectFree(editor)
Place(100, 100, 300, 150, #True) : Randomly(i, 120, #False, Str(i) + " mit wechselnder Größe und wechselndem Umbruch", #True) : AUI::ObjectFree(editor)
Place(100, 100, 300, 150, #True) : Randomly(i, 120, #False, Str(i) + " dazu mit wechselnder Schrift und wechselndem Rahmen", #True, #True) : AUI::ObjectFree(editor) : Inset = 8 : Above = 6 : Foot = 11 : If FontHandle : AUI::ObjectFree(FontHandle) : EndIf
FontHandle = 0 : FontName$ = "Segoe UI" : FontSize = 12 : FontWeight = 400 : FontItalic = 0 : FontSpace = 0 : FontFigures = 0 : Baseline = 13 : SetWrap = -1
Place(50, 40, 500, 320, #True) : Longer(200, 7000, 0, "200 Änderungen an einem einzigen langen Absatz") : Longer(200, 30000, 1, "200 Änderungen an langen Absätzen") : AUI::ObjectFree(editor)
Place(50, 40, 300, 320, #False) : Longer(200, 7000, 0, "200 Änderungen an einem langen Absatz ohne Umbruch") : Longer(200, 60000, 6, "200 Änderungen an 60000 Zeichen ohne Umbruch") : AUI::ObjectFree(editor)

; --- Zwischenablage ---

; Alle Testläufe eines Benutzers bekommen dieselbe eigene Zwischenablage, deshalb nacheinander, siehe FieldTests.pb
mutex = CreateMutex_(0, 0, "AsmUI-Test-Clipboard") : oldStation = GetProcessWindowStation_()
If WaitForSingleObject_(mutex, 15000) <> #WAIT_TIMEOUT : station = CreateWindowStationW(0, 0, $2000000, 0) : EndIf
If station And SetProcessWindowStation_(station)
  Place(100, 100, 300, 150, #True) : text$ = "Grüße" + #LF$ + #LF$ + Token$(8) + #TAB$ + "Ende" + #LF$
  AUI::ControlSetText(editor, text$) : AUI::TextFieldSelect(editor, 2, -1) : Press('C', #False, #True) : CheckContent(text$, 2, 14 - 1, "Kopieren ändert nichts")
  CheckClipboard(ReplaceString(Mid(text$, 3), #LF$, #CRLF$), "in der Zwischenablage steht jeder Umbruch als #CRLF$")
  AUI::ControlSetText(editor, "x") : Press(#VK_END) : Press('V', #False, #True) : CheckContent("x" + Mid(text$, 3), 14, 0, "Einfügen macht wieder ein Zeichen daraus") : CheckEvents(1, AUI::#Event_Change, editor, "ein Ereignis")
  Press('Z', #False, #True) : CheckContent("x", 1, 0, "Einfügen ist ein Schritt") : Pump() : Clicks = 0
  SetClipboardText("eins" + #CR$ + "zwei" + Chr($2028) + "drei" + Chr(7)) : AUI::ControlSetText(editor, "") : Press('V', #False, #True) : CheckContent("eins" + #LF$ + "zwei" + #LF$ + "drei", 14, 0, "fremde Umbrüche")
  AUI::ControlSetText(editor, "abc" + #LF$ + "def") : AUI::TextFieldSelect(editor, 1, 4) : Press('X', #False, #True) : CheckContent("aef", 1, 0, "Ausschneiden über einen Umbruch") : CheckClipboard("bc" + #CRLF$ + "d", "Ausschneiden") : Pump() : Clicks = 0
  SetClipboardText("neu") : ok = #True : i = 0
  Repeat ; Speichermangel an jeder Stelle: Ausgeschnitten wird nichts, was nicht kopiert ist
    i + 1 : AUI::ControlSetText(editor, "a" + #LF$ + "bc") : AUI::TextFieldSelect(editor, 0, 3) : before = AUI::TestCounter(0) : AUI::TestFailAlloc(i) : Press('X', #False, #True) : AUI::TestFailAlloc(0)
    If AUI::ControlGetText(editor) = "a" + #LF$ + "bc" : If AUI::TestCounter(0) <> before : ok = #False : EndIf : ElseIf GetClipboardText() <> "a" + #CRLF$ + "b" : ok = #False : EndIf
  Until AUI::ControlGetText(editor) <> "a" + #LF$ + "bc" Or i > 20
  Check(Bool(ok And i > 2 And AUI::ControlGetText(editor) = "c"), "Speichermangel beim Ausschneiden", " (" + Str(i) + ")")
  AUI::ObjectFree(editor) : Place(100, 100, 300, 150, #True) : ClearClipboard() : MClip$ = "" : Randomly(1000, 80, #True, "1000 zufällige Eingaben mit Zwischenablage gleich Modell")
  SetProcessWindowStation_(oldStation) : CloseWindowStation_(station)
Else
  Check(#False, "eigene Zwischenablage für den Test")
EndIf
ReleaseMutex_(mutex) : CloseHandle_(mutex)
CheckQuad(AUI::Shutdown(), 0, "kein Leck")
CheckAllFunctions("Font,Animation,Drop,Drag,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,List,Combo,Menu,ScrollArea,TextFieldSet,Option,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Theme,Version,Event,View,Label,Checkbox,Switch,Slider,Progress,Button,TextFieldCreate,LastError,Control,Table,TextFieldReplace")
TestEnd()
