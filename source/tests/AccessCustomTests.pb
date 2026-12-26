; AccessCustomTests.pb - prüft eigene Controls mit einem echten Client für UI Automation. Wie das geht, steht in
; AccessTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "UiaClient.pbi"
UiaClientRun()
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Access.pbi"

Global Freed, FreeOnKey, FreeOnPaint

Procedure.l Proc(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Select Event
    Case AUI::#Custom_Paint : AUI::PaintBox(0, 0, X, Y, RGB(200, 30, 30), 0, 0) : If FreeOnPaint = Control : FreeOnPaint = 0 : AUI::ObjectFree(Control) : EndIf
    Case AUI::#Custom_Free : Freed + 1
  EndSelect
EndProcedure

Define general, button, switch, slider, progress, image, silent, label, area, far, i, ok
Define eGeneral, eButton, eSwitch, eSlider, eProgress, eImage, eFar
AUI::Init() : OpenTestWindow(0, #W, #H)
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Pump()
general = AUI::CustomCreate(view, 10, 10, 100, 40, "Klavier", AUI::#Role_General, @Proc(), 1)
button = AUI::CustomCreate(view, 120, 10, 100, 40, "Los", AUI::#Role_Button, @Proc(), 2)
switch = AUI::CustomCreate(view, 230, 10, 100, 40, "Licht", AUI::#Role_Switch, @Proc(), 3)
AUI::LabelCreate(view, 10, 60, 100, 30, "Helligkeit", 0) : slider = AUI::CustomCreate(view, 120, 60, 100, 30, "", AUI::#Role_Slider, @Proc(), 4) : AUI::ControlSetRange(slider, 0, 200) : AUI::ControlSetValue(slider, 30)
AUI::LabelCreate(view, 10, 100, 100, 30, "Fortschritt", 0) : progress = AUI::CustomCreate(view, 120, 100, 100, 30, "", AUI::#Role_Progress, @Proc(), 5) : AUI::ControlSetValue(progress, 60)
image = AUI::CustomCreate(view, 10, 140, 50, 50, "Diagramm: Umsatz steigt", AUI::#Role_Image, @Proc(), 6) : silent = AUI::CustomCreate(view, 70, 140, 50, 50, "", AUI::#Role_Image, @Proc(), 7)
area = AUI::ScrollAreaCreate(view, 10, 200, 200, 80) : far = AUI::CustomCreate(area, 0, 300, 100, 30, "Unten", AUI::#Role_Button, @Proc(), 8)
AUI::ControlSetTooltip(button, "Startet alles") : Pump() : StartClient()

; --- Baum und Eigenschaften ---

eGeneral = Find("Klavier") : eButton = Find("Los") : eSwitch = Find("Licht") : eSlider = Find("Helligkeit", #UIA_SliderControlTypeId) : eProgress = Find("Fortschritt", #UIA_ProgressBarControlTypeId) : eImage = Find("Diagramm: Umsatz steigt") : eFar = Find("Unten")
CheckText(Get(eGeneral, #UIA_ControlTypePropertyId) + Get(eButton, #UIA_ControlTypePropertyId) + Get(eSwitch, #UIA_ControlTypePropertyId) + Get(eImage, #UIA_ControlTypePropertyId), Str(#UIA_CustomControlTypeId) + Str(#UIA_ButtonControlTypeId) + Str(#UIA_CheckBoxControlTypeId) + Str(#UIA_ImageControlTypeId), "Art")
CheckElement(eGeneral, "Name=Klavier Lage=10,10,100,40 +fokussierbar +benutzbar", "#Role_General")
CheckElement(eButton, "Name=Los Hilfe=Startet alles Lage=120,10,100,40 +fokussierbar +benutzbar +Invoke", "#Role_Button")
CheckElement(eSwitch, "Name=Licht Lage=230,10,100,40 +fokussierbar +benutzbar Haken=0 +Toggle", "#Role_Switch")
CheckElement(eSlider, "Name=Helligkeit Label=Helligkeit Lage=120,60,100,30 +fokussierbar +benutzbar Zahl=30 von=0 bis=200 Schritt=1 Sprung=20 +RangeValue", "#Role_Slider, das Label davor ist der Name")
CheckElement(eProgress, "Name=Fortschritt Label=Fortschritt Lage=120,100,100,30 +benutzbar Zahl=60 von=0 bis=100 Schritt=1 Sprung=10 +fest +RangeValue", "#Role_Progress")
CheckElement(eImage, "Name=Diagramm: Umsatz steigt Lage=10,140,50,50 +benutzbar", "#Role_Image")
CheckQuad(CountString(Tree(0, "content"), "Image"), 1, "ein Bild ohne Namen wird übergangen")
CheckText(Get(eFar, #UIA_IsOffscreenPropertyId), "1", "im Scrollbereich nicht zu sehen")
SetFocus_(window) : Pump() : SetFocus_(WindowID(0)) : Pump() : Ask("listen", Str(GetCurrentProcessId_())) : CheckNews(#Silent, "noch ist nichts geschehen") : Clicks = 0

; --- Bedienen ---

CheckText(Act(eButton, "invoke"), "ok", "Button") : CheckEvents(1, AUI::#Event_Click, button, "Button") : CheckNews("Invoked Los", "Button")
AUI::CustomClick(button) : CheckNews("Invoked Los", "CustomClick meldet es auch") : Clicks = 0
CheckText(Act(eSwitch, "toggle"), "ok", "Schalter") : CheckEvents(1, AUI::#Event_Change, switch, "Schalter") : CheckNews("Toggle Licht=1", "Schalter") : AUI::CustomChange(switch, 0) : CheckNews("Toggle Licht=0", "CustomChange") : Clicks = 0
CheckText(Act(eSlider, "number", "150") + Str(AUI::ControlGetValue(slider)), "ok150", "Slider") : CheckEvents(1, AUI::#Event_Change, slider, "Slider") : CheckNews("Number Helligkeit=150", "Slider") : CheckText(Act(eSlider, "number", "201"), #Invalid, "Slider, zu groß")
AUI::ControlSetValue(progress, 61) : CheckNews("Number Fortschritt=61", "Fortschritt") : CheckText(Act(eProgress, "number", "5"), #Refused, "Fortschritt ist nur Anzeige") : CheckEvents(0, 0, 0, "Fortschritt")
SetFocus_(window) : AUI::ControlFocus(slider) : SkipNews() : CheckText(Act(eGeneral, "focus"), "ok", "Fokus") : CheckQuad(AUI::TestFocus(view), general, "Fokus") : CheckNews("Focus Klavier", "Fokus") : AUI::ControlFocus(slider) : CheckNews("Focus Helligkeit", "ControlFocus")
; UIA gibt den Fokus manchmal erst dem Fenster, das ihn schon hat, siehe win_OnKillFocus
SendMessage_(window, #WM_KILLFOCUS, window, 0) : SendMessage_(window, #WM_SETFOCUS, window, 0) : CheckNews(#Silent, "Fokus an dasselbe Fenster ist nichts Neues") : SendMessage_(window, #WM_KILLFOCUS, WindowID(0), 0) : SendMessage_(window, #WM_SETFOCUS, WindowID(0), 0) : CheckNews("Focus Helligkeit", "kommt er von woanders zurück, schon")
AUI::ControlSetText(general, "Orgel") : CheckText(Get(eGeneral, #UIA_NamePropertyId), "Orgel", "neuer Text") : CheckNews("Name Orgel=Orgel", "neuer Text")
CheckText(Act(eFar, "reveal") + Get(eFar, #UIA_IsOffscreenPropertyId), "ok0", "in den Blick geholt") : SkipNews()
AUI::ControlEnable(button, 0) : CheckNews("Enabled Los=0", "gesperrt") : CheckText(Act(eButton, "invoke"), #Locked, "gesperrt") : AUI::ControlEnable(button, 1) : SkipNews() : Clicks = 0

; --- Freigabe ---

Ask("deaf") : AUI::ObjectFree(general) : CheckText(Get(eGeneral, #UIA_NamePropertyId), #Gone, "freigegeben") : CheckQuad(Freed, 1, "#Custom_Free") : FreeOnPaint = button : AUI::CustomRedraw(button) : Pump() : CheckText(Get(eButton, #UIA_NamePropertyId) + Str(Freed), #Gone + "2", "beim Zeichnen freigegeben")
ok = #True : For i = 1 To 50 : button = AUI::CustomCreate(view, 120, 10, 100, 40, "Neu", 1, @Proc(), 0) : eButton = Find("Neu") : If eButton < 1 Or Act(eButton, "invoke") <> "ok" : ok = #False : EndIf : AUI::ObjectFree(button) : If Get(eButton, #UIA_NamePropertyId) <> #Gone : ok = #False : EndIf : Next : Check(ok, "50-mal anlegen, auslösen, freigeben") : CheckQuad(Freed, 52, "jedes Mal #Custom_Free")
CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : CheckQuad(Freed, 58, "Shutdown") : StopClient()
i = ElapsedMilliseconds() : While AUI::TestCounter(3) And ElapsedMilliseconds() - i < 3000 : Pump() : Wend : CheckQuad(AUI::TestCounter(3), 0, "kein COM-Objekt übrig")
TestEnd()
