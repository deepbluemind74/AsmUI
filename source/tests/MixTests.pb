; MixTests.pb - alles Neue aus 1.6 zugleich: Zoom, Schriften, Felder ohne Rahmen, Fotos, Mauszeiger, Text und Listen
;
; Die anderen Tests prüfen jede Neuerung für sich. Hier ändern sich an zwölf Controls zufällig Text, Schrift, Größe, Rahmen,
; Bild, Lage, Zeilen und Zoom, und Schriften und Bilder werden gleich nach dem Setzen freigegeben. Danach müssen zwei Bilder Pixel für Pixel gleich sein:
;
;   - was AsmUI nur dort neu gezeichnet hat, wo sich etwas änderte, und dieselbe View ganz neu gezeichnet
;   - diese View und eine neue, die ohne Umwege gleich so angelegt wird
;
; Das erste findet Stellen, die sich nicht neu zeichnen, das zweite alles, was von früher übrig bleibt.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261226
CompilerEndIf
#Count = 12
#Rounds = 60
#Pictures = #PB_Compiler_FilePath + "pictures/"

Structure MIX ; wie ein Control gerade sein soll
  handle.i
  x.l
  y.l
  w.l
  h.l
  font.l   ; 0 = die übliche, sonst Zeile in Fonts
  size.l   ; 0 = die übliche
  bare.l
  picture.l
  rows.l
  value.l
  enabled.l
  text$
EndStructure

Global Dim M.MIX(#Count - 1), Zoom, Asked, Unexpected$, *Kept = AllocateMemory(#Wide * #High * 4)

Procedure Font(number)
  Select number
    Case 1 : ProcedureReturn AUI::FontCreate("Georgia", 700, 0, AUI::#Font_Italic)
    Case 2 : ProcedureReturn AUI::FontCreate("Consolas", 400, 1.5, 0)
    Case 3 : ProcedureReturn AUI::FontCreate("", 600, -0.4, AUI::#Font_Tabular)
  EndSelect
EndProcedure

Procedure Picture(number)
  Select number
    Case 1 : ProcedureReturn AUI::PictureLoad(#Pictures + "transparent.png")
    Case 2 : ProcedureReturn AUI::PictureLoad(#Pictures + "turn6.jpg")
    Case 3 : ProcedureReturn AUI::PictureLoad(#Pictures + "gray16.png")
  EndSelect
EndProcedure

; Text und Liste: Schrift, Foto und Zeilen kommen aus M
Procedure.l Paint(Control.i, *Info.MIX, Event.l, Value.l, X.f, Y.f)
  Protected i, font, picture
  Select Event
    Case AUI::#Custom_Paint
      font = Font(*Info\font) : picture = Picture(*Info\picture)
      AUI::PaintSetFont(font) : If font : AUI::ObjectFree(font) : EndIf
      AUI::PaintBox(0, 0, X, Y, AUI::ThemeGetColor(AUI::#Palette_Field), 4, 0)
      If picture : AUI::PaintPicture(X - 40, 2, 38, 38, picture, 0, 200) : AUI::ObjectFree(picture) : EndIf
      If *Info\rows < 0 : AUI::PaintText(2, 2, X - 4, Y - 4, *Info\text$, 0, AUI::#Text_Wrap | AUI::#Text_Top, *Info\size) : EndIf
      For i = 0 To *Info\rows - 1
        If i * 20 > Y : Break : EndIf
        If i = AUI::ControlGetValue(Control) : AUI::PaintBox(0, i * 20, X, 20, AUI::ThemeGetColor(AUI::#Palette_Accent), 0, 0) : EndIf
        AUI::PaintText(4, i * 20, X - 8, 20, *Info\text$ + " " + Str(i), 0, 0, *Info\size)
      Next
      AUI::PaintFocus()
    Case AUI::#Custom_Row
      Asked + 1 : AUI::CustomRow(*Info\text$ + " " + Str(Value), 0, Value * 20, 100, 20) : ProcedureReturn 1
  EndSelect
EndProcedure

Procedure.s RandomText()
  Protected i, n = Random(5), text$
  For i = 0 To n : text$ + StringField("Straße|42,50|漢字|Zug|😀|Ägypten|fi", Random(6) + 1, "|") + " " : Next
  ProcedureReturn Trim(text$)
EndProcedure

Procedure Create(i)
  With M(i)
    Select i
      Case 0 : \handle = AUI::LabelCreate(view, \x, \y, \w, \h, \text$, AUI::#Label_Wrap)
      Case 1 : \handle = AUI::ButtonCreate(view, \x, \y, \w, \h, \text$)
      Case 2 : \handle = AUI::CheckboxCreate(view, \x, \y, \w, \h, \text$)
      Case 3 : \handle = AUI::SwitchCreate(view, \x, \y, \w, \h, \text$)
      Case 4 : \handle = AUI::OptionCreate(view, \x, \y, \w, \h, \text$, 0)
      Case 5, 6 : \handle = AUI::TextFieldCreate(view, \x, \y, \w, \h, \text$)
      Case 7 : \handle = AUI::NumberFieldCreate(view, \x, \y, \w, \h, -9999, 9999)
      Case 8 : \handle = AUI::EditorCreate(view, \x, \y, \w, \h, \text$)
      Case 9 : \handle = AUI::ImageCreate(view, \x, \y, \w, \h, 0)
      Case 10 : \handle = AUI::CustomCreate(view, \x, \y, \w, \h, \text$, AUI::#Role_Text, @Paint(), @M(i))
      Case 11 : \handle = AUI::CustomCreate(view, \x, \y, \w, \h, "Liste", AUI::#Role_List, @Paint(), @M(i))
    EndSelect
  EndWith
EndProcedure

Procedure Expect(result, name$)
  If result = 0 And Unexpected$ = "" : Unexpected$ = name$ + ": Fehler " + Str(AUI::LastError()) : EndIf
EndProcedure

; Bringt eine Eigenschaft so ans Control, wie sie in M steht
Procedure Apply(i, what)
  Protected object
  With M(i)
    Select what
      Case 0 : Expect(AUI::ControlResize(\handle, \x, \y, \w, \h), "ControlResize")
      Case 1
        If i = 7 : Expect(AUI::ControlSetValue(\handle, \value), "ControlSetValue") : ElseIf i < 9 : Expect(AUI::ControlSetText(\handle, \text$), "ControlSetText") : EndIf
      Case 2
        If i < 9
          object = Font(\font) : Expect(AUI::ControlSetFont(\handle, object, \size), "ControlSetFont") : If object : AUI::ObjectFree(object) : EndIf
        EndIf
      Case 3 : If i = 5 Or i = 6 Or i = 8 : Expect(AUI::TextFieldSetFrame(\handle, Bool(\bare = 0)), "TextFieldSetFrame") : EndIf
      Case 4
        If i = 1 Or i = 9
          object = Picture(\picture) : Expect(AUI::ControlSetPicture(\handle, object), "ControlSetPicture") : If object : AUI::ObjectFree(object) : EndIf
        EndIf
      Case 5 : If i = 11 : Expect(AUI::CustomSetRowCount(\handle, \rows), "CustomSetRowCount") : If \value >= \rows : \value = -1 : EndIf : EndIf
      Case 6 : If i = 11 : Expect(AUI::ControlSetValue(\handle, \value), "ControlSetValue") : EndIf
      Case 7 : Expect(AUI::ControlEnable(\handle, \enabled), "ControlEnable")
    EndSelect
    If i >= 10 : Expect(AUI::CustomRedraw(\handle), "CustomRedraw") : Expect(AUI::CustomSetCursorHandle(\handle, LoadCursor_(0, #IDC_HAND)), "CustomSetCursorHandle") : EndIf
  EndWith
EndProcedure

Procedure Change()
  Protected i = Random(#Count - 1), what = Random(8)
  With M(i)
    Select what
      Case 0 : \x = Random(250) : \y = Random(200) : \w = 40 + Random(200) : \h = 20 + Random(120)
      Case 1 : \text$ = RandomText() : If i = 7 : \value = Random(19998) - 9999 : EndIf
      Case 2 : \font = Random(3) : \size = Random(3) * 8
      Case 3 : \bare = Random(1)
      Case 4 : \picture = Random(3)
      Case 5 : If i = 11 : \rows = Random(9) : EndIf
      Case 6 : If i = 11 : \value = Random(\rows) - 1 : EndIf
      Case 7 : \enabled = Random(1)
      Case 8 : Zoom = 25 + Random(375) : Expect(AUI::ViewSetZoom(view, Zoom), "ViewSetZoom") : ProcedureReturn
    EndSelect
  EndWith
  Apply(i, what)
EndProcedure

Procedure Look() : SendMessage_(window, #WM_MOUSELEAVE, 0, 0) : Pump(1) : Capture(window, #Wide, #High) : EndProcedure

Procedure.s Differs()
  Protected i
  If CompareMemory(*Image, *Kept, #Wide * #High * 4) : ProcedureReturn "" : EndIf
  While PeekL(*Image + i * 4) = PeekL(*Kept + i * 4) : i + 1 : Wend
  ProcedureReturn ": Pixel " + Str(i % #Wide) + "," + Str(i / #Wide)
EndProcedure

Define i, k, round, steps, bad, old, partial$, fresh$, a

OpenConsole()
OnErrorCall(@TestCrash())
RandomSeed(#SEED)
AUI::Init()
OpenTestWindow(0, #Wide, #High)
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : Zoom = 100
For i = 0 To #Count - 1
  With M(i)
    \x = 10 + (i % 3) * 130 : \y = 10 + (i / 3) * 80 : \w = 120 : \h = 60 : \text$ = RandomText() : \enabled = 1 : \rows = -Bool(i <> 11) : \value = -Bool(i = 11)
  EndWith
  Create(i) : Check(M(i)\handle, "Control " + Str(i) + " angelegt") : Apply(i, 1) ; das Zahlenfeld beginnt sonst beim kleinsten Wert
Next

For round = 1 To #Rounds
  steps = 1 + Random(12)
  For k = 1 To steps
    Change()
    If Random(3) = 0 : Pump(1) : EndIf ; manchmal wird zwischendurch gezeichnet, sonst mehreres auf einmal
  Next
  Look() : CopyMemory(*Image, *Kept, #Wide * #High * 4)
  InvalidateRect_(window, 0, 0) : Look()
  If Differs() And partial$ = "" : partial$ = " in Runde " + Str(round) + Differs() : EndIf

  old = view : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::ObjectFree(old)
  If Random(1) : AUI::ViewSetZoom(view, Zoom) : a = 1 : Else : a = 0 : EndIf ; vor oder nach den Controls ist gleich
  For i = 0 To #Count - 1 : Create(i) : For k = 1 To 7 : Apply(i, k) : Next : Next
  If a = 0 : AUI::ViewSetZoom(view, Zoom) : EndIf
  Look()
  If Differs() And fresh$ = "" : fresh$ = " in Runde " + Str(round) + Differs() : EndIf
Next
Check(Bool(Unexpected$ = ""), "keine Funktion scheitert", ": " + Unexpected$)
Check(Bool(partial$ = ""), Str(#Rounds) + " Runden: Teilweise gezeichnet ist es wie ganz neu gezeichnet", partial$)
Check(Bool(fresh$ = ""), Str(#Rounds) + " Runden: Umwege hinterlassen keine Spuren", fresh$)
AUI::ObjectFree(view)
CheckQuad(AUI::Shutdown(), 0, "Shutdown ohne Lecks")
TestEnd()
