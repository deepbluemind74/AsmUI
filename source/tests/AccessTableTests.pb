; AccessTableTests.pb - prüft die Barrierefreiheit der Tabelle und waagerechtes Scrollen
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

#Head = 30 : #Row = 28 : #Bar = 14 : #Frame = 2 ; aus table.inc, list.inc und bar.inc

Import "kernel32.lib"
  GetThreadUILanguage.l()
EndImport

; Die echte Maus steht nicht über dem Fenster, Windows meldet deshalb gleich, sie habe es verlassen
Procedure NoLeave(code, wParam, *message.MSG)
  If code >= 0 And *message\message = #WM_MOUSELEAVE : *message\message = #WM_NULL : EndIf
  ProcedureReturn CallNextHookEx_(0, code, wParam, *message)
EndProcedure

; Art und Name eines Elements, das ein Provider geliefert hat, und gibt es frei
Procedure.s NameOf(found.IUnknown)
  Protected simple.IRawElementProviderSimple, value.UiaVariant, a$
  If found = 0 : ProcedureReturn "nichts" : EndIf
  found\QueryInterface(?Guid_IRawElementProviderSimple, @simple) : found\Release()
  simple\GetPropertyValue(#UIA_ControlTypePropertyId, @value) : a$ = UiaTypeName(value\l) + " "
  value\p = 0 : simple\GetPropertyValue(#UIA_NamePropertyId, @value) : If value\vt = #VT_BSTR : a$ + UiaBstr(value\p) : EndIf
  simple\Release()
  ProcedureReturn a$
EndProcedure

; Was unter einer Stelle der View liegt. Fragt den Provider selbst: Ein Client sucht zuerst das Fenster, und auf dem
; Desktop der Tests liegt für ihn unter keinem Punkt eines
Procedure.s At(x, y)
  Protected object.IUnknown = AUI::TestProvider(view, -1), root.IRawElementProviderFragmentRoot, found, point.POINT, ax.d, ay.d
  point\x = x : point\y = y : ClientToScreen_(window, @point) : ax = point\x : ay = point\y
  object\QueryInterface(?Guid_IRawElementProviderFragmentRoot, @root) : object\Release()
  root\ElementProviderFromPoint(ax, ay, @found) : root\Release()
  ProcedureReturn NameOf(found)
EndProcedure

; Das Element mit dem Fokus, ebenso
Procedure.s Focused()
  Protected object.IUnknown = AUI::TestProvider(view, -1), root.IRawElementProviderFragmentRoot, found
  object\QueryInterface(?Guid_IRawElementProviderFragmentRoot, @root) : object\Release()
  root\GetFocus(@found) : root\Release()
  ProcedureReturn NameOf(found)
EndProcedure

Procedure.s Bounds(element)
  Protected a$ = Describe(element), p = FindString(a$, "Lage=")
  If p = 0 : ProcedureReturn "" : EndIf
  ProcedureReturn StringField(Mid(a$, p + 5), 1, " ")
EndProcedure

Define table, button, area, inside, list, i, a$, b$, up$, down$, e, eTable, eHead, eName, eCity, eAge, eRow, eCell, eArea, eInside, eList
AUI::Init() : OpenTestWindow(0, #W, #H) : SetWindowsHookEx_(#WH_GETMESSAGE, @NoLeave(), 0, GetCurrentThreadId_())
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Pump()
button = AUI::ButtonCreate(view, 400, 10, 80, 30, "Knopf") : AUI::LabelCreate(view, 10, 10, 200, 20, "Kunden", 0)
table = AUI::TableCreate(view, 10, 40, 2 * #Frame + 200 + #Bar - #Frame, #Head + 3 * #Row + 2 * #Frame)
AUI::TableAddColumn(table, "Name", 80, 0) : AUI::TableAddColumn(table, "Kürzel", 0, 0) : AUI::TableAddColumn(table, "Ort", 60, AUI::#Column_Unsorted) : AUI::TableAddColumn(table, "Alter", 60, AUI::#Column_Number | AUI::#Column_Right)
AUI::ListAdd(table, "Meier" + #LF$ + "M" + #LF$ + "Köln" + #LF$ + "42") : AUI::ListAdd(table, "Adam" + #LF$ + "A" + #LF$ + "" + #LF$ + "7") : AUI::ListAdd(table, "Zoe") : AUI::ListAdd(table, #LF$ + #LF$ + "Bonn" + #LF$ + "9")
AUI::ControlFocus(button) : Pump()
up$ = "sorted ascending" : down$ = "sorted descending" : If GetThreadUILanguage() & $3FF = #LANG_GERMAN : up$ = "aufsteigend sortiert" : down$ = "absteigend sortiert" : EndIf

; --- Baum und Eigenschaften ---

StartClient() : eTable = Find("Kunden", #UIA_DataGridControlTypeId)
CheckText(Tree(eTable), "Grid Kunden[Head[Column Name,Column Ort,Column Alter],Row Meier; Ort: Köln; Alter: 42[Text Meier,Text Köln,Text 42],Row Adam; Alter: 7[Text Adam,Text,Text 7],Row Zoe[Text Zoe,Text,Text],Row Bonn; Alter: 9[Text,Text Bonn,Text 9]]", "Baum, ohne versteckte Spalte")
CheckText(Tree(eTable, "content"), "Grid Kunden[Row Meier; Ort: Köln; Alter: 42[Text Meier,Text Köln,Text 42],Row Adam; Alter: 7[Text Adam,Text,Text 7],Row Zoe[Text Zoe,Text,Text],Row Bonn; Alter: 9[Text,Text Bonn,Text 9]]", "die Kopfzeile gehört nicht zum Inhalt")
CheckElement(eTable, "Name=Kunden Label=Kunden Lage=10,40,216,118 +fokussierbar +benutzbar mehrere=0 Stelle=0 Ausschnitt=75 +scrollbar Stelle=-1 Zeilen=4 Spalten=3 Folge=0 +Selection +Scroll +Grid +Table", "Tabelle")
eHead = Walk(eTable, "first") : eName = Walk(eHead, "first") : eCity = Walk(eName, "next") : eAge = Walk(eHead, "last")
CheckElement(eHead, "Lage=12,42,212,28 +benutzbar", "Kopfzeile")
CheckElement(eName, "Name=Name Lage=12,42,80,28 +benutzbar +Invoke +ScrollItem", "Überschrift")
CheckElement(eCity, "Name=Ort Lage=92,42,60,28 +benutzbar +ScrollItem", "Überschrift, die nicht sortiert")
eRow = Walk(eHead, "next") : eCell = Walk(eRow, "first")
CheckElement(eRow, "Name=Meier; Ort: Köln; Alter: 42 Lage=12,72,200,28 +fokussierbar +benutzbar Nr=1 von=4 gewählt=0 in=Kunden +Invoke +SelectionItem +ScrollItem", "Zeile")
CheckElement(eCell, "Name=Meier Lage=12,72,80,28 +benutzbar Zeile=0 Spalte=0 hoch=1 breit=1 in=Kunden +ScrollItem +GridItem +TableItem", "Zelle")
CheckElement(CellOf(eTable, 1, 2), "Name=7 Lage=152,100,60,28 +benutzbar Zeile=1 Spalte=2 hoch=1 breit=1 in=Kunden +ScrollItem +GridItem +TableItem", "Zelle nach der versteckten Spalte")
CheckElement(CellOf(eTable, 3, 0), "Name= +verborgen +benutzbar Zeile=3 Spalte=0 hoch=1 breit=1 in=Kunden +ScrollItem +GridItem +TableItem", "leere Zelle, unten herausgescrollt")

; --- Schritte ---

CheckText(Ask("same", Str(Walk(eCell, "parent")), Str(eRow)) + Ask("same", Str(Walk(eRow, "parent")), Str(eTable)) + Ask("same", Str(Walk(eName, "parent")), Str(eHead)) + Ask("same", Str(Walk(eHead, "parent")), Str(eTable)), "1111", "nach oben")
CheckText(Ask("same", Str(Walk(eRow, "previous")), Str(eHead)) + Ask("same", Str(Walk(eCity, "previous")), Str(eName)) + Ask("same", Str(Walk(Walk(eCell, "next"), "previous")), Str(eCell)), "111", "zurück")
CheckText(Str(Walk(eHead, "previous")) + Str(Walk(eName, "previous")) + Str(Walk(eAge, "next")) + Str(Walk(eCell, "previous")) + Str(Walk(eCell, "first")) + Str(Walk(eName, "last")) + Str(Walk(Walk(eTable, "last"), "next")), "-1-1-1-1-1-1-1", "dahinter kommt nichts")
CheckText(Get(Walk(eRow, "last"), #UIA_NamePropertyId) + "," + Get(Walk(eTable, "last"), #UIA_NamePropertyId), "42,Bonn; Alter: 9", "letztes Kind")
CheckText(Ask("same", Str(CellOf(eTable, 0, 0)), Str(eCell)), "1", "dieselbe Zelle") : a$ = Ask("id", Str(eCell)) : b$ = Ask("id", Str(eRow)) : Check(Bool(a$ <> b$ And a$ <> Ask("id", Str(eName)) And a$ <> Ask("id", Str(Walk(eCell, "next")))), "jede Kennung ist anders")
CheckText(Ask("heads", Str(eTable)) + " " + Ask("heads", Str(eCell)) + " " + Ask("heads", Str(CellOf(eTable, 0, 2))) + " " + Ask("heads", Str(eRow)), "|Name,Ort,Alter |Name |Alter kein Muster", "Überschriften")
CheckText(Str(CellOf(eTable, 4, 0)) + Str(CellOf(eTable, 0, 3)) + Str(CellOf(eTable, -1, 0)) + Str(CellOf(eTable, 0, -1)), "-1-1-1-1", "Zellen, die es nicht gibt") : CheckText(Ask("error"), #Invalid, "und warum")

; --- Stelle ---

CheckText(At(20, 45) + "|" + At(100, 45) + "|" + At(155, 45) + "|" + At(217, 45), "Column Name|Column Ort|Column Alter|Head ", "in der Kopfzeile")
CheckText(At(20, 72) + "|" + At(100, 100) + "|" + At(160, 100) + "|" + At(220, 100), "Text Meier|Text |Text 7|Grid Kunden", "in den Zeilen und auf der Leiste")

; --- Fokus, Auswahl, Ereignisse ---

SetFocus_(window) : Pump() : SetFocus_(WindowID(0)) : Pump() : Ask("listen", Str(GetCurrentProcessId_())) : AUI::ControlFocus(button) : SkipNews()
AUI::ControlFocus(table) : CheckNews("Focus Kunden", "Fokus ohne Auswahl") : Key(#VK_DOWN) : CheckNews("Focus Meier; Ort: Köln; Alter: 42,Selected Meier; Ort: Köln; Alter: 42", "Pfeil runter") : CheckText(Get(eRow, #UIA_HasKeyboardFocusPropertyId) + Get(eCell, #UIA_HasKeyboardFocusPropertyId) + Get(eTable, #UIA_HasKeyboardFocusPropertyId), "100", "der Fokus steht auf der Zeile")
CheckText(Ask("selection", Str(eTable)), "Meier; Ort: Köln; Alter: 42", "Auswahl") : Clicks = 0 : CheckText(Act(Find("Zoe", #UIA_DataItemControlTypeId), "select") + Str(AUI::ControlGetValue(table)), "ok2", "Zeile wählen") : CheckEvents(1, AUI::#Event_Change, table, "Zeile wählen") : CheckText(Act(eRow, "focus") + Str(AUI::ControlGetValue(table)), "ok0", "Fokus auf eine Zeile") : CheckText(Act(eCell, "focus") + Act(eName, "focus"), #Refused + #Refused, "Zellen und Überschriften bekommen keinen") : CheckText(Act(eCell, "select") + Act(eCity, "invoke"), "kein Musterkein Muster", "das geht dort nicht") : Pump() : Clicks = 0
CheckText(Act(eRow, "invoke"), "ok", "Zeile auslösen") : CheckEvents(1, AUI::#Event_Click, table, "wie ein Doppelklick") : SkipNews()
CheckText(Get(eAge, #UIA_ItemStatusPropertyId) + Get(eTable, #UIA_ItemStatusPropertyId) + Get(eCell, #UIA_ItemStatusPropertyId), "---", "nicht sortiert") : Clicks = 0 : CheckText(Act(eAge, "invoke"), "ok", "nach Alter sortieren") : CheckEvents(1, AUI::#Event_Sort, table, "sortiert") : CheckText(Get(eAge, #UIA_ItemStatusPropertyId) + Get(eName, #UIA_ItemStatusPropertyId), up$ + "-", "aufsteigend") : CheckText(Get(eCell, #UIA_NamePropertyId), "Zoe", "die Zelle ist jetzt eine andere") : CheckText(Focused(), "Row Meier; Ort: Köln; Alter: 42", "die Auswahl bleibt bei ihrer Zeile")
Act(eAge, "invoke") : CheckText(Get(eAge, #UIA_ItemStatusPropertyId), down$, "absteigend") : AUI::TableSort(table, -1, 0) : CheckText(Get(eAge, #UIA_ItemStatusPropertyId), "-", "wieder ohne") : CheckNews("Children Kunden,Children Kunden,Focus Meier; Ort: Köln; Alter: 42,Focus Meier; Ort: Köln; Alter: 42", "Sortieren: die Zeile mit dem Fokus steht jetzt woanders")
AUI::TableSetColumnTitle(table, 2, "Stadt") : CheckNews("Children Kunden", "neue Überschrift") : CheckText(Get(eCity, #UIA_NamePropertyId) + "," + Get(Walk(eHead, "next"), #UIA_NamePropertyId), "Stadt,Meier; Stadt: Köln; Alter: 42", "neue Überschrift") : AUI::TableSetText(table, 0, 0, "Mayer") : CheckNews("Children Kunden", "neuer Text") : AUI::TableSetColumnWidth(table, 0, 90) : CheckNews(#Silent, "nur breiter")
AUI::TableSetColumnWidth(table, 1, 30) : CheckNews("Children Kunden", "die versteckte Spalte erscheint") : CheckText(Ask("heads", Str(eTable)) + Get(Walk(eHead, "next"), #UIA_NamePropertyId), "|Name,Kürzel,Stadt,AlterMayer; Kürzel: M; Stadt: Köln; Alter: 42", "mit ihr") : CheckText(Get(CellOf(eTable, 0, 1), #UIA_NamePropertyId), "M", "ihre Zelle") : AUI::TableSetColumnWidth(table, 2, 0) : CheckText(Get(eCity, #UIA_NamePropertyId), #Gone, "versteckt gibt es sie nicht") : AUI::TableSetColumnWidth(table, 2, 60) : CheckText(Get(eCity, #UIA_NamePropertyId), "Stadt", "wieder da")
AUI::TableSetColumnTitle(table, 0, "") : AUI::TableSetColumnTitle(table, 1, "") : CheckText(Get(Walk(eHead, "next"), #UIA_NamePropertyId), "Mayer; M; Stadt: Köln; Alter: 42", "ohne Überschrift nur der Text")

; --- Waagerecht scrollen: Tabelle ---

AUI::TableSetColumnWidth(table, 0, 150) : AUI::TableSetColumnWidth(table, 1, 0) : AUI::TableSetColumnWidth(table, 2, 130) : AUI::TableSetColumnWidth(table, 3, 120) : AUI::TestScroll(table, 0) : SkipNews() ; 400 breit, 200 sichtbar
a$ = Describe(eTable) : Check(Bool(FindString(a$, "+scrollbar Stelle=0 +quer")), "beide Richtungen", ": " + a$) : CheckText(Get(eTable, #UIA_ScrollHorizontalViewSizePropertyId), "50", "sichtbarer Teil")
CheckText(Act(eTable, "percent", "50", "-1") + Str(AUI::ControlGetScrollX(table)), "ok100", "auf die Hälfte") : CheckText(Get(eTable, #UIA_ScrollHorizontalScrollPercentPropertyId), "50", "Stelle") : CheckText(Act(eTable, "scroll", "4", "2") + Str(AUI::ControlGetScrollX(table)), "ok140", "ein Schritt") : CheckText(Act(eTable, "scroll", "1", "2") + Str(AUI::ControlGetScrollX(table)), "ok100", "einer zurück") : CheckText(Act(eTable, "scroll", "0", "2") + Str(AUI::ControlGetScrollX(table)), "ok0", "eine Seite zurück, höchstens bis zum Anfang") : CheckText(Act(eTable, "scroll", "3", "3") + Str(AUI::ControlGetScrollX(table)), "ok200", "beide Richtungen") : Check(Bool(AUI::TestList(table, 0) > 0), "auch nach unten")
i = AUI::TestList(table, 0) : CheckText(Act(eTable, "percent", "0", "101") + Act(eTable, "percent", "101", "0") + Act(eTable, "scroll", "0", "5"), #Invalid + #Invalid + #Invalid, "eine Richtung ist falsch") : CheckText(Str(AUI::ControlGetScrollX(table)) + "," + Str(AUI::TestList(table, 0)), "200," + Str(i), "dann bewegt sich keine")
Act(eTable, "percent", "0", "0") : e = CellOf(eTable, 0, 2) : CheckText(Get(e, #UIA_IsOffscreenPropertyId) + Act(e, "reveal") + Get(e, #UIA_IsOffscreenPropertyId) + Str(AUI::ControlGetScrollX(table)), "1ok0200", "eine Zelle holen") : CheckText(Bounds(e), "92,72,120,28", "dort liegt sie") : e = CellOf(eTable, 3, 0) : CheckText(Act(e, "reveal") + Get(e, #UIA_IsOffscreenPropertyId) + Str(AUI::ControlGetScrollX(table)), "ok00", "eine andere, auch senkrecht") : CheckText(Act(eAge, "reveal") + Str(AUI::ControlGetScrollX(table)), "ok200", "eine Überschrift") : CheckText(At(100, 45) + "|" + At(100, 40 + #Head + 3 * #Row - 5), "Column Alter|Grid Kunden", "gescrollt, und die Leiste unten")
CheckText(Act(eCell, "reveal") + Str(AUI::ControlGetScrollX(table)), "ok0", "zurück") : CheckText(At(100, 143) + "|" + At(100, 147), "Text Adam|Grid Kunden", "über einer Zeile und auf der Leiste davor") : AUI::TableSetColumnWidth(table, 0, 500) : CheckText(Act(eAge, "reveal") + Act(eName, "reveal") + Str(AUI::ControlGetScrollX(table)), "okok0", "zu breit: der Anfang ist zu sehen")

; --- Waagerecht scrollen: Scrollbereich und Liste ---

area = AUI::ScrollAreaCreate(view, 250, 40, 100 + #Bar, 100 + #Bar) : AUI::LabelCreate(area, 0, 0, 100, 20, "oben", 0) : inside = AUI::ButtonCreate(area, 300, 200, 100, 100, "Ferner") : Pump() : eInside = Find("Ferner") : eArea = Walk(eInside, "parent")
CheckText(Get(eArea, #UIA_ScrollHorizontallyScrollablePropertyId) + Get(eArea, #UIA_ScrollHorizontalScrollPercentPropertyId) + Get(eArea, #UIA_ScrollHorizontalViewSizePropertyId) + Act(eArea, "scroll", "3", "2") + Act(eArea, "percent", "50", "-1"), "0-1100" + #Refused + #Refused, "nur senkrecht, wie bisher") : AUI::ScrollAreaSetHorizontal(area, 1) : Pump() : Clicks = 0
CheckText(Get(eArea, #UIA_ScrollHorizontallyScrollablePropertyId) + Get(eArea, #UIA_ScrollHorizontalScrollPercentPropertyId) + "," + Get(eArea, #UIA_ScrollHorizontalViewSizePropertyId) + "," + Get(eArea, #UIA_ScrollVerticalViewSizePropertyId), "10,25,33.333", "beide Richtungen") : CheckText(Act(eArea, "percent", "50", "25") + Str(AUI::ControlGetScrollX(area)) + "," + Str(AUI::ControlGetValue(area)), "ok150,50", "in Prozent") : CheckText(Act(eArea, "scroll", "4", "1") + Str(AUI::ControlGetScrollX(area)) + "," + Str(AUI::ControlGetValue(area)), "ok198,2", "in Schritten") : Check(Bool(Clicks > 0), "das meldet er") : AUI::ControlSetValue(area, 0) : AUI::ControlSetScrollX(area, 0) : CheckText(Act(eInside, "reveal") + Str(AUI::ControlGetScrollX(area)) + "," + Str(AUI::ControlGetValue(area)), "ok300,200", "das Control geholt")
AUI::LabelCreate(view, 400, 60, 80, 20, "Orte", 0) : list = AUI::ListCreate(view, 400, 80, 100, 60) : For i = 1 To 9 : AUI::ListAdd(list, "Ort " + Str(i)) : Next : Pump() : eList = Find("Orte", #UIA_ListControlTypeId) : CheckText(Get(eList, #UIA_ScrollHorizontallyScrollablePropertyId) + Act(eList, "scroll", "4", "4") + Str(AUI::TestList(list, 0)), "0" + #Refused + "0", "eine Liste scrollt nur senkrecht")

; --- Grenzfälle, Speichermangel, Lecks ---

AUI::ControlEnable(table, 0) : CheckText(Act(eAge, "invoke") + Act(eRow, "select"), #Locked + #Locked, "gesperrt") : AUI::ControlEnable(table, 1) : e = CellOf(eTable, 3, 0) : i = Walk(e, "parent") : AUI::ListRemove(table, 3) : CheckText(Get(e, #UIA_NamePropertyId) + Get(i, #UIA_NamePropertyId) + Get(eHead, #UIA_ControlTypePropertyId), #Gone + #Gone + Str(#UIA_HeaderControlTypeId), "gelöschte Zeile")
AUI::TableSetText(table, 0, 0, "Mayer") : AUI::TableSetColumnTitle(table, 0, "Name") : eRow = Walk(eHead, "next") : AUI::TestFailAlloc(1) : CheckText(Get(eRow, #UIA_NamePropertyId), "Mayer", "ohne Speicher nur die erste Zelle") : AUI::TestFailAlloc(0) : For i = 1 To 12 : AUI::TestFailAlloc(i) : Ask("heads", Str(eTable)) : Ask("heads", Str(eCell)) : AUI::TestFailAlloc(0) : Next : CheckText(Ask("heads", Str(eTable)), "|Name,Stadt,Alter", "nach Speichermangel geht es wieder")
AUI::ListClear(table) : CheckText(Tree(eTable), "Grid Kunden[Head[Column Name,Column Stadt,Column Alter]]", "ohne Zeilen") : CheckText(Ask("same", Str(Walk(eTable, "last")), Str(eHead)), "1", "die Kopfzeile ist das letzte Kind") : i = AUI::TableCreate(view, 10, 200, 100, 80) : AUI::ControlSetAccessibleName(i, "Leer") : Pump() : e = Find("Leer") : CheckText(Tree(e) + Ask("heads", Str(e)) + Get(e, #UIA_GridColumnCountPropertyId), "Grid Leer[Head]|0", "ohne Spalten") : AUI::ListAdd(i, "x") : CheckText(Tree(e), "Grid Leer[Head,Row]", "Zeile ohne Spalten") : AUI::TableAddColumn(i, "S", 40, 0) : Pump() : CheckText(At(20, 235) + "|" + At(80, 235) + "|" + At(80, 215) + "|" + At(20, 270), "Text x|Row x|Head |Grid Leer", "ohne Leisten, neben der Spalte und unter der Zeile") : CheckText(Get(e, #UIA_ScrollHorizontallyScrollablePropertyId) + Bounds(Walk(e, "last")), "012,232,96,28", "Zeile neben der Spalte") : AUI::TestSetDpi(view, 144) : Pump() : CheckText(Bounds(CellOf(e, 0, 0)), "18,348,60,42", "Lage bei 150 %")
AUI::ObjectFree(i) : AUI::ObjectFree(table) : CheckText(Get(eTable, #UIA_NamePropertyId) + Get(eHead, #UIA_NamePropertyId) + Get(eCell, #UIA_NamePropertyId), #Gone + #Gone + #Gone, "freigegeben") : SkipNews() : CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : StopClient()
i = ElapsedMilliseconds() : While AUI::TestCounter(3) And ElapsedMilliseconds() - i < 3000 : Pump() : Wend : CheckQuad(AUI::TestCounter(3), 0, "kein COM-Objekt übrig")
TestEnd()
