; AccessLiveTests.pb - prüft Überschriften, Bereiche, Meldungen, Alt+Buchstabe und Kommazahlen mit einem echten Client
; für UI Automation. Wie das geht, steht in AccessTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "UiaClient.pbi"
UiaClientRun()
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Access.pbi"

Import "kernel32.lib" : GetThreadUILanguage.l() : EndImport

Global ThreadResult

Procedure ForeignThread(control)
  ThreadResult = AUI::ControlSetAccessibleHeading(control, 1) + AUI::ControlSetAccessibleLandmark(control, 1) + AUI::ControlSetAccessibleLive(control, 1)
EndProcedure

; Überschrift, Art und Name des Bereichs, Vorlesen
Procedure.s Marks(element)
  ProcedureReturn Get(element, #UIA_HeadingLevelPropertyId) + "," + Get(element, #UIA_LandmarkTypePropertyId) + "," + Get(element, #UIA_LocalizedLandmarkTypePropertyId) + "," + Get(element, #UIA_LiveSettingPropertyId)
EndProcedure

Procedure CheckFails(control, code, name$)
  CheckQuad(AUI::ControlSetAccessibleHeading(control, 1), 0, "Überschrift, " + name$) : CheckError(code, "Überschrift, " + name$)
  CheckQuad(AUI::ControlSetAccessibleLandmark(control, 1), 0, "Bereich, " + name$) : CheckError(code, "Bereich, " + name$)
  CheckQuad(AUI::ControlSetAccessibleLive(control, 1), 0, "Vorlesen, " + name$) : CheckError(code, "Vorlesen, " + name$)
EndProcedure

Define title, group, inner, status, hidden, button, menu, layout, number, small, knob, i, k, ok, region$, none$, name$
Define eTitle, eGroup, eInner, eStatus, eButton, eNumber, eSmall, eName, name, field, check, eField, eCheck
CheckFails(1, AUI::#ErrorCode_NotInitialized, "ohne Init")
AUI::Init() : OpenTestWindow(0, #W, #H) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Pump()
title = AUI::LabelCreate(view, 10, 10, 200, 24, "Konto", 0) : group = AUI::GroupCreate(view, 10, 40, 280, 100, "Anmeldung") : inner = AUI::ScrollAreaCreate(view, 10, 150, 200, 60) : AUI::ControlSetAccessibleName(inner, "Filter")
status = AUI::LabelCreate(view, 10, 220, 200, 24, "Bereit", 0) : button = AUI::ButtonCreate(view, 10, 250, 100, 30, "&Los") : name = AUI::LabelCreate(view, 10, 290, 60, 30, "&Name", 0) : field = AUI::TextFieldCreate(view, 80, 290, 100, 30, "") : check = AUI::CheckboxCreate(view, 200, 290, 100, 30, "R && D")
AUI::LabelCreate(view, 300, 10, 100, 30, "Preis", 0) : number = AUI::NumberFieldCreate(view, 400, 10, 100, 30, -100, 100000) : AUI::NumberFieldSetDecimals(number, 2) : AUI::NumberFieldSetStep(number, 5) : AUI::ControlSetValue(number, 1999)
Pump() : StartClient() : region$ = "region" : If GetThreadUILanguage() & $3FF = #LANG_GERMAN : region$ = "Bereich" : EndIf : none$ = "-,-,-,-"

; --- Überschriften und Bereiche ---

eTitle = Find("Konto") : eGroup = Find("Anmeldung") : eInner = Find("Filter") : eStatus = Find("Bereit") : eButton = Find("&Los")
CheckText(Marks(Root) + "|" + Marks(eTitle) + "|" + Marks(eGroup) + "|" + Marks(eStatus) + "|" + Marks(eButton), none$ + "|" + none$ + "|" + none$ + "|" + none$ + "|" + none$, "von selbst ist nichts davon gesetzt")
For i = 1 To 9 : CheckQuad(AUI::ControlSetAccessibleHeading(title, i), 1, "Ebene " + Str(i)) : CheckText(Get(eTitle, #UIA_HeadingLevelPropertyId), Str(#HeadingLevel1 + i - 1), "Ebene " + Str(i)) : Next
AUI::ControlSetAccessibleHeading(title, 10) : CheckText(Get(eTitle, #UIA_HeadingLevelPropertyId), Str(#HeadingLevel9), "10 zählt wie 9") : AUI::ControlSetAccessibleHeading(title, 2147483647) : CheckText(Get(eTitle, #UIA_HeadingLevelPropertyId), Str(#HeadingLevel9), "sehr viel auch")
AUI::ControlSetAccessibleHeading(title, -1) : CheckText(Marks(eTitle), none$, "-1 zählt wie 0") : AUI::ControlSetAccessibleHeading(title, 1) : AUI::ControlSetAccessibleHeading(title, 0) : CheckText(Marks(eTitle), none$, "keine Überschrift mehr") : AUI::ControlSetAccessibleHeading(title, 2) : CheckText(Marks(eTitle), Str(#HeadingLevel2) + ",-,-,-", "nur die Ebene")
Dim types.i(5) : types(1) = #UIA_MainLandmarkTypeId : types(2) = #UIA_NavigationLandmarkTypeId : types(3) = #UIA_SearchLandmarkTypeId : types(4) = #UIA_FormLandmarkTypeId : types(5) = #UIA_CustomLandmarkTypeId
For k = 0 To 2
  i = view : eName = Root : name$ = "View" : If k = 1 : i = group : eName = eGroup : name$ = "Gruppenrahmen" : ElseIf k = 2 : i = inner : eName = eInner : name$ = "Scrollbereich" : EndIf
  For ok = AUI::#Landmark_Main To AUI::#Landmark_Region
    CheckQuad(AUI::ControlSetAccessibleLandmark(i, ok), 1, name$) : CheckText(Get(eName, #UIA_LandmarkTypePropertyId), Str(types(ok)), name$ + ", Bereich " + Str(ok)) : If ok = AUI::#Landmark_Region : CheckText(Marks(eName), "-,80000," + region$ + ",-", name$ + ", sonst nichts") : EndIf ; die anderen benennt UIA
  Next
  AUI::ControlSetAccessibleLandmark(i, 6) : CheckText(Marks(eName), none$, name$ + ", 6 zählt wie keiner") : AUI::ControlSetAccessibleLandmark(i, 1) : AUI::ControlSetAccessibleLandmark(i, -1) : CheckText(Marks(eName), none$, name$ + ", -1 auch") : AUI::ControlSetAccessibleLandmark(i, 1) : AUI::ControlSetAccessibleLandmark(i, 0) : CheckText(Marks(eName), none$, name$ + ", wieder keiner")
Next
CheckText(Get(eGroup, #UIA_NamePropertyId) + Get(eInner, #UIA_NamePropertyId), "AnmeldungFilter", "der Name bleibt")
layout = AUI::RowCreate(view, 0) : CheckFails(777, AUI::#ErrorCode_InvalidHandle, "ohne Handle") : CheckFails(layout, AUI::#ErrorCode_WrongType, "Layout") : AUI::ObjectFree(layout)
CheckQuad(AUI::ControlSetAccessibleHeading(view, 1), 0, "Überschrift, View") : CheckError(AUI::#ErrorCode_WrongType, "Überschrift, View") : CheckQuad(AUI::ControlSetAccessibleLive(view, 1), 0, "Vorlesen, View") : CheckError(AUI::#ErrorCode_WrongType, "Vorlesen, View")
menu = AUI::MenuCreate(view) : CheckFails(menu, AUI::#ErrorCode_WrongType, "Menü") : AUI::ObjectFree(menu) : WaitThread(CreateThread(@ForeignThread(), title)) : CheckQuad(ThreadResult, 0, "aus einem fremden Thread")

; --- Meldungen ---

AUI::ControlSetAccessibleLive(status, 1) : AUI::ControlSetText(status, "Vorher") : Pump()
SetFocus_(window) : Pump() : SetFocus_(WindowID(0)) : Pump() : Ask("listen", Str(GetCurrentProcessId_())) : CheckNews(#Silent, "noch ist nichts geschehen")
AUI::ControlSetText(status, "Bereit") : CheckNews("Live Bereit,Name Bereit=Bereit", "was sich änderte, bevor jemand zuhörte, zählt nicht") : AUI::ControlSetAccessibleLive(status, 0)
AUI::ControlSetText(status, "Lädt") : CheckNews("Name Lädt=Lädt", "ohne Vorlesen nur der neue Name")
CheckQuad(AUI::ControlSetAccessibleLive(status, AUI::#Live_Polite), 1, "Vorlesen") : CheckText(Marks(eStatus), "-,-,-,1", "Vorlesen, sobald es passt") : CheckNews(#Silent, "das Einschalten ist keine Meldung") : AUI::ControlSetText(status, "Lädt") : CheckNews("Name Lädt=Lädt", "derselbe Text nach dem Einschalten auch nicht")
AUI::ControlSetText(status, "Fertig") : CheckNews("Live Fertig,Name Fertig=Fertig", "neuer Text") : AUI::ControlSetText(status, "Fertig") : CheckNews("Name Fertig=Fertig", "derselbe Text ist keine Meldung")
For i = 1 To 5 : AUI::ControlSetText(status, Str(i * 20) + " %") : Next : CheckNews("Live 100 %,Name 100 %=100 %", "fünf auf einmal: eine Meldung mit dem letzten Stand")
AUI::ControlSetText(status, "") : CheckNews("Name =", "ein leerer Text ist keine Meldung") : AUI::ControlSetAccessibleLive(status, AUI::#Live_Assertive) : CheckText(Marks(eStatus), "-,-,-,2", "sofort vorlesen") : AUI::ControlSetText(status, "Fehler") : CheckNews("Live Fehler,Name Fehler=Fehler", "sofort vorlesen") : AUI::ControlSetText(status, "") : SkipNews() : AUI::ControlSetText(status, "Fehler") : CheckNews("Live Fehler,Name Fehler=Fehler", "derselbe Fehler noch einmal, dazwischen war er weg")
AUI::ControlShow(status, 0) : SkipNews() : AUI::ControlSetText(status, "Unsichtbar") : CheckText(Str(FindString(Ask("events", "0"), "Live")), "0", "versteckt keine Meldung") : AUI::ControlShow(status, 1) : Pump() : name$ = Ask("events", "2") : Check(Bool(FindString(name$, "Live Unsichtbar")), "beim Erscheinen", ": " + name$) : CheckQuad(CountString(name$, "Live"), 1, "beim Erscheinen einmal") : AUI::ControlShow(status, 0) : SkipNews() : AUI::ControlShow(status, 1) : Pump() : name$ = Ask("events", "2") : CheckQuad(CountString(name$, "Live"), 1, "jedes Erscheinen zählt, auch mit demselben Text")
AUI::ControlSetAccessibleName(status, "Stand") : CheckNews("Live Stand,Name Stand=Stand", "auch ein neuer eigener Name") : AUI::ControlSetText(status, "Text darunter") : CheckNews("Name Stand=Stand", "der Text dahinter ist nicht zu hören") : AUI::ControlSetTooltip(status, "Hinweis") : CheckNews("Name Stand=Stand", "der Tooltip auch nicht") : AUI::ControlSetAccessibleName(status, "") : SkipNews()
hidden = AUI::LabelCreate(view, 300, 220, 200, 24, "Neu", 0) : AUI::ControlSetAccessibleLive(hidden, AUI::#Live_Polite) : Pump() : SkipNews() : AUI::ControlSetText(hidden, "Neu 2") : CheckNews("Live Neu 2,Name Neu 2=Neu 2", "später angelegt")
AUI::ControlSetAccessibleLive(status, 3) : CheckText(Marks(eStatus), none$, "3 zählt wie aus") : AUI::ControlSetAccessibleLive(status, 1) : AUI::ControlSetAccessibleLive(status, -1) : CheckText(Marks(eStatus), none$, "-1 auch") : AUI::ControlSetText(status, "Still") : CheckNews("Name Still=Still", "wieder still")
AUI::ControlSetAccessibleLive(status, 1) : AUI::ControlSetText(status, "Weg") : AUI::ObjectFree(status) : Pump() : CheckText(Str(FindString(Ask("events", "0"), "Live")), "0", "gleich danach freigegeben")

; --- Alt+Buchstabe ---

CheckText(Get(eButton, #UIA_NamePropertyId) + Get(eButton, #UIA_AccessKeyPropertyId), "&Los-", "ausgeschaltet ist & ein gewöhnliches Zeichen") : AUI::ViewSetAccessKeys(view, 1) : CheckNews("Name Los=Los,Name Name=Name,Name R & D=R & D", "Alt+Buchstabe eingeschaltet")
eName = Find("Name", #UIA_TextControlTypeId) : eField = Find("Name", #UIA_EditControlTypeId) : eCheck = Find("R & D")
CheckText(Get(eButton, #UIA_NamePropertyId) + "," + Get(eButton, #UIA_AccessKeyPropertyId), "Los,Alt+L", "Button") : CheckText(Get(eField, #UIA_NamePropertyId) + "," + Get(eField, #UIA_AccessKeyPropertyId), "Name,Alt+N", "Textfeld, aus dem Label davor") : CheckText(Get(eName, #UIA_AccessKeyPropertyId), "-", "das Label selbst hat keinen") : CheckText(Str(Bool(eCheck > 0)) + Get(eCheck, #UIA_AccessKeyPropertyId), "1-", "&& ist ein Zeichen")
AUI::ControlSetText(button, "&Start") : CheckNews("Name Start=Start", "neuer Text ohne &") : CheckText(Get(eButton, #UIA_AccessKeyPropertyId), "Alt+S", "neuer Buchstabe") : AUI::ViewSetAccessKeys(view, 0) : Pump() : CheckText(Get(eButton, #UIA_NamePropertyId) + "," + Get(eButton, #UIA_AccessKeyPropertyId) + "," + Get(eField, #UIA_AccessKeyPropertyId), "&Start,-,-", "wieder aus") : SkipNews()

; --- Kommazahlen ---

eNumber = Find("Preis", #UIA_SpinnerControlTypeId) : name$ = Describe(eNumber) : Check(Bool(FindString(name$, "Zahl=19.99 von=-1 bis=1000 Schritt=0.05 Sprung=0.5 +RangeValue")), "Wert, Grenzen und Schritte", ": " + name$) : Clicks = 0
CheckText(Act(eNumber, "number", "7.25") + Str(AUI::ControlGetValue(number)), "ok725", "setzen") : CheckEvents(1, AUI::#Event_Change, number, "setzen") : CheckNews("Caret Preis,Number Preis=7.25,Text Preis", "setzen") : AUI::ControlSetValue(number, -5) : CheckNews("Caret Preis,Number Preis=-0.05,Text Preis", "vom Programm")
CheckText(Act(eNumber, "number", "0.07") + Str(AUI::ControlGetValue(number)), "ok7", "0,07 wird genau 7") : CheckText(Act(eNumber, "number", "0.29") + Str(AUI::ControlGetValue(number)), "ok29", "0,29 wird genau 29") : CheckText(Act(eNumber, "number", "1000") + Str(AUI::ControlGetValue(number)), "ok100000", "am Rand") : CheckText(Act(eNumber, "number", "1000.01") + Act(eNumber, "number", "-1.01") + Str(AUI::ControlGetValue(number)), #Invalid + #Invalid + "100000", "außerhalb")
ok = #True : RandomSeed(5) : For i = 1 To 60 : k = Random(100100) - 100 : If Act(eNumber, "number", StrD(k / 100, 2)) <> "ok" Or AUI::ControlGetValue(number) <> k Or Abs(ValD(Get(eNumber, #UIA_RangeValueValuePropertyId)) * 100 - k) > 0.001 : ok = #False : PrintN("Wert " + Str(k)) : EndIf : Next : Check(ok, "60 zufällige Werte kommen genau an") : SkipNews()
AUI::ControlSetValue(number, 250) : SkipNews() : AUI::NumberFieldSetDecimals(number, 0) : CheckNews("Caret Preis,Number Preis=250,Text Preis", "andere Zahl der Stellen, anderer Wert") : CheckText(Get(eNumber, #UIA_RangeValueMaximumPropertyId) + "," + Get(eNumber, #UIA_RangeValueSmallChangePropertyId), "100000,5", "wieder ohne Nachkommastellen")

Ask("deaf") : AUI::ObjectFree(title) : AUI::ObjectFree(group) : CheckText(Marks(eTitle), #Gone + "," + #Gone + "," + #Gone + "," + #Gone, "freigegeben") : CheckText(Get(eGroup, #UIA_LandmarkTypePropertyId), #Gone, "freigegeben")
CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : StopClient()
i = ElapsedMilliseconds() : While AUI::TestCounter(3) And ElapsedMilliseconds() - i < 3000 : Pump() : Wend : CheckQuad(AUI::TestCounter(3), 0, "kein COM-Objekt übrig")
TestEnd()
