; FontTests.pb - prüft Schriften des Programms: FontCreate, PaintSetFont, ControlSetFont und die Maße
;
; Maße und Bilder werden mit DirectWrite selbst verglichen, siehe fixtures\DWriteReference.pbi. Den Editor prüft EditorTests.pb
; mit wechselnden Schriften gegen sein Modell, was ein Screenreader erfährt, prüft AccessTextTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "fixtures/DWriteReference.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 400
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261226
CompilerEndIf
#Tolerance = 3 ; Stufen je Farbkanal, wie in TextTests.pb

Interface HitLayout Extends RefLayout
  P61() : P62() : P63() : P64()
  HitTestTextPosition.l(position.l, trailing.l, *x, *y, *metrics)
EndInterface

Structure STYLE ; eine zufällige Schrift und was DirectWrite dafür braucht
  handle.i
  family$
  weight.l
  spacing.f
  flags.l
  size.f
EndStructure

Global ThreadResult, Mode, Painted$, Flags, Size.f, Font, Second, PaintW1.f, PaintW2.f, PaintW3.f, PaintResult, PaintError, Dim Words.s(15), *Kept = AllocateMemory(#Wide * #High * 4)

Procedure Near(a.f, b.f, limit.f = 0.01) : ProcedureReturn Bool(Abs(a - b) <= limit) : EndProcedure

Procedure RoundEven(value.f)
  Protected low = Round(value, #PB_Round_Down), rest.f = value - low
  If rest > 0.5 Or (rest = 0.5 And low & 1) : low + 1 : EndIf
  ProcedureReturn low
EndProcedure

Procedure ForeignThread(handle)
  ThreadResult = Bool(AUI::FontCreate("Arial", 0, 0, 0)) + Bool(AUI::LastError() <> AUI::#ErrorCode_WrongThread) + Bool(AUI::FontTextWidth(handle, 12, "a")) + Bool(AUI::FontTextHeight(handle, 12, "a", 0)) + AUI::PaintSetFont(handle) + Bool(AUI::LastError() <> AUI::#ErrorCode_WrongThread)
EndProcedure

Procedure ForeignControl(control)
  ThreadResult = AUI::ControlSetFont(control, 0, 20) + Bool(AUI::LastError() <> AUI::#ErrorCode_WrongThread)
EndProcedure

Procedure.l Draw(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  If Event <> AUI::#Custom_Paint : ProcedureReturn 0 : EndIf
  Select Mode
    Case 0 : AUI::PaintSetFont(Font) : AUI::PaintText(0, 0, X, Y, Painted$, AUI::ThemeGetColor(AUI::#Palette_Text), Flags, Size)
    Case 1 ; ohne PaintSetFont: nichts bleibt vom letzten Mal
      AUI::PaintText(0, 0, X, Y, Painted$, 0, 0, Size)
    Case 2 ; hin und zurück
      AUI::PaintSetFont(Font) : PaintW1 = AUI::PaintTextWidth(Painted$, 0, Size) : AUI::PaintSetFont(Second) : PaintW2 = AUI::PaintTextWidth(Painted$, 0, Size) : AUI::PaintSetFont(0) : PaintW3 = AUI::PaintTextWidth(Painted$, 0, Size)
      AUI::PaintText(0, 0, X, Y, Painted$, 0, 0, Size)
    Case 3 ; die Schrift wird frei, während sie gesetzt ist
      AUI::PaintSetFont(Font) : PaintResult = AUI::ObjectFree(Font) : AUI::PaintText(0, 0, X, Y, Painted$, AUI::ThemeGetColor(AUI::#Palette_Text), Flags, Size) : PaintResult + AUI::PaintSetFont(Font) * 10 : PaintError = AUI::LastError()
    Case 4 ; ein falsches Handle ändert nichts
      AUI::PaintSetFont(Font) : PaintResult = AUI::PaintSetFont(4711) + AUI::PaintSetFont(Control) : PaintError = AUI::LastError() : AUI::PaintText(0, 0, X, Y, Painted$, AUI::ThemeGetColor(AUI::#Palette_Text), Flags, Size)
    Case 5 ; mehr Größen, als aufgehoben werden, und wieder die erste
      AUI::PaintSetFont(Font) : PaintW1 = AUI::PaintTextWidth(Painted$, 0, 10) : For Value = 1 To 40 : AUI::PaintTextWidth(Painted$, Value & 32, 10 + Value) : Next : PaintW2 = AUI::PaintTextWidth(Painted$, 0, 10)
    Case 6 : AUI::PaintSetFont(Font) : PaintW1 = AUI::PaintTextWidth(Painted$, AUI::#Text_Bold, Size) : AUI::PaintSetFont(Second) : PaintW2 = AUI::PaintTextWidth(Painted$, 0, Size)
  EndSelect
EndProcedure

Procedure Choose(*style.STYLE) ; neue zufällige Schrift
  *style\family$ = StringField("Segoe UI,Consolas,Times New Roman,Georgia,Gibt es nicht", Random(4, 1), ",") : *style\weight = 100 * Random(9, 1) : *style\spacing = 0 : If Random(1) : *style\spacing = (Random(60) - 20) / 10 : EndIf
  *style\flags = Random(3) : *style\size = 7 + Random(230) / 10
  *style\handle = AUI::FontCreate(*style\family$, *style\weight, *style\spacing, *style\flags)
EndProcedure

Procedure.s Describe(*style.STYLE, text$)
  ProcedureReturn ": '" + ReplaceString(text$, #LF$, "|") + "' " + *style\family$ + " " + Str(*style\weight) + " Abstand " + StrF(*style\spacing, 1) + " Flags " + Str(*style\flags) + " Größe " + StrF(*style\size, 1)
EndProcedure

Procedure Reference(*style.STYLE, text$, w, h, flags, scale.f = 1)
  Protected layout = RefLayoutCreate(*style\family$, *style\size * scale, *style\weight, *style\flags & 1, text$, w, h, flags)
  RefStyle(layout, *style\spacing * scale, *style\flags & 2) : ProcedureReturn layout
EndProcedure

Procedure.s Phrase(count)
  Protected i, text$ : count = Random(count)
  For i = 0 To count : text$ + Words(Random(15)) + Mid("    " + #LF$, Random(5, 1), 1) : Next : ProcedureReturn text$
EndProcedure

Procedure.s Usual(text$) : ProcedureReturn StrF(AUI::FontTextWidth(0, 0, text$), 4) : EndProcedure

; Sind zwei gleich große Ausschnitte des letzten Bilds gleich?
Procedure SameArea(x1, y1, x2, y2, w, h)
  Protected y
  For y = 0 To h - 1
    If CompareMemory(*Image + ((y1 + y) * #Wide + x1) * 4, *Image + ((y2 + y) * #Wide + x2) * 4, w * 4) = 0 : ProcedureReturn #False : EndIf
  Next
  ProcedureReturn #True
EndProcedure

Procedure HasInk(x, y, w, h) ; steht dort überhaupt etwas?
  Protected box.RECT : Ink(x, y, x + w, y + h, Ground, @box) : ProcedureReturn Bool(box\right > box\left)
EndProcedure

; Größter Unterschied zwischen einem Ausschnitt des letzten Bilds und dem, was Windows gezeichnet hat
Procedure Difference(left, top, w, h)
  Protected x, y, shift, a, b, d, result
  For y = 0 To h - 1 : For x = 0 To w - 1
    a = PeekL(*Image + ((top + y) * #Wide + left + x) * 4) : b = PeekL(*RefBits + (y * #RefW + x) * 4)
    If (a ! b) & $FFFFFF
      For shift = 0 To 16 Step 8 : d = (a >> shift & 255) - (b >> shift & 255) : If d < 0 : d = -d : EndIf : If d > result : result = d : EndIf : Next
    EndIf
  Next : Next
  ProcedureReturn result
EndProcedure

; Der Cursor muss vor jedem Zeichen dort stehen, wo DirectWrite es hinsetzt
Procedure.s Carets(field, *style.STYLE, text$, scale.f)
  Protected layout.HitLayout = Reference(*style, text$, 5000, 0, 0, scale), i, zero, x.f, y.f, point.POINT, Dim metrics.l(9), detail$
  AUI::ControlFocus(field)
  For i = 0 To Len(text$)
    AUI::TextFieldSelect(field, i, 0) : Pump(1) : GetCaretPos_(@point) : If i = 0 : zero = point\x : EndIf
    layout\HitTestTextPosition(i, 0, @x, @y, @metrics(0))
    If point\x - zero <> RoundEven(x) And detail$ = "" : detail$ = Describe(*style, text$) + ", Stelle " + Str(i) + ": " + Str(point\x - zero) + " statt " + StrF(x, 3) : EndIf
  Next
  layout\Release() : ProcedureReturn detail$
EndProcedure

Define i, j, k, n, a, b, c, w, h, d, worst, thread, ok, detail$, metrics.RefMetrics, reference.RefLayout, style.STYLE, other.STYLE, before, error, text$, x.f, y.f, scale.f, Dim boxes(9), custom, number

RefStart() : OpenTestWindow(0, #W, #H)
For i = 0 To 15 : Words(i) = StringField("Haus,Übergröße,Wo,iiii,WWW,1234,0,77.5,(fi),AVATAR,ä,öß,To,–,x,Zeile", i + 1, ",") : Next

; --- Fehler und Grenzen ---

CheckQuad(AUI::FontCreate("Arial", 0, 0, 0), 0, "FontCreate ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "FontCreate ohne Init")
Check(Bool(AUI::FontTextWidth(0, 0, "a") = 0), "FontTextWidth ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "FontTextWidth ohne Init")
Check(Bool(AUI::FontTextHeight(0, 0, "a", 0) = 0), "FontTextHeight ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "FontTextHeight ohne Init")
CheckQuad(AUI::PaintSetFont(0), 0, "PaintSetFont ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "PaintSetFont ohne Init")
CheckQuad(AUI::ControlSetFont(1, 0, 0), 0, "ControlSetFont ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ControlSetFont ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
b = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(b), Green(b), Red(b))
Font = AUI::FontCreate("Consolas", 0, 0, 0) : Check(Font, "FontCreate") : a = AUI::ButtonCreate(view, 0, 0, 50, 20, "")
Check(Bool(AUI::FontTextWidth(4711, 12, "a") = 0), "FontTextWidth, falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "FontTextWidth, falsches Handle")
Check(Bool(AUI::FontTextWidth(a, 12, "a") = 0), "FontTextWidth, Button") : CheckError(AUI::#ErrorCode_WrongType, "FontTextWidth, Button")
Check(Bool(AUI::FontTextHeight(4711, 12, "a", 0) = 0), "FontTextHeight, falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "FontTextHeight, falsches Handle")
Check(Bool(AUI::FontTextHeight(view, 12, "a", 0) = 0), "FontTextHeight, View") : CheckError(AUI::#ErrorCode_WrongType, "FontTextHeight, View")
CheckQuad(AUI::PaintSetFont(Font), 0, "PaintSetFont außerhalb von #Custom_Paint") : CheckError(AUI::#ErrorCode_NotPainting, "PaintSetFont außerhalb von #Custom_Paint")
CheckQuad(AUI::ControlSetFont(4711, Font, 0), 0, "ControlSetFont, falsches Control") : CheckError(AUI::#ErrorCode_InvalidHandle, "ControlSetFont, falsches Control")
CheckQuad(AUI::ControlSetFont(a, 4711, 0), 0, "ControlSetFont, falsche Schrift") : CheckError(AUI::#ErrorCode_InvalidHandle, "ControlSetFont, falsche Schrift")
CheckQuad(AUI::ControlSetFont(a, a, 0), 0, "ControlSetFont, Button als Schrift") : CheckError(AUI::#ErrorCode_WrongType, "ControlSetFont, Button als Schrift")
CheckQuad(AUI::ControlSetText(Font, "a"), 0, "Schrift als Control") : CheckError(AUI::#ErrorCode_WrongType, "Schrift als Control")
thread = CreateThread(@ForeignThread(), Font) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "Schriften im fremden Thread")
thread = CreateThread(@ForeignControl(), a) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "ControlSetFont im fremden Thread")
CheckQuad(AUI::ObjectFree(Font), 1, "Schrift freigeben") : CheckQuad(AUI::ObjectFree(Font), 0, "noch einmal") : CheckQuad(AUI::ControlSetFont(a, Font, 0), 0, "freigegebene Schrift") : CheckError(AUI::#ErrorCode_InvalidHandle, "freigegebene Schrift") : AUI::ObjectFree(a)

; Diese Arten haben keine eigene Schrift
For i = 0 To 14
  Select i
    Case 0 : a = view
    Case 1 : a = AUI::ListCreate(view, 0, 0, 50, 50)
    Case 2 : a = AUI::ComboCreate(view, 0, 0, 50, 24)
    Case 3 : a = AUI::TableCreate(view, 0, 0, 50, 50)
    Case 4 : a = AUI::TabsCreate(view, 0, 0, 50, 50)
    Case 5 : a = AUI::GroupCreate(view, 0, 0, 50, 50, "x")
    Case 6 : a = AUI::SliderCreate(view, 0, 0, 50, 24, 0, 9)
    Case 7 : a = AUI::ProgressCreate(view, 0, 0, 50, 24, 0, 9)
    Case 8 : a = AUI::ImageCreate(view, 0, 0, 50, 50, 0)
    Case 9 : a = AUI::CustomCreate(view, 0, 0, 50, 50, "", AUI::#Role_General, @Draw(), 0)
    Case 10 : a = AUI::ScrollAreaCreate(view, 0, 0, 50, 50)
    Case 11 : a = AUI::KnobCreate(view, 0, 0, 50, 50, 0, 9)
    Case 12 : a = AUI::RowCreate(view, 0)
    Case 13 : a = AUI::MenuCreate(view)
    Case 14 : a = AUI::MenuBarCreate(view, 0, 0, 50, 24)
  EndSelect
  Check(Bool(a And AUI::ControlSetFont(a, 0, 20) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "ControlSetFont lehnt Art " + Str(i) + " ab") : If a <> view : AUI::ObjectFree(a) : EndIf
Next

; Was keinen Sinn ergibt, wird begrenzt
Procedure Same(font, size.f, wanted$, name$)
  Check(Bool(StrF(AUI::FontTextWidth(font, size, "Breite 123"), 4) = wanted$), name$, ": " + StrF(AUI::FontTextWidth(font, size, "Breite 123"), 4) + " statt " + wanted$) : If font : AUI::ObjectFree(font) : EndIf
EndProcedure
text$ = Usual("Breite 123") : Same(0, 12, text$, "Größe 0 ist 12") : Same(0, -5, text$, "Größe -5") : Same(0, NaN(), text$, "Größe NaN") : Same(0, 0.01, StrF(AUI::FontTextWidth(0, 1, "Breite 123"), 4), "Größe 0,01 ist 1") : Same(0, Infinity(), StrF(AUI::FontTextWidth(0, 1000, "Breite 123"), 4), "unendliche Größe ist 1000")
Same(AUI::FontCreate("", 0, 0, 0), 0, text$, "leerer Name") : Same(AUI::FontCreate("Segoe UI", -3, 0, 0), 0, text$, "Stärke -3 ist 400") : Same(AUI::FontCreate("", 400, NaN(), 0), 0, text$, "Abstand NaN") : Same(AUI::FontCreate("", 400, 0, $7FFFFFFC), 0, text$, "unbekannte Flags")
a = AUI::FontCreate("", 999, 0, 0) : Same(AUI::FontCreate("", 2147483647, 0, 0), 0, StrF(AUI::FontTextWidth(a, 0, "Breite 123"), 4), "riesige Stärke ist 999") : AUI::ObjectFree(a)
a = AUI::FontCreate("", 400, 1000, 0) : Same(AUI::FontCreate("", 400, Infinity(), 0), 0, StrF(AUI::FontTextWidth(a, 0, "Breite 123"), 4), "unendlicher Abstand ist 1000") : AUI::ObjectFree(a)
a = AUI::FontCreate("", 400, -1000, 0) : Check(a, "Abstand -1000") : Check(Bool(AUI::FontTextWidth(a, 0, "Breite") >= 0), "Breite wird nicht negativ") : AUI::ObjectFree(a)
a = AUI::FontCreate(Space(5000) + "x", 0, 0, 0) : Check(a, "sehr langer Name") : Check(Bool(AUI::FontTextWidth(a, 12, "a") >= 0), "messen mit sehr langem Namen") : AUI::ObjectFree(a)
Check(Bool(AUI::FontTextWidth(0, 12, "") = 0), "leerer Text ist 0 breit") : Check(Bool(AUI::FontTextHeight(0, 12, "", 0) > 10 And AUI::FontTextHeight(0, 12, "", 0) = AUI::FontTextHeight(0, 12, "a", 0)), "und eine Zeile hoch")
x = AUI::FontTextHeight(0, 12, "ein Text", 0) : Check(Bool(AUI::FontTextHeight(0, 12, "ein Text", -5) = x And AUI::FontTextHeight(0, 12, "ein Text", NaN()) = x And AUI::FontTextHeight(0, 12, "ein Text", Infinity()) = x), "Breite negativ, NaN und unendlich: eine Zeile")
Check(Bool(AUI::FontTextHeight(0, 12, "ein Text", 0.001) > x * 5), "winzige Breite bricht nach jedem Zeichen um") : Check(Near(AUI::FontTextHeight(0, 12, "a" + #LF$ + "b", 0), 2 * x), "zwei Zeilen")
Check(Bool(AUI::FontTextWidth(0, 12, "breite Zeile" + #LF$ + "b") = AUI::FontTextWidth(0, 12, "breite Zeile")), "die breiteste Zeile zählt")

; --- Maße und Bilder gegen DirectWrite ---

RandomSeed(#SEED) : ok = #True : detail$ = ""
For n = 1 To #ROUNDS
  Choose(@style) : text$ = Phrase(9) : w = Random(300, 20)
  reference = Reference(@style, text$, 9000, 0, 0) : reference\GetMetrics(@metrics) : reference\Release() : x = metrics\fullWidth : If metrics\width > x : x = metrics\width : EndIf : y = AUI::FontTextWidth(style\handle, style\size, text$)
  If Near(x, y) = 0 : ok = #False : detail$ = Describe(@style, text$) + ": Breite " + StrF(y, 3) + " statt " + StrF(x, 3) : Break : EndIf
  y = AUI::FontTextHeight(style\handle, style\size, text$, 0) : If Near(metrics\height, y) = 0 : ok = #False : detail$ = Describe(@style, text$) + ": Höhe " + StrF(y, 3) + " statt " + StrF(metrics\height, 3) : Break : EndIf
  reference = Reference(@style, text$, w, 0, 16) : reference\GetMetrics(@metrics) : reference\Release() : y = AUI::FontTextHeight(style\handle, style\size, text$, w) : If Near(metrics\height, y) = 0 : ok = #False : detail$ = Describe(@style, text$) + ": Höhe bei Breite " + Str(w) + " " + StrF(y, 3) + " statt " + StrF(metrics\height, 3) : Break : EndIf
  AUI::ObjectFree(style\handle)
Next
Check(ok, Str(#ROUNDS) + " zufällige Schriften: Breite und Höhe gleich DirectWrite", detail$)

ok = #True : detail$ = "" : a = AUI::LabelCreate(view, 10, 10, 300, 120, "", 0) : b = AUI::LabelCreate(view, 10, 200, 300, 120, "", AUI::#Label_Wrap)
For n = 1 To #ROUNDS / 8
  Choose(@style) : text$ = Phrase(6) : AUI::ControlSetText(a, text$) : AUI::ControlSetText(b, text$) : AUI::ControlSetFont(a, style\handle, style\size) : AUI::ControlSetFont(b, style\handle, style\size) : AUI::ObjectFree(style\handle) : Shot()
  For i = 0 To 1
    reference = Reference(@style, text$, 300, 120, 32 | (i * 16) | ((1 - i) * 8))
    RefDraw(reference, 0, 0, #Ink, Ground) : reference\Release() : d = Difference(10, 10 + i * 190, 300, 120) : If d > worst : worst = d : EndIf
    If d > #Tolerance : ok = #False : detail$ = Describe(@style, text$) + ", Umbruch " + Str(i) + ": Abweichung " + Str(d) : Break 2 : EndIf
  Next
Next
Check(ok, "Label in zufälligen Schriften: Pixel höchstens " + Str(#Tolerance) + " Stufen neben Windows", detail$) : PrintN("      größte Abweichung " + Str(worst))
AUI::ObjectFree(a) : AUI::ObjectFree(b)

; Alle Ziffern gleich breit
; Segoe UI hat schon von sich aus gleich breite Ziffern, deshalb braucht der Vergleich eine Schrift, bei der man es sieht
detail$ = "" : For i = 1 To 8 : text$ = StringField("Georgia,Calibri,Candara,Constantia,Corbel,Gabriola,Sitka Text,Segoe UI Variable", i, ",") : b = AUI::FontCreate(text$, 0, 0, 0) : c = AUI::FontCreate(text$, 0, 0, 2)
  If AUI::FontTextWidth(b, 20, "11111") <> AUI::FontTextWidth(b, 20, "00000") And AUI::FontTextWidth(c, 20, "11111") = AUI::FontTextWidth(c, 20, "00000") : detail$ + text$ + " " : EndIf : AUI::ObjectFree(b) : AUI::ObjectFree(c) : Next
If detail$ : Check(#True, "die Wirkung ist zu sehen bei " + detail$) : Else : PrintN("NOT TESTED  Wirkung von #Font_Tabular, keine Schrift mit verschieden breiten Ziffern gefunden") : EndIf

; --- PaintSetFont ---

; PaintText und Label zeichnen dieselbe Schrift gleich, bei jeder Skalierung und jedem Zoom. Je nach Lage können ihre Kästen
; nach dem Runden einen Pixel verschieden breit sein, dann bricht der Text zu Recht anders um.
custom = AUI::CustomCreate(view, 10, 10, 110, 50, "", AUI::#Role_General, @Draw(), 0) : a = AUI::LabelCreate(view, 130, 10, 110, 50, "", AUI::#Label_Wrap) : j = 0 : Mode = 0 : ok = #True : detail$ = ""
For n = 1 To 60
  Choose(@style) : Font = style\handle : Size = style\size : Painted$ = Phrase(5) : Flags = AUI::#Text_Wrap | AUI::#Text_Top : k = Random(192, 96) : AUI::TestSetDpi(view, k) : d = Random(120, 70) : AUI::ViewSetZoom(view, d)
  AUI::ControlSetText(a, Painted$) : AUI::ControlSetFont(a, Font, Size) : AUI::CustomRedraw(custom) : Shot()
  w = AUI::TestGet(a, 3) - AUI::TestGet(a, 1) : h = AUI::TestGet(a, 4) - AUI::TestGet(a, 2)
  If w = AUI::TestGet(custom, 3) - AUI::TestGet(custom, 1) And h = AUI::TestGet(custom, 4) - AUI::TestGet(custom, 2)
    j + 1 : If SameArea(AUI::TestGet(custom, 1), AUI::TestGet(custom, 2), AUI::TestGet(a, 1), AUI::TestGet(a, 2), w, h) = 0 : ok = #False : detail$ = Describe(@style, Painted$) + " bei " + Str(k) + " DPI und " + Str(d) + " %" : Break : EndIf
  EndIf
  AUI::ObjectFree(Font)
Next
Check(Bool(ok And j > 20), "PaintText mit PaintSetFont gleich Label mit ControlSetFont", detail$ + " (" + Str(j) + " verglichen)") : AUI::TestSetDpi(view, 96) : AUI::ViewSetZoom(view, 100)
; Beim Zeichnen gelten keine Reste
Font = AUI::FontCreate("Consolas", 0, 2, 0) : Second = AUI::FontCreate("Times New Roman", 700, 0, AUI::#Font_Italic) : Painted$ = "Reste 12" : Size = 14 : Flags = 0
Mode = 1 : AUI::CustomRedraw(custom) : Shot() : CopyMemory(*Image, *Kept, #Wide * #High * 4) : Mode = 0 : AUI::CustomRedraw(custom) : Shot() : Check(Bool(CompareMemory(*Image, *Kept, #Wide * #High * 4) = 0), "PaintSetFont ändert das Bild")
Mode = 1 : AUI::CustomRedraw(custom) : Shot() : Check(CompareMemory(*Image, *Kept, #Wide * #High * 4), "beim nächsten Zeichnen gilt wieder die übliche Schrift")
Mode = 2 : AUI::CustomRedraw(custom) : Shot() : Check(CompareMemory(*Image, *Kept, #Wide * #High * 4), "PaintSetFont(0) setzt zurück") : x = AUI::FontTextWidth(Font, 14, Painted$) : y = AUI::FontTextWidth(Second, 14, Painted$) : scale = AUI::FontTextWidth(0, 14, Painted$)
Check(Bool(PaintW1 >= x And PaintW1 < x + 1.1 And PaintW2 >= y And PaintW2 < y + 1.1 And PaintW3 >= scale And PaintW3 < scale + 1.1), "PaintTextWidth rundet die genaue Breite auf", ": " + StrF(PaintW1) + "/" + StrF(x) + " " + StrF(PaintW2) + "/" + StrF(y) + " " + StrF(PaintW3) + "/" + StrF(scale))
Mode = 0 : AUI::CustomRedraw(custom) : Shot() : CopyMemory(*Image, *Kept, #Wide * #High * 4) : Mode = 4 : AUI::CustomRedraw(custom) : Shot() : Check(CompareMemory(*Image, *Kept, #Wide * #High * 4), "falsche Handles in PaintSetFont ändern nichts") : CheckQuad(PaintResult, 0, "PaintSetFont mit falschen Handles") : CheckQuad(PaintError, AUI::#ErrorCode_WrongType, "Fehlercode dazu")
Mode = 3 : AUI::CustomRedraw(custom) : Shot() : Check(CompareMemory(*Image, *Kept, #Wide * #High * 4), "eine beim Zeichnen freigegebene Schrift gilt weiter") : CheckQuad(PaintResult, 1, "ObjectFree beim Zeichnen") : CheckQuad(PaintError, AUI::#ErrorCode_InvalidHandle, "danach ist das Handle ungültig")
Font = AUI::FontCreate("Consolas", 300, 0, 0) : AUI::ObjectFree(Second) : Second = AUI::FontCreate("Consolas", 700, 0, 0) : Mode = 6 : AUI::CustomRedraw(custom) : Shot() : Check(Bool(PaintW1 = PaintW2 And PaintW1 > 0), "#Text_Bold ist Stärke 700") : AUI::ObjectFree(Font) : AUI::ObjectFree(Second)
Font = AUI::FontCreate("Georgia", 0, 0, 0) : Mode = 5 : AUI::CustomRedraw(custom) : Shot() : before = AUI::TestCounter(0) : Check(Bool(PaintW1 = PaintW2 And PaintW1 > 0), "mehr Größen als Plätze im Vorrat")
For i = 1 To 5 : AUI::CustomRedraw(custom) : Shot() : Next : For i = 1 To 500 : AUI::FontTextWidth(Font, i, "a") : Next : CheckQuad(AUI::TestCounter(0), before, "der Vorrat wächst nicht weiter") : AUI::ObjectFree(Font) : Check(Bool(AUI::TestCounter(0) <= before - 18), "alles wieder frei", ": " + Str(before - AUI::TestCounter(0)))
AUI::ObjectFree(custom) : AUI::ObjectFree(a)

; --- ControlSetFont ---

; Jedes Control sieht mit einer anderen Schrift anders aus und mit 0, 0 wieder wie vorher
For i = 0 To 9
  Select i
    Case 0 : text$ = "Label" : a = AUI::LabelCreate(view, 10, 10, 200, 40, text$, 0)
    Case 1 : text$ = "Button" : a = AUI::ButtonCreate(view, 10, 10, 200, 40, text$)
    Case 2 : text$ = "Checkbox" : a = AUI::CheckboxCreate(view, 10, 10, 200, 40, text$)
    Case 3 : text$ = "Schalter" : a = AUI::SwitchCreate(view, 10, 10, 200, 40, text$)
    Case 4 : text$ = "Optionsfeld" : a = AUI::OptionCreate(view, 10, 10, 200, 40, text$, 0)
    Case 5 : text$ = "Textfeld" : a = AUI::TextFieldCreate(view, 10, 10, 200, 40, text$)
    Case 6 : text$ = "Langes Label mit Umbruch" : a = AUI::LabelCreate(view, 10, 10, 90, 60, text$, AUI::#Label_Wrap)
    Case 7 : text$ = "Kennwort" : a = AUI::TextFieldCreate(view, 10, 10, 200, 40, text$) : AUI::TextFieldSetPassword(a, #True)
    Case 8 : text$ = "Zahlenfeld" : a = AUI::NumberFieldCreate(view, 10, 10, 200, 40, 0, 9999) : AUI::ControlSetValue(a, 1234)
    Case 9 : text$ = "Editor" : a = AUI::EditorCreate(view, 10, 10, 200, 60, text$ + #LF$ + "zwei")
  EndSelect
  ShotAway() : CopyMemory(*Image, *Kept, #Wide * #High * 4) : Font = AUI::FontCreate("Consolas", 0, 1, 0)
  CheckQuad(AUI::ControlSetFont(a, Font, 17), 1, text$ + ": ControlSetFont") : AUI::ObjectFree(Font) : ShotAway() : Check(Bool(CompareMemory(*Image, *Kept, #Wide * #High * 4) = 0), text$ + " sieht anders aus") : Swap k, Clicks : Clicks = 0
  AUI::TestSetDpi(view, 144) : AUI::TestSetDpi(view, 96) : AUI::ControlSetFont(a, 0, 17) : ShotAway() : Check(Bool(CompareMemory(*Image, *Kept, #Wide * #High * 4) = 0), text$ + ", nur eine andere Größe")
  CheckQuad(AUI::ControlSetFont(a, 0, 0), 1, text$ + ": zurück") : ShotAway() : Check(CompareMemory(*Image, *Kept, #Wide * #High * 4), text$ + " wieder wie vorher") : CheckEvents(0, 0, 0, text$ + ": kein Ereignis")
  AUI::ControlSetFont(a, 0, 17) : AUI::ObjectFree(a) ; mit gesetzter Größe
Next

; Zwei Felder nebeneinander, jedes mit seiner Schrift: Fokus, Text, Skalierung und Zoom ändern daran nichts
a = AUI::TextFieldCreate(view, 10, 10, 250, 40, "") : b = AUI::TextFieldCreate(view, 10, 60, 250, 40, "") : c = AUI::TextFieldCreate(view, 10, 110, 250, 40, "") : ok = #True : detail$ = ""
For n = 1 To 24
  Choose(@style) : Choose(@other) : text$ = Left(ReplaceString(Phrase(2), #LF$, " "), 12) : style\size = 8 + Random(8) : other\size = 8 + Random(8)
  AUI::ControlSetFont(a, style\handle, style\size) : AUI::ControlSetText(b, text$) : AUI::ControlSetText(a, text$) : AUI::ControlSetFont(b, other\handle, other\size) : AUI::ObjectFree(style\handle) : AUI::ObjectFree(other\handle)
  k = Val(StringField("96 96 144 120 192", Random(5, 1), " ")) : j = 100 : If k = 96 : j = Val(StringField("100 150 75", Random(3, 1), " ")) : EndIf : AUI::TestSetDpi(view, k) : AUI::ViewSetZoom(view, j) : scale = k / 96.0 * j / 100.0
  detail$ = Carets(a, @style, text$, scale) : If detail$ = "" : detail$ = Carets(b, @other, text$, scale) : EndIf : If detail$ = "" : detail$ = Carets(a, @style, text$, scale) : EndIf
  If detail$ : detail$ + " bei " + Str(k) + " DPI und " + Str(j) + " %" : ok = #False : Break : EndIf
Next
Check(ok, "Textfelder mit verschiedenen Schriften: der Cursor steht wie bei DirectWrite", detail$) : AUI::TestSetDpi(view, 96) : AUI::ViewSetZoom(view, 100)
; Cursor und Auswahl bleiben, und ein anderes Feld ändert sich nicht
AUI::ControlSetText(a, "Auswahl bleibt") : AUI::ControlSetText(c, "Nachbar") : AUI::ControlFocus(a) : AUI::TextFieldSelect(a, 3, 4) : Pump() : Clicks = 0 : Font = AUI::FontCreate("Consolas", 0, 0, 0) : AUI::ControlSetFont(a, Font, 18)
CheckQuad(AUI::TextFieldSelectionStart(a) * 100 + AUI::TextFieldSelectionLength(a), 304, "die Auswahl bleibt") : CheckEvents(0, 0, 0, "Schrift im Textfeld ist kein Ereignis")
Shot() : CopyMemory(*Image, *Kept, #Wide * #High * 4) : AUI::ControlSetFont(a, Font, 18) : Shot() : Check(CompareMemory(*Image, *Kept, #Wide * #High * 4), "dieselbe Schrift noch einmal")
; Ein langer Text scrollt nach, der Cursor bleibt zu sehen
AUI::ControlSetText(a, LSet("", 60, "W")) : AUI::TextFieldSelect(a, 60, 0) : AUI::ControlSetFont(a, Font, 8) : AUI::ControlSetFont(a, Font, 30) : Pump() : Define point.POINT : GetCaretPos_(@point) : Check(Bool(point\x > 200 And point\x < 260), "nach größerer Schrift ist der Cursor zu sehen", ": " + Str(point\x))
AUI::ControlSetFont(a, Font, 8) : Pump() : GetCaretPos_(@point) : Check(Bool(point\x > 10 And point\x < 260), "nach kleinerer Schrift auch", ": " + Str(point\x))
AUI::ObjectFree(a) : AUI::ObjectFree(b) : AUI::ObjectFree(c) : AUI::ObjectFree(Font)

; Viele Controls teilen sich eine Schrift, freigegeben in beliebiger Reihenfolge
before = AUI::TestCounter(0) : ok = #True
For j = 1 To 30
  Font = AUI::FontCreate("Consolas", 0, 0, 0) : Second = AUI::FontCreate("Georgia", 0, 0, 0)
  For i = 0 To 9 : boxes(i) = AUI::ButtonCreate(view, i * 50, 10, 48, 20, Str(i)) : d = 10 + i % 3 : AUI::ControlSetFont(boxes(i), Font, d) : Next : If j & 1 : AUI::ObjectFree(Font) : EndIf
  For i = 0 To 9 : If Random(1) : AUI::ControlSetFont(boxes(i), Second, 11) : EndIf : Next : Pump() : If j & 2 : AUI::ObjectFree(Second) : EndIf
  For i = 9 To 1 Step -1 : Swap boxes(i), boxes(Random(i)) : Next : For i = 0 To 9 : AUI::ObjectFree(boxes(i)) : Next
  If j & 1 = 0 : ok & AUI::ObjectFree(Font) : EndIf : If j & 2 = 0 : ok & AUI::ObjectFree(Second) : EndIf
Next
Check(ok, "Freigeben in beliebiger Reihenfolge") : CheckQuad(AUI::TestCounter(0), before, "nichts bleibt übrig")

; --- Speichermangel und Fehler von DirectWrite an jeder Stelle ---

For j = 0 To 1
  ; FontCreate selbst braucht DirectWrite noch nicht, dort gibt es bei j = 1 nichts, was scheitern kann
  text$ = StringField("Speichermangel|Fehler von DirectWrite", j + 1, "|")
  For k = 0 To 3
    ok = #True : number = 0 : a = AUI::TextFieldCreate(view, 10, 10, 200, 30, "Text") : Shot()
    Repeat
      number + 1 : before = AUI::TestCounter(0) : Font = 0 : If k : Font = AUI::FontCreate("Georgia", 0, 1, 2) : EndIf
      If j : AUI::TestFailCom(number) : Else : AUI::TestFailAlloc(number) : EndIf
      Select k
        Case 0 : Font = AUI::FontCreate("Georgia", 0, 1, 2) : d = Bool(Font)
        Case 1 : d = Bool(AUI::FontTextWidth(Font, 13, "abc") > 0)
        Case 2 : d = Bool(AUI::FontTextHeight(Font, 13, "abc abc", 20) > 20)
        Case 3 : d = AUI::ControlSetFont(a, Font, 13)
      EndSelect
      error = AUI::LastError() : i = AUI::TestFailCom(0) | AUI::TestFailAlloc(0)
      If d = 0 And error = 0 : ok = #False : EndIf
      If k = 3 : AUI::ControlSetFont(a, 0, 0) : Shot() : EndIf : If Font : AUI::ObjectFree(Font) : EndIf : If AUI::TestCounter(0) <> before : ok = #False : EndIf
    Until i Or number > 200
    Check(Bool(ok And number < 200 And (number > 1 Or (j And k = 0))), text$ + " in " + StringField("FontCreate|FontTextWidth|FontTextHeight|ControlSetFont", k + 1, "|"), ": Schritt " + Str(number)) : AUI::ObjectFree(a)
  Next
Next

; --- Ende ---

Font = AUI::FontCreate("Consolas", 0, 0, 0) : a = AUI::EditorCreate(view, 10, 10, 200, 60, "Text") : AUI::ControlSetFont(a, Font, 20) : Pump() : AUI::FontTextWidth(0, 33, "a") : AUI::FontTextWidth(Font, 33, "a")
CheckQuad(AUI::Shutdown(), 0, "Shutdown mit benutzter Schrift, keine Lecks") : AUI::Init() : CheckQuad(AUI::ObjectFree(Font), 0, "danach ist sie ungültig") : Check(Bool(AUI::FontTextWidth(0, 33, "a") > 0), "nach neuem Init geht es weiter") : CheckQuad(AUI::Shutdown(), 0, "keine Lecks")
For i = 0 To 4 : text$ = StringField("FontCreate,FontTextWidth,FontTextHeight,PaintSetFont,ControlSetFont", i + 1, ",") : CheckMask(text$, 0, text$ + " hält die ABI ein") : Next
TestEnd()
