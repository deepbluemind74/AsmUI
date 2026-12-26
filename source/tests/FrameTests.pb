; FrameTests.pb - prüft Textfeld und Editor ohne Rahmen: TextFieldSetFrame
;
; Ein Feld ohne Rahmen muss sich genauso verhalten wie eines mit, das um dessen Abstände versetzt ist. Darum bekommen beide
; dieselben zufälligen Eingaben, danach müssen Text, Auswahl, Cursor, Scrollstand und jedes Pixel gleich sein. Ohne Fokus muss
; es aussehen wie ein Label an derselben Stelle. EditorTests.pb, FieldTests.pb und die Tests für Screenreader und
; Drag-and-drop rechnen den Rahmen in ihren eigenen Prüfungen mit.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Ime.pbi"

CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261226
CompilerEndIf
UseCRC32Fingerprint()

Global ThreadResult, KeysDown = -1, Pattern, Zoom = 100, Dim Twin(1), Dim TX(1), Dim TY(1), TW, TH, *Kept = AllocateMemory(#Wide * #High * 4)

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": '" + is$ + "' statt '" + expected$ + "'")
EndProcedure

Procedure ForeignThread(handle)
  ThreadResult = AUI::TextFieldSetFrame(handle, 0) + Bool(AUI::LastError() <> AUI::#ErrorCode_WrongThread)
EndProcedure

; Der Untergrund: weiß wie die Fläche eines Felds oder gemustert
Procedure.l Draw(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected i
  If Event <> AUI::#Custom_Paint : ProcedureReturn 0 : EndIf
  AUI::PaintBox(0, 0, X, Y, $FFFFFF, 0, 0)
  If Pattern : For i = 0 To 60 : AUI::PaintLine(i * 20, 0, i * 20 - 200, Y, $F39621 + i * 700, 3) : Next : EndIf
EndProcedure

Procedure Scaled(value) : ProcedureReturn value * Zoom / 100 : EndProcedure

Procedure Hold(shift, control)
  Protected Dim state.a(255), keys = shift | control << 1
  If keys = KeysDown : ProcedureReturn : EndIf
  KeysDown = keys : state(#VK_SHIFT) = shift * $80 : state(#VK_CONTROL) = control * $80 : SetKeyboardState_(@state(0))
EndProcedure

Procedure Press(key, shift = #False, control = #False)
  Hold(shift, control) : SendMessage_(window, #WM_KEYDOWN, key, 1)
EndProcedure

Procedure Type(text$)
  Protected i
  Hold(#False, #False) : For i = 1 To Len(text$) : SendMessage_(window, #WM_CHAR, Asc(Mid(text$, i, 1)), 1) : Next
EndProcedure

; Bild ohne Maus und ohne den blinkenden Cursor
Procedure Look()
  SendMessage_(window, #WM_MOUSELEAVE, 0, 0) : Pump(1) : HideCaret_(window) : Capture(window, #Wide, #High) : ShowCaret_(window)
EndProcedure

Procedure Keep() : Look() : CopyMemory(*Image, *Kept, #Wide * #High * 4) : EndProcedure

Procedure.s Differs() ; leer, wenn das Bild noch dasselbe ist
  Protected i
  Look() : If CompareMemory(*Image, *Kept, #Wide * #High * 4) : ProcedureReturn "" : EndIf
  While PeekL(*Image + i * 4) = PeekL(*Kept + i * 4) : i + 1 : Wend
  ProcedureReturn ": Pixel " + Str(i % #Wide) + "," + Str(i / #Wide)
EndProcedure

; Alles, was gleich sein muss, Stellen ab der Ecke des Texts
Procedure.s Snap(which, picture, lines)
  Protected point.POINT, result$, y, *row, *copy, field = Twin(which)
  GetCaretPos_(@point) : If point\y < -1000 : result$ = "weg" : Else : result$ = Str(point\x - TX(which)) + "," + Str(point\y - TY(which)) : EndIf
  result$ = "Cursor " + result$ + ", Auswahl " + Str(AUI::TextFieldSelectionStart(field)) + "+" + Str(AUI::TextFieldSelectionLength(field)) + ", IME " + Str(ImeX - TX(which)) + "," + Str(ImeY - TY(which))
  If lines : result$ + ", oben " + Str(AUI::TestEditor(field, 0)) + ", verschoben " + Str(AUI::TestEditor(field, 3)) + ", Reihen " + Str(AUI::TestEditor(field, 1)) + "/" + Str(AUI::TestEditor(field, 2)) : EndIf
  If picture
    Look() : *copy = AllocateMemory(TW * TH * 4) : *row = *copy
    For y = 0 To TH - 1 : CopyMemory(*Image + ((TY(which) + y) * #Wide + TX(which)) * 4, *row, TW * 4) : *row + TW * 4 : Next
    result$ + ", Bild " + Fingerprint(*copy, TW * TH * 4, #PB_Cipher_CRC32) : FreeMemory(*copy)
  EndIf
  ProcedureReturn result$ + ", Text " + AUI::ControlGetText(field)
EndProcedure

; Trifft ein Klick beide Felder, das ohne Rahmen hat ja keinen Rand
Procedure Inside(x, y, lines)
  ProcedureReturn Bool(x >= 0 And y >= 0 And x < TW And y < TH)
EndProcedure

; Dieselben zufälligen Eingaben für ein Feld mit und eines ohne Rahmen
Procedure Twins(count, lines, wrap, name$)
  Protected i, k, n, x, y, goal, which, shift, control, picture, detail$, insert$, message, point.POINT, Dim seen$(1)
  Twin(0) = 0 : TX(0) = Scaled(28) : TX(1) = Scaled(28)
  If lines
    Twin(0) = AUI::EditorCreate(view, 20, 10, 200, 80, "") : Twin(1) = AUI::EditorCreate(view, 28, 100, 192, 68, "") : AUI::EditorSetWrap(Twin(0), wrap) : AUI::EditorSetWrap(Twin(1), wrap)
    TY(0) = Scaled(16) : TY(1) = Scaled(100) : TW = Scaled(176) : TH = Scaled(54)
  Else
    Twin(0) = AUI::TextFieldCreate(view, 20, 10, 200, 30, "") : Twin(1) = AUI::TextFieldCreate(view, 28, 100, 186, 30, "")
    TY(0) = Scaled(10) + Scaled(2) : TY(1) = Scaled(100) + Scaled(2) : TW = Scaled(186) : TH = Scaled(26)
  EndIf
  CheckQuad(AUI::TextFieldSetFrame(Twin(1), 0), 1, name$ + ", TextFieldSetFrame")
  For i = 1 To count
    k = Random(99) : shift = Bool(Random(3) = 0) : control = Bool(Random(3) = 0) : n = Random(5) : x = Random(TW + 20) - 10 : y = Random(TH + 10) - 5 : picture = Bool(Random(7) = 0) : ImeX = 0 : ImeY = 0
    insert$ = StringField("a,Wort,ß ,i.,W,über", n + 1, ",") : If k > 96 : insert$ = StringField("😀,e" + Chr($301) + ",漢字,العربية,ein längeres Stück Text ,👨‍👩‍👧", n + 1, ",") : EndIf
    For which = 0 To 1
      window = AUI::ViewWindow(view) : AUI::ControlFocus(Twin(which)) : ImeX = TX(which) : ImeY = TY(which)
      Select k
        Case 0 To 34 : If Len(AUI::ControlGetText(Twin(which))) < 150 : Type(insert$) : EndIf
        Case 35 To 41 : If lines : Press(#VK_RETURN) : EndIf
        Case 42 To 46 : Press(#VK_BACK, #False, control)
        Case 47 To 49 : Press(#VK_DELETE, #False, control)
        Case 50 To 58 : Press(#VK_LEFT + 2 * (n & 1), shift, control)
        Case 59 To 65 : Press(#VK_UP + 2 * (n & 1), shift, control)
        Case 66 To 70 : Press(#VK_END + (n & 1), shift, control)
        Case 71 To 73 : Press(#VK_PRIOR + (n & 1), shift)
        Case 74 To 82 ; klicken, manchmal ziehen, auch neben den Text
          Hold(shift, #False) : If Inside(x, y, lines) = 0 : Continue : EndIf
          Mouse(view, #WM_LBUTTONDOWN, TX(which) + x, TY(which) + y) : If n > 2 : goal = y + (n - 4) * 15 : If goal < 0 : goal = 0 : ElseIf goal >= TH : goal = TH - 1 : EndIf ; über dem Text liegt mit Rahmen noch dessen Rand
            Mouse(view, #WM_MOUSEMOVE, TX(which) + x + (n - 4) * 40, TY(which) + goal) : EndIf : Mouse(view, #WM_LBUTTONUP, TX(which) + x, TY(which) + y)
        Case 83 To 85 : Press('Z', #False, #True)
        Case 86 : Press('Y', #False, #True)
        Case 87 : Press('A', #False, #True)
        Case 88 To 90 : point\x = TX(which) + 5 : point\y = TY(which) + 5 : ClientToScreen_(window, @point) : SendMessage_(window, #WM_MOUSEWHEEL, ((n - 2) * 120 & $FFFF) << 16, (point\x & $FFFF) | (point\y & $FFFF) << 16)
        Case 91 To 96 : Compose(insert$ + "xyz", 1, "0123") : picture = #True ; eine laufende Eingabe
        Default : ImeResult$ = insert$ : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR)
      EndSelect
      seen$(which) = Snap(which, picture, lines)
      If k >= 91 And k <= 96 : If n & 1 : Compose("", 0) : Else : ImeResult$ = insert$ : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_RESULTSTR) : EndIf : EndIf
    Next
    If seen$(0) <> seen$(1) : detail$ = ", Schritt " + Str(i) + ", Eingabe " + Str(k) + "/" + Str(n) + Str(shift) + Str(control) + ": mit " + seen$(0) + " / ohne " + seen$(1) : Break : EndIf
  Next
  Hold(#False, #False) : Pump() : Check(Bool(detail$ = ""), name$, detail$) : CheckQuad(Clicks & 1, 0, name$ + ", gleich viele Ereignisse") : Clicks = 0 : AUI::ObjectFree(Twin(0)) : AUI::ObjectFree(Twin(1))
EndProcedure

Define i, k, n, a, b, c, area, field, editor, text$, detail$, before, ok, font, mask, point.POINT, box.RECT, number, error

CheckQuad(AUI::TextFieldSetFrame(1, 0), 0, "ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init")
AUI::Init() : OpenTestWindow(0, #W, #H) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view) : MockIme() : RandomSeed(#SEED)
a = AUI::CustomCreate(view, 0, 0, #Wide, #High, "", AUI::#Role_Image, @Draw(), 0)

; --- Falsche Aufrufe ---

field = AUI::TextFieldCreate(view, 20, 10, 200, 30, "Text") : editor = AUI::EditorCreate(view, 20, 50, 200, 80, "Text")
CheckQuad(AUI::TextFieldSetFrame(4711, 0), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle")
For i = 0 To 4
  Select i
    Case 0 : b = AUI::NumberFieldCreate(view, 300, 10, 80, 30, 0, 9)
    Case 1 : b = AUI::ButtonCreate(view, 300, 10, 80, 30, "x")
    Case 2 : b = AUI::LabelCreate(view, 300, 10, 80, 30, "x", 0)
    Case 3 : b = AUI::ListCreate(view, 300, 10, 80, 30)
    Case 4 : b = AUI::CustomCreate(view, 300, 10, 80, 30, "", 0, @Draw(), 0)
  EndSelect
  Keep() : CheckQuad(AUI::TextFieldSetFrame(b, 0), 0, "falsche Art " + Str(i)) : CheckError(AUI::#ErrorCode_WrongType, "falsche Art " + Str(i)) : CheckText(Differs(), "", "falsche Art " + Str(i) + " bleibt, wie sie ist") : AUI::ObjectFree(b)
Next
WaitThread(CreateThread(@ForeignThread(), field)) : CheckQuad(ThreadResult, 0, "aus einem fremden Thread")

; --- Ein- und ausschalten ---

For i = 0 To 1
  b = field : text$ = "Textfeld" : If i : b = editor : text$ = "Editor" : EndIf
  AUI::ControlFocus(b) : Type("neu ") : AUI::TextFieldSelect(b, 1, 3) : Pump() : Clicks = 0 : Keep()
  CheckQuad(AUI::TextFieldSetFrame(b, 5), 1, text$ + ", schon mit Rahmen") : CheckError(0, text$ + ", schon mit Rahmen") : CheckQuad(GetUpdateRect_(window, @box, 0), 0, text$ + ", dann zeichnet nichts neu")
  CheckQuad(AUI::TextFieldSetFrame(b, 0), 1, text$ + ", ohne Rahmen") : CheckError(0, text$ + ", ohne Rahmen") : Check(Bool(GetUpdateRect_(window, @box, 0)), text$ + ", das zeichnet neu") : Check(Bool(Differs()), text$ + ", anderes Bild")
  CheckText(Str(AUI::TextFieldSelectionStart(b)) + "+" + Str(AUI::TextFieldSelectionLength(b)) + AUI::ControlGetText(b), "1+3neu Text", text$ + ", Text und Auswahl bleiben") : CheckEvents(0, 0, 0, text$ + ", kein Ereignis")
  CheckQuad(AUI::TextFieldSetFrame(b, 0), 1, text$ + ", noch einmal") : CheckQuad(GetUpdateRect_(window, @box, 0), 0, text$ + ", auch dann zeichnet nichts neu")
  AUI::TextFieldSelect(b, 0, 0) : GetCaretPos_(@point) : CheckQuad(point\x, 20, text$ + ", der Cursor steht an der linken Kante") : If i : CheckQuad(point\y, 50, "Editor, und an der oberen") : EndIf
  Mouse(view, #WM_MOUSEMOVE, 20, 60 * i + 11) : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_IBEAM)), text$ + ", Mauszeiger ab der ersten Spalte") : Mouse(view, #WM_MOUSEMOVE, 19, 60 * i + 11) : Check(Bool(GetCursor_() = LoadCursor_(0, #IDC_ARROW)), text$ + ", davor nicht")
  AUI::TextFieldSelect(b, 1, 3) : AUI::TextFieldSetFrame(b, 1) : CheckText(Differs(), "", text$ + ", wieder dasselbe Bild wie vorher") : Press('Z', #False, #True) : CheckText(AUI::ControlGetText(b), "Text", text$ + ", der Verlauf bleibt")
  ImeOn = 0 : AUI::TextFieldSetFrame(b, 0) : SetFocus_(0) : AUI::ControlFocus(b) : SetFocus_(window) : CheckQuad(ImeOn, 1, text$ + ", die Eingabemethode bleibt erlaubt")
  AUI::TextFieldSetReadOnly(b, 1) : CheckQuad(ImeOn, 0, text$ + ", schreibgeschützt nicht") : Keep() : AUI::TextFieldSetReadOnly(b, 0) : CheckQuad(ImeOn, 1, text$ + ", wieder erlaubt") : CheckText(Differs(), "", text$ + ", schreibgeschützt ohne graue Fläche")
Next
AUI::ObjectFree(field) : AUI::ObjectFree(editor) : Pump() : Clicks = 0

; --- Kein Pixel zu viel ---

Pattern = 1 : AUI::CustomRedraw(a) : Keep()
For i = 0 To 1
  If i : b = AUI::EditorCreate(view, 20, 20, 300, 100, "") : Else : b = AUI::TextFieldCreate(view, 20, 20, 300, 30, "") : EndIf
  text$ = StringField("Textfeld,Editor", i + 1, ",") : AUI::TextFieldSetFrame(b, 0) : CheckText(Differs(), "", text$ + ", leer: nichts zu sehen") : AUI::ControlFocus(b) : CheckText(Differs(), "", text$ + ", leer mit Fokus: nur der Cursor")
  AUI::ControlSetText(b, "    ") : CheckText(Differs(), "", text$ + ", Leerzeichen") : AUI::TextFieldSelect(b, 0, 2) : Look() : ok = #True : GetCaretPos_(@point) : k = point\x : AUI::TextFieldSelect(b, 0, 0) : GetCaretPos_(@point)
  box\left = point\x : box\right = k : box\top = point\y : box\bottom = point\y + 16 : number = 0
  For n = 0 To #Wide * #High - 1
    error = Bool(n % #Wide >= box\left And n % #Wide < box\right And n / #Wide >= box\top And n / #Wide < box\bottom)
    If error : number + 1 : If PeekL(*Image + n * 4) & $FFFFFF <> #Accent : ok = #False : EndIf : ElseIf PeekL(*Image + n * 4) <> PeekL(*Kept + n * 4) : ok = #False : EndIf
  Next
  Check(Bool(ok And number > 50), text$ + ", Auswahl: genau ihr Rechteck", Edges(@box)) : AUI::ObjectFree(b)
Next

; Ohne Fokus wie ein Label an derselben Stelle, in jeder Schrift, Größe und Skalierung
detail$ = "" : field = AUI::TextFieldCreate(view, 0, 0, 10, 10, "") : AUI::TextFieldSetFrame(field, 0)
For i = 1 To 300
  k = Random(7) : AUI::ViewSetZoom(view, Val(StringField("100,125,150,175,200,83,61,300", k + 1, ","))) : n = Random(60, 10) : text$ = StringField("Größe,Äy|g_,fj漢字,😀 ab,1234567", Random(4) + 1, ",") : If Random(2) = 0 : font = AUI::FontCreate(StringField("Georgia,Consolas", Random(1) + 1, ","), Random(9) * 100, 0, Random(1)) : EndIf
  number = Random(24, 8) : b = AUI::LabelCreate(view, 15 + i % 9, 7 + i % 5, 190, n, text$, 0) : AUI::ControlSetFont(b, font, number) : If i % 7 = 0 : AUI::ControlEnable(b, 0) : EndIf : AUI::ControlShow(field, 0) : Keep() : AUI::ObjectFree(b)
  AUI::ControlResize(field, 15 + i % 9, 7 + i % 5, 190, n) : AUI::ControlSetText(field, text$) : AUI::ControlSetFont(field, font, number) : AUI::ControlEnable(field, Bool(i % 7)) : AUI::ControlShow(field, 1) : If font : AUI::ObjectFree(font) : font = 0 : EndIf
  detail$ = Differs() : If detail$ : detail$ + ", Versuch " + Str(i) + ", Zoom " + Str(AUI::ViewGetZoom(view)) + ", '" + text$ + "' " + Str(number) + " in " + Str(n) : Break : EndIf
Next
Check(Bool(detail$ = ""), "300 Felder ohne Rahmen sehen aus wie ein Label", detail$) : AUI::ObjectFree(field) : AUI::ViewSetZoom(view, 100) : Pattern = 0 : AUI::CustomRedraw(a) : Pump() : Clicks = 0

; --- Wie mit Rahmen, nur versetzt ---

For i = 0 To 2
  Zoom = Val(StringField("100,150,200", i + 1, ",")) : AUI::ViewSetZoom(view, Zoom) : text$ = " Eingaben wie mit Rahmen bei " + Str(Zoom) + " %"
  Twins(700, #False, 0, "Textfeld, 700" + text$) : Twins(700, #True, 1, "Editor, 700" + text$) : Twins(700, #True, 0, "Editor ohne Umbruch, 700" + text$)
Next
Zoom = 100 : AUI::ViewSetZoom(view, 100)

; --- Am Rand eines Scrollbereichs ist der Cursor noch zu sehen ---

area = AUI::ScrollAreaCreate(view, 10, 10, 200, 100) : field = AUI::TextFieldCreate(area, 0, 10, 200, 30, LSet("", 80, "m")) : AUI::TextFieldSetFrame(field, 0) : AUI::ControlFocus(field) : Press(#VK_END) : GetCaretPos_(@point)
Check(Bool(point\x = 208 And point\y > 0), "Cursor hinter langem Text im Scrollbereich", " " + Str(point\x) + "," + Str(point\y)) : AUI::ObjectFree(area)

; --- Speichermangel: Das Umschalten gelingt, zu sehen ist es spätestens nach der nächsten Eingabe ---

For i = 0 To 1
  For k = 0 To 1
    If i : b = AUI::EditorCreate(view, 20, 20, 200, 80, "ein Text, der umbricht, weil er länger ist") : Else : b = AUI::TextFieldCreate(view, 20, 20, 200, 30, "ein Text") : EndIf
    AUI::ControlFocus(b) : AUI::TextFieldSetFrame(b, 0) : Keep() : before = AUI::TestCounter(0) : ok = #True
    For number = 1 To 12
      AUI::TextFieldSetFrame(b, 1) : Look() : If k : AUI::TestFailCom(number) : Else : AUI::TestFailAlloc(number) : EndIf
      n = AUI::TextFieldSetFrame(b, 0) : AUI::TestFailCom(0) : AUI::TestFailAlloc(0) : If n <> 1 Or AUI::LastError() : ok = #False : EndIf
      If i : Press(#VK_HOME, #False, #True) : EndIf ; der Editor setzt seinen Text bei der nächsten Eingabe neu
      detail$ = Differs() : If detail$ Or AUI::TestCounter(0) <> before : ok = #False : detail$ + ", Schritt " + Str(number) + ", " + Str(AUI::TestCounter(0) - before) + " mehr" : Break : EndIf
    Next
    Check(ok, StringField("Textfeld,Editor", i + 1, ",") + ", " + StringField("Speichermangel,Fehler von DirectWrite", k + 1, ","), detail$) : AUI::ObjectFree(b)
  Next
Next

CheckQuad(ImeOpen, 0, "jeder Kontext wurde zurückgegeben") : field = AUI::TextFieldCreate(view, 20, 20, 200, 30, "Text") : AUI::TextFieldSetFrame(field, 0) : AUI::ControlFocus(field) : Pump()
CheckQuad(AUI::Shutdown(), 0, "kein Leck") : CheckMask("TextFieldSetFrame", 0, "TextFieldSetFrame hält die ABI ein")
TestEnd()
