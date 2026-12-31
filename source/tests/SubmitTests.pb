; SubmitTests.pb - prüft #Event_Submit: Eingabetaste in Textfeld und Zahlenfeld, Halten, andere Controls, Tastenkürzel

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Events.pbi"

Global ThreadResult

Procedure ForeignThread(handle)
  ThreadResult = AUI::ViewEnableSubmit(handle, 1) : If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

; Hält Tasten für die folgenden Nachrichten
Procedure Hold(first = 0, other = 0)
  Protected Dim board.a(255) : board(first) = $80 : board(other) = $80 : board(0) = 0 : SetKeyboardState_(@board(0))
EndProcedure

Procedure Post(message, key, flags = 1) : PostMessage_(GetFocus_(), message, key, flags) : Pump(1) : EndProcedure

; Eine echte Eingabetaste: gedrückt, so oft wiederholt, losgelassen
Procedure Enter(repeats = 0)
  Protected i
  Post(#WM_KEYDOWN, #VK_RETURN) : For i = 1 To repeats : Post(#WM_KEYDOWN, #VK_RETURN, 1 | 1 << 30) : Next : Post(#WM_KEYUP, #VK_RETURN, 1 | 3 << 30)
EndProcedure

Procedure Type(text$)
  Protected i : For i = 1 To Len(text$) : Post(#WM_CHAR, Asc(Mid(text$, i, 1))) : Next
EndProcedure

Procedure.l Draw(Control.i, *Info, Event.l, Value.l, X.f, Y.f) : EndProcedure

Define field, password, locked, bare, number, editor, button, check, list, combo, slider, custom, second, other, i, k, n, ok, detail$, expected$, is$, value, thread, before, NewList All.i(), shortcut
Define Dim F.i(4)

; --- Fehler ---

OpenTestWindow(0, #W, #H) : ListenEvents()
CheckQuad(AUI::ViewEnableSubmit(1, 1), 0, "ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view) : second = AUI::ViewCreate(WindowID(0), 0, #High, 300, 100)
field = Named(AUI::TextFieldCreate(view, 10, 10, 150, 30, "Text"), "Feld")
CheckQuad(AUI::ViewEnableSubmit(4711, 1), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle")
CheckQuad(AUI::ViewEnableSubmit(field, 1), 0, "ein Feld") : CheckError(AUI::#ErrorCode_WrongType, "ein Feld")
i = AUI::ViewCreate(WindowID(0), 0, 500, 10, 10) : AUI::ObjectFree(i) : CheckQuad(AUI::ViewEnableSubmit(i, 1), 0, "freigegeben") : CheckError(AUI::#ErrorCode_InvalidHandle, "freigegeben")
thread = CreateThread(@ForeignThread(), view) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "nicht aus einem anderen Thread")

password = Named(AUI::TextFieldCreate(view, 10, 50, 150, 30, "geheim"), "Passwort") : AUI::TextFieldSetPassword(password, 1)
locked = Named(AUI::TextFieldCreate(view, 10, 90, 150, 30, "fest"), "Lesen") : AUI::TextFieldSetReadOnly(locked, 1)
bare = Named(AUI::TextFieldCreate(view, 10, 130, 150, 30, "ohne"), "Rahmenlos") : AUI::TextFieldSetFrame(bare, 0)
number = Named(AUI::NumberFieldCreate(view, 10, 170, 150, 30, 0, 100), "Zahl")
editor = Named(AUI::EditorCreate(view, 200, 10, 150, 80, "ab"), "Editor") : button = Named(AUI::ButtonCreate(view, 200, 100, 100, 30, "Button"), "Button") : check = Named(AUI::CheckboxCreate(view, 200, 140, 100, 30, "Kästchen"), "Kästchen")
list = Named(AUI::ListCreate(view, 400, 10, 150, 80), "Liste") : AUI::ListAdd(list, "Eins") : AUI::ControlSetValue(list, 0) : combo = Named(AUI::ComboCreate(view, 400, 100, 150, 30), "Combo") : AUI::ListAdd(combo, "Eins")
slider = Named(AUI::SliderCreate(view, 400, 140, 150, 30, 0, 100), "Slider") : custom = Named(AUI::CustomCreate(view, 400, 180, 50, 50, "Eigenes", AUI::#Role_General, @Draw(), 0), "Eigenes")
other = Named(AUI::TextFieldCreate(second, 10, 10, 100, 30, ""), "Zweite")
F(0) = field : F(1) = password : F(2) = locked : F(3) = bare : F(4) = number

; --- Aus: alles wie bisher ---

Hold() : TakeEvents()
For i = 0 To 4 : AUI::ControlFocus(F(i)) : Enter(2) : Next : CheckAll("", "am Anfang ist es aus")
CheckQuad(AUI::ViewEnableSubmit(view, 5), 1, "einschalten") : CheckError(0, "einschalten") : CheckAll("", "einschalten meldet nichts")

; --- Einmal je Tastendruck ---

For i = 0 To 4
  AUI::ControlFocus(F(i)) : detail$ = Names(Str(F(i)))
  is$ = AUI::ControlGetText(F(i)) : Enter() : CheckAll("Submit " + detail$, detail$) : Enter(5) : CheckAll("Submit " + detail$, detail$ + ", gehalten") : Enter() : Enter() : CheckAll("Submit " + detail$ + ",Submit " + detail$, detail$ + ", zweimal")
  Check(Bool(AUI::ControlGetText(F(i)) = is$), detail$ + ", der Text bleibt")
Next
AUI::ControlFocus(field) : Hold(#VK_SHIFT) : Enter() : CheckAll("Submit Feld", "Umschalt ändert nichts") : Hold(#VK_CONTROL) : Enter() : CheckAll("Submit Feld", "Strg ändert nichts")
Hold(#VK_CONTROL, #VK_MENU) : Enter() : CheckAll("", "AltGr") : AUI::ControlFocus(number) : Enter() : CheckAll("", "AltGr im Zahlenfeld") : AUI::ControlFocus(field) : Hold(#VK_MENU) : Post(#WM_SYSKEYDOWN, #VK_RETURN, 1 | 1 << 29) : CheckAll("", "Alt") : Hold()
Post(#WM_KEYDOWN, #VK_PROCESSKEY) : CheckAll("", "die Taste gehört der Eingabemethode") : Post(#WM_CHAR, 13) : CheckAll("", "WM_CHAR allein") : Post(#WM_KEYDOWN, #VK_F5) : Post(#WM_KEYDOWN, #VK_ESCAPE) : CheckAll("", "andere Tasten")

; Unten war die Taste schon vorher: Der Button löst aus, das Programm geht ins Feld, der Benutzer hält weiter
AUI::ControlFocus(button) : Post(#WM_KEYDOWN, #VK_RETURN) : CheckAll("Click Button", "Button") : AUI::ControlFocus(field) : For i = 1 To 3 : Post(#WM_KEYDOWN, #VK_RETURN, 1 | 1 << 30) : Next : CheckAll("", "sie war schon unten")

; --- Zahlenfeld: zuerst der Wert ---

AUI::ControlFocus(number) : AUI::ControlSetValue(number, 7) : AUI::TextFieldSelect(number, 0, -1) : Type("999") : TakeEvents() : Enter() : CheckAll("Change Zahl,Submit Zahl", "zu groß: der Wert ändert sich zuerst") : CheckQuad(AUI::ControlGetValue(number), 100, "zu groß")
AUI::TextFieldSelect(number, 0, -1) : Type("5") : CheckAll("Change Zahl", "beim Tippen") : Enter(3) : CheckAll("Submit Zahl", "der Wert stand schon fest") : AUI::TextFieldSelect(number, 0, -1) : Post(#WM_KEYDOWN, #VK_DELETE) : TakeEvents() : Enter() : CheckAll("Submit Zahl", "leer: der alte Wert kommt zurück") : Check(Bool(AUI::ControlGetText(number) = "5"), "leer")
AUI::TextFieldSelect(number, 0, -1) : Type("888") : TakeEvents() : Post(#WM_KEYDOWN, #VK_RETURN, 1 | 1 << 30) : CheckAll("Change Zahl", "gehalten übernimmt nur, wie bisher")
AUI::NumberFieldSetDecimals(number, 2) : AUI::ControlSetValue(number, 50) : AUI::TextFieldSelect(number, 0, -1) : Type("77") : TakeEvents() : Enter() : CheckAll("Change Zahl,Submit Zahl", "mit Nachkommastellen") : CheckQuad(AUI::ControlGetValue(number), 100, "mit Nachkommastellen")

; --- Andere Controls ---

AUI::ControlFocus(editor) : AUI::TextFieldSelect(editor, 1, 0) : Enter(1) : CheckAll("Change Editor,Change Editor", "Editor") : Check(Bool(AUI::ControlGetText(editor) = "a" + #LF$ + #LF$ + "b"), "im Editor zwei neue Zeilen")
AUI::ControlFocus(button) : Enter(2) : CheckAll("Click Button", "Button") : AUI::ControlFocus(list) : Enter(2) : CheckAll("Click Liste", "Liste")
AUI::ControlFocus(check) : Enter() : AUI::ControlFocus(combo) : Enter() : AUI::ControlFocus(slider) : Enter() : AUI::ControlFocus(custom) : Enter() : CheckAll("", "Kästchen, ComboBox, Slider und eigenes Control")
AUI::ControlFocus(field) : AUI::ControlFocus(combo) : Post(#WM_KEYDOWN, #VK_F4) : Check(AUI::TestPopup(0, 0), "aufgeklappt") : Enter() : CheckAll("", "die Klappliste behält sie") : Check(Bool(AUI::TestPopup(0, 0) = 0), "zugeklappt")
AUI::ControlFocus(field) : Post(#WM_CONTEXTMENU, GetFocus_(), -1) : Check(AUI::TestMenu(3, 1), "Kontextmenü") : Enter() : CheckAll("", "das Menü behält sie") : Post(#WM_KEYDOWN, #VK_ESCAPE) : CheckQuad(AUI::TestMenu(3, 1), 0, "Menü zu")

; --- Jede View für sich, jederzeit umschaltbar ---

AUI::ControlFocus(other) : Enter() : CheckAll("", "die andere View ist aus") : AUI::ViewEnableSubmit(second, 1) : Enter() : CheckAll("Submit Zweite", "die andere View") : CheckQuad(AUI::ViewEnableSubmit(view, 0), 1, "ausschalten") : Enter() : CheckAll("Submit Zweite", "nur eine ausgeschaltet")
AUI::ControlFocus(field) : Enter() : CheckAll("", "ausgeschaltet") : AUI::ViewEnableSubmit(view, 1) : Enter() : CheckAll("Submit Feld", "wieder an")

; Das Fenster bekommt die Taste weiter; hat es ein Kürzel dafür, erfährt das Feld nichts
AddKeyboardShortcut(0, #PB_Shortcut_Return, 99) : SetActiveWindow_(WindowID(0)) : AUI::ControlFocus(field) : TakeEvents() : Hold(#VK_RETURN) : PostMessage_(GetFocus_(), #WM_KEYDOWN, #VK_RETURN, 1)
For i = 1 To 50 : k = WindowEvent() : If k = #PB_Event_Menu And EventMenu() = 99 : shortcut + 1 : EndIf : Next : Hold() : CheckQuad(shortcut, 1, "Kürzel des Fensters") : CheckAll("", "Kürzel des Fensters geht vor") : RemoveKeyboardShortcut(0, #PB_Shortcut_All) : Enter() : CheckAll("Submit Feld", "ohne Kürzel")

; --- Zufällige Folgen: Je Druck genau eines, davor höchstens ein Change ---

AUI::NumberFieldSetDecimals(number, 0) : AUI::ControlSetValue(number, 5) : value = 5 : TakeEvents() : ok = #True : RandomSeed(20261231)
For i = 1 To 600
  k = Random(4) : AUI::ControlFocus(F(k)) : expected$ = ""
  If k = 4 And Random(1)
    n = Random(300) : AUI::TextFieldSelect(number, 0, -1) : Type(Str(n)) : TakeEvents() : If n > 100 : If AUI::ControlGetValue(number) <> 100 : expected$ = "Change Zahl," : EndIf : n = 100 : EndIf : value = n
  EndIf
  Enter(Random(3)) : expected$ + "Submit " + Names(Str(F(k))) : is$ = TakeEvents()
  If is$ <> expected$ Or AUI::ControlGetValue(number) <> value : ok = #False : detail$ = ": Schritt " + Str(i) + ", " + is$ + " statt " + expected$ + ", Wert " + Str(AUI::ControlGetValue(number)) : Break : EndIf
Next
Check(ok, "600 zufällige Schritte", detail$)

AUI::ObjectFree(view) : AUI::ObjectFree(second) : Pump() : CheckQuad(AUI::Shutdown(), 0, "kein Leck") : CheckMask("ViewEnableSubmit", 0, "ViewEnableSubmit hält die ABI ein")
TestEnd()
