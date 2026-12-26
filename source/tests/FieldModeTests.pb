; FieldModeTests.pb - prüft Passwortfeld, Schreibschutz und Kontextmenü des Textfelds
;
; Das Menü selbst prüft PopupTests.pb, hier geht es um seine Einträge. Die Zwischenablage ist wie in
; FieldTests.pb eine eigene.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#German = $407 : #English = $409
#Dot = $25CF

Import "user32.lib"
  CreateWindowStationW.i(name.i, flags.l, access.l, security.i)
EndImport
Import "kernel32.lib"
  SetThreadUILanguage.w(language.w)
EndImport
Import "imm32.lib"
  ImmGetContext.i(window.i)
  ImmReleaseContext.l(window.i, context.i)
EndImport

Global field, ThreadResult, KeysDown = -1, Menu$, MenuAt.POINT, Parent, Shut, ImeText$, ImePlaced, LockOnBlur

Procedure Hold(shift, control)
  Protected Dim state.a(255), keys = shift | control << 1
  If keys = KeysDown : ProcedureReturn : EndIf
  KeysDown = keys : state(#VK_SHIFT) = shift * $80 : state(#VK_CONTROL) = control * $80
  SetKeyboardState_(@state(0))
EndProcedure

Procedure Press(key, shift = #False, control = #False)
  Hold(shift, control) : SendMessage_(window, #WM_KEYDOWN, key, 1) : Hold(#False, #False)
EndProcedure

Procedure Type(text$)
  Protected i
  For i = 0 To Len(text$) - 1 : SendMessage_(window, #WM_CHAR, PeekU(@text$ + i * 2), 1) : Next
EndProcedure

Procedure.s U(hex$)
  Protected i, text$ = Space(CountString(hex$, " ") + 1)
  For i = 1 To Len(text$) : PokeU(@text$ + i * 2 - 2, Val("$" + StringField(hex$, i, " "))) : Next
  ProcedureReturn text$
EndProcedure

Procedure CheckField(text$, first, count, name$)
  Protected is$ = AUI::ControlGetText(field), a = AUI::TextFieldSelectionStart(field), b = AUI::TextFieldSelectionLength(field)
  Check(Bool(is$ = text$ And a = first And b = count), name$, ": '" + is$ + "' " + Str(a) + "+" + Str(b) + " statt '" + text$ + "' " + Str(first) + "+" + Str(count))
EndProcedure

Procedure Fill(text$, first = 0, count = 0)
  AUI::ControlSetText(field, text$) : AUI::TextFieldSelect(field, first, count) : Pump(1) : Clicks = 0
EndProcedure

Procedure CaretX()
  Protected point.POINT
  GetCaretPos_(@point) : ProcedureReturn point\x
EndProcedure

Procedure Look()
  SendMessage_(window, #WM_MOUSELEAVE, 0, 0) : Pump() : HideCaret_(window) : Capture(window, #Wide, #High) : ShowCaret_(window)
EndProcedure

Procedure HasIme()
  Protected context = ImmGetContext(window)
  If context : ImmReleaseContext(window, context) : EndIf
  ProcedureReturn Bool(context)
EndProcedure

; --- Nachgestellte Eingabemethode, ausführlicher in FieldTests.pb ---

Procedure.i MockGetContext(window)
  ProcedureReturn 77
EndProcedure

Procedure.l MockReleaseContext(window, context)
  ProcedureReturn 1
EndProcedure

Procedure.l MockGetString(context, what.l, *buffer, size.l)
  If what <> #GCS_COMPSTR And what <> #GCS_RESULTSTR : ProcedureReturn 0 : EndIf
  If *buffer : CopyMemory(@ImeText$, *buffer, Len(ImeText$) * 2) : EndIf
  ProcedureReturn Len(ImeText$) * 2
EndProcedure

Procedure.l MockNotify(context, action.l, index.l, value.l)
  ProcedureReturn 1
EndProcedure

Procedure.l MockPlace(context, *form)
  ImePlaced + 1 : ProcedureReturn 1
EndProcedure

; --- Menü ---

; Liest die Einträge des offenen Menüs, gesperrte stehen in Klammern
Procedure ReadMenu()
  Protected i = 17, item, text$, box.RECT, popup = AUI::TestPopup(view, 0)
  Menu$ = "" : If popup = 0 : ProcedureReturn : EndIf
  Repeat
    item = AUI::TestPopup(view, i) : i + 1 : If item = 0 : Break : EndIf
    text$ = AUI::ControlGetText(item) : If AUI::LastError() : text$ = "-" : ElseIf AUI::TestGet(item, 0) & 2 = 0 : text$ = "(" + text$ + ")" : EndIf
    Menu$ + ReplaceString(text$, Chr(9), " ") + "|"
  ForEver
  GetWindowRect_(popup, @box) : MenuAt\x = box\left : MenuAt\y = box\top : ScreenToClient_(window, @MenuAt)
EndProcedure

; Öffnet das Menü und wählt den Eintrag Nummer count, 0 = nur ansehen. Einen gesperrten klickt es an.
; x < 0 öffnet es mit der Tastatur. act = was das Programm tut, solange es offen ist
Procedure OpenMenu(count = 0, x = 250, act = 0)
  Protected point.POINT, i = 16, item, turn, popup
  If x < 0
    SendMessage_(window, #WM_CONTEXTMENU, window, -1)
  Else
    point\x = x : point\y = 115 : ClientToScreen_(window, @point)
    SendMessage_(window, #WM_CONTEXTMENU, window, (point\x & $FFFF) | (point\y & $FFFF) << 16)
  EndIf
  ReadMenu()
  Select act
    Case 1 : AUI::ObjectFree(field)
    Case 2 : AUI::ObjectFree(view)
    Case 3 : AUI::ControlEnable(field, #False)
    Case 4 : AUI::TextFieldSetReadOnly(field, #True)
    Case 5 : Shut = AUI::Shutdown() : ProcedureReturn
    Case 6 : Key(#VK_TAB)
  EndSelect
  popup = AUI::TestPopup(0, 0) : If popup = 0 : ProcedureReturn : EndIf
  If count = 0 : Key(#VK_ESCAPE) : Check(Bool(AUI::TestPopup(0, 0) = 0), "Escape schließt das Menü") : ProcedureReturn : EndIf
  While count : i + 1 : item = AUI::TestPopup(0, i) : AUI::ControlGetText(item) : If AUI::LastError() = 0 : count - 1 : EndIf : Wend
  If AUI::TestGet(item, 0) & 2
    Repeat : Key(#VK_DOWN) : turn + 1 : Until AUI::TestPopup(0, 1) = item Or turn > 9
    Key(#VK_RETURN)
  Else
    x = 60 | (AUI::TestGet(item, 2) + 5) << 16 : SendMessage_(popup, #WM_LBUTTONDOWN, 0, x) : SendMessage_(popup, #WM_LBUTTONUP, 0, x) : Key(#VK_ESCAPE)
  EndIf
EndProcedure

Procedure CheckMenu(expected$, name$)
  Check(Bool(Menu$ = expected$), name$, ": " + Menu$ + " statt " + expected$)
EndProcedure

; Das Programm bekommt, was die View nicht braucht
Procedure ParentMessage(window, message, wParam, lParam)
  If message = #WM_CONTEXTMENU : Parent + 1 : ProcedureReturn 0 : EndIf
  If LockOnBlur And message = #WM_COMMAND And wParam >> 16 = #EN_KILLFOCUS : LockOnBlur = 0 : AUI::ControlEnable(field, #False) : EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Procedure ForeignThread(handle)
  ThreadResult = AUI::TextFieldSetPassword(handle, 1) + AUI::TextFieldSetReadOnly(handle, 1)
EndProcedure

Procedure Start()
  Protected value
  AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
  value = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(value), Green(value), Red(value))
  field = AUI::TextFieldCreate(view, 100, 100, 300, 30, "") : AUI::ControlFocus(field) : Pump() : Clicks = 0
EndProcedure

Define i, j, k, n, a, b, c, x, ok, before, error, detail$, text$, dots$, thread, mutex, station, oldStation, Dim ime(6), *copy = AllocateMemory(#Wide * #High * 4)
Define smile$ = U("D83D DE00"), family$ = U("D83D DC68 200D D83D DC69 200D D83D DC67"), accent$ = "e" + Chr($301)
Dim Token$(9)
Token$(0) = "a" : Token$(1) = "ß" : Token$(2) = " " : Token$(3) = smile$ : Token$(4) = family$ : Token$(5) = accent$ : Token$(6) = Chr($6F22) : Token$(7) = Chr($634) : Token$(8) = "." : Token$(9) = U("D83D DC4B D83C DFFD")

; --- Fehler ---

OpenTestWindow(0, #W, #H) : SetWindowCallback(@ParentMessage(), 0)
CheckQuad(AUI::TextFieldSetPassword(1, 1) + AUI::TextFieldSetReadOnly(1, 1), 0, "ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init")
Start()
CheckQuad(AUI::TextFieldSetPassword(4711, 1), 0, "Passwort: falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "Passwort: falsches Handle")
CheckQuad(AUI::TextFieldSetReadOnly(4711, 1), 0, "Schreibschutz: falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "Schreibschutz: falsches Handle")
b = AUI::ButtonCreate(view, 100, 200, 100, 30, "Knopf")
CheckQuad(AUI::TextFieldSetPassword(b, 1), 0, "Passwort: Button") : CheckError(AUI::#ErrorCode_WrongType, "Passwort: Button")
CheckQuad(AUI::TextFieldSetReadOnly(b, 1), 0, "Schreibschutz: Button") : CheckError(AUI::#ErrorCode_WrongType, "Schreibschutz: Button")
thread = CreateThread(@ForeignThread(), field) : WaitThread(thread, 10000) : CheckQuad(ThreadResult, 0, "fremder Thread wird abgewiesen")

; --- Passwort ---

CheckQuad(HasIme(), 1, "normales Feld mit Eingabemethode")
Fill("Geheim") : Look() : CopyMemory(*Image, *copy, #Wide * #High * 4)
CheckQuad(AUI::TextFieldSetPassword(field, 5), 1, "TextFieldSetPassword") : CheckError(0, "TextFieldSetPassword") : CheckQuad(HasIme(), 0, "Passwort: keine Eingabemethode")
Look() : Check(Bool(CompareMemory(*Image, *copy, #Wide * #High * 4) = 0), "der Text ist nicht mehr zu sehen") : CheckField("Geheim", 0, 0, "ControlGetText liefert ihn weiter")
AUI::TextFieldSetPassword(field, 0) : Look() : Check(CompareMemory(*Image, *copy, #Wide * #High * 4), "abgeschaltet: wieder dasselbe Bild") : CheckQuad(HasIme(), 1, "und wieder mit Eingabemethode")
; Ein Punkt je Zeichen: dasselbe Bild wie ein normales Feld, in dem Punkte stehen
ok = #True : RandomSeed(20261224)
For i = 1 To 60
  text$ = "" : dots$ = "" : n = Random(12) : If i % 10 = 0 : n = 60 : EndIf
  For k = 1 To n : j = Random(9) : text$ + Token$(j) : Next
  Fill(text$) : a = 0 : k = -1 ; so viele Zeichen, wie der Cursor im normalen Feld zählt
  While AUI::TextFieldSelectionStart(field) <> k : k = AUI::TextFieldSelectionStart(field) : Press(#VK_RIGHT) : a + 1 : Wend
  dots$ = ReplaceString(Space(a - 1), " ", Chr(#Dot)) ; Arabisch neben einem langen Emoji zerlegt DirectWrite
  If FindString(text$, Token$(7)) = 0 And a - 1 <> n : ok = #False : detail$ + ": " + Str(a - 1) + " statt " + Str(n) + " Zeichen" : EndIf
  Fill(dots$, 0, i % 3) : Press(#VK_END, Bool(i & 1)) : x = CaretX() : Look() : CopyMemory(*Image, *copy, #Wide * #High * 4)
  AUI::ControlSetText(field, text$) : AUI::TextFieldSetPassword(field, 1) : Press(#VK_END, Bool(i & 1)) : Look()
  If CaretX() <> x Or CompareMemory(*Image, *copy, #Wide * #High * 4) = 0 : ok = #False : detail$ + ": Text " + Str(i) + " mit " + Str(CountString(dots$, Chr(#Dot))) + " Zeichen, Cursor " + Str(CaretX()) + " statt " + Str(x) : EndIf
  AUI::TextFieldSetPassword(field, 0)
Next
Check(ok, "60 Texte: ein Punkt je Zeichen, auch bei Emoji und Akzenten", detail$)
; Zeichengrenzen bleiben an denselben Stellen
ok = #True : detail$ = ""
For i = 1 To 200
  text$ = "" : For k = 0 To Random(8) : text$ + Token$(Random(9)) : Next : AUI::ControlSetText(field, text$)
  For k = 0 To Len(text$)
    n = Random(5) : AUI::TextFieldSetPassword(field, 0) : AUI::TextFieldSelect(field, k, n) : a = AUI::TextFieldSelectionStart(field) : j = AUI::TextFieldSelectionLength(field)
    AUI::TextFieldSetPassword(field, 1)
    If AUI::TextFieldSelectionStart(field) <> a Or AUI::TextFieldSelectionLength(field) <> j : ok = #False : detail$ = ": Umschalten ändert die Auswahl" : EndIf
    AUI::TextFieldSelect(field, k, n)
    If AUI::TextFieldSelectionStart(field) <> a Or AUI::TextFieldSelectionLength(field) <> j : ok = #False : detail$ = ": Stelle " + Str(k) + " in Text " + Str(i) : EndIf
  Next
Next
Check(ok, "200 Texte: Zeichengrenzen wie ohne Passwort", detail$)
AUI::TextFieldSetPassword(field, 1) : Fill("") : Type("ab c" + smile$ + accent$) : CheckField("ab c" + smile$ + accent$, 8, 0, "Tippen") : Pump() : CheckQuad(Clicks, 7, "Tippen meldet Änderungen") : Clicks = 0
Press(#VK_BACK) : Press(#VK_BACK) : CheckField("ab c", 4, 0, "Rücktaste löscht ganze Zeichen") : Fill("eins zwei. drei", 7)
Press(#VK_LEFT, #False, #True) : CheckField("eins zwei. drei", 0, 0, "Strg+Links verrät keine Wörter") : Press(#VK_RIGHT, #True, #True) : CheckField("eins zwei. drei", 0, 15, "Strg+Umschalt+Rechts auch nicht")
Fill("eins zwei. drei", 7) : Press(#VK_BACK, #False, #True) : CheckField("ei. drei", 0, 0, "Strg+Rücktaste löscht bis zum Anfang") : Press('Z', #False, #True) : CheckField("eins zwei. drei", 7, 0, "Rückgängig")
Fill("eins zwei. drei") : Mouse(view, #WM_LBUTTONDOWN, 130, 115) : Mouse(view, #WM_LBUTTONUP, 130, 115) : Mouse(view, #WM_LBUTTONDOWN, 130, 115) : Mouse(view, #WM_LBUTTONUP, 130, 115) : CheckField("eins zwei. drei", 0, 15, "Doppelklick wählt alles")
Fill("") : Type("eins zwei") : Press('Z', #False, #True) : CheckField("", 0, 0, "Rückgängig verrät keine Wörter") : AUI::TextFieldSetPassword(field, 0)
Type("eins zwei") : Press('Z', #False, #True) : CheckField("eins ", 5, 0, "im normalen Feld geht es wortweise") : AUI::TextFieldSetPassword(field, 1)
SendMessage_(window, #WM_IME_STARTCOMPOSITION, 0, 0) : SendMessage_(window, #WM_IME_COMPOSITION, 0, $800) : CheckField("eins ", 5, 0, "Nachrichten der Eingabemethode zählen nicht")
AUI::ControlFocus(b) : AUI::ControlFocus(field) : CheckQuad(HasIme(), 0, "auch nach einem Fokuswechsel keine Eingabemethode")
AUI::TestSetDpi(view, 192) : Press(#VK_END) : a = CaretX() : AUI::TestSetDpi(view, 96) : Check(Bool(Abs(a - CaretX() * 2) <= 3), "192 DPI", ": " + Str(a) + " und " + Str(CaretX()))
AUI::ControlSetText(field, Space(32767)) : AUI::TextFieldSelect(field, 0, -1) : CheckQuad(AUI::TextFieldSelectionLength(field), 32767, "volles Feld") : Fill("")

; --- Schreibschutz ---

AUI::TextFieldSetPassword(field, 0) : Fill("eins zwei", 9) : Type("x") : Pump() : Clicks = 0
CheckQuad(AUI::TextFieldSetReadOnly(field, 1), 1, "TextFieldSetReadOnly") : CheckQuad(HasIme(), 0, "Schreibschutz: keine Eingabemethode") : AUI::TextFieldSelect(field, 0, 4)
Type("y") : Press(#VK_BACK) : Press(#VK_DELETE) : Press('Z', #False, #True) : Press('Y', #False, #True) : CheckField("eins zweix", 0, 4, "keine Taste ändert den Text") : CheckEvents(0, 0, 0, "Schreibschutz")
SendMessage_(window, #WM_IME_COMPOSITION, 0, $800) : CheckField("eins zweix", 0, 4, "die Eingabemethode auch nicht")
Press(#VK_RIGHT) : Press(#VK_RIGHT, #True, #True) : CheckField("eins zweix", 4, 1, "Cursor und Auswahl gehen") : Look() : CheckPixel(103, 104, #FillDisabled, "Fläche grau") : CheckPixel(101, 115, #Accent, "Rahmen mit Fokus")
n = 0 : For i = 108 To 200 : For k = 104 To 126 : n + Bool(Pixel(i, k) = #Ink) : Next : Next : Check(n, "Text schwarz")
CheckQuad(AUI::ControlSetText(field, "neu"), 1, "das Programm darf") : CheckField("neu", 0, 0, "ControlSetText")
AUI::TextFieldSetPassword(field, 1) : Type("y") : CheckField("neu", 0, 0, "beides zugleich") : AUI::TextFieldSetReadOnly(field, 0) : CheckQuad(HasIme(), 0, "noch ein Passwort") : Type("y") : CheckField("yneu", 1, 0, "wieder frei")
AUI::TextFieldSetPassword(field, 0) : CheckQuad(HasIme(), 1, "wieder ein normales Feld") : Look() : CheckPixel(103, 104, #White, "Fläche weiß")
Fill("ab", 2) : Type("c") : AUI::TextFieldSetReadOnly(field, 1) : AUI::TextFieldSetReadOnly(field, 0) : Press('Z', #False, #True) : CheckField("ab", 2, 0, "der Verlauf bleibt erhalten")

; --- Eingabemethode ---

CopyMemory(AUI::TestImeTable(), @ime(0), 56)
PokeI(AUI::TestImeTable() + 8, @MockGetContext()) : PokeI(AUI::TestImeTable() + 16, @MockReleaseContext()) : PokeI(AUI::TestImeTable() + 24, @MockGetString())
PokeI(AUI::TestImeTable() + 32, @MockNotify()) : PokeI(AUI::TestImeTable() + 40, @MockPlace()) : PokeI(AUI::TestImeTable() + 48, @MockPlace())
ImeText$ = Chr($6F22)
For i = 0 To 1
  Fill("ab", 1) : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_COMPSTR) : CheckField("ab", 1, 0, "die Eingabe läuft noch")
  If i : AUI::TextFieldSetReadOnly(field, 1) : Else : AUI::TextFieldSetPassword(field, 1) : EndIf
  detail$ = StringField("Passwort,Schreibschutz", i + 1, ",") : text$ = "a" + ImeText$ + "b" : CheckField(text$, 2, 0, detail$ + " übernimmt die laufende Eingabe") : ImePlaced = 0
  SendMessage_(window, #WM_IME_STARTCOMPOSITION, 0, 0) : CheckQuad(ImePlaced, 0, detail$ + ": eine neue beginnt nicht") : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_COMPSTR | #GCS_RESULTSTR)
  CheckField(text$, 2, 0, detail$ + ": ein Ergebnis zählt nicht") : AUI::TextFieldSetPassword(field, 0) : AUI::TextFieldSetReadOnly(field, 0)
Next
Fill("ab", 1) : ImePlaced = 0 : SendMessage_(window, #WM_IME_STARTCOMPOSITION, 0, 0) : Check(ImePlaced, "im normalen Feld beginnt sie") : SendMessage_(window, #WM_IME_ENDCOMPOSITION, 0, 0)
CopyMemory(@ime(0), AUI::TestImeTable(), 56) : Pump() : Clicks = 0

; --- Speichermangel ---

For j = 0 To 1
  i = 0 : ok = #True : detail$ = ""
  Repeat
    i + 1 : Fill("Geheim", 2, 2) : Look() : CopyMemory(*Image, *copy, #Wide * #High * 4) : before = AUI::TestCounter(0)
    If j : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
    n = AUI::TextFieldSetPassword(field, 1) : error = AUI::LastError() : AUI::TestFailAlloc(0) : AUI::TestFailCom(0)
    If n = 0
      If error <> 6 + j Or AUI::TestCounter(0) <> before : ok = #False : detail$ = ": Fehlercode " + Str(error) + ", Blöcke " + Str(AUI::TestCounter(0) - before) : EndIf
      InvalidateRect_(window, 0, 0) : Look() : If CompareMemory(*Image, *copy, #Wide * #High * 4) = 0 : ok = #False : detail$ = ": Bild geändert" : EndIf
      AUI::ControlSetText(field, "") : Fill("Geheim", 2, 2) : Look() : If CompareMemory(*Image, *copy, #Wide * #High * 4) = 0 : ok = #False : detail$ = ": danach doch ein Passwortfeld" : EndIf
    EndIf
  Until n Or i > 40
  Check(Bool(ok And i > 4 And i < 40), StringField("Speichermangel,COM-Fehler", j + 1, ",") + " beim Umschalten", detail$ + " (" + Str(i) + ")")
  ; Beim Zeichnen darf der Text auch dann nicht kurz erscheinen
  Fill("Geheim") : Look() : CopyMemory(*Image, *copy, #Wide * #High * 4) : ok = #True : k = 0
  For i = 1 To 20
    AUI::ControlFocus(b) : AUI::ControlResize(field, 100, 100, 299, 30) : AUI::ControlResize(field, 100, 100, 300, 30) : AUI::ControlFocus(field)
    AUI::ControlResize(field, 100, 100, 299, 30) : Pump(1) : If j : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
    AUI::ControlResize(field, 100, 100, 300, 30) : SendMessage_(window, #WM_MOUSELEAVE, 0, 0) : InvalidateRect_(window, 0, 0) : UpdateWindow_(window) : AUI::TestFailAlloc(0) : AUI::TestFailCom(0)
    HideCaret_(window) : Capture(window, #Wide, #High) : ShowCaret_(window)
    For a = 100 + 8 To 390 : For n = 104 To 126
      x = PeekL(*copy + (n * #Wide + a) * 4) & $FFFFFF : If Pixel(a, n) <> #White And Pixel(a, n) <> x : ok = #False : EndIf
      k + Bool(Pixel(a, n) <> x)
    Next : Next
  Next
  Check(Bool(ok And k), StringField("Speichermangel,COM-Fehler", j + 1, ",") + " beim Zeichnen: Punkte oder nichts, nie der Text") : AUI::TextFieldSetPassword(field, 0) : Pump() : Clicks = 0
Next

; --- Kontextmenü ---

mutex = CreateMutex_(0, 0, "AsmUI-Test-Clipboard") : oldStation = GetProcessWindowStation_()
If WaitForSingleObject_(mutex, 15000) <> #WAIT_TIMEOUT : station = CreateWindowStationW(0, 0, $2000000, 0) : EndIf
If station And SetProcessWindowStation_(station)
  SetThreadUILanguage(#German) : ClearClipboard() : Fill("eins zwei", 0)
  OpenMenu(0, 390) : CheckMenu("(Rückgängig Strg+Z)|(Wiederholen Strg+Y)|-|(Ausschneiden Strg+X)|(Kopieren Strg+C)|(Einfügen Strg+V)|(Löschen Entf)|-|Alles markieren Strg+A|", "Menü ohne Auswahl")
  CheckField("eins zwei", 9, 0, "Rechtsklick setzt den Cursor") : CheckEvents(0, 0, 0, "Ansehen ändert nichts")
  Check(Bool(MenuAt\x >= 385 And MenuAt\x <= 395 And MenuAt\y >= 110 And MenuAt\y <= 120), "das Menü steht an der Maus", ": " + Str(MenuAt\x) + "," + Str(MenuAt\y))
  SetClipboardText("neu") : Type("x") : AUI::TextFieldSelect(field, 0, -1) : OpenMenu(0, 115)
  CheckMenu("Rückgängig Strg+Z|(Wiederholen Strg+Y)|-|Ausschneiden Strg+X|Kopieren Strg+C|Einfügen Strg+V|Löschen Entf|-|(Alles markieren Strg+A)|", "Menü mit Auswahl") : CheckField("eins zweix", 0, 10, "Rechtsklick in die Auswahl lässt sie stehen")
  AUI::TextFieldSelect(field, 0, 2) : OpenMenu(0, 390) : CheckField("eins zweix", 10, 0, "daneben hebt sie auf")
  AUI::TextFieldSelect(field, 5, 5) : OpenMenu(0, 112) : Check(Bool(AUI::TextFieldSelectionStart(field) < 3 And AUI::TextFieldSelectionLength(field) = 0), "links daneben auch")
  AUI::TextFieldSelect(field, 5, 2) : AUI::TestFailCom(1) : OpenMenu(0, 390) : AUI::TestFailCom(0) : CheckField("eins zweix", 5, 2, "Stelle nicht zu bestimmen: die Auswahl bleibt") : Check(Bool(Menu$ <> ""), "und das Menü kommt trotzdem") : AUI::TextFieldSelect(field, 10, 0)
  SetThreadUILanguage(#English) : OpenMenu(0, -1) : CheckMenu("Undo Ctrl+Z|(Redo Ctrl+Y)|-|(Cut Ctrl+X)|(Copy Ctrl+C)|Paste Ctrl+V|(Delete Del)|-|Select all Ctrl+A|", "Menü auf Englisch mit der Tastatur")
  Check(Bool(Abs(MenuAt\x - CaretX()) <= 5 And MenuAt\y > 115 And MenuAt\y < 135), "es steht unter dem Cursor", ": " + Str(MenuAt\x) + "," + Str(MenuAt\y)) : SetThreadUILanguage(#German) : Pump() : Clicks = 0
  ; Jeder Eintrag tut, was er sagt
  OpenMenu(1, -1) : CheckField("eins zwei", 9, 0, "Rückgängig") : CheckEvents(1, AUI::#Event_Change, field, "Rückgängig") : OpenMenu(2, -1) : CheckField("eins zweix", 10, 0, "Wiederholen")
  Fill("eins zwei", 0, 4) : OpenMenu(3, -1) : CheckField(" zwei", 0, 0, "Ausschneiden") : Check(Bool(GetClipboardText() = "eins"), "Ausschneiden füllt die Zwischenablage", ": " + GetClipboardText())
  Fill("abc", 1, 1) : OpenMenu(4, -1) : CheckField("abc", 1, 1, "Kopieren") : Check(Bool(GetClipboardText() = "b"), "Kopieren füllt die Zwischenablage")
  SetClipboardText("neu") : OpenMenu(5, -1) : CheckField("aneuc", 4, 0, "Einfügen") : Fill("abc", 1, 1) : OpenMenu(6, -1) : CheckField("ac", 1, 0, "Löschen") : OpenMenu(7, -1) : CheckField("ac", 0, 2, "Alles markieren")
  Fill("abc", 1, 1) : OpenMenu(2, -1) : CheckField("abc", 1, 1, "ein grauer Eintrag tut nichts")
  ; Passwort und Schreibschutz
  AUI::TextFieldSetPassword(field, 1) : Fill("abc", 0, 2) : OpenMenu(0, -1) : CheckMenu("(Rückgängig Strg+Z)|(Wiederholen Strg+Y)|-|(Ausschneiden Strg+X)|(Kopieren Strg+C)|Einfügen Strg+V|Löschen Entf|-|Alles markieren Strg+A|", "Menü im Passwortfeld")
  SetClipboardText("alt") : Press('C', #False, #True) : Press('X', #False, #True) : Press(#VK_INSERT, #False, #True) : Press(#VK_DELETE, #True) : Check(Bool(GetClipboardText() = "alt"), "Passwort: nichts kommt in die Zwischenablage", ": " + GetClipboardText()) : CheckField("abc", 0, 2, "Passwort: Ausschneiden ändert nichts")
  Press('V', #False, #True) : CheckField("altc", 3, 0, "Passwort: Einfügen geht") : AUI::TextFieldSetPassword(field, 0) : Fill("abc", 1) : Type("x") : AUI::TextFieldSetReadOnly(field, 1) : AUI::TextFieldSelect(field, 0, 2)
  OpenMenu(0, -1) : CheckMenu("(Rückgängig Strg+Z)|(Wiederholen Strg+Y)|-|(Ausschneiden Strg+X)|Kopieren Strg+C|(Einfügen Strg+V)|(Löschen Entf)|-|Alles markieren Strg+A|", "Menü mit Schreibschutz")
  Press('X', #False, #True) : Press('V', #False, #True) : Press(#VK_INSERT, #True) : Check(Bool(GetClipboardText() = "alt"), "Schreibschutz: Ausschneiden tut gar nichts") : CheckField("axbc", 0, 2, "Schreibschutz: Einfügen auch nicht")
  Press('C', #False, #True) : Check(Bool(GetClipboardText() = "ax"), "Schreibschutz: Kopieren geht") : AUI::TextFieldSetReadOnly(field, 0)
  ; Fokus, andere Controls
  Fill("abc") : AUI::ControlFocus(b) : OpenMenu(0, 390) : Check(Bool(Menu$ And AUI::TestFocus(view) = field), "Rechtsklick gibt dem Feld den Fokus") : CheckQuad(Parent, 0, "das Programm merkt davon nichts")
  Click(150, 215) : Pump() : Clicks = 0 : OpenMenu(0, -1) : Check(Bool(Menu$ = "" And Parent = 1), "ein Button hat keines, das Programm bekommt die Nachricht", ": " + Str(Parent))
  AUI::ControlEnable(field, #False) : OpenMenu(0, 390) : Check(Bool(Menu$ = "" And Parent = 2), "gesperrtes Feld auch") : AUI::ControlEnable(field, #True) : AUI::ControlFocus(field) : OpenMenu(0, 500) : CheckQuad(Parent, 3, "neben allen Controls auch")
  Hold(#True, #False) : Parent = 0 : SendMessage_(window, #WM_SYSKEYDOWN, #VK_F10, 1) : ReadMenu() : Key(#VK_ESCAPE) : Hold(#False, #False) : Check(Bool(Menu$ And Parent = 0), "Umschalt+F10 öffnet das Menü")
  ; Das Programm greift ein, solange das Menü offen ist
  Fill("abc", 0, 2) : OpenMenu(6, -1, 3) : CheckField("abc", 0, 2, "dabei gesperrt: nichts geschieht") : AUI::ControlEnable(field, #True) : AUI::ControlFocus(field)
  Fill("abc", 0, 2) : OpenMenu(6, -1, 4) : CheckField("abc", 0, 2, "dabei schreibgeschützt: nichts geschieht") : AUI::TextFieldSetReadOnly(field, 0)
  Fill("abc", 1, 1) : OpenMenu(6, -1, 6) : CheckQuad(AUI::TestFocus(view), field, "Tab im Menü wechselt nicht das Control") : CheckField("ac", 1, 0, "danach geht es im Menü weiter")
  Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), b, "nach dem Menü wechselt Tab wieder") : AUI::ControlFocus(field)
  StringGadget(1, 10, #High + 10, 100, 20, "") : SetActiveGadget(1) : LockOnBlur = 1 : OpenMenu(0, 390) : Check(Bool(Menu$ = "" And LockOnBlur = 0), "beim Fokuswechsel gesperrt: kein Menü") : FreeGadget(1) : AUI::ControlEnable(field, #True) : AUI::ControlFocus(field)
  OpenMenu(6, -1, 1) : Check(Bool(Menu$ And AUI::ObjectFree(field) = 0), "dabei freigegebenes Feld") : field = AUI::TextFieldCreate(view, 100, 100, 300, 30, "abc") : AUI::ControlFocus(field)
  OpenMenu(6, -1, 2) : Check(Bool(Menu$ And AUI::ObjectFree(view) = 0), "dabei freigegebene View") : CheckQuad(AUI::Shutdown(), 0, "danach kein Leck")
  Start() : Shut = -1 : OpenMenu(6, -1, 5) : CheckQuad(Shut, 0, "Shutdown bei offenem Menü ist erlaubt") : Start() : b = 0
  SetProcessWindowStation_(oldStation) : CloseWindowStation_(station)
Else
  Check(#False, "eigene Zwischenablage für den Test")
EndIf
ReleaseMutex_(mutex) : CloseHandle_(mutex)
For i = 1 To 100 : OpenMenu(0, -1) : If i = 5 : n = GetGuiResources_(GetCurrentProcess_(), 1) : EndIf : Next : k = GetGuiResources_(GetCurrentProcess_(), 1) : Check(Bool(k <= n + 3), "100 Menüs: nichts bleibt übrig", ": " + Str(n) + " und " + Str(k))

; --- Vom Programm ersetzen ---

AUI::ControlSetText(field, "eins zwei drei") : AUI::TextFieldSelect(field, 5, 4) : Pump() : Clicks = 0
CheckQuad(AUI::TextFieldReplace(field, "Köln 🙂"), 1, "ersetzen") : CheckQuad(AUI::LastError(), 0, "ohne Fehlercode") : CheckField("eins Köln 🙂 drei", 12, 0, "Auswahl ersetzt, Cursor dahinter") : CheckEvents(0, 0, 0, "kein Ereignis")
AUI::TextFieldReplace(field, "!") : AUI::TextFieldReplace(field, "?") : CheckField("eins Köln 🙂!? drei", 14, 0, "am Cursor eingefügt")
Press('Z', #False, #True) : CheckField("eins Köln 🙂! drei", 13, 0, "jeder Aufruf ist ein Schritt") : Press('Z', #False, #True) : Press('Z', #False, #True) : CheckField("eins zwei drei", 5, 4, "alles zurück, auch die Auswahl")
Press('Y', #False, #True) : CheckField("eins Köln 🙂 drei", 12, 0, "wiederholen") : Type("a") : Type("b") : AUI::TextFieldReplace(field, "c") : Type("d") : Press('Z', #False, #True) : CheckField("eins Köln 🙂abc drei", 15, 0, "Getipptes danach ist ein eigener Schritt")
Press('Z', #False, #True) : CheckField("eins Köln 🙂ab drei", 14, 0, "und davor auch")
AUI::TextFieldSelect(field, 0, 5) : CheckQuad(AUI::TextFieldReplace(field, ""), 1, "leerer Text") : CheckField("Köln 🙂ab drei", 0, 0, "löscht die Auswahl") : CheckQuad(AUI::TextFieldReplace(field, ""), 1, "nichts durch nichts") : CheckQuad(AUI::LastError(), 0, "ist kein Fehler") : Press('Z', #False, #True) : CheckField("eins Köln 🙂ab drei", 0, 5, "und kein Schritt")
AUI::ControlSetText(field, Chr($301) + "x") : AUI::TextFieldReplace(field, "e") : CheckField("e" + Chr($301) + "x", 2, 0, "der Cursor steht nicht mitten im Zeichen")
AUI::ControlSetText(field, "ab") : AUI::TextFieldSelect(field, 1, 0) : AUI::TextFieldReplace(field, "1" + #CRLF$ + "2" + #TAB$ + "3" + Chr(7)) : CheckField("a1 2 3b", 6, 0, "bereinigt wie bei ControlSetText")
AUI::ControlSetText(field, "ab") : AUI::TextFieldSelect(field, 1, 1) : AUI::TextFieldSetReadOnly(field, #True) : CheckQuad(AUI::TextFieldReplace(field, "c"), 1, "geht auch beim Nur-Lesen") : Pump() : Type("x") : CheckField("ac", 2, 0, "der Schutz bleibt") : AUI::TextFieldSetReadOnly(field, #False)
AUI::ControlSetText(field, Space(32767)) : AUI::TextFieldSelect(field, 1, 1) : CheckQuad(AUI::TextFieldReplace(field, "xy"), 0, "ein Zeichen zu viel") : CheckQuad(AUI::LastError(), AUI::#ErrorCode_TextTooLong, "Fehlercode dazu") : CheckQuad(Len(AUI::ControlGetText(field)) + AUI::TextFieldSelectionLength(field), 32767 + 1, "alles bleibt")
CheckQuad(AUI::TextFieldReplace(field, "x"), 1, "genau voll") : AUI::TextFieldSelect(field, 0, -1) : CheckQuad(AUI::TextFieldReplace(field, Space(32767 + 1)), 0, "Text allein zu lang") : CheckQuad(AUI::TextFieldReplace(field, Space(32767)), 1, "alles durch die größte Länge ersetzt")
AUI::TextFieldSetPassword(field, #True) : AUI::ControlSetText(field, "geheim") : AUI::TextFieldSelect(field, 0, 3) : CheckQuad(AUI::TextFieldReplace(field, "x"), 1, "Passwortfeld") : CheckField("xeim", 1, 0, "Passwortfeld") : AUI::TextFieldSetPassword(field, #False)
a = AUI::NumberFieldCreate(view, 10, 10, 60, 30, 0, 9) : CheckQuad(AUI::TextFieldReplace(a, "5"), 0, "Zahlenfeld") : CheckQuad(AUI::LastError(), AUI::#ErrorCode_WrongType, "Fehlercode dazu") : AUI::ObjectFree(a)
i = 0 : n = 1 ; Speichermangel an jeder Stelle: ganz oder gar nicht
Repeat
  i + 1 : AUI::ControlSetText(field, "abc") : AUI::TextFieldSelect(field, 1, 1) : AUI::TestFailAlloc(i) : k = AUI::TextFieldReplace(field, "xyz") : c = AUI::LastError() : AUI::TestFailAlloc(0)
  If (k And (AUI::ControlGetText(field) <> "axyzc" Or c)) Or (k = 0 And (AUI::ControlGetText(field) <> "abc" Or c <> AUI::#ErrorCode_OutOfMemory)) : n = 0 : EndIf
Until k Or i > 30
Check(Bool(n And k And i > 2), "Speichermangel beim Ersetzen", ": " + Str(i)) : AUI::ControlSetText(field, "") : Pump() : Clicks = 0

; --- Lebensdauer ---

AUI::ObjectFree(field) : Pump() : before = AUI::TestCounter(0)
For i = 1 To 300
  field = AUI::TextFieldCreate(view, 100, 100, 300, 30, "Text " + Str(i)) : AUI::TextFieldSetPassword(field, i & 1) : AUI::ControlFocus(field) : Type("ab") : AUI::TextFieldSetReadOnly(field, i & 2) : Type("c")
  If i % 10 = 0 : UpdateWindow_(window) : EndIf : AUI::ObjectFree(field)
Next
CheckQuad(AUI::TestCounter(0), before, "300 Felder angelegt, benutzt und freigegeben") : field = AUI::TextFieldCreate(view, 100, 100, 300, 30, "abc") : AUI::TextFieldSetPassword(field, 1) : Look()
SetWindowCallback(0, 0) : CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")

CheckAllFunctions("TextFieldSetFrame,Font,Animation,Drop,Drag,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,List,Combo,Menu,ScrollArea,Option,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Version,Event,View,Label,Checkbox,Switch,Slider,Progress,Control,Theme,TextFieldSelectionLength,Table,Editor")
TestEnd()
