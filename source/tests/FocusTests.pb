; FocusTests.pb - prüft ViewGetFocus: jede Art von Control, Reiter, fremder Fokus, Menü und Klappliste, Rückrufe
;
; Was richtig ist, sagt zuerst Windows: Nur wenn GetFocus() das Fenster der View nennt, darf ein Handle kommen. Welches, weiß bei
; den zufälligen Eingaben ein Modell aus Rechtecken: der Klick trifft das Control an dieser Stelle.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

Structure Item
  handle.i
  name$
  x.l
  y.l
EndStructure

Global ThreadResult, second, custom, asked, Painted, freeing, NewList Item.Item()

Procedure ForeignThread(handle)
  ThreadResult = AUI::ViewGetFocus(handle)
  If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

Procedure.l Draw(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  If Event = AUI::#Custom_Paint : Painted + 1 : asked = AUI::ViewGetFocus(view) : EndIf
EndProcedure

; Das Gadget verliert den Fokus, das läuft mitten in SetFocus
Procedure Lost()
  If freeing : AUI::ObjectFree(freeing) : freeing = 0 : EndIf
EndProcedure

Procedure Add(handle, name$, x, y)
  Check(handle, name$ + " anlegen") : AddElement(Item()) : Item()\handle = handle : Item()\name$ = name$ : Item()\x = x : Item()\y = y
EndProcedure

Procedure CheckFocus(handle, name$)
  CheckQuad(AUI::ViewGetFocus(view), handle, name$) : CheckQuad(AUI::LastError(), 0, name$ + ", kein Fehler")
EndProcedure

Define i, k, n, a, b, c, tabs, page1, page2, inner, menu, thread, want, ok, detail$, other, gadget, before

OpenTestWindow(0, #W, #H)
CheckQuad(AUI::ViewGetFocus(1), 0, "ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
second = AUI::ViewCreate(WindowID(0), 0, #High, 200, 100) : gadget = StringGadget(1, 300, #High + 10, 100, 25, "")

; --- Fehler ---

a = AUI::ButtonCreate(view, 0, 0, 50, 20, "") : b = AUI::ScrollAreaCreate(view, 0, 30, 50, 20)
CheckQuad(AUI::ViewGetFocus(4711), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle")
CheckQuad(AUI::ViewGetFocus(0), 0, "Handle 0") : CheckError(AUI::#ErrorCode_InvalidHandle, "Handle 0")
CheckQuad(AUI::ViewGetFocus(a), 0, "Button") : CheckError(AUI::#ErrorCode_WrongType, "Button")
CheckQuad(AUI::ViewGetFocus(b), 0, "Scrollbereich") : CheckError(AUI::#ErrorCode_WrongType, "Scrollbereich")
thread = CreateThread(@ForeignThread(), view) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "fremder Thread")
CheckFocus(0, "am Anfang hat nichts den Fokus")
AUI::ControlFocus(a) : CheckFocus(a, "Button") : AUI::ObjectFree(a) : CheckFocus(0, "freigegeben, sonst ist nichts da") : AUI::ObjectFree(b)

; --- Jede Art von Control ---

Add(AUI::ButtonCreate(view, 10, 10, 100, 30, "Button"), "Button", 60, 25)
Add(AUI::CheckboxCreate(view, 10, 50, 100, 30, "Checkbox"), "Checkbox", 20, 65)
Add(AUI::SwitchCreate(view, 10, 90, 100, 30, "Schalter"), "Schalter", 30, 105)
Add(AUI::SliderCreate(view, 10, 130, 100, 30, 0, 100), "Slider", 60, 145)
Add(AUI::TextFieldCreate(view, 10, 170, 100, 30, "Text"), "Textfeld", 60, 185)
Add(AUI::TextFieldCreate(view, 10, 210, 100, 30, "Text"), "Textfeld ohne Rahmen", 60, 225) : AUI::TextFieldSetFrame(Item()\handle, 0)
Add(AUI::EditorCreate(view, 120, 10, 100, 60, "Text"), "Editor", 160, 30)
Add(AUI::EditorCreate(view, 120, 80, 100, 60, "Text"), "Editor ohne Rahmen", 160, 100) : AUI::TextFieldSetFrame(Item()\handle, 0)
Add(AUI::NumberFieldCreate(view, 120, 150, 100, 30, 0, 100), "Zahlenfeld", 150, 165)
Add(AUI::KnobCreate(view, 120, 190, 50, 50, 0, 100), "Drehregler", 145, 215)
Add(AUI::ListCreate(view, 230, 10, 100, 80), "Liste", 270, 20) : AUI::ListAdd(Item()\handle, "Zeile")
Add(AUI::TableCreate(view, 230, 100, 100, 80), "Tabelle", 270, 165)
Add(AUI::OptionCreate(view, 230, 190, 100, 30, "Option", 0), "Optionsfeld", 240, 205)
custom = AUI::CustomCreate(view, 340, 10, 80, 50, "Eigenes", AUI::#Role_Button, @Draw(), 0) : Add(custom, "eigenes Control", 380, 30)
ForEach Item()
  CheckQuad(AUI::ControlFocus(Item()\handle), 1, Item()\name$ + ", ControlFocus") : CheckFocus(Item()\handle, Item()\name$)
  SetFocus_(gadget) : CheckFocus(0, Item()\name$ + ", ein Gadget hat den Fokus") : SetFocus_(window) : CheckFocus(Item()\handle, Item()\name$ + ", zurück aus dem Gadget")
  SetFocus_(0) : CheckFocus(0, Item()\name$ + ", niemand hat ihn")
  Click(Item()\x, Item()\y) : CheckFocus(Item()\handle, Item()\name$ + ", Klick")
Next
Pump()

; Bei beliebigen Eingaben: ein Klick trifft das Control an der Stelle, Fokus außerhalb der View heißt 0
want = Item()\handle : ok = #True
For i = 1 To 600
  k = Random(5) : n = Random(ListSize(Item()) - 1) : SelectElement(Item(), n)
  Select k
    Case 0, 1 : Click(Item()\x, Item()\y) : want = Item()\handle : detail$ = "Klick auf " + Item()\name$
    Case 2 : AUI::ControlFocus(Item()\handle) : want = Item()\handle : detail$ = "ControlFocus " + Item()\name$
    Case 3 : SetFocus_(gadget) : detail$ = "Gadget"
    Case 4 : SetFocus_(window) : detail$ = "zurück"
    Case 5 : Click(500, 300) : If GetFocus_() = window : want = AUI::TestFocus(view) : EndIf : detail$ = "Klick ins Leere"
  EndSelect
  If GetFocus_() = window : b = want : Else : b = 0 : EndIf
  If AUI::ViewGetFocus(view) <> b : ok = #False : Break : EndIf
Next
Check(ok, "600 zufällige Wechsel wie im Modell", ": Versuch " + Str(i) + ", " + detail$)

; Tab geht durch alle, in jeder Richtung einmal herum
FirstElement(Item()) : AUI::ControlFocus(Item()\handle)
ForEach Item() : CheckFocus(Item()\handle, "Tab bis " + Item()\name$) : Key(#VK_TAB) : Next

; --- Verstecken, Sperren, Freigeben ---

a = AUI::TextFieldCreate(view, 340, 100, 80, 30, "") : AUI::ControlFocus(a) : AUI::ControlEnable(a, 0) : Check(Bool(AUI::ViewGetFocus(view) <> a), "gesperrt") : AUI::ControlEnable(a, 1)
AUI::ControlFocus(a) : AUI::ControlShow(a, 0) : Check(Bool(AUI::ViewGetFocus(view) <> a), "versteckt") : AUI::ControlShow(a, 1)
AUI::ControlFocus(a) : AUI::ObjectFree(a) : CheckFocus(AUI::TestFocus(view), "freigegeben") : Check(Bool(AUI::ViewGetFocus(view) <> a), "freigegeben, nicht mehr das alte Handle")

; --- Reiter: das Handle aus TabsCreate, auch wenn einer in einem anderen liegt ---

tabs = AUI::TabsCreate(view, 10, 250, 300, 150) : page1 = AUI::TabsAdd(tabs, "Eins") : page2 = AUI::TabsAdd(tabs, "Zwei") : a = AUI::ButtonCreate(page1, 5, 5, 50, 20, "") : inner = AUI::TabsCreate(page2, 0, 0, 200, 80) : b = AUI::ButtonCreate(AUI::TabsAdd(inner, "Innen"), 0, 0, 50, 20, "")
CheckQuad(AUI::ControlFocus(tabs), 1, "Fokus auf die Reiter") : CheckFocus(tabs, "Reiter") : Check(Bool(AUI::TestFocus(view) <> tabs), "dahinter steht ein Teil, den das Programm nicht kennt")
CheckQuad(AUI::ControlFocus(AUI::ViewGetFocus(view)), 1, "ControlFocus nimmt das Handle wieder an")
Key(#VK_RIGHT) : CheckFocus(tabs, "Pfeil rechts") : CheckQuad(AUI::ControlGetValue(tabs), 1, "zweite Seite") : Key(#VK_TAB) : CheckFocus(inner, "Reiter in der Seite") : Key(#VK_TAB) : CheckFocus(b, "Control in den inneren Reitern")
AUI::ControlSetValue(tabs, 0) : CheckFocus(tabs, "die Seite mit dem Fokus verschwindet") : AUI::ControlFocus(a) : CheckFocus(a, "Control auf einer Seite")
Click(30, 268) : CheckFocus(tabs, "Klick auf den Reiter") : SetFocus_(gadget) : CheckFocus(0, "Reiter, ein Gadget hat den Fokus") : AUI::ControlFocus(tabs)
AUI::ObjectFree(page1) : c = AUI::ViewGetFocus(view) : CheckQuad(c, tabs, "seine Seite ist weg, der nächste Reiter hat ihn") : AUI::ObjectFree(tabs) : CheckQuad(AUI::ViewGetFocus(view), AUI::TestFocus(view), "Reiter weg") : Check(Bool(AUI::ViewGetFocus(view) <> tabs), "Reiter weg, nicht mehr ihr Handle")

; --- Scrollbereich, ComboBox und Menü ---

a = AUI::ScrollAreaCreate(view, 10, 250, 100, 60) : AUI::LabelCreate(a, 0, 0, 50, 300, "hoch", 0) : CheckQuad(AUI::ControlFocus(a), 1, "Scrollbereich ohne Inhalt für den Fokus") : CheckFocus(a, "Scrollbereich") : b = AUI::ButtonCreate(a, 0, 0, 50, 20, "") : AUI::ControlFocus(b) : CheckFocus(b, "Button im Scrollbereich")
c = AUI::ComboCreate(view, 120, 250, 100, 30) : AUI::ListAdd(c, "Eins") : AUI::ListAdd(c, "Zwei") : AUI::ControlFocus(c) : CheckFocus(c, "ComboBox") : Key(#VK_F4) : Check(AUI::TestPopup(0, 0), "aufgeklappt") : CheckFocus(c, "ComboBox, aufgeklappt") : Key(#VK_ESCAPE) : CheckFocus(c, "ComboBox, wieder zu")
menu = AUI::MenuCreate(view) : AUI::MenuAdd(menu, "Eintrag") : AUI::ControlFocus(b) : AUI::MenuShow(menu, b) : Check(AUI::TestMenu(3, 1), "Menü offen") : CheckFocus(b, "Menü offen") : Key(#VK_ESCAPE) : CheckFocus(b, "Menü zu")

; --- Zweite View: jede kennt nur ihren eigenen Fokus ---

other = AUI::ButtonCreate(second, 0, 0, 50, 20, "") : AUI::ControlFocus(other) : CheckFocus(0, "die andere View hat ihn") : CheckQuad(AUI::ViewGetFocus(second), other, "die andere View") : AUI::ControlFocus(b) : CheckFocus(b, "zurück") : CheckQuad(AUI::ViewGetFocus(second), 0, "die andere hat ihn nicht mehr")

; --- In Rückrufen ---

Painted = 0 : AUI::ControlFocus(custom) : AUI::CustomRedraw(custom) : Pump() : RedrawWindow_(window, 0, 0, #RDW_UPDATENOW) : Check(Painted, "gezeichnet") : CheckQuad(asked, custom, "gefragt beim Zeichnen")
SetFocus_(gadget) : AUI::CustomRedraw(custom) : RedrawWindow_(window, 0, 0, #RDW_UPDATENOW) : CheckQuad(asked, 0, "gefragt beim Zeichnen ohne Fokus")
BindGadgetEvent(1, @Lost(), #PB_EventType_LostFocus)
SetFocus_(window) : SetFocus_(gadget) : Pump() : a = AUI::TextFieldCreate(view, 340, 100, 80, 30, "") : freeing = a : AUI::ControlFocus(a) : Pump() : CheckQuad(freeing, 0, "im Rückruf freigegeben") : Check(Bool(AUI::ViewGetFocus(view) <> a), "nicht das freigegebene Handle")

before = AUI::TestCounter(0) : For i = 1 To 1000 : AUI::ViewGetFocus(view) : Next : CheckQuad(AUI::TestCounter(0), before, "die Abfrage belegt nichts")
AUI::ObjectFree(view) : CheckQuad(AUI::ViewGetFocus(view), 0, "View freigegeben") : CheckError(AUI::#ErrorCode_InvalidHandle, "View freigegeben")
CheckQuad(AUI::Shutdown(), 0, "kein Leck") : CheckMask("ViewGetFocus", 0, "ViewGetFocus hält die ABI ein")
TestEnd()
