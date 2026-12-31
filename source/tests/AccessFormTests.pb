; AccessFormTests.pb - prüft Reiter, Gruppenrahmen, Zahlenfeld und Drehregler mit einem echten Client für UI
; Automation. Wie das geht, steht in AccessTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "UiaClient.pbi"
UiaClientRun()
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Access.pbi"

Import "kernel32.lib"
  GetThreadUILanguage.l()
EndImport

Define tabs, a, b, c, buttonA, buttonB, group, inner, number, knob, i, k, a$, eTabs, eA, eB, eC, eNumber, eKnob, eGroup, ePage, ok
AUI::Init() : OpenTestWindow(0, #W, #H)
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Pump()
tabs = AUI::TabsCreate(view, 10, 10, 300, 150) : a = AUI::TabsAdd(tabs, "Erste") : b = AUI::TabsAdd(tabs, "Zweite") : c = AUI::TabsAdd(tabs, "Dritte")
buttonA = AUI::ButtonCreate(a, 10, 10, 80, 30, "auf A") : buttonB = AUI::ButtonCreate(b, 10, 10, 80, 30, "auf B")
group = AUI::GroupCreate(view, 10, 200, 200, 100, "Rechnung") : AUI::LabelCreate(group, 10, 30, 60, 30, "Anzahl", 0) : number = AUI::NumberFieldCreate(group, 80, 30, 100, 30, -5, 50) : AUI::ControlSetValue(number, 7)
knob = AUI::KnobCreate(view, 400, 10, 60, 60, 0, 200) : AUI::ControlSetAccessibleName(knob, "Lautstärke") : AUI::ControlSetValue(knob, 40) : Pump() : StartClient()

; --- Baum und Eigenschaften ---

CheckText(Tree(), "Pane[Tab[TabItem Erste,TabItem Zweite,TabItem Dritte,Pane Erste[Button auf A]],Group Rechnung[Text Anzahl,Spinner Anzahl],Slider Lautstärke]", "alles in seiner Reihenfolge, nur die sichtbare Seite")
eA = Find("Erste", #UIA_TabItemControlTypeId) : eTabs = Walk(eA, "parent") : eB = Walk(eA, "next") : eC = Walk(eB, "next") : ePage = Walk(eC, "next") : eGroup = Find("Rechnung") : eNumber = Find("Anzahl", #UIA_SpinnerControlTypeId) : eKnob = Find("Lautstärke")
CheckElement(eTabs, "Lage=10,10,300,150 +benutzbar mehrere=0 +Selection", "Reiter")
AUI::ControlSetValue(tabs, 0) : Shot() : Define e.RECT, x$ = Get(eA, #UIA_BoundingRectanglePropertyId), y$ = Get(eB, #UIA_BoundingRectanglePropertyId)
Check(Bool(ValD(StringField(x$, 1, ",")) + ValD(StringField(x$, 3, ",")) = ValD(StringField(y$, 1, ",")) And ValD(StringField(x$, 4, ",")) = 36), "sie liegen nebeneinander", " " + x$ + " " + y$)
a$ = Describe(eA) : CheckText(ReplaceString(a$, StringField(StringField(a$, 3, "="), 1, " "), ""), "Name=Erste Lage= +fokussierbar +benutzbar Nr=1 von=3 gewählt=1 in= +SelectionItem +ScrollItem", "der gewählte Reiter")
a$ = Describe(eB) : CheckText(ReplaceString(a$, StringField(StringField(a$, 3, "="), 1, " "), ""), "Name=Zweite Lage= +fokussierbar +benutzbar Nr=2 von=3 gewählt=0 in= +SelectionItem +ScrollItem", "ein anderer")
AUI::ControlSetAccessibleName(tabs, "Einstellungen") : CheckText(Get(eTabs, #UIA_NamePropertyId) + "|" + Get(eB, #UIA_SelectionItemSelectionContainerPropertyId), "Einstellungen|Einstellungen", "Name der Reiter")
CheckElement(ePage, "Name=Erste Lage=10,46,300,114 +benutzbar Stelle=-1 Ausschnitt=100 Stelle=-1 +Scroll +ScrollItem", "die Seite heißt wie ihr Reiter")
CheckElement(eGroup, "Name=Rechnung Lage=10,200,200,100 +benutzbar", "Gruppenrahmen")
CheckElement(eNumber, "Name=Anzahl Label=Anzahl Lage=90,230,100,30 +fokussierbar +benutzbar Zahl=7 von=-5 bis=50 Schritt=1 Sprung=10 +RangeValue +ScrollItem +Text", "Zahlenfeld")
CheckElement(eKnob, "Name=Lautstärke Lage=400,10,60,60 +fokussierbar +benutzbar Zahl=40 von=0 bis=200 Schritt=1 Sprung=20 +RangeValue", "Drehregler, er hat keine Richtung")
a$ = "knob" : If GetThreadUILanguage() & $3FF = #LANG_GERMAN : a$ = "Drehregler" : EndIf : CheckText(Get(eKnob, #UIA_LocalizedControlTypePropertyId), a$, "der Drehregler heißt auch so")
CheckText(Ask("selection", Str(eTabs)), "Erste", "Auswahl")
AUI::TabsSetVertical(tabs, 1) : CheckElement(eTabs, "Name=Einstellungen Lage=10,10,300,150 +benutzbar Richtung=2 mehrere=0 +Selection", "Reiter links nennen ihre Richtung") : Shot() : x$ = Get(eA, #UIA_BoundingRectanglePropertyId) : y$ = Get(eB, #UIA_BoundingRectanglePropertyId)
Check(Bool(StringField(x$, 1, ",") = StringField(y$, 1, ",") And ValD(StringField(x$, 2, ",")) + 36 = ValD(StringField(y$, 2, ","))), "sie liegen untereinander", " " + x$ + " " + y$) : AUI::TabsSetVertical(tabs, 0) : Pump()
SetFocus_(window) : Pump() : SetFocus_(WindowID(0)) : Pump() : Ask("listen", Str(GetCurrentProcessId_())) : CheckNews(#Silent, "noch ist nichts geschehen") : Clicks = 0

; --- Bedienen ---

CheckText(Act(eB, "select"), "ok", "Reiter wählen") : CheckEvents(1, AUI::#Event_Change, tabs, "Reiter wählen") : CheckQuad(AUI::ControlGetValue(tabs), 1, "Reiter wählen") : CheckNews("Children Einstellungen,Children Zweite,Selected Zweite", "Reiter wählen")
CheckText(Tree(eTabs), "Tab Einstellungen[TabItem Erste,TabItem Zweite,TabItem Dritte,Pane Zweite[Button auf B]]", "jetzt die zweite Seite") : CheckText(Ask("selection", Str(eTabs)) + Get(eA, #UIA_SelectionItemIsSelectedPropertyId) + Get(eB, #UIA_SelectionItemIsSelectedPropertyId), "Zweite01", "Auswahl")
CheckText(Act(eB, "add") + Act(eA, "add") + Act(eB, "remove") + Act(eA, "remove"), "ok" + #Refused + #Refused + "ok", "genau einer bleibt gewählt") : CheckEvents(0, 0, 0, "genau einer") : CheckNews(#Silent, "genau einer")
AUI::ControlSetText(c, "Letzte") : CheckText(Get(eC, #UIA_NamePropertyId), "Letzte", "neuer Text") : CheckNews("Name Letzte=Letzte", "neuer Text") : AUI::ControlSetAccessibleName(c, "Zum Schluss") : CheckText(Get(eC, #UIA_NamePropertyId), "Zum Schluss", "eigener Name") : SkipNews()
AUI::ControlFocus(knob) : SkipNews() : AUI::ControlFocus(tabs) : CheckNews("Focus Zweite", "Fokus auf dem Reiter") : Key(#VK_RIGHT) : CheckNews("Children Einstellungen,Focus Zum Schluss,Selected Zum Schluss", "Pfeiltaste") : AUI::ControlEnable(b, 0) : CheckNews("Enabled Zweite=0", "gesperrt") : CheckText(Act(eB, "select"), #Locked, "gesperrt") : AUI::ControlEnable(b, 1) : SkipNews()
AUI::ObjectFree(c) : CheckText(Get(eC, #UIA_NamePropertyId) + Tree(eTabs), #Gone + "Tab Einstellungen[TabItem Erste,TabItem Zweite,Pane Zweite[Button auf B]]", "Seite freigegeben") : AUI::ControlSetValue(tabs, 0) : SkipNews() : Clicks = 0

CheckText(Act(eNumber, "number", "12"), "ok", "Zahlenfeld") : CheckEvents(1, AUI::#Event_Change, number, "Zahlenfeld") : CheckText(Str(AUI::ControlGetValue(number)) + AUI::ControlGetText(number), "1212", "Zahlenfeld") : CheckNews("Caret Anzahl,Number Anzahl=12,Text Anzahl", "Zahlenfeld")
CheckText(Act(eNumber, "number", "51") + Act(eNumber, "number", "-6") + Str(AUI::ControlGetValue(number)), #Invalid + #Invalid + "12", "außerhalb") : CheckText(Act(eNumber, "number", "-5") + Str(AUI::ControlGetValue(number)), "ok-5", "am Rand") : SkipNews()
AUI::ControlFocus(number) : CheckNews("Focus Anzahl", "Fokus") : Key(#VK_UP) : CheckNews("Caret Anzahl,Number Anzahl=-4,Text Anzahl", "Pfeiltaste") : CheckText(Ask("read", Str(eNumber)), "-4", "der Text ist zu lesen")
AUI::TextFieldSetReadOnly(number, 1) : CheckText(Act(eNumber, "number", "3") + Get(eNumber, #UIA_RangeValueIsReadOnlyPropertyId), #Refused + "1", "nur lesen") : AUI::TextFieldSetReadOnly(number, 0) : AUI::ControlEnable(number, 0) : CheckText(Act(eNumber, "number", "3"), #Locked, "gesperrt") : AUI::ControlEnable(number, 1) : SkipNews() : Clicks = 0
AUI::ControlSetValue(number, 9) : CheckNews("Caret Anzahl,Number Anzahl=9,Text Anzahl", "vom Programm")
CheckText(Act(eKnob, "number", "150") + Str(AUI::ControlGetValue(knob)), "ok150", "Drehregler") : CheckEvents(1, AUI::#Event_Change, knob, "Drehregler") : CheckNews("Number Lautstärke=150", "Drehregler") : CheckText(Act(eKnob, "number", "201"), #Invalid, "Drehregler, zu groß")

; --- Reiter schließen und verschieben ---

a$ = "Close" : If GetThreadUILanguage() & $3FF = #LANG_GERMAN : a$ = "Schließen" : EndIf : AUI::ControlEnable(b, 1) : SkipNews() : AUI::TabsSetClosable(a, 1)
CheckText(Tree(eTabs), "Tab Einstellungen[TabItem Erste,Button " + a$ + ",TabItem Zweite,Pane Erste[Button auf A]]", "das Kreuz ist ein Button") : i = Walk(eA, "next") : CheckNews("Children Einstellungen", "das Kreuz kommt dazu")
CheckText(Get(i, #UIA_NamePropertyId) + "|" + Get(i, #UIA_HelpTextPropertyId) + "|" + Get(i, #UIA_IsKeyboardFocusablePropertyId), a$ + "|Erste|0", "es nennt seinen Reiter")
Clicks = 0 : CheckText(Act(i, "invoke"), "ok", "Schließen") : CheckEvents(1, AUI::#Event_Close, a, "Schließen") : AUI::TabsSetMovable(tabs, 1) : SkipNews() : AUI::TabsMove(a, 1)
CheckText(Tree(eTabs), "Tab Einstellungen[TabItem Zweite,TabItem Erste,Button " + a$ + ",Pane Erste[Button auf A]]", "verschoben") : CheckText(Get(eA, #UIA_PositionInSetPropertyId) + Get(eB, #UIA_PositionInSetPropertyId), "21", "neue Nummern") : CheckNews("Children Einstellungen", "verschoben")
AUI::TabsSetClosable(tabs, 0) : CheckText(Get(i, #UIA_NamePropertyId), #Gone, "das Kreuz ist weg") : AUI::TabsMove(a, 0) : SkipNews() : Clicks = 0

; --- #Event_Focus: Ein Screenreader handelt für den Benutzer ---

Define gadget = StringGadget(1, 10, #High + 10, 100, 25, ""), eButtonA
AUI::ControlSetValue(tabs, 0) : AUI::ControlEnable(number, 1) : AUI::TextFieldSetReadOnly(number, 0) : AUI::ControlFocus(buttonA) : Pump() : eButtonA = Find("auf A") : Clicks = 0
CheckText(Act(eNumber, "focus"), "ok", "Fokus, ausgeschaltet") : CheckEvents(0, 0, 0, "Fokus, ausgeschaltet") : AUI::ViewEnableFocus(view, 1) : AUI::ControlFocus(buttonA) : CheckEvents(0, 0, 0, "ControlFocus")
CheckText(Act(eNumber, "focus"), "ok", "Fokus") : CheckEvents(1, AUI::#Event_Focus, number, "Fokus") : CheckText(Act(eNumber, "focus"), "ok", "noch einmal") : CheckEvents(0, 0, 0, "noch einmal") : CheckText(Act(eButtonA, "focus"), "ok", "Button") : CheckEvents(1, AUI::#Event_Focus, buttonA, "Button")
SetFocus_(gadget) : CheckEvents(0, 0, 0, "zum Gadget") : CheckText(Act(eButtonA, "focus"), "ok", "aus dem Gadget auf dasselbe Control") : CheckEvents(1, AUI::#Event_Focus, buttonA, "aus dem Gadget auf dasselbe Control")
SetFocus_(gadget) : Pump() : CheckText(Act(eNumber, "focus"), "ok", "aus dem Gadget auf ein anderes") : CheckEvents(1, AUI::#Event_Focus, number, "aus dem Gadget auf ein anderes")
AUI::ControlFocus(buttonA) : Pump() : Clicks = 0 : CheckText(Act(eB, "select"), "ok", "Reiter wählen, der Fokus war auf der Seite") : Pump() : CheckQuad(Clicks, 2, "Fokus und Änderung") : CheckQuad(AUI::ViewGetFocus(view), tabs, "der Reiter hat ihn") : Clicks = 0 : AUI::ViewEnableFocus(view, 0)

; --- #Event_Leave: Auch wenn ein Screenreader den Fokus holt ---

AUI::ControlSetValue(tabs, 0) : AUI::ControlFocus(buttonA) : Pump() : AUI::ViewEnableLeave(view, 1) : Clicks = 0
CheckText(Act(eNumber, "focus"), "ok", "verlassen") : CheckEvents(1, AUI::#Event_Leave, buttonA, "verlassen") : CheckText(Act(eNumber, "focus"), "ok", "schon dort") : CheckEvents(0, 0, 0, "schon dort")
SetFocus_(gadget) : CheckEvents(1, AUI::#Event_Leave, number, "verlassen, zum Gadget") : CheckText(Act(eButtonA, "focus"), "ok", "aus dem Gadget") : CheckEvents(0, 0, 0, "aus dem Gadget ist kein Control zu verlassen, auch nicht das von vorhin")
CheckText(Act(eNumber, "focus"), "ok", "danach wieder") : CheckEvents(1, AUI::#Event_Leave, buttonA, "danach wieder")
SetFocus_(gadget) : Pump() : Clicks = 0 : SetFocus_(window) : CheckText(Act(eButtonA, "focus"), "ok", "zuerst das Fenster, dann das Control") : CheckEvents(0, 0, 0, "so macht es UIA manchmal: Im vorigen Control war der Benutzer dabei nie") : AUI::ViewEnableLeave(view, 0)

; --- Viele Aufrufe, Freigabe, Ende ---

ok = #True : For i = 1 To 40 : If Act(eA, "select") + Act(eB, "select") <> "okok" : ok = #False : EndIf : Next : Check(ok, "40-mal hin und her") : SkipNews()
inner = AUI::GroupCreate(group, 0, 60, 50, 30, "") : CheckText(Tree(eGroup), "Group Rechnung[Text Anzahl,Spinner Anzahl,Group]", "Rahmen im Rahmen, ohne Titel") : AUI::ControlShow(group, 0) : CheckText(Tree(), "Pane[Tab Einstellungen[TabItem Erste,TabItem Zweite,Pane Zweite[Button auf B]],Slider Lautstärke]", "versteckt")
AUI::ObjectFree(group) : AUI::ObjectFree(tabs) : CheckText(Get(eNumber, #UIA_NamePropertyId) + Get(eTabs, #UIA_NamePropertyId) + Get(eA, #UIA_NamePropertyId) + Get(ePage, #UIA_NamePropertyId) + Get(eGroup, #UIA_NamePropertyId), #Gone + #Gone + #Gone + #Gone + #Gone, "freigegeben")
CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : StopClient()
i = ElapsedMilliseconds() : While AUI::TestCounter(3) And ElapsedMilliseconds() - i < 3000 : Pump() : Wend : CheckQuad(AUI::TestCounter(3), 0, "kein COM-Objekt übrig")
TestEnd()
