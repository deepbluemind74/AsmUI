; AccessHostTests.pb - Barrierefreiheit unter Last: Der Client fragt ununterbrochen, während sich alles ändert
;
; Test.ps1 übersetzt das zweimal: für ein Programm, dessen UI-Thread COM wie üblich als STA benutzt, und mit
; /CONSTANT MTA=1. Dort kommen die Fragen in fremden Threads an und warten auf den UI-Thread, während dieser
; vielleicht gerade UIA bittet, alles loszulassen. Keiner von beiden darf dabei auf den anderen warten.

#GUARD = 1
CompilerIf Not Defined(MTA, #PB_Constant) : #MTA = 0 : CompilerEndIf
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "UiaClient.pbi"
UiaClientRun() ; als Client gestartet
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Access.pbi"

Import "ole32.lib"
  CoGetApartmentType.l(*type, *qualifier)
EndImport

Global Longest, Last ; Millisekunden
Global Host ; das Fenster

Procedure Beat() ; längste Pause zwischen zwei Schritten
  Protected now = ElapsedMilliseconds()
  If now - Last > Longest : Longest = now - Last : EndIf
  Last = now
EndProcedure

; Legt an, ändert und entfernt, bis der Client fertig ist, mindestens dreimal: Auf einem ausgelasteten Rechner reicht
; seine Zeit nicht für mehr. Ergebnis: wie viele Runden
Procedure Churn(restart)
  Protected rounds, calm, i, other, list, menu, area, field, button, Dim items(9)
  Last = ElapsedMilliseconds() : Longest = 0
  While rounds < 3 Or (AvailableProgramOutput(Client) = 0 And ProgramRunning(Client))
    For i = 0 To 9 : items(i) = AUI::ButtonCreate(view, 10, i * 30, 80, 25, "Knopf " + i) : Next
    field = AUI::TextFieldCreate(view, 100, 10, 100, 30, "Text") : list = AUI::ListCreate(view, 210, 10, 100, 100)
    For i = 1 To 20 : AUI::ListAdd(list, "Zeile " + i) : Next : AUI::ControlSetValue(list, 5) : AUI::ControlFocus(field) : Pump(1) : Beat()
    ; Im MTA dauert eine Runde nur 15 ms, kürzer als eine ganze Abfrage. Ohne Ruhe dazwischen ist bei jeder Antwort schon
    ; alles gelöscht, wonach der Client fragt. Der UI-Thread muss dabei weiter Nachrichten holen, sonst antwortet niemand
    If #MTA And rounds % 8 = 0 : calm = ElapsedMilliseconds() : While ElapsedMilliseconds() - calm < 60 : Pump(2) : Wend : Beat() : EndIf
    area = AUI::ScrollAreaCreate(view, 320, 10, 100, 100) : AUI::CheckboxCreate(area, 0, 0, 80, 200, "Innen") : AUI::ControlSetText(field, "Neuer Text " + rounds)
    menu = AUI::MenuCreate(view) : AUI::MenuAdd(menu, "Eins") : AUI::MenuAdd(menu, "Zwei") : AUI::MenuShow(menu, items(0)) : Pump(1) : Key(#VK_DOWN) : Beat()
    other = AUI::ViewCreate(Host, 450, 0, 100, 100) : button = AUI::ButtonCreate(other, 0, 0, 80, 30, "Woanders") : Pump(1) : AUI::ControlFocus(button) : Pump(1) : Beat()
    For i = 0 To 9 Step 2 : AUI::ObjectFree(items(i)) : Next : AUI::ListRemove(list, 3) : AUI::ObjectFree(list) : AUI::ObjectFree(menu) : Pump(1) : AUI::ObjectFree(other) : AUI::ObjectFree(area) : Beat()
    rounds + 1
    If restart And rounds % 4 = 0
      If AUI::Shutdown() : ProcedureReturn -1 : EndIf
      AUI::Init() : view = AUI::ViewCreate(Host, 0, 0, #Wide, #High)
    Else
      AUI::ObjectFree(field) : For i = 1 To 9 Step 2 : AUI::ObjectFree(items(i)) : Next
    EndIf
    Beat()
  Wend
  ProcedureReturn rounds
EndProcedure

Global Released ; so oft bat AsmUI UIA, einen Provider loszulassen
Procedure.l MockDisconnect(*provider)
  Released + 1
EndProcedure

Define kind.l, qualifier.l, rounds, total, i, restart, start, button, field, list, combo, check
If #MTA : While CoInitializeEx_(0, 0) = $80010106 And i < 10 : CoUninitialize_() : i + 1 : Wend : Else : CoInitializeEx_(0, 2) : EndIf
CoGetApartmentType(@kind, @qualifier) : Check(Bool(Bool(kind = 1) = #MTA), "Art des Threads", " " + Str(kind))
AUI::Init() : OpenTestWindow(0, #W, #H) : Host = WindowID(0) : view = AUI::ViewCreate(Host, 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : Pump()
StartClient() : CheckText(Ask("listen", Str(Root)), "0", "Ereignisse bestellt")
For restart = 0 To 1
  WriteProgramStringN(Client, "storm" + #T + Str(Host) + #T + StringField("1000,4000", #MTA + 1, ","), #PB_UTF8) ; im MTA stürzte Windows dabei in zwei von drei Läufen ab
  rounds = Churn(restart) : i = Val(Answer()) : Check(Bool(rounds > 2 And i > 0), "anlegen und entfernen, während der Client fragt", ", Runden " + Str(rounds) + ", Antworten " + Str(i))
  Check(Bool(Longest < 2000), "keiner wartet auf den anderen", ", längste Pause " + Str(Longest) + " ms")
  ; Im MTA bleibt je View und Menü eines, solange der Client läuft, siehe acc_Drop: zwei je Runde, dazu jede vierte
  ; Runde das der Hauptview. Er lebt in beiden Durchgängen, deshalb zählen alle Runden
  total + rounds : Pump() : i = AUI::TestCounter(3) : PrintN("info  " + Str(i) + " Objekte nach " + Str(total) + " Runden")
  Check(Bool(i < 20 + #MTA * (total * 9 / 4 + 1)), "der Client hält nichts auf Dauer fest", ", " + Str(i) + " nach " + Str(total) + " Runden")
Next

; Der Absturz kam nur in manchen Läufen. Sicher zu erkennen ist, was ihn auslöst: Im MTA darf AsmUI das für eine View nicht
; verlangen, für ihre Controls schon
Define other = AUI::ViewCreate(Host, 450, 0, 100, 100), *table = AUI::TestAccessTable(), saved : AUI::ButtonCreate(other, 0, 0, 80, 30, "Woanders") : Pump() : i = Val(Ask("window", Str(AUI::ViewWindow(other)))) : Check(Bool(i > 0 And Find("Woanders", 0, i) > 0), "der Client hält View und Button")
saved = PeekI(*table + 56) : PokeI(*table + 56, @MockDisconnect()) : AUI::ObjectFree(other) : PokeI(*table + 56, saved) : CheckQuad(Released, 2 - #MTA, "loslassen: im STA beides, im MTA nur der Button")

; Danach muss alles noch gehen, im MTA also auch über fremde Threads
AUI::ObjectFree(view) : view = AUI::ViewCreate(Host, 0, 0, #Wide, #High) : window = AUI::ViewWindow(view)
button = AUI::ButtonCreate(view, 10, 10, 80, 30, "Los") : field = AUI::TextFieldCreate(view, 10, 50, 100, 30, "Köln am Rhein") : check = AUI::CheckboxCreate(view, 10, 90, 100, 30, "Haken")
list = AUI::ListCreate(view, 150, 10, 100, 100) : For i = 1 To 3 : AUI::ListAdd(list, "Zeile " + i) : Next : combo = AUI::ComboCreate(view, 270, 10, 100, 30) : AUI::ListAdd(combo, "Klein") : AUI::ListAdd(combo, "Groß") : Pump()
Root = Val(Ask("window", Str(window))) : CheckText(Tree(), "Pane[Button Los,Edit,CheckBox Haken,List[Item Zeile 1,Item Zeile 2,Item Zeile 3],ComboBox[Item Klein,Item Groß]]", "Baum")
Clicks = 0 : CheckText(Act(Find("Los"), "invoke"), "ok", "Button") : CheckEvents(1, AUI::#Event_Click, button, "Button")
CheckText(Act(Find("Haken"), "toggle"), "ok", "Checkbox") : CheckEvents(1, AUI::#Event_Change, check, "Checkbox") : CheckQuad(AUI::ControlGetValue(check), 1, "Haken gesetzt")
i = Find("", #UIA_EditControlTypeId) : CheckText(Act(i, "text", "Ulm"), "ok", "Textfeld") : CheckText(AUI::ControlGetText(field), "Ulm", "neuer Text") : CheckText(Get(i, #UIA_ValueValuePropertyId), "Ulm", "und gelesen")
CheckText(Act(Find("Zeile 2"), "select"), "ok", "Zeile wählen") : CheckQuad(AUI::ControlGetValue(list), 1, "Zeile gewählt")
CheckText(Act(Find("", #UIA_ComboBoxControlTypeId), "expand"), "ok", "ComboBox") : Check(Bool(AUI::TestPopup(0, 0)), "ComboBox offen") : CheckText(Act(Find("Groß"), "select"), "ok", "Eintrag") : CheckQuad(AUI::ControlGetValue(combo), 1, "Eintrag gewählt")
AUI::ObjectFree(button) : CheckText(Get(Val(Ask("step", Str(Root), "first")), #UIA_ValueValuePropertyId), "Ulm", "nach dem Entfernen")

CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : StopClient()
start = ElapsedMilliseconds() : While AUI::TestCounter(3) And ElapsedMilliseconds() - start < 3000 : Pump() : Wend : CheckQuad(AUI::TestCounter(3), 0, "ohne Client kein COM-Objekt übrig") : CloseWindow(0)
TestEnd()
