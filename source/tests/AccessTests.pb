; AccessTests.pb - prüft die Barrierefreiheit mit einem echten Client für UI Automation
;
; Der Client läuft als eigener Prozess (UiaClient.pbi) und sieht die Controls nur über Windows, so wie
; ein Screenreader. Fehlerfälle, die er nicht auslösen kann, und den Text im Textfeld prüft
; AccessTextTests.pb.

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

#News = #WM_USER + 4 ; WIN_MSG_NEWS

; Die echte Maus steht nicht über dem Fenster, Windows meldet deshalb gleich, sie habe es verlassen
Procedure NoLeave(code, wParam, *message.MSG)
  If code >= 0 And *message\message = #WM_MOUSELEAVE : *message\message = #WM_NULL : EndIf
  ProcedureReturn CallNextHookEx_(0, code, wParam, *message)
EndProcedure

Define label, field, secret, button, check, switch, red, blue, volume, slider, progress, list, combo, area, inside, image, hidden, row, i, e, a$, b$
Define msg.MSG, n, menu, item, marked, off, popup, second, other, eItem, eMarked, eOff
Define eLabel, eField, eSecret, eButton, eCheck, eSwitch, eRed, eBlue, eSlider, eProgress, eList, eCombo, eArea, eInside
AUI::Init() : OpenTestWindow(0, #W, #H)
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view)
AUI::TestSetDpi(view, 96) : Pump()

; --- Ein Control von jeder Art ---

label = AUI::LabelCreate(view, 10, 10, 100, 20, "Straße", 0)
field = AUI::TextFieldCreate(view, 10, 40, 150, 30, "Köln am Rhein")
secret = AUI::TextFieldCreate(view, 10, 80, 150, 30, "geheim") : AUI::TextFieldSetPassword(secret, 1)
button = AUI::ButtonCreate(view, 200, 10, 100, 30, "Speichern")
check = AUI::CheckboxCreate(view, 200, 50, 100, 30, "Immer")
switch = AUI::SwitchCreate(view, 200, 90, 100, 30, "WLAN")
red = AUI::OptionCreate(view, 200, 130, 100, 30, "Rot", 0) : blue = AUI::OptionCreate(view, 200, 170, 100, 30, "Blau", red)
volume = AUI::LabelCreate(view, 10, 210, 100, 20, "Lautstärke", 0)
slider = AUI::SliderCreate(view, 200, 210, 100, 30, 0, 50) : AUI::ControlSetValue(slider, 30)
progress = AUI::ProgressCreate(view, 200, 250, 100, 30, -10, 10) : AUI::ControlSetValue(progress, 4)
AUI::LabelCreate(view, 320, 10, 100, 20, "Orte", 0)
list = AUI::ListCreate(view, 320, 40, 100, 100) : For i = 1 To 6 : AUI::ListAdd(list, "Ort " + i) : Next : AUI::ControlSetValue(list, 1)
combo = AUI::ComboCreate(view, 320, 150, 100, 30) : AUI::ListAdd(combo, "Klein") : AUI::ListAdd(combo, "Groß")
area = AUI::ScrollAreaCreate(view, 440, 10, 100, 100) : For i = 0 To 3 : inside = AUI::ButtonCreate(area, 10, i * 40, 80, 30, "Knopf " + i) : Next
image = AUI::ImageCreate(view, 440, 150, 30, 30, 0)
hidden = AUI::ButtonCreate(view, 10, 300, 100, 30, "Unsichtbar") : AUI::ControlShow(hidden, 0)
row = AUI::RowCreate(view, 5) : i = AUI::ButtonCreate(view, 10, 340, 80, 30, "In der Zeile") : AUI::LayoutAdd(row, i, 80, 0) : AUI::ControlResize(row, 10, 340, 100, 30)
Pump()

CompilerIf Not #PB_Compiler_Debugger ; dann läuft der Test auf dem normalen Desktop, und dort fragt vielleicht schon ein anderer
SendMessage_(window, #WM_GETOBJECT, 0, 5) : CheckQuad(AUI::TestCounter(4), 0, "ohne Client ist UI Automation nicht geladen") : CheckQuad(GetModuleHandle_("UIAutomationCore.dll"), 0, "die DLL auch nicht")
CheckQuad(AUI::TestCounter(3), 0, "und kein COM-Objekt")
CompilerEndIf
SendMessage_(window, #News, 0, 0) : StartClient() : CheckQuad(AUI::TestCounter(4), 1, "mit Client schon")

; --- Baum ---

a$ = "Pane[Text Straße,Edit Straße,Edit,Button Speichern,CheckBox Immer,Button WLAN,Radio Rot,Radio Blau,Text Lautstärke,Slider Lautstärke,Progress,Text Orte,List Orte[Item Ort 1,Item Ort 2,Item Ort 3,Item Ort 4,Item Ort 5,Item Ort 6],ComboBox[Item Klein,Item Groß],Pane[Button Knopf 0,Button Knopf 1,Button Knopf 2,Button Knopf 3],"
CheckText(Tree(), a$ + "Image,Button In der Zeile]", "alle Controls in ihrer Reihenfolge, verdeckte nicht")
CheckText(Tree(0, "control"), a$ + "Button In der Zeile]", "ein Bild ohne Namen ist nur Schmuck")

eLabel = Find("Straße", #UIA_TextControlTypeId) : eField = Walk(eLabel, "next") : eSecret = Walk(eField, "next") : eButton = Walk(eSecret, "next") : eCheck = Walk(eButton, "next") : eSwitch = Walk(eCheck, "next")
eRed = Walk(eSwitch, "next") : eBlue = Walk(eRed, "next") : eSlider = Find("Lautstärke", #UIA_SliderControlTypeId) : eProgress = Walk(eSlider, "next") : eList = Find("Orte", #UIA_ListControlTypeId) : eCombo = Walk(eList, "next") : eArea = Walk(eCombo, "next") : eInside = Walk(eArea, "last")
CheckElement(Root, "Name= Lage=0,0,600,400 +benutzbar", "View")
CheckElement(eLabel, "Name=Straße Lage=10,10,100,20 +benutzbar", "Label")
CheckElement(eField, "Name=Straße Label=Straße Lage=10,40,150,30 +fokussierbar +benutzbar Wert=Köln am Rhein +Value +Text", "Textfeld, der Name kommt vom Label davor")
CheckElement(eSecret, "Lage=10,80,150,30 +fokussierbar +benutzbar +Passwort Wert=" + RSet("", 6, "●") + " +Value", "Passwortfeld verrät nichts und bietet keinen Text an")
CheckElement(eButton, "Name=Speichern Lage=200,10,100,30 +fokussierbar +benutzbar +Invoke", "Button")
CheckElement(eCheck, "Name=Immer Lage=200,50,100,30 +fokussierbar +benutzbar Haken=0 +Toggle", "Checkbox")
CheckElement(eSwitch, "Name=WLAN Lage=200,90,100,30 +fokussierbar +benutzbar Haken=0 +Toggle", "Schalter")
a$ = "toggle switch" : If GetThreadUILanguage() & $3FF = #LANG_GERMAN : a$ = "Schalter" : EndIf
CheckText(Get(eSwitch, #UIA_LocalizedControlTypePropertyId), a$, "der Schalter heißt auch so")
CheckElement(eRed, "Name=Rot Lage=200,130,100,30 +fokussierbar +benutzbar Nr=1 von=2 gewählt=0 in= +SelectionItem", "Optionsfeld")
CheckElement(eBlue, "Name=Blau Lage=200,170,100,30 +fokussierbar +benutzbar Nr=2 von=2 gewählt=0 in= +SelectionItem", "das zweite der Gruppe")
CheckElement(eSlider, "Name=Lautstärke Label=Lautstärke Lage=200,210,100,30 +fokussierbar +benutzbar Richtung=1 Zahl=30 von=0 bis=50 Schritt=1 Sprung=5 +RangeValue", "Slider")
CheckElement(eProgress, "Lage=200,250,100,30 +benutzbar Richtung=1 Zahl=4 von=-10 bis=10 Schritt=1 Sprung=2 +fest +RangeValue", "Fortschrittsbalken")
CheckElement(eList, "Name=Orte Label=Orte Lage=320,40,100,100 +fokussierbar +benutzbar mehrere=0 Stelle=0 Ausschnitt=57.143 +scrollbar Stelle=-1 +Selection +Scroll", "Liste")
CheckElement(Walk(eList, "first"), "Name=Ort 1 Lage=322,42,84,28 +fokussierbar +benutzbar Nr=1 von=6 gewählt=0 in=Orte +Invoke +SelectionItem +ScrollItem", "Eintrag")
CheckElement(Find("Ort 2"), "Name=Ort 2 Lage=322,70,84,28 +fokussierbar +benutzbar Nr=2 von=6 gewählt=1 in=Orte +Invoke +SelectionItem +ScrollItem", "der gewählte")
CheckElement(Find("Ort 4"), "Name=Ort 4 Lage=322,126,84,12 +fokussierbar +benutzbar Nr=4 von=6 gewählt=0 in=Orte +Invoke +SelectionItem +ScrollItem", "halb zu sehen")
CheckElement(Walk(eList, "last"), "Name=Ort 6 +verborgen +fokussierbar +benutzbar Nr=6 von=6 gewählt=0 in=Orte +Invoke +SelectionItem +ScrollItem", "gar nicht zu sehen")
CheckElement(eCombo, "Lage=320,150,100,30 +fokussierbar +benutzbar Wert= +fest mehrere=0 offen=0 +Value +Selection +ExpandCollapse", "ComboBox")
CheckElement(Walk(eCombo, "first"), "Name=Klein +verborgen +benutzbar Nr=1 von=2 gewählt=0 in= +SelectionItem", "Eintrag einer zugeklappten ComboBox")
CheckElement(Walk(eCombo, "last"), "Name=Groß +verborgen +benutzbar Nr=2 von=2 gewählt=0 in= +SelectionItem", "ihr Eintrag")
CheckElement(eArea, "Lage=440,10,100,100 +benutzbar Stelle=0 Ausschnitt=66.667 +scrollbar Stelle=-1 +Scroll", "Scrollbereich")
CheckElement(eInside, "Name=Knopf 3 +verborgen +fokussierbar +benutzbar +Invoke +ScrollItem", "Button darin, noch nicht zu sehen")
CheckElement(Walk(Walk(eInside, "previous"), "previous"), "Name=Knopf 1 Lage=450,50,76,30 +fokussierbar +benutzbar +Invoke +ScrollItem", "einer, den die Leiste anschneidet")
CheckText(Ask("selection", Str(eList)) + "|" + Ask("selection", Str(eCombo)), "Ort 2|", "Auswahl")
CheckQuad(Walk(eInside, "next") + Walk(Root, "previous") * 0 + Walk(Walk(eList, "last"), "next") + Walk(Walk(eList, "first"), "previous") + Walk(Walk(eList, "first"), "first"), -4, "dahinter kommt nichts mehr")
CheckText(Ask("same", Str(Walk(eInside, "parent")), Str(eArea)) + Ask("same", Str(Walk(eArea, "parent")), Str(Root)) + Ask("same", Str(Walk(Walk(eList, "last"), "parent")), Str(eList)) + Ask("same", Str(eList), Str(eCombo)), "1110", "hinauf")
a$ = Ask("id", Str(eList)) : b$ = Ask("id", Str(Walk(eList, "first"))) : Check(Bool(a$ <> b$ And a$ And a$ = Ask("id", Str(Walk(eCombo, "previous")))), "jedes Element hat seine Kennung", a$ + " " + b$)
; Beim allerersten Fokus meldet sich auch das Fenster von PureBasic, das hat hier nichts zu suchen
SetFocus_(window) : Pump() : SetFocus_(WindowID(0)) : Pump() : Ask("listen", Str(GetCurrentProcessId_())) : CheckNews(#Silent, "noch ist nichts geschehen")

; --- Bedienen: das Programm bekommt dieselben Ereignisse wie vom Benutzer ---

CheckText(Act(eButton, "invoke"), "ok", "Button auslösen") : CheckEvents(1, AUI::#Event_Click, button, "Button auslösen") : CheckNews("Invoked Speichern", "Button auslösen")
CheckText(Act(eCheck, "toggle"), "ok", "Checkbox umschalten") : CheckEvents(1, AUI::#Event_Change, check, "Checkbox umschalten") : CheckQuad(AUI::ControlGetValue(check), 1, "ein") : CheckNews("Toggle Immer=1", "Checkbox umschalten")
CheckText(Act(eCheck, "toggle") + Get(eCheck, #UIA_ToggleToggleStatePropertyId), "ok0", "wieder aus") : CheckNews("Toggle Immer=0", "wieder aus") : Clicks = 0
CheckText(Act(eSwitch, "toggle") + Get(eSwitch, #UIA_ToggleToggleStatePropertyId), "ok1", "Schalter") : CheckEvents(1, AUI::#Event_Change, switch, "Schalter") : CheckNews("Toggle WLAN=1", "Schalter")
CheckText(Act(eBlue, "select"), "ok", "Optionsfeld wählen") : CheckEvents(1, AUI::#Event_Change, blue, "Optionsfeld wählen") : CheckText(Get(eRed, #UIA_SelectionItemIsSelectedPropertyId) + Get(eBlue, #UIA_SelectionItemIsSelectedPropertyId), "01", "Blau") : CheckNews("Selected Blau", "Optionsfeld wählen")
CheckText(Act(eBlue, "select") + Act(eBlue, "add"), "okok", "noch einmal") : CheckText(Act(eRed, "add") + Act(eBlue, "remove") + Act(eRed, "remove"), #Refused + #Refused + "ok", "mehr als eins oder keins geht nicht") : CheckEvents(0, 0, 0, "das ändert nichts") : CheckNews(#Silent, "das ändert nichts")
CheckText(Act(eRed, "select"), "ok", "Rot") : CheckText(Str(AUI::ControlGetValue(red)) + Str(AUI::ControlGetValue(blue)), "10", "Rot") : CheckNews("Selected Rot", "Rot") : Clicks = 0
AUI::ControlSetValue(red, 0) : CheckNews(#Silent, "abwählen ist keine Auswahl") : AUI::ControlSetValue(red, 1) : CheckNews("Selected Rot", "wieder gewählt")
CheckText(Act(eSlider, "number", "42"), "ok", "Slider") : CheckEvents(1, AUI::#Event_Change, slider, "Slider") : CheckQuad(AUI::ControlGetValue(slider), 42, "Slider") : CheckNews("Number Lautstärke=42", "Slider")
CheckText(Act(eSlider, "number", "50.4") + Get(eSlider, #UIA_RangeValueValuePropertyId), #Invalid + "42", "über dem Ende") : CheckText(Act(eSlider, "number", "-1"), #Invalid, "unter dem Anfang") : CheckText(Act(eSlider, "number", "49.6") + Get(eSlider, #UIA_RangeValueValuePropertyId), "ok50", "gerundet") : CheckNews("Number Lautstärke=50", "gerundet")
CheckText(Act(eProgress, "number", "5"), #Refused, "einen Fortschrittsbalken stellt nur das Programm") : CheckNews(#Silent, "Fortschrittsbalken") : Clicks = 0
CheckText(Act(eField, "text", "Bonn"), "ok", "Text ersetzen") : CheckEvents(1, AUI::#Event_Change, field, "Text ersetzen") : CheckText(AUI::ControlGetText(field), "Bonn", "Text ersetzen") : CheckNews("Caret Straße,Text Straße,Value Straße=Bonn", "Text ersetzen")
CheckText(Act(eField, "text", "") + Get(eField, #UIA_ValueValuePropertyId), "ok", "leeren") : CheckNews("Caret Straße,Text Straße,Value Straße=", "leeren") : AUI::ControlFocus(field) : SkipNews() : Key(#VK_Z, #False, #True) : CheckText(AUI::ControlGetText(field), "Bonn", "rückgängig") : CheckNews("Caret Straße,Text Straße,Value Straße=Bonn", "rückgängig")
AUI::TextFieldSetReadOnly(field, 1) : CheckText(Act(eField, "text", "x") + Get(eField, #UIA_ValueIsReadOnlyPropertyId), #Refused + "1", "nur lesen") : AUI::TextFieldSetReadOnly(field, 0)
CheckText(Act(eSecret, "text", "Neu!"), "ok", "Passwort eingeben") : CheckText(AUI::ControlGetText(secret), "Neu!", "Passwort eingeben") : CheckNews("Value =●●●●", "auch das Ereignis verrät es nicht") : Clicks = 0
CheckText(Act(Find("Ort 3"), "select"), "ok", "Eintrag wählen") : CheckEvents(1, AUI::#Event_Change, list, "Eintrag wählen") : CheckQuad(AUI::ControlGetValue(list), 2, "Eintrag wählen") : CheckNews("Selected Ort 3", "Eintrag wählen")
CheckText(Act(Find("Ort 1"), "add") + Act(Find("Ort 3"), "remove") + Act(Find("Ort 3"), "add") + Act(Find("Ort 1"), "remove"), #Refused + #Refused + "okok", "genau einer bleibt gewählt") : CheckEvents(0, 0, 0, "genau einer") : CheckNews(#Silent, "genau einer")
AUI::ControlSetValue(list, -1) : CheckText(Ask("selection", Str(eList)), "", "nichts gewählt") : CheckText(Act(Find("Ort 1"), "add") + Ask("selection", Str(eList)), "okOrt 1", "dann geht auch das") : CheckNews("Selected Ort 1", "hinzugefügt") : Clicks = 0
CheckText(Act(Find("Ort 2"), "invoke"), "ok", "Eintrag auslösen, wie ein Doppelklick") : CheckEvents(2, AUI::#Event_Click, list, "erst wählen, dann auslösen") : CheckQuad(AUI::ControlGetValue(list), 1, "gewählt ist er dann auch") : CheckNews("Selected Ort 2", "ausgelöst")
CheckText(Act(Find("Groß"), "select"), "ok", "ComboBox, ohne sie zu öffnen") : CheckEvents(1, AUI::#Event_Change, combo, "ComboBox") : CheckText(AUI::ControlGetText(combo) + Get(eCombo, #UIA_ValueValuePropertyId) + Ask("selection", Str(eCombo)), "GroßGroßGroß", "ComboBox") : CheckNews("Value =Groß", "ComboBox")
CheckText(Act(eCombo, "text", "Klein"), #Refused, "tippen kann man dort nicht") : CheckText(Act(eLabel, "invoke") + Act(eButton, "toggle"), "kein Musterkein Muster", "was es nicht gibt")

; --- Scrollen ---

CheckText(Act(eList, "percent", "-1", "100") + Get(eList, #UIA_ScrollVerticalScrollPercentPropertyId), "ok100", "Liste ans Ende") : CheckQuad(AUI::TestList(list, 0), 72, "Liste ans Ende") : CheckText(Act(eList, "percent", "-1", "50") + Str(AUI::TestList(list, 0)), "ok36", "in die Mitte")
CheckText(Act(eList, "percent", "0", "50") + Act(eList, "percent", "-1", "101") + Act(eList, "percent", "-1", "-0.5") + Act(eList, "percent", "-1", "-1"), #Refused + #Invalid + #Invalid + "ok", "quer oder außerhalb nicht")
CheckText(Act(eList, "scroll", "2", "0") + Str(AUI::TestList(list, 0)) + Act(eList, "scroll", "2", "4") + Str(AUI::TestList(list, 0)) + Act(eList, "scroll", "2", "3") + Str(AUI::TestList(list, 0)) + Act(eList, "scroll", "2", "1") + Str(AUI::TestList(list, 0)) + Act(eList, "scroll", "2", "2") + Str(AUI::TestList(list, 0)), "ok0ok28ok72ok44ok44", "Seite zurück, Zeile vor, Seite vor, Zeile zurück, nichts")
CheckText(Act(eList, "scroll", "3", "2") + Act(eList, "scroll", "2", "5"), #Refused + #Invalid, "quer oder Unsinn") : CheckEvents(0, 0, 0, "davon erfährt das Programm nichts")
CheckText(Act(eArea, "scroll", "2", "3") + Get(eArea, #UIA_ScrollVerticalScrollPercentPropertyId), "ok100", "Scrollbereich") : CheckText(Get(eInside, #UIA_IsOffscreenPropertyId) + Get(Walk(eArea, "first"), #UIA_IsOffscreenPropertyId), "01", "jetzt ist der letzte zu sehen") : CheckEvents(1, AUI::#Event_Change, area, "der Scrollbereich meldet es wie beim Mausrad") : CheckText(Act(Walk(eArea, "first"), "reveal") + Get(eArea, #UIA_ScrollVerticalScrollPercentPropertyId), "ok0", "bis der erste zu sehen ist")
CheckText(Act(Walk(eList, "last"), "reveal") + Str(AUI::TestList(list, 0)), "ok72", "bis der Eintrag zu sehen ist") : CheckQuad(AUI::ControlGetValue(list), 1, "gewählt wird er dabei nicht") : Clicks = 0 : CheckNews(#Silent, "Scrollen meldet nichts")

; --- Gesperrt, verborgen, hinter einem Dialog ---

SetFocus_(WindowID(0)) : AUI::ControlEnable(button, 0) : AUI::ControlEnable(slider, 0) : AUI::ControlEnable(field, 0) : AUI::ControlEnable(list, 0) : CheckNews("Enabled Lautstärke=0,Enabled Orte=0,Enabled Speichern=0,Enabled Straße=0", "gesperrt")
CheckText(Act(eButton, "invoke") + Act(eSlider, "number", "1") + Act(eField, "text", "x") + Act(Find("Ort 1"), "select"), #Locked + #Locked + #Locked + #Locked, "gesperrt") : CheckText(Get(eButton, #UIA_IsEnabledPropertyId) + Get(eButton, #UIA_IsKeyboardFocusablePropertyId) + Get(Walk(eList, "first"), #UIA_IsEnabledPropertyId), "000", "gesperrt")
AUI::ControlEnable(button, 1) : AUI::ControlEnable(slider, 1) : AUI::ControlEnable(field, 1) : AUI::ControlEnable(list, 1) : Pump() : CheckEvents(0, 0, 0, "gesperrt geschieht nichts") : SkipNews()
EnableWindow_(WindowID(0), 0) : CheckText(Act(eButton, "invoke"), #Locked, "hinter einem Dialog") : EnableWindow_(WindowID(0), 1) : CheckEvents(0, 0, 0, "hinter einem Dialog")
AUI::ControlShow(button, 0) : CheckNews("Children ", "verborgen") : CheckText(Act(eButton, "invoke"), #Gone, "verborgen") : AUI::ControlShow(button, 1) : CheckNews("Children ", "wieder da") : CheckText(Act(eButton, "invoke"), "ok", "wieder da") : CheckEvents(1, AUI::#Event_Click, button, "wieder da") : CheckNews("Invoked Speichern", "wieder da")

; --- Namen ---

a$ = AUI::ControlGetText(button) : For i = 1 To 100 : AUI::ControlSetAccessibleName(secret, "Name " + i) : AUI::ControlSetText(button, "Text " + i) : Next : n = 0 : While PeekMessage_(@msg, window, #News, #News, #PM_REMOVE) : n + 1 : Wend
CheckQuad(n, 1, "200 Änderungen, eine Nachricht") : AUI::ControlSetText(button, a$) : PostMessage_(window, #News, 0, 0) : SkipNews()
CheckQuad(AUI::ControlSetAccessibleName(secret, "Kennwort"), 1, "ControlSetAccessibleName") : CheckText(Get(eSecret, #UIA_NamePropertyId), "Kennwort", "Name") : CheckNews("Name Kennwort=Kennwort", "Name")
AUI::ControlSetTooltip(secret, "Mindestens 8 Zeichen") : CheckText(Get(eSecret, #UIA_NamePropertyId) + "|" + Get(eSecret, #UIA_HelpTextPropertyId), "Kennwort|Mindestens 8 Zeichen", "der Tooltip ist dann die Hilfe") : SkipNews()
CheckQuad(AUI::ControlSetAccessibleName(secret, ""), 1, "Name wieder von selbst") : CheckText(Get(eSecret, #UIA_NamePropertyId) + "|" + Get(eSecret, #UIA_HelpTextPropertyId), "Mindestens 8 Zeichen|-", "sonst der Name") : CheckNews("Name Mindestens 8 Zeichen=Mindestens 8 Zeichen", "sonst der Name")
AUI::ControlSetTooltip(secret, "") : CheckText(Get(eSecret, #UIA_NamePropertyId), "-", "und ohne ihn keiner") : CheckNews("Name =", "und ohne ihn keiner")
AUI::ControlSetAccessibleName(field, "Ort") : CheckText(Get(eField, #UIA_NamePropertyId) + Get(eField, #UIA_LabeledByPropertyId), "Ort-", "er geht vor dem Label") : AUI::ControlSetAccessibleName(field, "") : SkipNews()
AUI::ControlSetAccessibleName(button, "Datei speichern") : CheckText(Get(eButton, #UIA_NamePropertyId), "Datei speichern", "und vor der Beschriftung") : AUI::ControlSetAccessibleName(button, "") : SkipNews() : AUI::ControlSetText(button, "Sichern") : CheckText(Get(eButton, #UIA_NamePropertyId), "Sichern", "neue Beschriftung") : CheckNews("Name Sichern=Sichern", "neue Beschriftung")
AUI::ControlSetAccessibleName(image, "Logo") : CheckText(Right(Tree(0, "control"), 32), ",Image Logo,Button In der Zeile]", "ein Bild mit Namen zählt") : AUI::ControlSetAccessibleName(image, "") : SkipNews()
AUI::ControlShow(label, 0) : CheckText(Get(eField, #UIA_NamePropertyId) + Get(eField, #UIA_LabeledByPropertyId), "Straße-", "auch ein verborgenes Label benennt") : AUI::ControlShow(label, 1) : SkipNews()
i = AUI::ScrollAreaCreate(view, 500, 300, 90, 90) : n = AUI::LabelCreate(view, 500, 280, 90, 20, "Draußen", 0) : e = AUI::SliderCreate(i, 0, 0, 50, 30, 0, 9) : Pump() : Check(Bool(Find("", #UIA_SliderControlTypeId) > 0), "ein Label außerhalb des Scrollbereichs benennt nichts darin") : AUI::ObjectFree(i) : AUI::ObjectFree(n) : SkipNews()
CheckQuad(AUI::ControlSetAccessibleName(row, "x"), 0, "Zeile") : CheckError(AUI::#ErrorCode_WrongType, "Zeile") : CheckQuad(AUI::ControlSetAccessibleName(view, "x"), 0, "View") : CheckError(AUI::#ErrorCode_WrongType, "View") : CheckQuad(AUI::ControlSetAccessibleName(4711, "x"), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle")
AUI::TestFailAlloc(1) : CheckQuad(AUI::ControlSetAccessibleName(button, "x"), 0, "ohne Speicher") : CheckError(AUI::#ErrorCode_OutOfMemory, "ohne Speicher") : AUI::TestFailAlloc(0) : CheckText(Get(eButton, #UIA_NamePropertyId), "Sichern", "dann bleibt der alte") : CheckNews(#Silent, "Fehler melden nichts")

; --- Was das Programm und der Benutzer ändern ---

AUI::ControlSetText(volume, "Laut") : AUI::ControlSetValue(check, 1) : AUI::ControlSetValue(slider, 7) : AUI::ControlSetValue(progress, 5) : AUI::ControlSetValue(progress, 6) : AUI::ControlSetValue(blue, 1) : AUI::ControlSetValue(list, 4) : AUI::ControlSetValue(combo, 0) : AUI::ControlSetText(field, "Ulm")
CheckNews("Caret Straße,Name Laut=Laut,Number =6,Number Laut=7,Selected Blau,Selected Ort 5,Text Straße,Toggle Immer=1,Value =Klein,Value Straße=Ulm", "vom Programm geändert, je Control eine Meldung")
For i = 1 To 100 : AUI::ListAdd(list, "neu") : Next : CheckNews("Children Orte", "100 Einträge sind eine Meldung") : AUI::ListRemove(list, 0) : CheckNews("Children Orte", "einer weniger") : CheckText(Get(Walk(eList, "first"), #UIA_NamePropertyId) + Get(Walk(eList, "last"), #UIA_SizeOfSetPropertyId), "Ort 2105", "Einträge") : AUI::ListClear(list) : CheckNews("Children Orte", "geleert") : CheckText(Tree(eList), "List Orte", "geleert")
i = AUI::ButtonCreate(view, 10, 260, 80, 30, "Neu") : e = AUI::ButtonCreate(area, 10, 300, 80, 30, "darin") : CheckNews("Children ,Children ", "neue Controls, eines in der View, eines im Scrollbereich") : AUI::ObjectFree(e) : AUI::ObjectFree(i) : CheckNews("Children ,Children ", "wieder fort")
For i = 1 To 6 : AUI::ListAdd(list, "Ort " + i) : Next : SkipNews() : AUI::ControlFocus(list) : CheckNews("Focus Orte", "Fokus auf der Liste, nichts gewählt") : Key(#VK_DOWN) : CheckNews("Focus Ort 1,Selected Ort 1", "Pfeiltaste") : CheckText(Get(Find("Ort 1"), #UIA_HasKeyboardFocusPropertyId) + Get(eList, #UIA_HasKeyboardFocusPropertyId), "10", "der Eintrag hat ihn")
n = AUI::TestCounter(3) : For i = 1 To 150 : PostMessage_(window, #WM_KEYDOWN, #VK_DOWN, 1) : PostMessage_(window, #WM_KEYDOWN, #VK_UP, 1) : Pump(1) : Next : Pump() : i = AUI::TestCounter(3) : Check(Bool(i < n + 110), "300 Tasten sammeln nichts an", ": " + Str(n) + " -> " + Str(i)) : SkipNews()
Key(#VK_TAB) : CheckNews("Focus ", "Tab zur ComboBox") : Key(#VK_DOWN) : CheckNews("Value =Groß", "Pfeiltaste") : AUI::ControlFocus(field) : CheckNews("Focus Straße", "Textfeld") : PostMessage_(window, #WM_CHAR, 'x', 1) : CheckNews("Caret Straße,Text Straße,Value Straße=xUlm", "tippen") : Key(#VK_RIGHT) : CheckNews("Caret Straße", "Cursor") : AUI::ControlFocus(secret) : SkipNews() : PostMessage_(window, #WM_CHAR, 'y', 1) : CheckNews("Value =●●●●●", "im Passwort nur Punkte")
AUI::ControlFocus(button) : CheckNews("Focus Sichern", "Button") : Key(#VK_SPACE) : PostMessage_(window, #WM_KEYUP, #VK_SPACE, 1) : CheckNews("Invoked Sichern", "Leertaste") : AUI::ControlEnable(button, 0) : CheckNews("Enabled Sichern=0,Focus Immer", "gesperrt: der Fokus geht weiter") : AUI::ControlEnable(button, 1) : SetFocus_(WindowID(0)) : SkipNews() : SetFocus_(window) : CheckNews("Focus Immer", "das Fenster bekommt ihn wieder") : Clicks = 0
Dim many(199) : For i = 0 To 199 : many(i) = AUI::LabelCreate(view, 0, 380, 10, 10, "", 0) : Next : SkipNews() : For i = 0 To 199 : AUI::ControlSetText(many(i), "n") : Next : Pump() : CheckText(Str(CountString(Ask("events", "200"), "Name n=n")), "200", "200 Meldungen auf einmal") : For i = 0 To 199 : AUI::ObjectFree(many(i)) : Next : CheckNews("Children ", "alle fort")

; --- ComboBox, Menü und Tooltip haben eigene Fenster ---

AUI::ControlFocus(combo) : SkipNews() : CheckText(Act(eCombo, "expand") + Get(eCombo, #UIA_ExpandCollapseExpandCollapseStatePropertyId) + Act(eCombo, "expand"), "ok1ok", "aufklappen") : CheckNews("Expanded =1,Focus Groß", "aufklappen", #True) : popup = Val(Ask("window", Str(AUI::TestPopup(0, 0)))) : CheckText(Tree(popup), "Pane[List[Item Klein,Item Groß]]", "Aufklappfenster")
AUI::ControlSetAccessibleName(combo, "Größe") : CheckText(Tree(popup), "Pane[List Größe[Item Klein,Item Groß]]", "seine Liste heißt wie die ComboBox") : SkipNews() : Key(#VK_UP) : CheckNews("Focus Klein,Selected Klein", "Pfeiltaste", #True) : CheckText(Get(Find("Klein", 0, popup), #UIA_HasKeyboardFocusPropertyId) + Get(eCombo, #UIA_HasKeyboardFocusPropertyId), "10", "Fokus im Aufklappfenster")
CheckText(Act(Find("Klein", 0, popup), "invoke"), "ok", "Eintrag übernehmen") : CheckEvents(1, AUI::#Event_Change, combo, "Eintrag übernehmen") : CheckText(AUI::ControlGetText(combo) + Str(AUI::TestPopup(0, 0)), "Klein0", "übernommen und zu") : CheckNews("Expanded Größe=0,Focus Größe,Value Größe=Klein", "übernommen und zu", #True) : CheckText(Get(Find("Klein", 0, popup), #UIA_IsOffscreenPropertyId), "1", "seine Einträge sind jetzt verborgen")
; Wählen heißt hier übernehmen, gleich ob über das Aufklappfenster oder über die ComboBox selbst
Act(eCombo, "expand") : SkipNews() : CheckText(Act(Find("Groß", 0, Val(Ask("window", Str(AUI::TestPopup(0, 0))))), "select"), "ok", "im Aufklappfenster wählen") : CheckEvents(1, AUI::#Event_Change, combo, "im Aufklappfenster wählen") : CheckText(AUI::ControlGetText(combo) + Str(AUI::TestPopup(0, 0)), "Groß0", "gewählt und zu")
Act(eCombo, "expand") : SkipNews() : Clicks = 0 : CheckText(Act(Find("Klein", 0, eCombo), "select"), "ok", "aufgeklappt, aber über die ComboBox") : CheckEvents(1, AUI::#Event_Change, combo, "über die ComboBox") : CheckText(AUI::ControlGetText(combo) + Str(AUI::TestPopup(0, 0)), "Klein0", "auch gewählt und zu") : SkipNews() : Clicks = 0
Act(eCombo, "expand") : CheckText(Act(eCombo, "collapse") + Act(eCombo, "collapse") + Get(eCombo, #UIA_ExpandCollapseExpandCollapseStatePropertyId), "okok0", "zuklappen") : AUI::ListClear(combo) : CheckText(Act(eCombo, "expand"), #Refused, "ohne Einträge") : SkipNews() : Clicks = 0

menu = AUI::MenuCreate(view) : item = AUI::MenuAdd(menu, "Öffnen" + #T + "Strg+O") : AUI::MenuAdd(menu, "") : marked = AUI::MenuAdd(menu, "Raster") : AUI::ControlSetValue(marked, 1) : off = AUI::MenuAdd(menu, "Drucken") : AUI::ControlEnable(off, 0) : SkipNews()
AUI::MenuShow(menu, button) : CheckNews("MenuOpened ", "Menü öffnen", #True) : popup = Val(Ask("window", Str(AUI::TestPopup(0, 0)))) : CheckText(Tree(popup), "Menu[MenuItem Öffnen,Separator,MenuItem Raster,MenuItem Drucken]", "Menü") : CheckText(Tree(popup, "content"), "Menu[MenuItem Öffnen,MenuItem Raster,MenuItem Drucken]", "eine Linie ist kein Inhalt")
eItem = Find("Öffnen", 0, popup) : eMarked = Find("Raster", 0, popup) : eOff = Find("Drucken", 0, popup)
CheckText(Get(eItem, #UIA_AcceleratorKeyPropertyId) + Get(eItem, #UIA_PositionInSetPropertyId) + Get(eItem, #UIA_SizeOfSetPropertyId) + Get(eItem, #UIA_IsTogglePatternAvailablePropertyId) + Get(eItem, #UIA_IsInvokePatternAvailablePropertyId) + Get(eItem, #UIA_IsKeyboardFocusablePropertyId), "Strg+O13-11", "Eintrag") : CheckText(Get(eMarked, #UIA_ToggleToggleStatePropertyId) + Get(eMarked, #UIA_AcceleratorKeyPropertyId) + Get(eOff, #UIA_IsEnabledPropertyId) + Get(eOff, #UIA_PositionInSetPropertyId), "1-03", "Häkchen und gesperrt")
Key(#VK_DOWN) : CheckNews("Focus Öffnen", "Pfeiltaste", #True) : CheckText(Get(eItem, #UIA_HasKeyboardFocusPropertyId), "1", "Pfeiltaste") : Key(#VK_DOWN) : CheckNews("Focus Raster", "über die Linie hinweg", #True) : CheckText(Act(eOff, "invoke"), #Locked, "gesperrter Eintrag") : CheckText(Act(eItem, "invoke"), "ok", "Eintrag wählen") : CheckEvents(1, AUI::#Event_Click, item, "Eintrag wählen") : CheckNews("Focus Größe,Invoked Öffnen,MenuClosed ", "Eintrag wählen", #True) : CheckText(Act(eItem, "invoke"), #Gone, "das Menü ist zu")

SetWindowsHookEx_(#WH_GETMESSAGE, @NoLeave(), 0, GetCurrentThreadId_())
n = AUI::TestCounter(3) : For i = 1 To 20 : AUI::MenuShow(menu, button) : Pump() : Key(#VK_ESCAPE) : Next : SkipNews() : i = AUI::TestCounter(3) : Check(Bool(i < n + 8), "20-mal geöffnet sammelt nichts an", ": " + Str(n) + " -> " + Str(i))
AUI::ControlSetTooltip(button, "Schreibt alles auf die Platte") : SkipNews() : Mouse(view, #WM_MOUSEMOVE, 210, 20) : Send(#WM_TIMER, 1, 0) : CheckNews("TipOpened Schreibt alles auf die Platte", "Tooltip", #True) : CheckText(Tree(Val(Ask("window", Str(AUI::TestPopup(view, 3))))), "ToolTip Schreibt alles auf die Platte", "Tooltip") : Send(#WM_MOUSELEAVE, 0, 0) : CheckNews("TipClosed Schreibt alles auf die Platte", "Tooltip schließt", #True)
; Am Eintrag eines Menüs ist er der Hilfetext, auch ohne die Maus
AUI::ControlSetTooltip(item, "Holt eine Datei von der Platte") : AUI::MenuShow(menu, button) : Pump() : Delay(120) : SkipNews() : popup = Val(Ask("window", Str(AUI::TestPopup(0, 0)))) : eItem = Find("Öffnen", 0, popup) : CheckText(Get(eItem, #UIA_NamePropertyId) + "|" + Get(eItem, #UIA_HelpTextPropertyId) + "|" + Get(Find("Raster", 0, popup), #UIA_HelpTextPropertyId), "Öffnen|Holt eine Datei von der Platte|-", "Hilfetext eines Eintrags")
SendMessage_(AUI::TestPopup(0, 0), #WM_MOUSEMOVE, 0, 40 | 15 << 16) : SendMessage_(AUI::TestPopup(0, 0), #WM_TIMER, 1, 0) : CheckNews("Focus Öffnen,TipOpened Holt eine Datei von der Platte", "Tooltip im Menü", #True) : CheckText(Tree(Val(Ask("window", Str(AUI::TestMenu(12, 1))))), "ToolTip Holt eine Datei von der Platte", "Tooltip im Menü") : CheckText(Tree(popup), "Menu[MenuItem Öffnen,Separator,MenuItem Raster,MenuItem Drucken]", "das Menü ist wie ohne ihn")
Key(#VK_SHIFT) : CheckNews("TipClosed Holt eine Datei von der Platte", "Tooltip im Menü schließt", #True) : Key(#VK_ESCAPE) : SkipNews() : AUI::ControlSetTooltip(item, "")

; --- Oberfläche aus SVG ---

; <desc> ist der Name, ohne sichtbare Beschriftung auch <title>. Sonst gilt, was immer gilt
second = AUI::ViewCreate(WindowID(0), 0, #High, 300, 200)
Define svg$ = "<svg xmlns='http://www.w3.org/2000/svg' width='300' height='200'>" +
              "<rect id='button-a' width='50' height='20'><title>Sichtbar</title></rect><rect id='button-b' width='50' height='20'><title>Los</title><desc>  Druck " + #LF$ + " starten </desc></rect>" +
              "<rect id='button-c' width='50' height='20'><desc>Nur gesprochen</desc></rect><rect id='slider-d' width='50' height='20'><title>Laut</title></rect>" +
              "<rect id='progress-e' width='50' height='20'><title>Titel</title><desc>Fortschritt</desc></rect><g id='image-f'><title>Logo</title><rect width='50' height='20'/></g>" +
              "<rect id='image-g' width='50' height='20'/><text id='label-h' y='50'>Name:</text><rect id='field-i' width='50' height='20'><title>Inhalt</title></rect>" +
              "<rect id='field-j' width='50' height='20'><title>Berlin</title><desc>Ort</desc></rect><rect id='checkbox-k' width='50' height='20'><title>Haken</title><desc/></rect></svg>"
Define surface = AUISvg::GuiParse(second, svg$) : Check(Bool(surface And AUISvg::Report() = ""), "Oberfläche aus SVG")
popup = Val(Ask("window", Str(AUI::ViewWindow(second))))
CheckText(Tree(popup), "Pane[Button Sichtbar,Button Druck starten,Button Nur gesprochen,Slider Laut,Progress Fortschritt,Image Logo,Image,Text Name:,Edit Name:,Edit Ort,CheckBox Haken]", "Namen aus SVG")
CheckText(AUI::ControlGetText(AUISvg::GuiControl(surface, "button-b")) + "|" + AUI::ControlGetText(AUISvg::GuiControl(surface, "button-c")) + "|" + AUI::ControlGetText(AUISvg::GuiControl(surface, "field-j")), "Los||Berlin", "zu sehen ist davon nichts")
AUI::ObjectFree(second) : Pump() : SkipNews()

; --- Editor: Textbereiche prüft AccessEditorTests.pb ---

second = AUI::ViewCreate(WindowID(0), 0, #High, 300, 200) : AUI::TestSetDpi(second, 96) : AUI::LabelCreate(second, 10, 10, 100, 20, "Notiz", 0) : i = AUI::EditorCreate(second, 10, 30, 200, 100, "Hallo" + #LF$ + "Welt") : popup = Val(Ask("window", Str(AUI::ViewWindow(second)))) : e = Find("Notiz", #UIA_EditControlTypeId, popup)
other = window : window = AUI::ViewWindow(second) : CheckElement(e, "Name=Notiz Label=Notiz Lage=10,30,200,100 +fokussierbar +benutzbar Wert=Hallo\nWelt Stelle=-1 Ausschnitt=100 Stelle=-1 +Value +Scroll +Text", "Editor") : window = other : CheckText(Ask("read", Str(e)), "Hallo\nWelt", "Editor lesen")
AUI::ControlFocus(i) : AUI::TextFieldSelect(i, 5, 0) : SkipNews() : Key('X') : CheckText(AUI::ControlGetText(i), "Hallox" + #LF$ + "Welt", "tippen im Editor") : CheckNews("Caret Notiz,Text Notiz", "Tippen meldet Text und Cursor, aber nicht den ganzen Wert") : Key(#VK_RETURN) : CheckNews("Caret Notiz,Text Notiz", "Eingabetaste")
Key(#VK_DOWN) : CheckNews("Caret Notiz", "Pfeiltaste nur den Cursor") : AUI::EditorAppend(i, #LF$ + "mehr") : CheckNews("Text Notiz", "Anhängen nur den Text") : CheckText(Act(e, "text", "neu"), "ok", "Text im Editor ersetzen") : CheckText(AUI::ControlGetText(i), "neu", "Text im Editor ersetzen")
AUI::ControlSetText(i, ReplaceString(Space(30), " ", "Zeile" + #LF$) + "Schluss") : SkipNews() : Clicks = 0 : n = AUI::TestEditor(i, 1) - AUI::TestEditor(i, 2) : CheckText(Get(e, #UIA_ScrollVerticallyScrollablePropertyId) + Get(e, #UIA_ScrollVerticalScrollPercentPropertyId) + Get(e, #UIA_ScrollHorizontallyScrollablePropertyId), "100", "ein langer Text beginnt oben") : CheckText(Act(e, "percent", "-1", "100") + Str(AUI::TestEditor(i, 0)) + Get(e, #UIA_ScrollVerticalScrollPercentPropertyId), "ok" + Str(n) + "100", "Editor ans Ende")
CheckText(Act(e, "scroll", "2", "1") + Str(AUI::TestEditor(i, 0)) + Act(e, "scroll", "2", "0") + Str(AUI::TestEditor(i, 0)), "ok" + Str(n - 1) + "ok" + Str(n - 1 - AUI::TestEditor(i, 2)), "eine Zeile und eine Seite zurück") : CheckText(Act(e, "scroll", "4", "2") + Act(e, "percent", "-1", "101"), #Refused + #Invalid, "quer oder außerhalb nicht") : CheckEvents(0, 0, 0, "davon erfährt das Programm nichts")
AUI::ObjectFree(second) : SetFocus_(window) : Pump() : SkipNews() : Clicks = 0

; --- Was der Client länger behält als wir ---

; Er hält 30 Elemente fest, die es nicht mehr gibt. UIA bekommt sie trotzdem los
Dim many(29) : n = AUI::TestCounter(3) : For i = 0 To 29 : many(i) = AUI::ButtonCreate(view, 500, 300, 50, 20, "Viele " + i) : Next : Pump() : For i = 0 To 29 : e = Find("Viele " + i) : Next
i = AUI::TestCounter(3) : Check(Bool(i >= n + 30), "je Element ein Provider", ": " + Str(n) + " -> " + Str(i)) : For i = 0 To 29 : AUI::ObjectFree(many(i)) : Next : SkipNews() : i = AUI::TestCounter(3) : Check(Bool(i < n + 5), "danach sind sie wieder frei", ": " + Str(n) + " -> " + Str(i))
AUI::ObjectFree(button) : CheckText(Get(eButton, #UIA_NamePropertyId) + Act(eButton, "invoke") + Str(Walk(eButton, "next")), #Gone + "kein Muster-1", "Control freigegeben") : button = AUI::ButtonCreate(view, 200, 10, 100, 30, "Nachfolger") : CheckText(Get(eButton, #UIA_NamePropertyId), #Gone, "ein neues auf seinem Platz ist ein anderes") : Pump()
e = Find("Ort 6") : AUI::ListRemove(list, 5) : CheckText(Get(e, #UIA_NamePropertyId), #Gone, "Eintrag entfernt") : AUI::ListAdd(list, "x") : CheckText(Get(e, #UIA_NamePropertyId), "x", "ein Eintrag ist seine Zeile") : AUI::ObjectFree(menu) : CheckText(Get(eItem, #UIA_NamePropertyId) + Get(popup, #UIA_NamePropertyId), #Gone + #Gone, "Menü freigegeben")
second = AUI::ViewCreate(WindowID(0), 0, #High, 200, 100) : i = AUI::ButtonCreate(second, 0, 0, 80, 30, "Zweite View") : popup = Val(Ask("window", Str(AUI::ViewWindow(second)))) : e = Find("Zweite View", 0, popup) : CheckText(Act(e, "invoke"), "ok", "zweite View") : CheckEvents(1, AUI::#Event_Click, i, "zweite View") : AUI::ObjectFree(second) : CheckText(Get(e, #UIA_NamePropertyId) + Get(popup, #UIA_NamePropertyId), #Gone + #Gone, "View freigegeben")
CheckQuad(AUI::Shutdown(), 0, "keine Lecks, obwohl der Client noch Elemente hat") : CheckText(Get(eList, #UIA_NamePropertyId) + Get(Root, #UIA_NamePropertyId) + Act(eCheck, "toggle"), #Gone + #Gone + "kein Muster", "nach Shutdown")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : check = AUI::CheckboxCreate(view, 0, 0, 80, 30, "Neustart") : Pump() : CheckText(Get(eCheck, #UIA_NamePropertyId), #Gone, "nach einem Neustart") : CheckText(Tree(Val(Ask("window", Str(window)))), "Pane[CheckBox Neustart]", "ist alles Neue wieder da") : SkipNews() : AUI::ControlSetText(check, "Neu") : CheckNews("Name Neu=Neu", "auch die Ereignisse")

CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : StopClient()
i = ElapsedMilliseconds() : While AUI::TestCounter(3) And ElapsedMilliseconds() - i < 3000 : Pump() : Wend : CheckQuad(AUI::TestCounter(3), 0, "kein COM-Objekt übrig")
TestEnd()
