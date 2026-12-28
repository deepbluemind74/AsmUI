; AccessMenuTests.pb - prüft die Barrierefreiheit von Menüleiste, Untermenüs und Mehrfachauswahl
;
; Wie AccessTests.pb mit einem echten Client für UI Automation in einem eigenen Prozess.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "UiaClient.pbi"
UiaClientRun()
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Access.pbi"

; Die echte Maus steht nicht über dem Fenster, Windows meldet deshalb gleich, sie habe es verlassen
Procedure NoLeave(code, wParam, *message.MSG)
  If code >= 0 And *message\message = #WM_MOUSELEAVE : *message\message = #WM_NULL : EndIf
  ProcedureReturn CallNextHookEx_(0, code, wParam, *message)
EndProcedure

; Dass ein Menü erscheint, meldet UIA selbst, manchmal erst nach allem anderen
Procedure Quiet()
  Pump() : Delay(120) : SkipNews()
EndProcedure

; Alt+Buchstabe
Procedure AltKey(key)
  Protected Dim keys.a(255)
  keys(#VK_MENU) = $80 : SetKeyboardState_(@keys(0)) : PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, key, 1 | 1 << 29) : Pump() : keys(#VK_MENU) = 0 : SetKeyboardState_(@keys(0))
EndProcedure

Procedure Alt()
  PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, #VK_MENU, 1 | 1 << 29) : PostMessage_(GetFocus_(), #WM_SYSKEYUP, #VK_MENU, 1 | 3 << 30) : Pump()
EndProcedure

Procedure Menu(level) : ProcedureReturn Val(Ask("window", Str(AUI::TestMenu(3, level)))) : EndProcedure
Procedure.s Open(element) : ProcedureReturn Get(element, #UIA_ExpandCollapseExpandCollapseStatePropertyId) : EndProcedure

Define bar, datei, bearbeiten, leer, neu, export, png, ende, button, list, single, second, long, late, i, n, e, m, a$
Define eBar, eDatei, eBearbeiten, eLeer, eNeu, eExport, ePng, eList, e1, e2, e3, eButton
AUI::Init() : OpenTestWindow(0, #W, #H) : SetWindowsHookEx_(#WH_GETMESSAGE, @NoLeave(), 0, GetCurrentThreadId_())
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Pump()
bar = AUI::MenuBarCreate(view, 0, 0, #Wide, 32) : datei = AUI::MenuAddSub(bar, "&Datei") : bearbeiten = AUI::MenuAddSub(bar, "Bearbeiten") : leer = AUI::MenuAddSub(bar, "&Leer")
neu = AUI::MenuAdd(datei, "&Neu" + #T + "Strg+N") : export = AUI::MenuAddSub(datei, "E&xportieren") : AUI::MenuAdd(datei, "") : ende = AUI::MenuAdd(datei, "R && D") : png = AUI::MenuAdd(export, "&PNG") : AUI::MenuAdd(export, "PDF") : AUI::MenuAdd(bearbeiten, "Kopieren")
button = AUI::ButtonCreate(view, 10, 50, 100, 30, "Knopf") : AUI::LabelCreate(view, 200, 50, 100, 20, "Orte", 0) : list = AUI::ListCreate(view, 200, 80, 100, 32 + 4 * 28) : For i = 1 To 6 : AUI::ListAdd(list, "Ort " + i) : Next : AUI::ListSetMultiSelect(list, 1)
AUI::ControlFocus(button) : Pump()

; --- Menüleiste ---

StartClient() : CheckText(Tree(Root), "Pane[MenuBar[MenuItem Datei,MenuItem Bearbeiten,MenuItem Leer],Button Knopf,Text Orte,List Orte[Item Ort 1,Item Ort 2,Item Ort 3,Item Ort 4,Item Ort 5,Item Ort 6]]", "Baum")
eBar = Walk(Root, "first") : eDatei = Find("Datei") : eBearbeiten = Find("Bearbeiten") : eLeer = Find("Leer") : eButton = Find("Knopf") : eList = Find("Orte", #UIA_ListControlTypeId)
CheckElement(eBar, "Lage=0,0,600,32 +benutzbar", "Leiste")
CheckElement(eDatei, "Name=Datei Alt=Alt+D Lage=0,0," + Str(AUI::TestGet(datei, 3)) + ",32 +fokussierbar +benutzbar Nr=1 von=3 offen=0 +ExpandCollapse +ScrollItem", "Menü der Leiste") : CheckText(Get(eBearbeiten, #UIA_AccessKeyPropertyId) + "," + Get(eBearbeiten, #UIA_PositionInSetPropertyId), "-,2", "ohne unterstrichenen Buchstaben")
SetFocus_(window) : Pump() : SetFocus_(WindowID(0)) : Pump() : Ask("listen", Str(GetCurrentProcessId_())) : AUI::ControlFocus(button) : SkipNews()
Alt() : CheckNews("Focus Datei", "Alt") : CheckText(Get(eDatei, #UIA_HasKeyboardFocusPropertyId) + Get(eButton, #UIA_HasKeyboardFocusPropertyId), "10", "der Fokus steht in der Leiste") : Key(#VK_RIGHT) : CheckNews("Focus Bearbeiten", "Pfeil rechts") : Key(#VK_ESCAPE) : CheckNews("Focus Knopf", "Escape")

; --- Menüs und Untermenüs ---

AltKey('D') : CheckNews("Expanded Datei=1,Focus Neu,MenuOpened Datei", "Alt+D", #True) : CheckText(Open(eDatei) + Open(eBearbeiten), "10", "offen") : m = Menu(1) : CheckText(Tree(m), "Menu Datei[MenuItem Neu,MenuItem Exportieren,Separator,MenuItem R & D]", "das Menü heißt wie sein Eintrag")
eNeu = Find("Neu", 0, m) : eExport = Find("Exportieren", 0, m)
a$ = Describe(eNeu) : CheckText(Left(a$, 28), "Name=Neu Tasten=Strg+N Alt=N", "Eintrag") : Check(Bool(FindString(a$, "+fokussierbar +benutzbar Nr=1 von=3 +Invoke")), "Eintrag", ": " + a$) : a$ = Describe(eExport) : Check(Bool(FindString(a$, "Name=Exportieren Alt=X") = 1 And FindString(a$, "+fokussierbar +benutzbar Nr=2 von=3 offen=0 +ExpandCollapse")), "Eintrag mit Untermenü", ": " + a$)
Key(#VK_DOWN) : CheckNews("Focus Exportieren", "Pfeil runter", #True) : Key(#VK_RIGHT) : CheckNews("Expanded Exportieren=1,Focus PNG,MenuOpened Exportieren", "Pfeil rechts", #True) : n = Menu(2) : ePng = Find("PNG", 0, n) : CheckText(Get(ePng, #UIA_HasKeyboardFocusPropertyId) + Get(eExport, #UIA_HasKeyboardFocusPropertyId) + Get(eNeu, #UIA_IsOffscreenPropertyId) + Open(eExport), "1001", "zwei Ebenen offen")
Key(#VK_LEFT) : CheckNews("Expanded Exportieren=0,Focus Exportieren,MenuClosed Exportieren", "Pfeil links", #True) : CheckText(Get(ePng, #UIA_IsOffscreenPropertyId) + Act(ePng, "invoke"), "1" + #Gone, "geschlossen ist er nicht zu bedienen") : Key(#VK_ESCAPE) : CheckNews("Expanded Datei=0,Focus Datei,MenuClosed Datei", "Escape", #True) : Key(#VK_ESCAPE) : SkipNews()
; Bedienen
CheckText(Act(eDatei, "expand"), "ok", "Expand") : CheckQuad(AUI::TestMenu(5, 0), datei, "in der Leiste markiert") : CheckNews("Expanded Datei=1,Focus Neu,MenuOpened Datei", "Expand", #True) : CheckText(Act(eDatei, "expand"), "ok", "Expand noch einmal") : CheckNews(#Silent, "das ändert nichts", #True) : CheckText(Act(eExport, "expand") + Open(eExport), "ok1", "Untermenü öffnen") : CheckQuad(AUI::TestMenu(0, 0), 2, "zwei Ebenen") : CheckText(Act(eNeu, "focus") + Str(AUI::TestMenu(0, 0)), "ok1", "Fokus unten schließt, was darüber liegt") : CheckText(Get(eNeu, #UIA_HasKeyboardFocusPropertyId), "1", "Fokus unten") : Act(eExport, "expand") : CheckText(Act(eExport, "collapse") + Str(AUI::TestMenu(0, 0)), "ok1", "Untermenü schließen") : Act(eExport, "expand") : CheckText(Act(eBearbeiten, "expand") + Open(eDatei) + Open(eBearbeiten), "ok01", "ein anderes Menü der Leiste")
CheckText(Act(eBearbeiten, "collapse") + Open(eBearbeiten), "ok0", "Collapse") : CheckQuad(AUI::TestMenu(5, 0), 0, "danach ist die Leiste verlassen") : CheckText(Act(eBearbeiten, "collapse"), "ok", "Collapse noch einmal") : CheckText(Act(eLeer, "expand"), #Refused, "ein leeres geht nicht auf") : CheckText(Act(eDatei, "invoke"), "kein Muster", "Invoke gibt es dort nicht") : AltKey('L') : SkipNews() : m = AUI::TestMenu(5, 0)
; UIA gibt den Fokus manchmal erst dem Fenster, das ihn schon hat, siehe win_OnKillFocus
SendMessage_(window, #WM_KILLFOCUS, window, 0) : SendMessage_(window, #WM_SETFOCUS, window, 0) : Check(Bool(m And AUI::TestMenu(5, 0) = m), "Fokus an dasselbe Fenster lässt die Leiste markiert") : CheckNews(#Silent, "Fokus an dasselbe Fenster ist nichts Neues")
CheckText(Act(eDatei, "focus"), "ok", "Fokus in die Leiste") : CheckQuad(AUI::TestMenu(5, 0), datei, "wie mit Alt") : CheckNews("Focus Datei", "Fokus in die Leiste", #True) : AUI::ControlEnable(datei, 0) : CheckText(Act(eDatei, "expand") + Act(eDatei, "focus"), #Locked + #Locked, "gesperrt") : AUI::ControlEnable(datei, 1) : Quiet() : AltKey('D') : Key(#VK_DOWN) : Key(#VK_RIGHT) : CheckNews("Expanded Datei=1,Expanded Exportieren=1,Focus Exportieren,Focus Neu,Focus PNG,MenuOpened Datei,MenuOpened Exportieren", "bis ins Untermenü", #True) : Clicks = 0 : CheckText(Act(ePng, "invoke"), "ok", "Eintrag im Untermenü wählen") : CheckEvents(1, AUI::#Event_Click, png, "Eintrag im Untermenü") : CheckNews("Expanded Datei=0,Expanded Exportieren=0,Focus Knopf,Invoked PNG,MenuClosed Datei,MenuClosed Exportieren", "alles schließt sich", #True)
AltKey('D') : CheckText(Act(eNeu, "invoke"), "ok", "Invoke") : Pump() : Clicks = 0 : AUI::ControlSetValue(export, 1) : CheckText(Get(eExport, #UIA_ToggleToggleStatePropertyId) + Open(eExport), "10", "Untermenü mit Häkchen") : AUI::ControlSetValue(export, 0)
Quiet() : AUI::ControlSetText(datei, "Da&tei") : CheckNews("Name Datei=Datei", "nur der Buchstabe wandert") : CheckText(Get(eDatei, #UIA_AccessKeyPropertyId), "Alt+T", "nur der Buchstabe wandert") : second = AUI::MenuBarCreate(view, 0, 300, 200, 30) : AUI::MenuAddSub(second, "Zweite") : Pump() : CheckText(Get(eDatei, #UIA_SizeOfSetPropertyId) + Get(Find("Zweite"), #UIA_SizeOfSetPropertyId), "31", "jede Leiste zählt für sich") : AUI::ObjectFree(second)
AltKey('T') : Key(#VK_DOWN) : Key(#VK_RIGHT) : AUI::ObjectFree(export) : CheckText(Get(eExport, #UIA_NamePropertyId) + Get(ePng, #UIA_NamePropertyId) + Get(n, #UIA_NamePropertyId), #Gone + #Gone + #Gone, "offenes Untermenü freigegeben") : Alt() : Quiet()

; --- Ein Menü, höher als der Bildschirm ---

long = AUI::MenuCreate(view) : For i = 1 To 120 : n = AUI::MenuAdd(long, "Punkt " + i) : If i = 110 : late = n : EndIf : Next : AUI::ControlFocus(button) : AUI::MenuShow(long, button) : Quiet() : m = Menu(1) : e1 = Find("Punkt 1", 0, m) : e2 = Find("Punkt 110", 0, m)
Check(Bool(AUI::TestMenu(10, 0) > 0), "das Menü scrollt") : CheckText(Get(e1, #UIA_IsOffscreenPropertyId) + Get(e2, #UIA_IsOffscreenPropertyId), "01", "unten verborgen") : CheckText(Get(e2, #UIA_PositionInSetPropertyId) + "," + Get(e2, #UIA_SizeOfSetPropertyId) + "," + Get(e2, #UIA_IsScrollItemPatternAvailablePropertyId), "110,120,1", "trotzdem ist er da")
CheckText(Act(e2, "reveal") + Get(e1, #UIA_IsOffscreenPropertyId) + Get(e2, #UIA_IsOffscreenPropertyId), "ok10", "ins Bild geholt") : CheckText(Get(e2, #UIA_HasKeyboardFocusPropertyId), "0", "das markiert ihn nicht") : i = AUI::TestMenu(9, 0) : CheckText(Act(e2, "reveal") + Str(AUI::TestMenu(9, 0)), "ok" + Str(i), "noch einmal bewegt nichts")
; Holt ein Hilfsmittel einen Eintrag ins Bild, liegt unter der Maus ein anderer: Ihr Tooltip passt nicht mehr
Act(e1, "reveal") : n = AUI::TestPopup(0, 17) : AUI::ControlSetTooltip(n, "Hinweis") : SendMessage_(AUI::TestMenu(3, 1), #WM_MOUSEMOVE, 0, 50 | 30 << 16) : SendMessage_(AUI::TestMenu(3, 1), #WM_TIMER, 1, 0) : Check(AUI::TestMenu(12, 1), "Tooltip im langen Menü") : Act(e2, "reveal") : CheckQuad(AUI::TestMenu(12, 1), 0, "er verschwindet beim Scrollen") : AUI::ControlSetTooltip(n, "")
CheckText(Act(e1, "focus") + Get(e1, #UIA_IsOffscreenPropertyId) + Get(e1, #UIA_HasKeyboardFocusPropertyId) + Get(e2, #UIA_IsOffscreenPropertyId), "ok011", "der Fokus holt ihn ins Bild") : Key(#VK_END) : CheckText(Get(Find("Punkt 120", 0, m), #UIA_IsOffscreenPropertyId) + Get(Find("Punkt 120", 0, m), #UIA_HasKeyboardFocusPropertyId), "01", "Ende") : Key(#VK_HOME) : SkipNews() : Clicks = 0
CheckText(Get(e2, #UIA_IsOffscreenPropertyId) + Act(e2, "invoke"), "1ok", "auch verborgen zu wählen") : CheckEvents(1, AUI::#Event_Click, late, "auch verborgen zu wählen") : CheckQuad(AUI::TestMenu(0, 0), 0, "danach ist es zu") : AUI::ObjectFree(long) : CheckText(Get(e2, #UIA_NamePropertyId), #Gone, "freigegeben") : Quiet()

; --- Mehrfachauswahl ---

AUI::ControlFocus(list) : SkipNews() : CheckText(Get(eList, #UIA_SelectionCanSelectMultiplePropertyId), "1", "mehrere") : CheckText(Ask("selection", Str(eList)), "", "nichts gewählt") : e1 = Find("Ort 1") : e2 = Find("Ort 2") : e3 = Find("Ort 3")
Key(#VK_DOWN) : CheckNews("Focus Ort 1,Selected Ort 1", "Pfeil") : Key(#VK_DOWN, #True) : CheckNews("Added Ort 2,Focus Ort 2", "Umschalt+Pfeil") : Key(#VK_DOWN, #False, #True) : CheckNews("Focus Ort 3", "Strg+Pfeil bewegt nur den Fokus") : Key(#VK_SPACE, #False, #True) : CheckNews("Added Ort 3", "Strg+Leertaste") : Key(#VK_SPACE, #False, #True) : CheckNews("Removed Ort 3", "noch einmal") : Key(#VK_END, #True) : CheckNews("Focus Ort 6,Selection Orte", "mehrere auf einmal") : Key(#VK_HOME) : CheckNews("Focus Ort 1,Selected Ort 1", "nur noch einer") : Key(#VK_DOWN, #True) : Key(#VK_DOWN, #True) : SkipNews() : Key(#VK_HOME) : CheckNews("Focus Ort 1,Selected Ort 1", "er war schon gewählt") : Pump() : Clicks = 0
CheckText(Act(e2, "add"), "ok", "hinzufügen") : CheckNews("Added Ort 2", "hinzufügen") : CheckEvents(1, AUI::#Event_Change, list, "hinzufügen") : CheckText(Act(e2, "add"), "ok", "noch einmal") : CheckEvents(0, 0, 0, "noch einmal") : Act(e3, "add") : CheckText(Ask("selection", Str(eList)), "Ort 1,Ort 2,Ort 3", "alle drei") : CheckText(Get(e1, #UIA_SelectionItemIsSelectedPropertyId) + Get(Find("Ort 4"), #UIA_SelectionItemIsSelectedPropertyId), "10", "gewählt") : SkipNews() : CheckText(Act(e1, "remove"), "ok", "abwählen") : CheckNews("Removed Ort 1", "abwählen") : CheckText(Act(e2, "remove"), "ok", "bis auf einen") : CheckNews("Removed Ort 2", "bis auf einen") : CheckText(Act(e3, "remove") + Ask("selection", Str(eList)), "ok", "auch den letzten") : CheckNews("Removed Ort 3", "auch den letzten") : CheckText(Act(e2, "select") + Ask("selection", Str(eList)), "okOrt 2", "Select wählt nur diesen") : Pump() : Clicks = 0
AUI::ListSelect(list, 4, 1) : AUI::ListRemove(list, 0) : CheckText(Ask("selection", Str(eList)), "Ort 2,Ort 5", "das Programm ändert sie") : SkipNews() : AUI::ListSelect(list, -1, 1) : CheckNews("Selection Orte", "alle") : AUI::ListSelect(list, 1, 0) : AUI::ListSelect(list, 2, 0) : SkipNews() : AUI::ListSelect(list, 1, 1) : AUI::ListInsert(list, 0, "vorn") : CheckNews("Children Orte,Focus Ort 2,Selection Orte", "eingefügt, bevor es gemeldet ist") : AUI::ListRemove(list, 0) : AUI::ListSelect(list, -1, 1) : SkipNews() : For i = 1 To 500 : AUI::ListAdd(list, "x" + i) : Next : AUI::ListSelect(list, -1, 1) : Pump() : CheckQuad(CountString(Ask("selection", Str(eList)), ","), 504, "505 gewählte") : AUI::ControlEnable(list, 0) : CheckText(Act(e2, "add") + Act(e2, "remove"), #Locked + #Locked, "gesperrt") : AUI::ControlEnable(list, 1)
AUI::ListSetMultiSelect(list, 0) : CheckText(Get(eList, #UIA_SelectionCanSelectMultiplePropertyId) + Act(e3, "remove") + Act(e3, "add"), "0ok" + #Refused, "einfache Auswahl wie bisher") : single = AUI::ListNextSelected(list, -1) : CheckText(Act(Find("Ort 2"), "remove"), #Refused, "abwählen geht dort nicht")

; --- Speichermangel, Lecks ---

AUI::ListClear(list) : AUI::ListSetMultiSelect(list, 1) : For i = 1 To 5 : AUI::ListAdd(list, "y" + i) : Next : AUI::ListSelect(list, -1, 1) : Pump() : For i = 1 To 9 : AUI::TestFailAlloc(i) : Ask("selection", Str(eList)) : AUI::TestFailAlloc(0) : Next : CheckText(Ask("selection", Str(eList)), "y1,y2,y3,y4,y5", "nach Speichermangel geht es wieder")
AltKey('T') : AUI::ObjectFree(bar) : CheckText(Get(eBar, #UIA_NamePropertyId) + Get(eDatei, #UIA_NamePropertyId), #Gone + #Gone, "offene Leiste freigegeben") : SkipNews() : CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : StopClient()
i = ElapsedMilliseconds() : While AUI::TestCounter(3) And ElapsedMilliseconds() - i < 3000 : Pump() : Wend : CheckQuad(AUI::TestCounter(3), 0, "kein COM-Objekt übrig")
TestEnd()
