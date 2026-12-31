; LeaveTests.pb - prüft #Event_Leave: jeder Weg des Benutzers hinaus, alles, was das Programm tut, Gadgets, zweite View, zweites Fenster
;
; Welches Ereignis richtig ist, steht in der Tabelle unter "Entschieden in M31" in PLAN.md. Den Wechsel durch einen Screenreader
; prüft AccessFormTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Events.pbi"

Structure Item : handle.i : x.l : y.l : after$ : EndStructure
Global ThreadResult, freeing, locking, going, gadget, second, NewList Item.Item()

Procedure ForeignThread(handle)
  ThreadResult = AUI::ViewEnableLeave(handle, 1) : If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

Procedure.l Draw(Control.i, *Info, Event.l, Value.l, X.f, Y.f) : EndProcedure

; Das Gadget verliert den Fokus, das läuft mitten in SetFocus
Procedure Lost()
  If freeing : AUI::ObjectFree(freeing) : freeing = 0 : EndIf
  If locking : AUI::ControlEnable(locking, 0) : locking = 0 : EndIf
  If going : AUI::ControlFocus(going) : going = 0 : EndIf
EndProcedure

; after$ = was ein Klick danach noch meldet
Procedure Add(handle, name$, x, y, after$ = "")
  Named(handle, name$) : AddElement(Item()) : Item()\handle = handle : Item()\x = x : Item()\y = y : If after$ : Item()\after$ = "," + after$ + " " + name$ : EndIf : ProcedureReturn handle
EndProcedure

Procedure ClickSecond() : Mouse(second, #WM_LBUTTONDOWN, 10, 10) : Mouse(second, #WM_LBUTTONUP, 10, 10) : EndProcedure

; Ein echter Klick: Das Gadget holt sich den Fokus selbst
Procedure ClickGadget() : SendMessage_(gadget, #WM_LBUTTONDOWN, 1, 5 | 5 << 16) : SendMessage_(gadget, #WM_LBUTTONUP, 0, 5 | 5 << 16) : EndProcedure

; Kurz in ein anderes Fenster und zurück. PureBasic gibt den Fokus meistens selbst wieder dorthin, wo er war
Procedure Away() : SetActiveWindow_(WindowID(1)) : Pump(1) : EndProcedure
Procedure Back(handle) : SetActiveWindow_(WindowID(0)) : If GetFocus_() <> handle : SetFocus_(handle) : EndIf : Pump(1) : EndProcedure

Define other, far, farButton, a, b, c, d, field, number, list, tabs, page1, page2, inside, group1, group2, target, i, k, n, m, ok, held, now, was, thread, left$, name$, expected$, detail$, is$

; --- Fehler ---

OpenTestWindow(0, #W, #H) : ListenEvents()
CheckQuad(AUI::ViewEnableLeave(1, 1), 0, "ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
second = AUI::ViewCreate(WindowID(0), 0, #High, 200, 100) : gadget = StringGadget(1, 300, #High + 10, 100, 25, "")
a = AUI::ButtonCreate(view, 0, 0, 10, 10, "")
CheckQuad(AUI::ViewEnableLeave(4711, 1), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle")
CheckQuad(AUI::ViewEnableLeave(a, 1), 0, "ein Button") : CheckError(AUI::#ErrorCode_WrongType, "ein Button")
AUI::ObjectFree(a) : i = AUI::ViewCreate(WindowID(0), 0, 500, 10, 10) : AUI::ObjectFree(i) : CheckQuad(AUI::ViewEnableLeave(i, 1), 0, "freigegeben") : CheckError(AUI::#ErrorCode_InvalidHandle, "freigegeben")
thread = CreateThread(@ForeignThread(), view) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "nicht aus einem anderen Thread")

; --- Jede Art von Control ---

a = Add(AUI::ButtonCreate(view, 10, 10, 100, 30, "Button"), "Button", 60, 25, "Click")
b = Add(AUI::CheckboxCreate(view, 10, 50, 100, 30, "Checkbox"), "Checkbox", 20, 65, "Change")
Add(AUI::SwitchCreate(view, 10, 90, 100, 30, "Schalter"), "Schalter", 30, 105, "Change")
Add(AUI::KnobCreate(view, 10, 130, 40, 40, 0, 100), "Drehregler", 30, 150)
field = Add(AUI::TextFieldCreate(view, 10, 180, 100, 30, "Text"), "Textfeld", 60, 195)
Add(AUI::EditorCreate(view, 120, 10, 100, 60, "Text"), "Editor", 160, 30)
number = Add(AUI::NumberFieldCreate(view, 120, 80, 100, 30, 0, 100), "Zahl", 140, 95)
list = Add(AUI::ListCreate(view, 230, 10, 100, 80), "Liste", 270, 85) : AUI::ListAdd(list, "Eins") : AUI::ListAdd(list, "Zwei")
Add(AUI::CustomCreate(view, 340, 10, 80, 50, "Eigenes", AUI::#Role_General, @Draw(), 0), "Eigenes", 380, 30)

ForEach Item() : Click(Item()\x, Item()\y) : expected$ + Item()\after$ : Next : SetFocus_(gadget) : CheckAll(Mid(expected$, 2), "am Anfang ist es aus")
AUI::ControlFocus(field) : CheckQuad(AUI::ViewEnableLeave(view, 7), 1, "einschalten") : CheckError(0, "einschalten") : CheckAll("", "einschalten meldet nichts") : Click(60, 25) : CheckAll("Leave Textfeld,Click Button", "das Control von vorher zählt schon, ohne #Event_Focus") : AUI::ViewEnableFocus(view, 1)
name$ = "Eigenes" : LastElement(Item()) : Click(Item()\x, Item()\y) : TakeEvents()
ForEach Item()
  detail$ = Names(Str(Item()\handle)) : Click(Item()\x, Item()\y) : CheckAll("Leave " + name$ + ",Focus " + detail$ + Item()\after$, detail$ + ", Klick") : name$ = detail$
  Click(Item()\x, Item()\y) : is$ = TakeEvents() : Check(Bool(FindString(is$, "Leave") = 0), detail$ + ", noch ein Klick", ": " + is$)
Next
Click(560, 380) : CheckAll("", "Klick auf leere Fläche")

; --- Tab, in jeder Richtung einmal herum ---

FirstElement(Item()) : AUI::ControlFocus(Item()\handle) : CheckAll("", "ControlFocus") : name$ = Names(Str(Item()\handle))
While NextElement(Item()) : Key(#VK_TAB) : detail$ = Names(Str(Item()\handle)) : CheckAll("Leave " + name$ + ",Focus " + detail$, "Tab") : name$ = detail$ : Wend
While PreviousElement(Item()) : Key(#VK_TAB, #True) : detail$ = Names(Str(Item()\handle)) : CheckAll("Leave " + name$ + ",Focus " + detail$, "Umschalt+Tab") : name$ = detail$ : Wend

; --- Was das Programm tut, meldet nichts und wird trotzdem beachtet ---

AUI::ControlFocus(a) : AUI::ControlFocus(field) : CheckAll("", "ControlFocus von einem zum anderen") : Click(60, 25) : CheckAll("Leave Textfeld,Focus Button,Click Button", "danach verlässt er das zweite")
AUI::ControlShow(a, 0) : CheckAll("", "versteckt") : Key(#VK_TAB) : CheckAll("Leave Checkbox,Focus Schalter", "danach verlässt er das nächste") : AUI::ControlShow(a, 1)
AUI::ControlFocus(a) : AUI::ControlEnable(a, 0) : CheckAll("", "gesperrt") : SetFocus_(gadget) : CheckAll("Leave Checkbox", "danach geht er zum Gadget") : AUI::ControlEnable(a, 1) : CheckAll("", "wieder frei")
c = Named(AUI::ButtonCreate(view, 340, 70, 80, 30, "Kurz"), "Kurz") : AUI::ControlFocus(c) : AUI::ObjectFree(c) : CheckAll("", "freigegeben") : Click(60, 25) : CheckAll("Leave Eigenes,Focus Button,Click Button", "nach der Freigabe")
c = Named(AUI::ButtonCreate(view, 340, 70, 80, 30, "Kurz"), "Kurz") : AUI::ControlFocus(c) : AUI::LastError() : Click(60, 25) : AUI::ObjectFree(c) : CheckAll("Leave Kurz,Focus Button,Click Button", "freigegeben, bevor das Programm das Ereignis liest") : CheckQuad(AUI::ControlFocus(c), 0, "das Handle darin ist dann ungültig") : CheckError(AUI::#ErrorCode_InvalidHandle, "das Handle darin ist dann ungültig")

; --- Optionsfeld, Reiter, Alt+Buchstabe, rechte Maustaste ---

group1 = Named(AUI::OptionCreate(view, 440, 10, 80, 30, "A", 0), "A") : group2 = Named(AUI::OptionCreate(view, 440, 40, 80, 30, "B", group1), "B")
Click(450, 25) : CheckAll("Leave Button,Focus A,Change A", "Optionsfeld, Klick") : Key(#VK_DOWN) : CheckAll("Leave A,Focus B,Change B", "Pfeiltaste")
tabs = Named(AUI::TabsCreate(view, 10, 220, 260, 150), "Reiter") : page1 = AUI::TabsAdd(tabs, "Eins") : page2 = AUI::TabsAdd(tabs, "Zwei") : inside = Named(AUI::NumberFieldCreate(page1, 10, 10, 80, 30, 0, 100), "Innen") : AUI::ButtonCreate(page2, 10, 10, 80, 30, "") : TakeEvents()
Click(30, 238) : CheckAll("Leave B,Focus Reiter", "zum Reiter") : Key(#VK_RIGHT) : CheckAll("Change Reiter", "von Reiter zu Reiter verlässt er nichts") : Key(#VK_LEFT) : CheckAll("Change Reiter", "und zurück") : Key(#VK_TAB) : CheckAll("Leave Reiter,Focus Innen", "Tab in die Seite")
AUI::TextFieldSelect(inside, 0, -1) : Post(#WM_CHAR, '7') : TakeEvents() : Key(#VK_TAB, #False, #True) : CheckAll("Leave Innen,Focus Reiter,Change Reiter", "Strg+Tab aus der Seite") : CheckQuad(AUI::ControlGetValue(inside), 7, "die Zahl darin")
AUI::ControlSetValue(tabs, 0) : AUI::ControlFocus(inside) : AUI::ControlSetValue(tabs, 1) : CheckAll("", "das Programm wechselt die Seite") : Click(60, 25) : CheckAll("Leave Reiter,Focus Button,Click Button", "danach hatte ihn der Reiter")
AUI::ControlSetValue(tabs, 0) : AUI::ControlFocus(inside) : AUI::ObjectFree(page1) : CheckAll("", "Seite mit dem Fokus freigegeben") : Click(60, 25) : CheckAll("Leave Reiter,Focus Button,Click Button", "danach auch") : AUI::ObjectFree(tabs) : TakeEvents()
AUI::ViewSetAccessKeys(view, 1) : AUI::LabelCreate(view, 10, 230, 80, 30, "&Name", 0) : target = Named(AUI::TextFieldCreate(view, 100, 230, 80, 30, ""), "Name") : AltKey('N') : CheckAll("Leave Button,Focus Name", "Alt+Buchstabe") : AltKey('N') : CheckAll("", "noch einmal")
RightClick(60, 195) : Check(AUI::TestMenu(3, 1), "Kontextmenü") : Key(#VK_ESCAPE) : CheckAll("Leave Name,Focus Textfeld", "Rechtsklick ins Textfeld, das Menü selbst ist kein Verlassen") : AUI::ListEnableMenu(list, 1) : RightClick(270, 25) : CheckAll("Leave Textfeld,Focus Liste,Change Liste,Menu Liste", "Rechtsklick auf eine Zeile") : AUI::ListEnableMenu(list, 0)

; --- Gadget ---

AUI::ControlFocus(a) : ClickGadget() : CheckQuad(GetFocus_(), gadget, "Klick auf ein Gadget") : CheckAll("Leave Button", "Klick auf ein Gadget") : Click(60, 25) : CheckAll("Focus Button,Click Button", "zurück: verlassen hat er nur das Gadget")
SetActiveGadget(1) : CheckAll("Leave Button", "SetActiveGadget meldet sich auch") : SetFocus_(window) : CheckAll("", "das Programm gibt dem Fenster den Fokus") : SetActiveGadget(1) : CheckAll("Leave Button", "und er geht wieder")
AUI::ControlShow(a, 0) : AUI::ControlShow(a, 1) : AUI::ControlFocus(b) : CheckAll("", "das Programm holt ihn aus dem Gadget") : SetActiveGadget(1) : CheckAll("Leave Checkbox", "zuletzt war er dort")
LastElement(Item()) : AUI::ControlFocus(target) : TakeEvents() : Key(#VK_TAB) : CheckQuad(GetFocus_(), gadget, "Tab aus der View") : CheckAll("Leave Name", "Tab aus der View")

; --- Zahlenfeld: Der neue Wert zuerst ---

OpenTestWindow(1, 200, 100) : SetActiveWindow_(WindowID(0)) : Pump()
For i = 0 To 2
  AUI::ControlFocus(number) : AUI::ControlSetValue(number, 5) : AUI::TextFieldSelect(number, 0, -1) : Post(#WM_CHAR, '9') : Post(#WM_CHAR, '9') : Post(#WM_CHAR, '9') : TakeEvents()
  Select i
    Case 0 : Click(60, 25) : CheckAll("Change Zahl,Leave Zahl,Focus Button,Click Button", "Klick aus dem Zahlenfeld")
    Case 1 : ClickGadget() : CheckAll("Change Zahl,Leave Zahl", "aus dem Zahlenfeld zum Gadget")
    Case 2 : Away() : CheckAll("Change Zahl", "aus dem Zahlenfeld in ein anderes Fenster") : Back(window)
  EndSelect
  CheckQuad(AUI::ControlGetValue(number), 100, "übernommen " + Str(i))
Next

; --- Zweite View ---

other = Named(AUI::ButtonCreate(second, 0, 0, 80, 30, "Andere"), "Andere") : AUI::ControlFocus(a) : TakeEvents()
ClickSecond() : CheckAll("Leave Button,Click Andere", "zu einer View, in der es aus ist") : Click(60, 25) : CheckAll("Focus Button,Click Button", "zurück") : AUI::ViewEnableLeave(second, 1) : AUI::ViewEnableFocus(second, 1)
ClickSecond() : CheckAll("Leave Button,Focus Andere,Click Andere", "zu einer View, in der es an ist") : Click(60, 25) : CheckAll("Leave Andere,Focus Button,Click Button", "und zurück")
AUI::ControlFocus(other) : CheckAll("", "ControlFocus in die andere View") : AUI::ControlFocus(a) : CheckAll("", "ControlFocus zurück") : ClickSecond() : CheckAll("Leave Button,Focus Andere,Click Andere", "danach der Benutzer") : AUI::ControlFocus(a) : TakeEvents()

; --- Zweites Fenster ---

far = AUI::ViewCreate(WindowID(1), 0, 0, 200, 100) : farButton = Named(AUI::ButtonCreate(far, 0, 0, 80, 30, "Fern"), "Fern") : AUI::ViewEnableLeave(far, 1) : SetActiveWindow_(WindowID(0)) : AUI::ControlFocus(a) : Pump() : TakeEvents()
Away() : CheckAll("", "in ein anderes Fenster") : CheckQuad(AUI::ViewGetFocus(view), 0, "in ein anderes Fenster") : Back(window) : CheckAll("", "Rückkehr") : Click(20, 65) : CheckAll("Leave Button,Focus Checkbox,Change Checkbox", "nach der Rückkehr zählt es")
Away() : SetActiveWindow_(WindowID(0)) : Click(60, 25) : CheckAll("Leave Checkbox,Focus Button,Click Button", "Rückkehr mit einem Klick auf ein anderes") : Away() : SetActiveWindow_(WindowID(0)) : Click(60, 25) : CheckAll("Click Button", "Rückkehr mit einem Klick auf dasselbe")
Away() : SetActiveWindow_(WindowID(0)) : ClickGadget() : CheckAll("Leave Button", "Rückkehr mit einem Klick auf ein Gadget") : AUI::ControlFocus(a) : Away() : AUI::ControlShow(a, 0) : Back(window) : CheckAll("", "inzwischen versteckt") : Click(30, 105) : CheckAll("Leave Checkbox,Focus Schalter,Change Schalter", "das nächste hatte ihn") : AUI::ControlShow(a, 1)
SetActiveWindow_(WindowID(1)) : AUI::ControlFocus(farButton) : CheckAll("", "ControlFocus in das andere Fenster") : Back(window) : CheckAll("", "auch das andere Fenster verlässt er nicht")
SetActiveGadget(1) : TakeEvents() : AUI::ControlFocus(a) : AUI::ControlFocus(b) : SetActiveGadget(1) : TakeEvents() : AUI::ControlShow(b, 0) : AUI::ControlShow(b, 1) : Click(60, 25) : CheckAll("Focus Button,Click Button", "während das Gadget ihn hat, ist nichts zu verlassen")
SetActiveGadget(1) : TakeEvents() : AUI::ControlFocus(b) : SetActiveGadget(1) : TakeEvents() : AUI::ControlShow(b, 0) : SetFocus_(0) : SetFocus_(window) : AUI::ControlShow(b, 1) : was = AUI::ViewGetFocus(view) : TakeEvents() : Click(20, 65) : CheckAll("Leave " + Names(Str(was)) + ",Focus Checkbox,Change Checkbox", "was das Programm danach wählte, verlässt er")
AUI::ControlFocus(a) : SetFocus_(0) : Pump() : SetActiveGadget(1) : CheckAll("", "erst niemand, dann das Gadget: Die View erfährt es nicht") : Click(20, 65) : CheckAll("Leave Button,Focus Checkbox,Change Checkbox", "sie holt es nach, sobald er zurückkommt")
AUI::ControlFocus(a) : SetFocus_(0) : AUI::ControlShow(a, 0) : Click(30, 105) : CheckAll("Leave Checkbox,Focus Schalter,Change Schalter", "versteckt, während niemand die Tastatur hat: verlassen hat er das nächste") : AUI::ControlShow(a, 1)
AUI::ControlFocus(a) : SetFocus_(0) : Pump() : SetActiveGadget(1) : Click(60, 25) : CheckAll("Focus Button,Click Button", "zurück auf dasselbe") : Click(20, 65) : CheckAll("Leave Button,Focus Checkbox,Change Checkbox", "danach wieder wie immer")

; --- Mitten im Wechsel ändert das Programm etwas ---

BindGadgetEvent(1, @Lost(), #PB_EventType_LostFocus)
For i = 0 To 2
  SetActiveGadget(1) : Pump() : c = Named(AUI::ButtonCreate(view, 340, 70, 80, 30, "Weg"), "Weg") : If i = 0 : freeing = c : ElseIf i = 1 : locking = c : Else : going = b : EndIf : TakeEvents() : Click(380, 85) : is$ = TakeEvents() : Check(Bool(FindString(is$, "Leave") = 0), "mitten im Wechsel " + Str(i), ": " + is$)
  now = AUI::ViewGetFocus(view) : detail$ = Names(Str(now)) : Check(now, "eines hat ihn " + Str(i)) : SetActiveGadget(1) : CheckAll("Leave " + detail$, "das verlässt er " + Str(i)) : If i : AUI::ObjectFree(c) : EndIf
Next
UnbindGadgetEvent(1, @Lost(), #PB_EventType_LostFocus)

; --- Wofür es da ist: prüfen und zurückschicken ---

For i = 0 To 3
  AUI::ControlFocus(field) : TakeEvents() : ok = 0
  Select i
    Case 0 : Key(#VK_TAB) : Case 1 : ClickGadget() : Case 2 : ClickSecond() : Case 3 : Click(60, 25)
  EndSelect
  is$ = TakeEvents() : Check(Bool(CountString("," + is$ + ",", ",Leave Textfeld,") = 1), "prüfen " + Str(i), ": " + is$) : CheckQuad(AUI::ControlFocus(field), 1, "zurückschicken " + Str(i)) : CheckQuad(AUI::ViewGetFocus(view), field, "zurückgeschickt " + Str(i)) : CheckAll("", "das meldet nichts, also keine Schleife " + Str(i))
Next
AUI::ControlFocus(field) : TakeEvents() : Key(#VK_TAB) : is$ = TakeEvents() : Away() : Back(window) : CheckAll("", "ein Meldungsfenster dabei auch nicht")

; --- Aus und wieder an ---

AUI::ControlFocus(a) : CheckQuad(AUI::ViewEnableLeave(view, 0), 1, "ausschalten") : Click(20, 65) : CheckAll("Focus Checkbox,Change Checkbox", "ausgeschaltet") : AUI::ViewEnableLeave(view, 1) : Click(60, 25) : CheckAll("Leave Checkbox,Focus Button,Click Button", "wieder an")

; --- Zufällige Schritte gegen ein Modell ---
; held = das Control, das der Benutzer noch nicht verlassen hat, in beiden Views zusammen: 0, solange das Gadget den Fokus hat

RandomSeed(20270101) : AUI::ControlFocus(a) : held = a : TakeEvents() : ok = #True : n = ListSize(Item())
For i = 1 To 1500
  k = Random(10) : SelectElement(Item(), Random(n - 1)) : was = held : left$ = "" : detail$ = "Schritt " + Str(i) + ", Art " + Str(k) + ", " + Names(Str(Item()\handle)) + ", vorher " + Names(Str(held))
  Select k
    Case 0, 1, 2 : Click(Item()\x, Item()\y) : held = Item()\handle : If was And was <> held : left$ = Names(Str(was)) : EndIf
    Case 3 : AUI::ControlFocus(Item()\handle) : held = Item()\handle
    Case 4 : ClickGadget() : held = 0 : If was : left$ = Names(Str(was)) : EndIf
    Case 5 : ClickSecond() : held = other : If was And was <> held : left$ = Names(Str(was)) : EndIf
    Case 6 : now = GetFocus_() : Away() : Back(now)
    Case 7 : If GetFocus_() = window : m = Random(1) : Key(#VK_TAB, m) : held = AUI::ViewGetFocus(view) : If held = 0 And GetFocus_() = AUI::ViewWindow(second) : held = other : EndIf : If was <> held : left$ = Names(Str(was)) : EndIf : EndIf
    Case 8 : now = Bool(GetFocus_() = window) : AUI::ControlShow(Item()\handle, 0) : If now : held = AUI::ViewGetFocus(view) : EndIf : AUI::ControlShow(Item()\handle, 1)
    Case 9 : now = Bool(GetFocus_() = window) : AUI::ControlEnable(Item()\handle, 0) : If now : held = AUI::ViewGetFocus(view) : EndIf : AUI::ControlEnable(Item()\handle, 1)
    Case 10 : AUI::ControlFocus(other) : held = other
  EndSelect
  is$ = TakeEvents() : If left$ = "" : ok = Bool(FindString(is$, "Leave") = 0) : Else : ok = Bool(FindString("," + is$ + ",", ",Leave " + left$ + ",") And CountString(is$, "Leave") = 1) : EndIf
  m = FindString(is$, "Focus") : If m And m < FindString(is$, "Leave") : ok = #False : EndIf ; das Verlassen zuerst
  If ok = 0 : detail$ + ": '" + is$ + "' statt '" + left$ + "'" : Break : EndIf
Next
Check(ok, "1500 zufällige Schritte", " " + detail$)

AUI::ControlFocus(a) : TakeEvents() : AUI::ObjectFree(view) : CheckAll("", "View mit dem Fokus freigegeben") : AUI::ObjectFree(second) : AUI::ObjectFree(far) : Pump() : CheckQuad(AUI::Shutdown(), 0, "kein Leck") : CheckMask("ViewEnableLeave", 0, "ViewEnableLeave hält die ABI ein")
TestEnd()
