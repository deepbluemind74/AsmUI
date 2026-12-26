; AccessChartTests.pb - prüft Diagramme mit einem echten Client für UI Automation. Wie das geht, steht in AccessTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Chart.pbi"
XIncludeFile "UiaClient.pbi"
UiaClientRun()
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Access.pbi"

Define seen, x, y, timed, eTimed, bars, pie, empty, area, far, eBars, ePie, eEmpty, eFar, i, ok, name$
AUI::Init() : OpenTestWindow(0, #W, #H)
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Pump()
bars = AUIChart::Create(view, 10, 10, 280, 180, "Umsatz", AUIChart::#Type_Bar) : AUIChart::SeriesAdd(bars, "Nord") : AUIChart::SeriesAdd(bars, "Süd")
For i = 0 To 11 : AUIChart::ValueAdd(bars, 0, i * 10) : AUIChart::ValueAdd(bars, 1, -i) : AUIChart::LabelSet(bars, i, "Monat " + Str(i + 1)) : Next : AUIChart::ValueSet(bars, 1, 2, NaN())
pie = AUIChart::Create(view, 300, 10, 200, 180, "Ausgaben", AUIChart::#Type_Pie) : AUIChart::SeriesAdd(pie, "") : AUIChart::ValueAdd(pie, 0, 3) : AUIChart::ValueAdd(pie, 0, 1) : AUIChart::LabelSet(pie, 0, "Miete") : AUIChart::LabelSet(pie, 1, "Essen")
empty = AUIChart::Create(view, 10, 200, 100, 100, "Leer", AUIChart::#Type_Line)
area = AUI::ScrollAreaCreate(view, 200, 200, 200, 100) : far = AUIChart::Create(area, 0, 300, 180, 80, "", AUIChart::#Type_Line) : AUIChart::SeriesAdd(far, "") : AUIChart::ValueAdd(far, 0, 7)
Pump() : StartClient()

; --- Was ein Screenreader liest ---

eBars = Find("Umsatz, Monat 1: Nord 0; Süd 0") : ePie = Find("Ausgaben, Miete: 3 (75" + Chr(160) + "%)") : eEmpty = Find("Leer, Keine Daten") : eFar = Find("1: 7")
CheckElement(eBars, "Name=Umsatz, Monat 1: Nord 0; Süd 0 Lage=10,10,280,180 +fokussierbar +benutzbar Zahl=0 von=0 bis=11 Schritt=1 Sprung=1 +RangeValue", "Balken")
Check(Bool(ePie > 0), "Kreis") : Check(Bool(eEmpty > 0), "ohne Werte") : Check(Bool(eFar > 0), "auch, wenn es noch nie zu sehen war")
SetFocus_(window) : Pump() : SetFocus_(WindowID(0)) : Pump() : Ask("listen", Str(GetCurrentProcessId_())) : CheckNews(#Silent, "noch ist nichts geschehen") : Clicks = 0

; --- Bedienen: Jeder Wert ist mit den Tasten und durch den Client zu erreichen ---

SetFocus_(window) : AUI::ControlFocus(bars) : SkipNews() : Key(#VK_RIGHT)
CheckNews("Name Umsatz, Monat 2: Nord 10; Süd -1=Umsatz, Monat 2: Nord 10; Süd -1,Number Umsatz, Monat 2: Nord 10; Süd -1=1", "eine Taste") : CheckEvents(1, AUI::#Event_Change, bars, "eine Taste")
Key(#VK_RIGHT) : SkipNews() : CheckText(Get(eBars, #UIA_NamePropertyId), "Umsatz, Monat 3: Nord 20; Süd leer", "leerer Wert") : Clicks = 0
ok = #True : name$ = "" : For i = 11 To 0 Step -1 : If Act(eBars, "number", Str(i)) <> "ok" : ok = #False : EndIf : If i <> 2 And Get(eBars, #UIA_NamePropertyId) <> "Umsatz, Monat " + Str(i + 1) + ": Nord " + Str(i * 10) + "; Süd " + Str(-i) : ok = #False : name$ + " " + Str(i) : EndIf : Next : Check(ok, "jeder Wert durch den Client", name$)
CheckText(Act(eBars, "number", "12"), #Invalid, "dahinter ist nichts") : CheckText(Act(ePie, "number", "1") + Get(ePie, #UIA_NamePropertyId), "okAusgaben, Essen: 1 (25" + Chr(160) + "%)", "Kreis") : SkipNews()

; --- Änderungen durch das Programm ---

AUIChart::ValueSet(bars, 0, 0, 5) : Pump() : CheckText(Get(eBars, #UIA_NamePropertyId), "Umsatz, Monat 1: Nord 5; Süd 0", "neuer Wert") : AUI::ControlSetText(bars, "Kosten") : Pump() : CheckText(Get(eBars, #UIA_NamePropertyId), "Kosten, Monat 1: Nord 5; Süd 0", "neuer Titel") : SkipNews()
AUIChart::ValueSet(bars, 0, 5, 99) : CheckNews(#Silent, "eine andere Stelle stört nicht") : AUIChart::ValueSet(far, 0, 0, 8) : CheckText(Get(eFar, #UIA_NamePropertyId), "1: 8", "neuer Wert außerhalb des Blicks") : SkipNews()

; --- Zeitachse und Ausschnitt: weiterhin jeder Wert, auch was gerade nicht zu sehen ist ---

AUIChart::ZoomEnable(bars, 1) : AUIChart::ZoomSet(bars, 8, 10) : AUI::ControlSetValue(bars, 9) : Pump() : ok = #True : name$ = ""
For i = 0 To 11 : If Act(eBars, "number", Str(i)) <> "ok" Or FindString(Get(eBars, #UIA_NamePropertyId), "Kosten, Monat " + Str(i + 1) + ": Nord") <> 1 : ok = #False : name$ + " " + Str(i) : EndIf : If AUIChart::ZoomFrom(bars) > i Or AUIChart::ZoomTill(bars) < i : ok = #False : name$ + " verdeckt " + Str(i) : EndIf : Next : Check(ok, "jeder Wert im Ausschnitt, er geht mit", name$)
timed = AUIChart::Create(view, 300, 200, 200, 180, "Messung", AUIChart::#Type_Line) : AUIChart::SeriesAdd(timed, "") : For i = 0 To 9 : AUIChart::ValueAdd(timed, 0, i * i) : AUIChart::TimeSet(timed, i, Date(2026, 12, 1, 0, 0, 0) + i * i * 86400) : Next : AUIChart::TimeSet(timed, 5, NaN()) : AUIChart::ZoomSet(timed, Date(2026, 12, 1, 0, 0, 0), Date(2026, 12, 3, 0, 0, 0)) : Pump()
ok = #True : name$ = "" : eTimed = Find("Messung, " + AUIChart::ValueText(timed, 0)) : For i = 9 To 0 Step -1 : If Act(eTimed, "number", Str(i)) <> "ok" Or Get(eTimed, #UIA_NamePropertyId) <> "Messung, " + AUIChart::ValueText(timed, i) Or Right(AUIChart::ValueText(timed, i), Len(Str(i * i)) + 2) <> ": " + Str(i * i) : ok = #False : name$ + " " + Str(i) : EndIf : Next : Check(ok, "jeder Wert der Zeitachse, auch ohne Zeit", name$) : SkipNews()

; Vergrößerter Kreis: Welches Stück der Client auch wählt, es kommt ins Bild
AUI::ObjectFree(timed) : timed = AUIChart::Create(view, 300, 200, 200, 180, "Anteile", AUIChart::#Type_Pie) : AUIChart::SeriesAdd(timed, "") : For i = 0 To 19 : AUIChart::ValueAdd(timed, 0, 1) : AUIChart::SeriesSetColor(timed, i, RGB(20 + i * 10, 200 - i * 10, 90)) : Next : AUIChart::ZoomEnable(timed, 1) : SetFocus_(window) : AUI::ControlFocus(timed) : For i = 1 To 6 : SendMessage_(window, #WM_CHAR, '+', 1) : Next : Pump() : Clicks = 0
ok = #True : name$ = "" : eTimed = Find("Anteile, " + AUIChart::ValueText(timed, 0)) : For i = 19 To 0 Step -1 : If Act(eTimed, "number", Str(i)) <> "ok" Or Get(eTimed, #UIA_NamePropertyId) <> "Anteile, " + AUIChart::ValueText(timed, i) : ok = #False : name$ + " " + Str(i) : EndIf : Shot() : seen = 0 : For y = 200 To 379 : For x = 300 To 499 : seen + Bool(Pixel(x, y) = (20 + i * 10) << 16 | (200 - i * 10) << 8 | 90) : Next : Next : If seen < 1000 : ok = #False : name$ + " verdeckt " + Str(i) : EndIf : Next : Check(ok, "jedes Stück des vergrößerten Kreises", name$)
; Waagerechte Balken auf einer Zeitachse
AUI::ObjectFree(timed) : timed = AUIChart::Create(view, 300, 200, 200, 180, "Schichten", AUIChart::#Type_BarHorizontal) : AUIChart::SeriesAdd(timed, "") : For i = 0 To 9 : AUIChart::ValueAdd(timed, 0, i) : AUIChart::TimeSet(timed, i, Date(2026, 12, 1, 6, 0, 0) + i * 28800) : Next : AUIChart::ZoomSet(timed, Date(2026, 12, 1, 0, 0, 0), Date(2026, 12, 2, 0, 0, 0)) : Pump()
ok = #True : name$ = "" : eTimed = Find("Schichten, " + AUIChart::ValueText(timed, 0)) : For i = 9 To 0 Step -1 : If Act(eTimed, "number", Str(i)) <> "ok" Or Get(eTimed, #UIA_NamePropertyId) <> "Schichten, " + AUIChart::ValueText(timed, i) Or AUIChart::ZoomFrom(timed) > AUIChart::TimeGet(timed, i) Or AUIChart::ZoomTill(timed) < AUIChart::TimeGet(timed, i) : ok = #False : name$ + " " + Str(i) : EndIf : Next : Check(ok, "jeder Wert waagerechter Balken mit Zeit", name$)

Ask("deaf") : AUI::ObjectFree(bars) : CheckText(Get(eBars, #UIA_NamePropertyId), #Gone, "freigegeben")
CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : StopClient()
i = ElapsedMilliseconds() : While AUI::TestCounter(3) And ElapsedMilliseconds() - i < 3000 : Pump() : Wend : CheckQuad(AUI::TestCounter(3), 0, "kein COM-Objekt übrig")
TestEnd()
