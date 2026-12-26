; AccessRowTests.pb - prüft #Role_List und #Role_Text mit einem echten Client für UI Automation in einem eigenen Prozess.
; Wie das geht, steht in AccessTests.pb. Von innen prüft RowTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "UiaClient.pbi"
UiaClientRun()
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Access.pbi"

#RowH = 24
Enumeration : #Nothing : #FreeSelf : #FreeView : #Dialog : EndEnumeration

Global List, Rows, Scroll, Asked, Freed, Action, ActionOn, Prefix$ = "Lied "

; Eine Liste, wie sie ein Programm schreibt: Zeilen zu je 24 Einheiten, 100 Einheiten sind zu sehen
Procedure.l Proc(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected i, message.MSG
  Select Event
    Case AUI::#Custom_Paint
      For i = Scroll / #RowH To (Scroll + Y) / #RowH
        If i < Rows : AUI::PaintText(0, i * #RowH - Scroll, X, #RowH, Prefix$ + Str(i), 0, 0, 0) : EndIf
      Next
    Case AUI::#Custom_Row
      Asked + 1 : AUI::CustomRow(Prefix$ + Str(Value), 0, Value * #RowH - Scroll, 150, #RowH)
    Case AUI::#Custom_RowShow
      If Value * #RowH < Scroll : Scroll = Value * #RowH : EndIf
      If (Value + 1) * #RowH > Scroll + 100 : Scroll = (Value + 1) * #RowH - 100 : EndIf
      AUI::CustomRedraw(Control)
    Case AUI::#Custom_Free : Freed + 1
  EndSelect
  If Action And ActionOn = Event
    Select Action
      Case #FreeSelf : AUI::ObjectFree(Control)
      Case #FreeView : AUI::ObjectFree(view)
      Case #Dialog : For i = 1 To 20 : If PeekMessage_(@message, 0, 0, 0, #PM_REMOVE) : DispatchMessage_(@message) : EndIf : Next
    EndSelect
  EndIf
EndProcedure

; Eine Zeile über ihre Nachbarn: das erste Kind und dann weiter
Procedure RowOf(element, row)
  Protected i, result = Walk(element, "first")
  For i = 1 To row : result = Walk(result, "next") : Next
  ProcedureReturn result
EndProcedure

Define text, eText, eList, eRow, eLast, eOther, i, k, n, ok, start, spent, a$, found, silent

AUI::Init() : OpenTestWindow(0, #W, #H)
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96)
text = AUI::CustomCreate(view, 10, 10, 200, 20, "Es läuft: Lied 3", AUI::#Role_Text, @Proc(), 0) : silent = AUI::CustomCreate(view, 300, 10, 50, 20, "", AUI::#Role_Text, @Proc(), 0)
AUI::LabelCreate(view, 10, 40, 100, 20, "Warteschlange", 0) : List = AUI::CustomCreate(view, 10, 60, 150, 100, "", AUI::#Role_List, @Proc(), 0) : Rows = 6 : AUI::CustomSetRowCount(List, 6) : AUI::ControlSetValue(List, 1)
Pump() : CheckQuad(Asked, 0, "ohne Client keine Frage") : StartClient()

; --- Baum und Eigenschaften ---

eText = Find("Es läuft: Lied 3") : eList = Find("Warteschlange", #UIA_ListControlTypeId)
CheckText(Tree(eList), "List Warteschlange[Item Lied 0,Item Lied 1,Item Lied 2,Item Lied 3,Item Lied 4,Item Lied 5]", "Baum") : CheckText(Tree(eList, "content"), "List Warteschlange[Item Lied 0,Item Lied 1,Item Lied 2,Item Lied 3,Item Lied 4,Item Lied 5]", "Baum, nur Inhalt")
CheckText(Get(eText, #UIA_ControlTypePropertyId), Str(#UIA_TextControlTypeId), "Art") : CheckElement(eText, "Name=Es läuft: Lied 3 Lage=10,10,200,20 +benutzbar", "#Role_Text")
CheckElement(eList, "Name=Warteschlange Label=Warteschlange Lage=10,60,150,100 +fokussierbar +benutzbar mehrere=0 +Selection", "#Role_List, das Label davor ist der Name")
eRow = RowOf(eList, 1) : eLast = Walk(eList, "last")
CheckElement(eRow, "Name=Lied 1 Lage=10,84,150,24 +fokussierbar +benutzbar Nr=2 von=6 gewählt=1 in=Warteschlange +Invoke +SelectionItem +ScrollItem", "gewählte Zeile")
CheckElement(eLast, "Name=Lied 5 +verborgen +fokussierbar +benutzbar Nr=6 von=6 gewählt=0 in=Warteschlange +Invoke +SelectionItem +ScrollItem", "letzte Zeile, nicht zu sehen")
CheckText(Get(Walk(eLast, "previous"), #UIA_NamePropertyId) + Get(Walk(eLast, "parent"), #UIA_NamePropertyId) + Str(Walk(eLast, "next")), "Lied 4Warteschlange-1", "Nachbarn") : CheckText(Ask("selection", Str(eList)), "Lied 1", "Auswahl")
CheckQuad(Bool(Ask("id", Str(eRow)) <> Ask("id", Str(eLast)) And Ask("id", Str(eRow)) <> Ask("id", Str(eList))), 1, "jede Zeile ist eindeutig") : CheckText(Ask("same", Str(eRow), Str(Walk(RowOf(eList, 0), "next"))), "1", "dieselbe Zeile auf zwei Wegen")
CheckQuad(CountString(Tree(0, "content"), "Text"), 2, "ein #Role_Text ohne Namen wird übergangen")

; --- Bedienen ---

SetFocus_(window) : AUI::ControlFocus(List) : Pump() : SetFocus_(WindowID(0)) : Pump() : Ask("listen", Str(GetCurrentProcessId_())) : CheckNews(#Silent, "noch ist nichts geschehen") : Clicks = 0
CheckText(Act(eLast, "reveal") + " " + Str(Scroll), "ok 44", "in den Blick gerollt") : CheckQuad(AUI::ControlGetValue(List), 1, "gerollt, nicht gewählt") : CheckText(Get(eLast, #UIA_IsOffscreenPropertyId), "0", "jetzt zu sehen") : CheckEvents(0, 0, 0, "gerollt") : SkipNews()
CheckText(Act(eLast, "select"), "ok", "gewählt") : CheckQuad(AUI::ControlGetValue(List), 5, "gewählt") : CheckEvents(1, AUI::#Event_Change, List, "gewählt") : CheckNews("Selected Lied 5", "gewählt") : CheckText(Get(eLast, #UIA_SelectionItemIsSelectedPropertyId) + Get(eRow, #UIA_SelectionItemIsSelectedPropertyId) + Ask("selection", Str(eList)), "10Lied 5", "gewählt")
eOther = RowOf(eList, 0) : CheckText(Act(eOther, "select") + " " + Str(Scroll), "ok 0", "wählen rollt sie herein") : SkipNews() : CheckText(Act(eOther, "invoke"), "ok", "ausgelöst") : CheckEvents(2, AUI::#Event_Click, List, "ausgelöst") : CheckNews(#Silent, "ausgelöst, wie bei der eingebauten Liste")
CheckText(Act(eRow, "add"), #Refused, "nur eine ist gewählt") : CheckText(Act(eOther, "remove"), #Refused, "abwählen geht nicht") : CheckQuad(AUI::ControlGetValue(List), 0, "beides ändert nichts") : Clicks = 0
SetFocus_(window) : SkipNews() : CheckText(Act(eRow, "focus"), "ok", "Fokus") : CheckQuad(AUI::ControlGetValue(List), 1, "Fokus wählt") : CheckQuad(AUI::TestFocus(view), List, "Fokus") : CheckNews("Focus Lied 1,Selected Lied 1", "Fokus") : CheckText(Get(eRow, #UIA_HasKeyboardFocusPropertyId) + Get(eList, #UIA_HasKeyboardFocusPropertyId), "10", "der Fokus steht auf der Zeile")
Clicks = 0 : Key(#VK_DOWN) : CheckNews("Focus Lied 2,Selected Lied 2", "Pfeil runter") : CheckEvents(1, AUI::#Event_Change, List, "Pfeil runter") : AUI::ControlSetValue(List, 3) : CheckNews("Focus Lied 3,Selected Lied 3", "ControlSetValue") : AUI::ControlSetValue(List, -1) : CheckNews("Focus Warteschlange", "keine gewählt: der Fokus steht auf der Liste") : CheckText(Ask("selection", Str(eList)), "", "nichts gewählt")
AUI::ControlEnable(List, 0) : SkipNews() : CheckText(Act(eRow, "select") + Act(eRow, "invoke") + Get(eRow, #UIA_IsEnabledPropertyId), #Locked + #Locked + "0", "gesperrt") : AUI::ControlEnable(List, 1) : AUI::ControlFocus(List) : SkipNews() : Clicks = 0

; Die Daten ändern sich
Rows = 3 : AUI::CustomSetRowCount(List, 3) : CheckNews("Children Warteschlange", "andere Zahl") : CheckText(Get(eLast, #UIA_NamePropertyId), #Gone, "die Zeile gibt es nicht mehr") : CheckText(Tree(eList), "List Warteschlange[Item Lied 0,Item Lied 1,Item Lied 2]", "drei Zeilen")
Prefix$ = "Song " : CheckNews(#Silent, "davon weiß AsmUI nichts") : AUI::CustomSetRowCount(List, 3) : CheckNews("Children Warteschlange", "dieselbe Zahl: andere Texte") : CheckText(Tree(eList), "List Warteschlange[Item Song 0,Item Song 1,Item Song 2]", "andere Texte")
Rows = 0 : AUI::CustomSetRowCount(List, 0) : SkipNews() : CheckText(Tree(eList), "List Warteschlange", "leer") : CheckQuad(Walk(eList, "first"), -1, "leer")
AUI::ControlSetText(text, "Es läuft: Lied 4") : CheckNews("Name Es läuft: Lied 4=Es läuft: Lied 4", "neuer Text") : AUI::ControlSetAccessibleLive(text, 1) : SkipNews() : AUI::ControlSetText(text, "Pause") : CheckNews("Live Pause,Name Pause=Pause", "#Role_Text sagt sich selbst an")

; --- 100.000 Zeilen ---

Rows = 100000 : Scroll = 0 : start = ElapsedMilliseconds() : AUI::CustomSetRowCount(List, Rows) : AUI::ControlSetValue(List, 99999) : SkipNews() : Asked = 0
start = ElapsedMilliseconds() : a$ = Ask("selection", Str(eList)) : eLast = Walk(eList, "last") : a$ + "|" + Get(eLast, #UIA_NamePropertyId) + "|" + Get(eLast, #UIA_PositionInSetPropertyId) + "|" + Get(Walk(eLast, "previous"), #UIA_NamePropertyId) + "|" + Act(eLast, "reveal") + "|" + Get(eLast, #UIA_IsOffscreenPropertyId)
spent = ElapsedMilliseconds() - start : CheckText(a$, "Song 99999|Song 99999|100000|Song 99998|ok|0", "100.000 Zeilen") : Check(Bool(spent < 2000), "ohne Verzögerung", ": " + Str(spent) + " ms") : Check(Bool(Asked < 200), "AsmUI fragt nur nach wenigen Zeilen", ": " + Str(Asked))
PrintN("      100.000 Zeilen: " + Str(spent) + " ms für 6 Abfragen, " + Str(Asked) + " Fragen, ein Name " + Ask("time", Str(eLast), "300") + " µs")

; --- Freigabe während der Frage, während ein Client wartet ---

Ask("deaf") : Rows = 6 : Freed = 0 : ok = #True : AUI::ObjectFree(List)
For i = 1 To 40
  n = AUI::ViewCreate(WindowID(0), 700, 0, 300, 200) : k = view : view = n : List = AUI::CustomCreate(n, 10, 10, 150, 100, "Kurz", AUI::#Role_List, @Proc(), 0) : AUI::CustomSetRowCount(List, 6) : Scroll = 0
  eOther = Val(Ask("window", Str(AUI::ViewWindow(n)))) : eList = Find("Kurz", 0, eOther) : eRow = Walk(eList, "first") : ActionOn = AUI::#Custom_Row : If i % 4 > 1 : ActionOn = AUI::#Custom_RowShow : EndIf : Action = #FreeSelf + i % 3
  If ActionOn = AUI::#Custom_Row : a$ = Get(eRow, #UIA_NamePropertyId) : found = Bool(a$ = #Gone) : If Action = #Dialog : found = Bool(a$ = "Song 0") : EndIf : Else : a$ = Act(eRow, "select") : found = 1 : EndIf
  If found = 0 : ok = #False : PrintN("Runde " + Str(i) + ": " + a$) : EndIf
  If Action <> #Dialog And Get(eRow, #UIA_NamePropertyId) <> #Gone : ok = #False : PrintN("Runde " + Str(i) + ": noch da") : EndIf
  Action = 0 : view = k : AUI::ObjectFree(n) : Pump(1)
Next
AUI::LastError() : Check(ok, "40-mal Freigabe oder Dialog, während der Client wartet") : CheckQuad(Freed, 41, "jedes Mal #Custom_Free")

; Einer fragt ohne Pause, während Zeilen kommen und gehen
List = AUI::CustomCreate(view, 10, 60, 150, 100, "Sturm", AUI::#Role_List, @Proc(), 0) : Asked = 0 : WriteProgramStringN(Client, "storm" + #T + Str(window) + #T + "1500", #PB_UTF8) : start = ElapsedMilliseconds()
While AvailableProgramOutput(Client) = 0 And ElapsedMilliseconds() - start < 9000 : Rows = Random(20) : AUI::CustomSetRowCount(List, Rows) : AUI::ControlSetValue(List, Random(20)) : Pump(1) : k + 1 : If Random(9) = 0 : AUI::ObjectFree(List) : List = AUI::CustomCreate(view, 10, 60, 150, 100, "Sturm", AUI::#Role_List, @Proc(), 0) : EndIf : Wend
Check(Bool(Val(Answer()) > 0 And Asked > 0), "Dauerfragen, während sich alles ändert", ": " + Str(Asked))
CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : StopClient()
i = ElapsedMilliseconds() : While AUI::TestCounter(3) And ElapsedMilliseconds() - i < 3000 : Pump() : Wend : CheckQuad(AUI::TestCounter(3), 0, "kein COM-Objekt übrig")
TestEnd()
