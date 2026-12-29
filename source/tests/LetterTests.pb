; LetterTests.pb - prüft Alt+Buchstabe für Controls
;
; Die Tasten gehen durch die Warteschlange, nur so laufen sie durch den Hook. Ein Modell in PureBasic sagt bei
; zufälligen Controls in zwei Views voraus, wer den Fokus bekommt und was ausgelöst wird. Was ein Screenreader davon
; erfährt, steht in AccessLiveTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 60
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261224
CompilerEndIf

Enumeration : #KLabel : #KButton : #KCheck : #KSwitch : #KField : EndEnumeration
Structure Item : handle.i : kind.l : letter.l : usable.l : visible.l : value.l : view.l : EndStructure

Global Keys, Shortcut, second, window2, ThreadResult

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

; Hält Alt für die folgenden Nachrichten
Procedure Hold(menuDown)
  Protected Dim board.a(255) : board(#VK_MENU) = menuDown * $80 : SetKeyboardState_(@board(0))
EndProcedure

Procedure Post(message, key, flags = 1) : PostMessage_(GetFocus_(), message, key, flags) : Pump(1) : EndProcedure
Procedure AltDown() : Hold(1) : Post(#WM_SYSKEYDOWN, #VK_MENU, 1 | 1 << 29) : EndProcedure
Procedure AltUp() : Hold(0) : Post(#WM_KEYUP, #VK_MENU, 1 | 3 << 30) : EndProcedure
Procedure AltKey(key) : AltDown() : Post(#WM_SYSKEYDOWN, key, 1 | 1 << 29) : AltUp() : EndProcedure

; Ein Zeichen, wie Windows es bei gehaltenem Alt schickt
Procedure AltChar(char, repeated = 0) : Hold(1) : Post(#WM_SYSCHAR, char, 1 | 1 << 29 | repeated << 30) : Hold(0) : EndProcedure

; Handle des Controls mit dem Tastaturfokus, 0 = keins
Procedure Focused()
  If GetFocus_() = window : ProcedureReturn AUI::TestFocus(view) : ElseIf second And GetFocus_() = window2 : ProcedureReturn AUI::TestFocus(second) : EndIf
EndProcedure

; Längster Strich in der Farbe der Beschriftung: "x,y,Länge" oder leer
Procedure.s Stroke(handle)
  Protected x, y, n, best, all$, color, left = AUI::TestGet(handle, 1), top = AUI::TestGet(handle, 2), right = AUI::TestGet(handle, 3), bottom = AUI::TestGet(handle, 4)
  Shot()
  For y = top To bottom - 1 : n = 0 : For x = left To right
    color = 0 : If x < right : color = Pixel(x, y) : EndIf
    If color = #Ink : n + 1 : Else : If n > 5 And n > best : best = n : all$ = Str(x - n - left) + "," + Str(y - top) + "," + Str(n) : EndIf : n = 0 : EndIf
  Next : Next : ProcedureReturn all$
EndProcedure

Procedure Callback(hwnd, message, wParam, lParam)
  If message = #WM_SYSCHAR : Keys + 1 : EndIf
  If message = #WM_SYSCOMMAND And wParam & $FFF0 = #SC_KEYMENU : ProcedureReturn 0 : EndIf ; sonst wartete Windows dort auf Tasten
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Procedure ForeignThread(dummy)
  ThreadResult = AUI::ViewSetAccessKeys(view, 1) : If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

; Wen das Modell für einen Buchstaben erwartet. press = 1: er wird auch ausgelöst
Procedure Expect(Array N.Item(1), count, letter, focus, *press.Long)
  Protected i, k, target, first, after, seen, hits, direct
  For i = 1 To count
    If N(i)\letter <> letter Or N(i)\usable = 0 Or N(i)\visible = 0 : Continue : EndIf
    target = i
    If N(i)\kind = #KLabel
      target = 0 : k = i + 1
      If k <= count And N(k)\view = N(i)\view And N(k)\usable And N(k)\visible
        While k <= count And N(k)\view = N(i)\view : If N(k)\usable And N(k)\visible And N(k)\kind <> #KLabel : target = k : Break : EndIf : k + 1 : Wend
      EndIf
    EndIf
    If target = 0 : Continue : EndIf
    hits + 1 : If first = 0 : first = target : direct = Bool(target = i) : EndIf
    If seen And after = 0 : after = target : EndIf : If target = focus : seen = 1 : EndIf
  Next
  *press\l = Bool(hits = 1 And direct)
  If hits > 1 And after : ProcedureReturn after : EndIf
  ProcedureReturn first
EndProcedure

Define a, b, c, d, e, f, g, i, j, k, x, y, count, focus, letter, ok = #True, detail$, thread, gadget, bar, menu, tabs, page, other, press.l, cues, plain$, text$, box.RECT, box2.RECT
Define Dim N.Item(40)
AUI::Init() : OpenTestWindow(0, #W, #H) : SetWindowCallback(@Callback())
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Pump()
Ground = AUI::ThemeBackground() : Ground = Red(Ground) << 16 | Green(Ground) << 8 | Blue(Ground)
SystemParametersInfo_($100A, 0, @cues, 0) ; SPI_GETKEYBOARDCUES: Der Benutzer will die Unterstriche immer sehen

; --- Aus: & ist ein gewöhnliches Zeichen ---

a = AUI::LabelCreate(view, 10, 10, 200, 30, "&Name", 0) : b = AUI::TextFieldCreate(view, 220, 10, 100, 30, "") : c = AUI::ButtonCreate(view, 10, 50, 200, 34, "&mmm && Co") : d = AUI::CheckboxCreate(view, 10, 90, 200, 30, "ma&g") : e = AUI::SwitchCreate(view, 10, 130, 200, 30, "&Über") : f = AUI::OptionCreate(view, 10, 170, 200, 30, "Weg &1", 0) : g = AUI::OptionCreate(view, 10, 210, 200, 30, "Weg &2", f)
CheckQuad(AUI::TestMenu(7, 0), 0, "kein Hook") : AUI::ControlFocus(b) : AltKey('M') : AltKey('G') : CheckEvents(0, 0, 0, "aus: nichts reagiert") : CheckQuad(Focused(), b, "aus: der Fokus bleibt") : CheckText(Stroke(c), "", "aus: kein Strich")
other = AUI::ButtonCreate(view, 220, 50, 200, 34, "x") : AUI::ControlSetText(c, "&") : AUI::ControlSetText(other, "") : Shot() : Ink(20, 55, 200, 80, #Fill, @box) : Check(Bool(box\right > box\left), "aus: ein & ist zu sehen") : AUI::ControlSetText(c, "&mmm && Co") : AUI::ObjectFree(other)

; --- An ---

CheckQuad(AUI::ViewSetAccessKeys(view, 5), 1, "ViewSetAccessKeys") : CheckQuad(AUI::TestMenu(7, 0), 1, "ein Hook") : CheckQuad(AUI::ViewSetAccessKeys(view, 1), 1, "zweimal schadet nicht") : CheckQuad(AUI::TestMenu(7, 0), 1, "immer noch einer")
CheckText(AUI::ControlGetText(c), "&mmm && Co", "ControlGetText liefert den Text mit &")
AltKey('M') : CheckEvents(1, AUI::#Event_Click, c, "Button") : CheckQuad(Focused(), c, "der Button hat den Fokus")
AltKey('N') : CheckEvents(0, 0, 0, "Label") : CheckQuad(Focused(), b, "das Feld hinter dem Label hat den Fokus") : CheckText(AUI::ControlGetText(b), "", "es bekommt kein Zeichen")
AltKey('G') : CheckEvents(1, AUI::#Event_Change, d, "Checkbox") : CheckQuad(AUI::ControlGetValue(d), 1, "Checkbox")
AltChar('ü') : CheckEvents(1, AUI::#Event_Change, e, "Umlaut, klein geschrieben") : CheckQuad(AUI::ControlGetValue(e), 1, "Schalter")
AltKey('2') : CheckEvents(1, AUI::#Event_Change, g, "Ziffer") : CheckQuad(AUI::ControlGetValue(g), 1, "Optionsfeld") : AltKey('2') : CheckEvents(0, 0, 0, "schon gewählt") : AltKey('1') : CheckEvents(1, AUI::#Event_Change, f, "das andere") : CheckQuad(AUI::ControlGetValue(g), 0, "das andere")
SetFocus_(WindowID(0)) : Pump() : Keys = 0 : AltKey('J') : CheckQuad(Keys, 1, "unbenutzt bekommt ihn das Fenster") : AltKey('M') : CheckEvents(1, AUI::#Event_Click, c, "Fokus im Fenster") : CheckQuad(Keys, 1, "benutzt erfährt es nichts davon")
AltKey('C') : CheckEvents(0, 0, 0, "&& ist kein Buchstabe") : AltKey('W') : CheckEvents(0, 0, 0, "ein Anfangsbuchstabe zählt nicht")
AltChar('m', 1) : CheckEvents(0, 0, 0, "gehaltene Taste") : AltChar(' ') : CheckEvents(0, 0, 0, "Leerzeichen")
Post(#WM_KEYDOWN, 'M') : CheckEvents(0, 0, 0, "ohne Alt")
AUI::ControlSetText(c, "Neu &x") : AltKey('M') : CheckEvents(0, 0, 0, "alter Text") : AltKey('X') : CheckEvents(1, AUI::#Event_Click, c, "neuer Text") : AUI::ControlSetText(c, "&mmm && Co")
AUI::ControlEnable(c, 0) : AltKey('M') : CheckEvents(0, 0, 0, "gesperrt") : AUI::ControlEnable(c, 1) : AUI::ControlShow(c, 0) : AltKey('M') : CheckEvents(0, 0, 0, "versteckt") : AUI::ControlShow(c, 1)
AUI::ControlFocus(c) : AUI::ControlEnable(b, 0) : AltKey('N') : CheckQuad(Focused(), c, "gesperrtes Feld hinter dem Label") : AUI::ControlEnable(b, 1) : AUI::ControlEnable(a, 0) : AltKey('N') : CheckQuad(Focused(), c, "gesperrtes Label") : AUI::ControlEnable(a, 1)

; --- Mehrere mit demselben Buchstaben, Seite eines Reiters, Label vor einer Gruppe ---

AUI::ControlSetText(d, "&mal") : AUI::ControlFocus(b) : AltKey('M') : CheckQuad(Focused(), c, "der erste von zweien") : AltKey('M') : CheckQuad(Focused(), d, "der zweite") : AltKey('M') : CheckQuad(Focused(), c, "reihum") : CheckEvents(0, 0, 0, "dabei wird nichts ausgelöst") : AUI::ControlSetText(d, "ma&g")
tabs = AUI::TabsCreate(view, 330, 100, 200, 150) : page = AUI::TabsAdd(tabs, "Eins") : x = AUI::ButtonCreate(page, 10, 10, 100, 30, "&Zu") : page = AUI::TabsAdd(tabs, "Zwei") : y = AUI::ButtonCreate(page, 10, 10, 100, 30, "&Zu")
AltKey('Z') : CheckEvents(1, AUI::#Event_Click, x, "nur die sichtbare Seite zählt") : AUI::ControlSetValue(tabs, 1) : AltKey('Z') : CheckEvents(1, AUI::#Event_Click, y, "jetzt die andere") : AUI::ObjectFree(tabs)
x = AUI::LabelCreate(view, 330, 100, 100, 30, "&Wahl", 0) : a = AUI::OptionCreate(view, 330, 130, 100, 30, "A", 0) : b = AUI::OptionCreate(view, 330, 160, 100, 30, "B", a) : AUI::ControlSetValue(b, 1) : AltKey('W') : CheckQuad(Focused(), b, "in einer Gruppe das gewählte") : CheckEvents(0, 0, 0, "Gruppe")
AUI::ObjectFree(a) : AUI::ObjectFree(b) : AltKey('W') : CheckEvents(0, 0, 0, "hinter dem Label ist nichts") : AUI::ObjectFree(x)
x = AUI::ScrollAreaCreate(view, 330, 100, 200, 100) : y = AUI::ButtonCreate(x, 10, 500, 100, 30, "&Tief") : AltKey('T') : CheckEvents(1, AUI::#Event_Click, y, "im Scrollbereich") : Check(Bool(AUI::ControlGetValue(x) > 0), "er scrollt dorthin") : AUI::ObjectFree(x)

; Zwischen Taste und Nachricht ändert sich etwas
Procedure Late(handle) : PostMessage_(window, #WM_USER + 5, handle, 1) : EndProcedure
AUI::ControlFocus(d) : Late(c) : AUI::ControlEnable(c, 0) : CheckEvents(0, 0, 0, "inzwischen gesperrt") : CheckQuad(Focused(), d, "inzwischen gesperrt") : AUI::ControlEnable(c, 1) : Late(c) : AUI::ControlShow(c, 0) : CheckEvents(0, 0, 0, "inzwischen versteckt") : AUI::ControlShow(c, 1) : Late(c) : CheckEvents(1, AUI::#Event_Click, c, "sonst nicht") : AUI::ControlFocus(d)

; --- Unterstriche ---

AUI::ControlSetText(c, "&mmm") : Pump() : ValidateRect_(window, 0) : AUI::ViewSetAccessKeys(view, 0) : Check(GetUpdateRect_(window, @box, 0), "ausgeschaltet zeichnet es neu") : Check(Bool(box\top >= 0 And box\bottom <= 240), "aber nur Beschriftungen", Edges(@box)) : AUI::ViewSetAccessKeys(view, 1) : Click(500, 350)
If cues = 0 : CheckText(Stroke(c), "", "ohne Alt kein Strich") : EndIf
AltDown() : text$ = Stroke(c) : AltUp() : Check(Bool(text$ <> ""), "mit Alt ein Strich", " " + text$) : CheckText(Stroke(c), text$, "er bleibt nach dem Loslassen")
AUI::ControlSetText(c, "m&mm") : plain$ = Stroke(c) : Check(Bool(StringField(plain$, 2, ",") = StringField(text$, 2, ",") And Abs(Val(StringField(plain$, 3, ",")) - Val(StringField(text$, 3, ","))) <= 1), "zweites Zeichen, gleiche Höhe und Länge", " " + plain$ + " und " + text$)
Check(Bool(Abs(Val(plain$) - Val(text$) - Val(StringField(text$, 3, ","))) <= 1), "es steht genau eine Breite weiter rechts", " " + plain$ + " und " + text$)
Ink(12, 52, 208, 82, #Fill, @box) : AUI::ViewSetAccessKeys(view, 0) : AUI::ControlSetText(c, "mmm") : Shot() : Ink(12, 52, 208, 82, #Fill, @box2) : CheckText(Str(box\left) + "," + Str(box\top) + "," + Str(box\right), Str(box2\left) + "," + Str(box2\top) + "," + Str(box2\right), "der Text steht so da wie ohne &") : AUI::ViewSetAccessKeys(view, 1)
x = AUI::LabelCreate(view, 330, 100, 60, 80, "aaaaaaa bbbbbb &mmmmm", AUI::#Label_Wrap) : AltDown() : AltUp() : text$ = Stroke(x) : Check(Bool(Val(text$) < 3 And Val(StringField(text$, 2, ",")) > 30), "umbrochenes Label: Strich in der dritten Zeile", " " + text$) : AUI::ObjectFree(x)
x = AUI::LabelCreate(view, 330, 100, 40, 30, "aaaaaaaaaaaaaaaaaa&mmmm", 0) : CheckText(Stroke(x), "", "abgeschnittenes Zeichen: kein Strich") : AUI::ObjectFree(x)
AUI::ControlSetText(c, "&mmm") : Stroke(c) : Click(500, 350) : If cues = 0 : CheckText(Stroke(c), "", "nach einem Mausklick keiner mehr") : EndIf

; --- Fokus in einem Gadget, zweite View, Menüleiste, Tastenkürzel des Programms ---

gadget = StringGadget(#PB_Any, 700, 10, 100, 25, "") : SetActiveGadget(gadget) : Pump() : AltKey('M') : CheckEvents(1, AUI::#Event_Click, c, "Fokus im Gadget") : CheckQuad(Focused(), c, "danach hat ihn der Button")
second = AUI::ViewCreate(WindowID(0), 0, #High, #Wide, 100) : window2 = AUI::ViewWindow(second) : AUI::TestSetDpi(second, 96) : x = AUI::ButtonCreate(second, 10, 10, 100, 30, "&Quer") : AltKey('Q') : CheckEvents(0, 0, 0, "zweite View, aus") : AUI::ViewSetAccessKeys(second, 1) : AltKey('Q') : CheckEvents(1, AUI::#Event_Click, x, "zweite View") : CheckQuad(Focused(), x, "zweite View") : AltKey('M') : CheckEvents(1, AUI::#Event_Click, c, "und zurück")
AUI::ViewSetAccessKeys(view, 0) : AltKey('Q') : CheckEvents(1, AUI::#Event_Click, x, "die erste aus, die zweite geht") : AltKey('M') : CheckEvents(0, 0, 0, "die erste aus") : AUI::ViewSetAccessKeys(view, 1) : AltKey('J') : AltKey('Q') : CheckEvents(1, AUI::#Event_Click, x, "die erste wieder an") : AltKey('M') : CheckEvents(1, AUI::#Event_Click, c, "beide gehen")
HideWindow(0, 0) : ShowWindow_(window2, #SW_HIDE) : AltKey('Q') : CheckEvents(0, 0, 0, "unsichtbare View") : ShowWindow_(window2, #SW_SHOWNA) : EnableWindow_(window2, 0) : AltKey('Q') : CheckEvents(0, 0, 0, "gesperrte View") : EnableWindow_(window2, 1) : AUI::ControlFocus(c)
bar = AUI::MenuBarCreate(second, 0, 50, 300, 30) : menu = AUI::MenuAddSub(bar, "&Mehr") : AUI::MenuAdd(menu, "&Quer") : AltKey('M') : CheckEvents(0, 0, 0, "die Menüleiste geht vor") : CheckQuad(AUI::TestMenu(0, 0), 1, "die Menüleiste geht vor") : Post(#WM_KEYDOWN, #VK_ESCAPE) : Post(#WM_KEYDOWN, #VK_ESCAPE)
AltDown() : AltUp() : AltKey('G') : CheckEvents(1, AUI::#Event_Change, d, "aus der Leiste heraus") : CheckQuad(AUI::TestMenu(5, 0), 0, "sie ist verlassen") : AUI::ObjectFree(bar) : CheckQuad(AUI::TestMenu(7, 0), 1, "der Hook bleibt")
AddKeyboardShortcut(0, #PB_Shortcut_Alt | #PB_Shortcut_M, 7) : AltKey('M') : CheckEvents(0, 0, 0, "Tastenkürzel des Programms gehen vor") : RemoveKeyboardShortcut(0, #PB_Shortcut_All)
Keys = 0 : SetActiveGadget(gadget) : AltKey('J') : CheckQuad(Keys, 0, "unbenutzt: das Gadget behält die Taste") : AUI::ObjectFree(second) : second = 0 : AltKey('M') : CheckEvents(1, AUI::#Event_Click, c, "nach der Freigabe der zweiten View")

; --- Zufällige Controls gegen das Modell ---

AUI::ObjectFree(view) : CheckQuad(AUI::TestMenu(7, 0), 0, "mit der View ist der Hook weg") : RandomSeed(#SEED)
For j = 1 To #ROUNDS
  view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, 300) : window = AUI::ViewWindow(view) : second = AUI::ViewCreate(WindowID(0), 0, 300, #Wide, 300) : window2 = AUI::ViewWindow(second)
  If Random(1) : AUI::ViewSetAccessKeys(view, 1) : AUI::ViewSetAccessKeys(second, 1) : EndIf
  count = 6 + Random(18)
  For i = 1 To count
    N(i)\view = Bool(i > count / 2) : a = view : If N(i)\view : a = second : EndIf : N(i)\kind = Random(4) : N(i)\letter = 0 : N(i)\value = 0 : text$ = "zz" : x = 10 + (i % 5) * 100 : y = 10 + (i / 5) * 35
    If N(i)\kind <> #KField And Random(4) : N(i)\letter = 'a' + Random(5) : text$ = Left("zzz", Random(3)) + "&" + Chr(N(i)\letter) + "z" : EndIf
    Select N(i)\kind : Case #KLabel : b = AUI::LabelCreate(a, x, y, 90, 30, text$, 0) : Case #KButton : b = AUI::ButtonCreate(a, x, y, 90, 30, text$) : Case #KCheck : b = AUI::CheckboxCreate(a, x, y, 90, 30, text$) : Case #KSwitch : b = AUI::SwitchCreate(a, x, y, 90, 30, text$) : Case #KField : b = AUI::TextFieldCreate(a, x, y, 90, 30, "") : EndSelect
    N(i)\handle = b : N(i)\usable = Bool(Random(6)) : N(i)\visible = Bool(Random(6)) : AUI::ControlEnable(b, N(i)\usable) : AUI::ControlShow(b, N(i)\visible)
  Next
  AUI::ViewSetAccessKeys(view, 1) : AUI::ViewSetAccessKeys(second, 1) : SetFocus_(WindowID(0)) : focus = 0 : Pump() : Clicks = 0
  For i = 1 To 25
    letter = 'a' + Random(6) : k = Expect(N(), count, letter, focus, @press) : If Random(1) : AltKey(letter - 32) : Else : AltChar(letter) : EndIf
    If k : focus = k : EndIf : x = 0 : a = 0 : If focus : a = N(focus)\handle : EndIf
    If k And press : x = 1 : If N(k)\kind <> #KButton : N(k)\value ! 1 : EndIf : EndIf
    If Focused() <> a Or Clicks <> x Or (x And ClickHandle <> a) : ok = #False : EndIf
    If k And N(k)\kind <> #KButton And N(k)\kind <> #KField And AUI::ControlGetValue(N(k)\handle) <> N(k)\value : ok = #False : EndIf
    If ok = #False : detail$ = ": Runde " + Str(j) + ", Schritt " + Str(i) + ", " + Chr(letter) + ", erwartet Nr. " + Str(k) + ", " + Str(Clicks) + " Ereignisse" : Break 2 : EndIf : Clicks = 0
    If Random(7) = 0 : x = 1 + Random(count - 1) : If x <> focus : N(x)\usable ! 1 : AUI::ControlEnable(N(x)\handle, N(x)\usable) : EndIf : EndIf : If Random(9) = 0 : UpdateWindow_(window) : EndIf
  Next
  AUI::ObjectFree(view) : AUI::ObjectFree(second) : If AUI::TestMenu(7, 0) : ok = #False : detail$ = ": Hook nach Runde " + Str(j) : Break : EndIf
Next
Check(ok, Str(#ROUNDS * 25) + " zufällige Tasten gleich Modell", detail$) : second = 0 : Pump() : Clicks = 0

; --- Fehler, Speichermangel, Lecks ---

view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : a = AUI::ButtonCreate(view, 10, 10, 100, 30, "&Los")
CheckQuad(AUI::ViewSetAccessKeys(0, 1), 0, "kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "kein Handle") : CheckQuad(AUI::ViewSetAccessKeys(a, 1), 0, "ein Control") : CheckError(AUI::#ErrorCode_WrongType, "ein Control")
thread = CreateThread(@ForeignThread(), 0) : If thread : WaitThread(thread) : EndIf : CheckQuad(ThreadResult, 0, "fremder Thread")
CheckQuad(AUI::ViewSetAccessKeys(view, 1) + AUI::LastError(), 1, "danach ohne Fehler") : ok = #True : text$ = AUI::ControlGetText(a)
For i = 1 To 6 : AUI::TestFailAlloc(i) : k = AUI::ControlSetText(a, "&Neu") : AUI::TestFailAlloc(0) : x = AUI::LastError() : If k = 0 And (x <> AUI::#ErrorCode_OutOfMemory Or AUI::ControlGetText(a) <> text$) : ok = #False : EndIf : AUI::ControlSetText(a, text$) : Next : Check(ok, "Speichermangel: der alte Text bleibt")
AltKey('L') : CheckEvents(1, AUI::#Event_Click, a, "danach geht alles") : PostMessage_(window, #WM_USER + 5, a, 1) : AUI::ObjectFree(a) : CheckEvents(0, 0, 0, "zwischendurch freigegeben")
CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")
CheckAllFunctions("ControlGetX,ControlGetY,ControlGetWidth,ControlGetHeight,ControlGetVisible,ViewEnableZoom,Font,ViewSetZoom,ViewGetZoom,ViewGetFocus,Animation,Drop,Drag,TabsCount,TabsGet,TabsMove,TabsSet,TabsEnable,Custom,Paint,Path,Outline,NumberField,Knob,Group,ControlSet,ControlGet,ControlRe,Slider,Progress,TextFieldS,ImageCreate,Board,Picture,ErrorSet,Test,Row,Column,Layout,Version,Event,ViewResize,Theme,Combo,List,Table,MenuCreate,MenuShow,ScrollAreaSet,Editor,TextFieldReplace")
TestEnd()
