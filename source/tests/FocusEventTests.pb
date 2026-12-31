; FocusEventTests.pb - prüft #Event_Focus: jeder Weg des Benutzers, alles, was das Programm tut, Gadgets, zweite View, zweites Fenster
;
; Welches Ereignis richtig ist, steht in der Tabelle unter "Entschieden in M30" in PLAN.md. Den Wechsel durch einen Screenreader
; prüft AccessFormTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Events.pbi"

Structure Item : handle.i : x.l : y.l : after$ : EndStructure
Global ThreadResult, freeing, locking, hiding, gadget, NewList Item.Item()

Procedure ForeignThread(handle)
  ThreadResult = AUI::ViewEnableFocus(handle, 1) : If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

Procedure.l Draw(Control.i, *Info, Event.l, Value.l, X.f, Y.f) : EndProcedure

; Das Gadget verliert den Fokus, das läuft mitten in SetFocus
Procedure Lost()
  If freeing : AUI::ObjectFree(freeing) : freeing = 0 : EndIf
  If locking : AUI::ControlEnable(locking, 0) : locking = 0 : EndIf
  If hiding : AUI::ControlFocus(hiding) : hiding = 0 : EndIf
EndProcedure

; after$ = was ein Klick danach noch meldet
Procedure Add(handle, name$, x, y, after$ = "")
  Named(handle, name$) : AddElement(Item()) : Item()\handle = handle : Item()\x = x : Item()\y = y : If after$ : Item()\after$ = "," + after$ + " " + name$ : EndIf : ProcedureReturn handle
EndProcedure

Procedure Hold(first = 0, other = 0)
  Protected Dim board.a(255) : board(first) = $80 : board(other) = $80 : board(0) = 0 : SetKeyboardState_(@board(0))
EndProcedure
Procedure Post(message, key, flags = 1) : PostMessage_(GetFocus_(), message, key, flags) : Pump(1) : EndProcedure
Procedure AltKey(key)
  Hold(#VK_MENU) : Post(#WM_SYSKEYDOWN, #VK_MENU, 1 | 1 << 29) : Post(#WM_SYSKEYDOWN, key, 1 | 1 << 29) : Hold() : Post(#WM_KEYUP, #VK_MENU, 1 | 3 << 30)
EndProcedure
Procedure RightClick(x, y) : Mouse(view, #WM_RBUTTONDOWN, x, y) : Mouse(view, #WM_RBUTTONUP, x, y) : EndProcedure

Define second, far, farButton, other, a, b, c, d, tabs, page1, page2, inside, list, number, group1, group2, group3, label, target, i, k, n, m, ok, detail$, is$, expected$, thread, menu, known, now, combo, wait, inFar, held

; --- Fehler ---

OpenTestWindow(0, #W, #H) : ListenEvents()
CheckQuad(AUI::ViewEnableFocus(1, 1), 0, "ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
second = AUI::ViewCreate(WindowID(0), 0, #High, 200, 100) : gadget = StringGadget(1, 300, #High + 10, 100, 25, "")
a = AUI::ButtonCreate(view, 0, 0, 10, 10, "")
CheckQuad(AUI::ViewEnableFocus(4711, 1), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle")
CheckQuad(AUI::ViewEnableFocus(a, 1), 0, "ein Button") : CheckError(AUI::#ErrorCode_WrongType, "ein Button")
AUI::ObjectFree(a) : i = AUI::ViewCreate(WindowID(0), 0, 500, 10, 10) : AUI::ObjectFree(i) : CheckQuad(AUI::ViewEnableFocus(i, 1), 0, "freigegeben") : CheckError(AUI::#ErrorCode_InvalidHandle, "freigegeben")
thread = CreateThread(@ForeignThread(), view) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "nicht aus einem anderen Thread")

; --- Jede Art von Control ---

Add(AUI::ButtonCreate(view, 10, 10, 100, 30, "Button"), "Button", 60, 25, "Click")
Add(AUI::CheckboxCreate(view, 10, 50, 100, 30, "Checkbox"), "Checkbox", 20, 65, "Change")
Add(AUI::SwitchCreate(view, 10, 90, 100, 30, "Schalter"), "Schalter", 30, 105, "Change")
Add(AUI::KnobCreate(view, 10, 130, 40, 40, 0, 100), "Drehregler", 30, 150)
Add(AUI::TextFieldCreate(view, 10, 180, 100, 30, "Text"), "Textfeld", 60, 195)
Add(AUI::EditorCreate(view, 120, 10, 100, 60, "Text"), "Editor", 160, 30)
number = Add(AUI::NumberFieldCreate(view, 120, 80, 100, 30, 0, 100), "Zahl", 140, 95)
list = Add(AUI::ListCreate(view, 230, 10, 100, 80), "Liste", 270, 85) : AUI::ListAdd(list, "Eins") : AUI::ListAdd(list, "Zwei")
Add(AUI::CustomCreate(view, 340, 10, 80, 50, "Eigenes", AUI::#Role_General, @Draw(), 0), "Eigenes", 380, 30)

ForEach Item() : Click(Item()\x, Item()\y) : expected$ + Item()\after$ : Next : CheckAll(Mid(expected$, 2), "am Anfang ist es aus")
CheckQuad(AUI::ViewEnableFocus(view, 7), 1, "einschalten") : CheckError(0, "einschalten") : Click(Item()\x, Item()\y) : CheckAll("", "was schon da ist, meldet sich nicht nachträglich")
ForEach Item()
  Click(Item()\x, Item()\y) : detail$ = Names(Str(Item()\handle)) : CheckAll("Focus " + detail$ + Item()\after$, detail$ + ", Klick") : CheckQuad(AUI::ViewGetFocus(view), Item()\handle, detail$ + ", ViewGetFocus")
  Click(Item()\x, Item()\y) : is$ = TakeEvents() : Check(Bool(FindString(is$, "Focus") = 0), detail$ + ", noch ein Klick", ": " + is$)
Next
Click(560, 380) : CheckAll("", "Klick auf leere Fläche")

; --- Tab, in jeder Richtung einmal herum ---

FirstElement(Item()) : AUI::ControlFocus(Item()\handle) : CheckAll("", "ControlFocus")
While NextElement(Item()) : Key(#VK_TAB) : CheckAll("Focus " + Names(Str(Item()\handle)), "Tab") : Wend
While PreviousElement(Item()) : Key(#VK_TAB, #True) : CheckAll("Focus " + Names(Str(Item()\handle)), "Umschalt+Tab") : Wend

; --- Was das Programm tut, meldet nichts und wird trotzdem beachtet ---

ForEach Item() : AUI::ControlFocus(Item()\handle) : detail$ = Names(Str(Item()\handle)) : Click(Item()\x, Item()\y) : is$ = TakeEvents() : Check(Bool(FindString(is$, "Focus") = 0), detail$ + ", ControlFocus und dann ein Klick", ": " + is$) : Next
FirstElement(Item()) : a = Item()\handle : NextElement(Item()) : b = Item()\handle
AUI::ControlFocus(a) : AUI::ControlFocus(b) : Click(60, 25) : CheckAll("Focus Button,Click Button", "nach ControlFocus auf ein anderes")
AUI::ControlShow(a, 0) : CheckAll("", "versteckt") : CheckQuad(AUI::ViewGetFocus(view), b, "versteckt: der Fokus geht zum nächsten") : Key(#VK_TAB) : CheckAll("Focus Schalter", "von dort weiter") : AUI::ControlShow(a, 1)
AUI::ControlFocus(a) : AUI::ControlEnable(a, 0) : CheckAll("", "gesperrt") : CheckQuad(AUI::ViewGetFocus(view), b, "gesperrt") : Click(20, 65) : CheckAll("Change Checkbox", "er war schon dort") : AUI::ControlEnable(a, 1) : CheckAll("", "wieder frei")
c = Named(AUI::ButtonCreate(view, 340, 70, 80, 30, "Kurz"), "Kurz") : Click(380, 85) : CheckAll("Focus Kurz,Click Kurz", "vor der Freigabe") : AUI::ObjectFree(c) : CheckAll("", "freigegeben") : Click(380, 30) : CheckAll("", "das vorige hat ihn schon")

; --- Pfeiltasten im Optionsfeld ---

group1 = Named(AUI::OptionCreate(view, 440, 10, 80, 30, "A", 0), "A") : group2 = Named(AUI::OptionCreate(view, 440, 40, 80, 30, "B", group1), "B") : group3 = Named(AUI::OptionCreate(view, 440, 70, 80, 30, "C", group1), "C")
Click(450, 25) : CheckAll("Focus A,Change A", "Optionsfeld, Klick") : Key(#VK_DOWN) : CheckAll("Focus B,Change B", "Pfeil ab: zuerst der Fokus") : Key(#VK_LEFT) : CheckAll("Focus A,Change A", "Pfeil links") : AUI::ControlEnable(group2, 0) : AUI::ControlEnable(group3, 0) : Key(#VK_DOWN) : CheckAll("", "es gibt kein anderes") : AUI::ControlEnable(group2, 1) : AUI::ControlEnable(group3, 1)

; --- Reiter: gemeldet wird das Handle aus TabsCreate ---

tabs = Named(AUI::TabsCreate(view, 10, 220, 260, 150), "Reiter") : page1 = Named(AUI::TabsAdd(tabs, "Eins"), "Seite1") : page2 = Named(AUI::TabsAdd(tabs, "Zwei"), "Seite2") : inside = Named(AUI::ButtonCreate(page1, 10, 10, 80, 30, "Innen"), "Innen") : d = Named(AUI::TextFieldCreate(page2, 10, 10, 80, 30, ""), "Innen2") : TakeEvents()
Click(30, 238) : CheckAll("Focus Reiter", "Klick auf den gewählten Reiter") : Key(#VK_RIGHT) : CheckAll("Change Reiter", "von Reiter zu Reiter ist es dasselbe Control") : Key(#VK_HOME) : CheckAll("Change Reiter", "Pos1") : Key(#VK_TAB) : CheckAll("Focus Innen", "Tab in die Seite")
Key(#VK_TAB, #False, #True) : CheckAll("Focus Reiter,Change Reiter", "Strg+Tab") : AUI::ControlFocus(d) : Key(#VK_PRIOR, #False, #True) : CheckAll("Focus Reiter,Change Reiter", "Strg+Bild auf") : AUI::ControlFocus(inside) : AUI::ControlSetValue(tabs, 1) : CheckAll("", "das Programm wechselt die Seite") : CheckQuad(AUI::ViewGetFocus(view), tabs, "das Programm wechselt die Seite")
Key(#VK_LEFT) : CheckAll("Change Reiter", "danach war er schon dort") : AUI::ControlFocus(inside) : Click(30, 238) : CheckAll("Focus Reiter", "Klick aus der Seite auf ihren Reiter")
AUI::ControlFocus(inside) : AUI::ObjectFree(page1) : CheckAll("", "Seite mit dem Fokus freigegeben") : CheckQuad(AUI::ViewGetFocus(view), tabs, "Seite freigegeben") : Click(30, 238) : CheckAll("", "Klick auf den Reiter, der ihn schon hat") : AUI::ObjectFree(tabs) : CheckAll("", "Reiter freigegeben")

; --- Alt+Buchstabe und rechte Maustaste ---

AUI::ViewSetAccessKeys(view, 1) : label = AUI::LabelCreate(view, 10, 230, 80, 30, "&Name", 0) : target = Named(AUI::TextFieldCreate(view, 100, 230, 80, 30, ""), "Name") : c = Named(AUI::ButtonCreate(view, 200, 230, 80, 30, "&Sichern"), "Sichern") : AUI::ControlFocus(a)
AltKey('N') : CheckAll("Focus Name", "Alt+Buchstabe am Label") : AltKey('N') : CheckAll("", "noch einmal") : AltKey('S') : CheckAll("Focus Sichern,Click Sichern", "Alt+Buchstabe am Button") : SetFocus_(gadget) : AltKey('N') : CheckAll("Focus Name", "aus dem Gadget")
AUI::ControlFocus(a) : RightClick(60, 195) : Check(AUI::TestMenu(3, 1), "Kontextmenü des Textfelds") : Key(#VK_ESCAPE) : CheckAll("Focus Textfeld", "Rechtsklick ins Textfeld") : RightClick(270, 25) : CheckAll("", "Rechtsklick, der den Fokus nicht nimmt") : AUI::ListEnableMenu(list, 1) : RightClick(270, 25) : CheckAll("Focus Liste,Change Liste,Menu Liste", "Rechtsklick auf eine Zeile")

; --- Zahlenfeld: Der alte Wert zuerst ---

Click(140, 95) : AUI::TextFieldSelect(number, 0, -1) : Post(#WM_CHAR, '9') : Post(#WM_CHAR, '9') : Post(#WM_CHAR, '9') : TakeEvents() : Click(60, 25) : CheckAll("Change Zahl,Focus Button,Click Button", "Klick aus dem Zahlenfeld") : CheckQuad(AUI::ControlGetValue(number), 100, "übernommen")

; --- Gadget ---

SetFocus_(gadget) : CheckAll("", "zum Gadget") : CheckQuad(AUI::ViewGetFocus(view), 0, "zum Gadget") : Click(60, 25) : CheckAll("Focus Button,Click Button", "zurück auf dasselbe Control")
SetFocus_(gadget) : AUI::ControlFocus(a) : Click(60, 25) : CheckAll("Click Button", "zurück durch das Programm") : SetFocus_(gadget) : SetFocus_(window) : CheckAll("", "das Programm gibt dem Fenster den Fokus") : Click(60, 25) : CheckAll("Click Button", "und der Benutzer klickt dort")
SetActiveGadget(1) : CheckQuad(GetFocus_(), gadget, "SetActiveGadget") : Key(#VK_TAB) : is$ = Names(Str(AUI::ViewGetFocus(view)) + "") : If AUI::ViewGetFocus(view) = 0 : is$ = "Fenster " + Str(GetFocus_()) : EndIf : CheckAll("Focus " + is$, "Tab aus dem Gadget") : CheckQuad(GetFocus_(), window, "Tab aus dem Gadget")

; --- Zweite View ---

other = Named(AUI::ButtonCreate(second, 0, 0, 80, 30, "Andere"), "Andere") : AUI::ControlFocus(a) : TakeEvents()
Mouse(second, #WM_LBUTTONDOWN, 10, 10) : Mouse(second, #WM_LBUTTONUP, 10, 10) : CheckAll("Click Andere", "zu einer View, in der es aus ist") : Click(60, 25) : CheckAll("Focus Button,Click Button", "zurück")
AUI::ViewEnableFocus(second, 1) : Mouse(second, #WM_LBUTTONDOWN, 10, 10) : Mouse(second, #WM_LBUTTONUP, 10, 10) : CheckAll("Focus Andere,Click Andere", "zu einer View, in der es an ist") : AUI::ControlFocus(a) : Click(60, 25) : CheckAll("Click Button", "vom Programm zurück")

; --- Zweites Fenster: Rückkehr ist kein Wechsel ---

OpenTestWindow(1, 200, 100) : far = AUI::ViewCreate(WindowID(1), 0, 0, 200, 100) : farButton = Named(AUI::ButtonCreate(far, 0, 0, 80, 30, "Fern"), "Fern") : Named(AUI::ButtonCreate(far, 0, 40, 80, 30, "Fern2"), "Fern2") : AUI::ViewEnableFocus(far, 1)
SetActiveWindow_(WindowID(0)) : AUI::ControlFocus(a) : Pump() : TakeEvents()
For i = 0 To 1 ; mit und ohne eigenen Fokus im anderen Fenster
  SetActiveWindow_(WindowID(1)) : Pump() : If i : SetFocus_(AUI::ViewWindow(far)) : EndIf : CheckAll("", "ein anderes Fenster") : CheckQuad(AUI::ViewGetFocus(view), 0, "ein anderes Fenster") : SetActiveWindow_(WindowID(0)) : If GetFocus_() <> window : SetFocus_(window) : EndIf : CheckAll("", "Rückkehr") : CheckQuad(AUI::ViewGetFocus(view), a, "Rückkehr") : Click(60, 25) : CheckAll("Click Button", "Klick auf dasselbe Control")
  SetActiveWindow_(WindowID(1)) : Pump() : Click(60, 25) : CheckAll("Click Button", "Rückkehr mit einem Klick auf dasselbe") : SetActiveWindow_(WindowID(1)) : Pump() : Click(20, 65) : CheckAll("Focus Checkbox,Change Checkbox", "Rückkehr mit einem Klick auf ein anderes") : AUI::ControlFocus(a)
Next
SetActiveWindow_(WindowID(1)) : AUI::ControlShow(a, 0) : Pump() : SetActiveWindow_(WindowID(0)) : If GetFocus_() <> window : SetFocus_(window) : EndIf : CheckAll("", "inzwischen versteckt") : CheckQuad(AUI::ViewGetFocus(view), b, "inzwischen versteckt") : Click(20, 65) : CheckAll("Change Checkbox", "das nächste hatte ihn schon") : AUI::ControlShow(a, 1)
SetFocus_(gadget) : SetActiveWindow_(WindowID(1)) : Pump() : SetActiveWindow_(WindowID(0)) : SetFocus_(gadget) : Click(20, 65) : CheckAll("Focus Checkbox,Change Checkbox", "vom Gadget aus fort und zurück")
AUI::ControlFocus(b) : TakeEvents() : SetActiveWindow_(WindowID(1)) : Pump() : SetActiveWindow_(WindowID(0)) : SetFocus_(WindowID(0)) : Click(20, 65) : CheckAll("Change Checkbox", "zurück nur ins Programmfenster, dann ein Klick auf dasselbe Control")
SetFocus_(gadget) : SetActiveWindow_(WindowID(1)) : Pump() : SetActiveWindow_(WindowID(0)) : SetFocus_(WindowID(0)) : Click(20, 65) : CheckAll("Focus Checkbox,Change Checkbox", "vom Gadget aus fort, zurück nur ins Programmfenster")
For i = 0 To 1 ; erst verliert das Fenster die Tastatur, dann bekommt sie das Gadget: Die View erfährt davon erst, wenn der Benutzer wieder zu ihr kommt
  k = a : If i : k = b : EndIf : AUI::ControlFocus(k) : SetFocus_(0) : Pump() : SetActiveGadget(1) : CheckQuad(GetFocus_(), gadget, "erst niemand, dann das Gadget") : TakeEvents()
  If i : Click(20, 65) : CheckAll("Focus Checkbox,Change Checkbox", "danach ein Klick") : Else : Key(#VK_TAB) : CheckAll("Focus Button", "danach Tab") : EndIf
Next
Mouse(far, #WM_LBUTTONDOWN, 10, 50) : Mouse(far, #WM_LBUTTONUP, 10, 50) : CheckAll("Focus Fern2,Click Fern2", "Klick im anderen Fenster")
EnableWindow_(WindowID(0), 0) : EnableWindow_(window, 0) : TakeEvents() : AUI::ControlFocus(a) : Click(20, 65) : is$ = TakeEvents() : Check(Bool(FindString(is$, "Focus") = 0), "das Fenster nimmt ihn nicht an", ": " + is$) : EnableWindow_(window, 1) : EnableWindow_(WindowID(0), 1) : SetActiveWindow_(WindowID(0)) : AUI::ControlFocus(a) : TakeEvents()

; --- Mitten im Wechsel ändert das Programm etwas ---

BindGadgetEvent(1, @Lost(), #PB_EventType_LostFocus)
SetActiveGadget(1) : Pump() : c = Named(AUI::ButtonCreate(view, 340, 70, 80, 30, "Weg"), "Weg") : freeing = c : TakeEvents() : Click(380, 85) : CheckQuad(freeing, 0, "der Rückruf lief") : CheckAll("", "freigegeben, bevor er ankam")
SetActiveGadget(1) : Pump() : c = Named(AUI::ButtonCreate(view, 340, 70, 80, 30, "Zu"), "Zu") : locking = c : TakeEvents() : Click(380, 85) : CheckAll("", "gesperrt, bevor er ankam") : AUI::ObjectFree(c)
SetActiveGadget(1) : Pump() : hiding = b : TakeEvents() : Click(60, 25) : is$ = TakeEvents() : Check(Bool(FindString(is$, "Focus Checkbox") = 0), "das Programm ging woanders hin", ": " + is$) : UnbindGadgetEvent(1, @Lost(), #PB_EventType_LostFocus)

; --- Aus und wieder an ---

AUI::ControlFocus(a) : CheckQuad(AUI::ViewEnableFocus(view, 0), 1, "ausschalten") : Click(20, 65) : CheckAll("Change Checkbox", "ausgeschaltet") : AUI::ViewEnableFocus(view, 1) : Click(20, 65) : CheckAll("Change Checkbox", "wieder an, der Fokus war schon hier") : Click(60, 25) : CheckAll("Focus Button,Click Button", "wieder an")

; --- Zufällige Schritte gegen ein Modell ---
; known = was das Programm für das Control mit der Tastatur hält: 0, sobald ein Gadget oder die andere View sie hatte

RandomSeed(20261231) : AUI::ControlFocus(a) : known = a : TakeEvents() : ok = #True : n = ListSize(Item())
For i = 1 To 1500
  k = Random(9) : SelectElement(Item(), Random(n - 1)) : expected$ = "" : detail$ = "Schritt " + Str(i) + ", Art " + Str(k) + ", " + Names(Str(Item()\handle))
  Select k
    Case 0, 1, 2 : Click(Item()\x, Item()\y) : If known <> Item()\handle : expected$ = "Focus " + Names(Str(Item()\handle)) : EndIf : known = Item()\handle
    Case 3 : AUI::ControlFocus(Item()\handle) : known = Item()\handle
    Case 4 : SetActiveGadget(1) : known = 0
    Case 5 : Mouse(second, #WM_LBUTTONDOWN, 10, 10) : Mouse(second, #WM_LBUTTONUP, 10, 10) : known = 0
    Case 6 : SetActiveWindow_(WindowID(1)) : Pump(1) : SetActiveWindow_(WindowID(0)) : now = AUI::ViewGetFocus(view) : If now And known = 0 : known = now : EndIf
    Case 7 : If GetFocus_() = window : m = Random(1) : Key(#VK_TAB, m) : now = AUI::ViewGetFocus(view) : If now And now <> known : expected$ = "Focus " + Names(Str(now)) : known = now : ElseIf now = 0 : known = 0 : EndIf : EndIf
    Case 8 : AUI::ControlShow(Item()\handle, 0) : now = AUI::ViewGetFocus(view) : If now : known = now : ElseIf known = Item()\handle : known = AUI::TestFocus(view) : EndIf : AUI::ControlShow(Item()\handle, 1)
    Case 9 : AUI::ControlEnable(Item()\handle, 0) : now = AUI::ViewGetFocus(view) : If now : known = now : ElseIf known = Item()\handle : known = AUI::TestFocus(view) : EndIf : AUI::ControlEnable(Item()\handle, 1)
  EndSelect
  is$ = TakeEvents() : If expected$ = "" : ok = Bool(FindString(ReplaceString(is$, "Focus Andere", ""), "Focus") = 0) : Else : ok = Bool(FindString("," + is$ + ",", "," + expected$ + ",") And CountString(is$, "Focus") = 1) : EndIf
  If ok = 0 : detail$ + ": '" + is$ + "' statt '" + expected$ + "'" : Break : EndIf
Next
Check(ok, "1500 zufällige Schritte", " " + detail$)

AUI::ObjectFree(view) : AUI::ObjectFree(second) : AUI::ObjectFree(far) : Pump() : CheckQuad(AUI::Shutdown(), 0, "kein Leck") : CheckMask("ViewEnableFocus", 0, "ViewEnableFocus hält die ABI ein")
TestEnd()
