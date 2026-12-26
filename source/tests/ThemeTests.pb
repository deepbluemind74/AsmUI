; ThemeTests.pb - prüft den hohen Kontrast, helles und dunkles Design prüft LayoutTests.pb
;
; Der Prüfkörper ersetzt die Antworten von Windows, die Einstellung des Benutzers bleibt unberührt. Die fünf
; Farben sind so gewählt, dass jede Mischung verrät, woraus sie entstand: Kommt irgendwo noch eine Farbe des
; Designs vor, liegt sie auf keiner Strecke zwischen zweien davon.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#Face = 0 : #Type = 1 : #Choice = 2 : #OnChoice = 3 : #Dim = 4 ; wie THM_... in theme.inc
Structure HighContrast
  cbSize.l
  dwFlags.l
  *scheme
EndStructure

Structure FiveColors
  color.l[5] ; wie von RGB()
EndStructure

Global System.FiveColors, Themes, ThemeHandles$

Procedure SetColors(face, text, mark, marked, gray)
  System\color[0] = face : System\color[1] = text : System\color[2] = mark : System\color[3] = marked : System\color[4] = gray
EndProcedure

; Eine der fünf Farben so, wie Pixel() sie liefert
Procedure Is(index)
  Protected color = System\color[index]
  ProcedureReturn Red(color) << 16 | Green(color) << 8 | Blue(color)
EndProcedure

; Wie viel Prozent einer Farbe b stecken in dieser Mischung mit a? -1 = es ist keine Mischung aus beiden
Procedure Share(color, a, b)
  Protected dot, length, part.d, dr, dg, db, r, g, i
  dr = Red(Is(b)) - Red(Is(a)) : dg = Green(Is(b)) - Green(Is(a)) : db = Blue(Is(b)) - Blue(Is(a))
  r = Red(color) - Red(Is(a)) : g = Green(color) - Green(Is(a)) : i = Blue(color) - Blue(Is(a))
  dot = r * dr + g * dg + i * db : length = dr * dr + dg * dg + db * db
  If dot < 0 Or dot > length : ProcedureReturn -1 : EndIf
  part = dot : part / length
  If Abs(part * dr - r) > 2.5 Or Abs(part * dg - g) > 2.5 Or Abs(part * db - i) > 2.5 : ProcedureReturn -1 : EndIf
  ProcedureReturn Round(part * 100, #PB_Round_Down)
EndProcedure

Procedure Allowed(color)
  Protected a, b
  For a = 0 To 3 : For b = a + 1 To 4 : If Share(color, a, b) >= 0 : ProcedureReturn #True : EndIf : Next : Next
  ProcedureReturn #False
EndProcedure

; Prüft jedes Pixel des letzten Bilds. In der View treffen am Knopf des Sliders, an den runden Ecken des
; Fortschrittsbalkens und am Bogen des Drehreglers drei der Farben aufeinander, die Stellen fehlen deshalb
Procedure CheckAllowed(w, h, name$)
  Protected x, y, bad, first$, color, last = -1, good
  For y = 0 To h - 1
    For x = 0 To w - 1
      color = PeekL(*Image + (y * w + x) * 4) & $FFFFFF
      If w = #Wide And ((x < 110 And y >= 190 And y < 220) Or (x < 20 And y >= 230 And y < 250) Or (x < 70 And y >= 300 And y < 360)) : Continue : EndIf
      If color <> last : last = color : good = Allowed(color) : EndIf
      If good = 0 : bad + 1 : If first$ = "" : first$ = " zuerst $" + Hex(color) + " bei " + Str(x) + "," + Str(y) : EndIf : EndIf
    Next
  Next
  Check(Bool(bad = 0), name$ + ": nur Farben von Windows", ": " + Str(bad) + " andere Pixel," + first$)
EndProcedure

; Zählt Pixel einer der fünf Farben in einem Rechteck
Procedure CountColor(index, left, top, right, bottom, w = #Wide)
  Protected x, y, n, color = Is(index)
  For y = top To bottom - 1 : For x = left To right - 1 : n + Bool(PeekL(*Image + (y * w + x) * 4) & $FFFFFF = color) : Next : Next
  ProcedureReturn n
EndProcedure

; Steht hier Schrift in einer Farbe auf einer anderen, und kommt keine dritte vor?
Procedure CheckInk(ink, ground, left, top, right, bottom, name$, w = #Wide)
  Protected x, y, text, plain, other, share
  For y = top To bottom - 1
    For x = left To right - 1
      share = Share(PeekL(*Image + (y * w + x) * 4) & $FFFFFF, ground, ink)
      If share < 0 : other + 1 : ElseIf share > 60 : text + 1 : ElseIf share = 0 : plain + 1 : EndIf
    Next
  Next
  Check(Bool(text > 3 And plain > 20 And other = 0), name$, ": Schrift " + Str(text) + ", Grund " + Str(plain) + ", andere " + Str(other))
EndProcedure

; Arbeitet die Nachrichten ab und zählt #Event_Theme
Procedure PumpThemes()
  Protected event, idle, message.MSG
  Themes = 0 : ThemeHandles$ = ""
  While idle < 3
    event = WindowEvent()
    If event = AUI::#Event And EventType() = AUI::#Event_Theme : Themes + 1 : ThemeHandles$ + " " + Str(EventData()) + "@" + Str(EventWindow()) : EndIf
    If event Or PeekMessage_(@message, 0, 0, 0, #PM_NOREMOVE) : idle = 0 : Else : idle + 1 : Delay(1) : EndIf
  Wend
EndProcedure

Procedure CheckThemes(expected$, name$)
  PumpThemes() : Check(Bool(ThemeHandles$ = expected$), name$, ": '" + ThemeHandles$ + "' statt '" + expected$ + "'")
EndProcedure

; Schaltet um, wie Windows es tut: Danach wird alles neu gezeichnet
Procedure Contrast(on)
  AUI::TestContrast(on, @System) : RedrawWindow_(WindowID(0), 0, 0, #RDW_INVALIDATE | #RDW_ALLCHILDREN)
EndProcedure

; Die echte Maus steht nicht über dem Fenster, Windows meldet deshalb gleich, sie habe es verlassen
Procedure NoLeave(code, wParam, *message.MSG)
  If code >= 0 And *message\message = #WM_MOUSELEAVE : *message\message = #WM_NULL : EndIf
  ProcedureReturn CallNextHookEx_(0, code, wParam, *message)
EndProcedure

Procedure Popup(what = 0)
  ProcedureReturn AUI::TestPopup(view, what)
EndProcedure

Define knob, knoboff, number, numberoff, tabs, tabsoff, label, off, button, icon, locked, check, checkoff, switch, switchoff, option, slider, slideroff, progress, progressoff, field, fieldoff, list, listoff, combo, area, image, svg, menu, item, last, second, i, n, w, h, box.RECT, before, high.HIGHCONTRAST
Define *Before = AllocateMemory(#Wide * #High * 4), *Dark = AllocateMemory(#Wide * #High * 4)

high\cbSize = SizeOf(HIGHCONTRAST) : SystemParametersInfo_(#SPI_GETHIGHCONTRAST, high\cbSize, @high, 0)
CheckQuad(AUI::ThemeHighContrast(), 0, "ThemeHighContrast ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ThemeHighContrast ohne Init")
AUI::Init() : CheckQuad(AUI::ThemeHighContrast(), high\dwFlags & 1, "sagt, was in Windows eingestellt ist")
SetColors(GetSysColor_(#COLOR_3DFACE), 0, 0, 0, 0) : AUI::TestContrast(0, @System) ; ab hier unabhängig davon
OpenTestWindow(0, #W, #H) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96)
second = AUI::ViewCreate(WindowID(0), #Wide, 0, 50, 50)

svg = AUISvg::Parse("<svg viewBox='0 0 16 16'><path fill='currentColor' d='M2 2h12v12H2z'/></svg>")
label = AUI::LabelCreate(view, 10, 5, 100, 20, "Beschriftung", 0) : off = AUI::LabelCreate(view, 120, 5, 100, 20, "Beschriftung", 0)
button = AUI::ButtonCreate(view, 10, 30, 100, 30, "Speichern") : locked = AUI::ButtonCreate(view, 120, 30, 100, 30, "Speichern")
icon = AUI::ButtonCreate(view, 230, 30, 30, 30, "") : AUI::ControlSetPicture(icon, svg) : image = AUI::ImageCreate(view, 270, 30, 30, 30, svg)
check = AUI::CheckboxCreate(view, 10, 70, 100, 30, "Haken") : AUI::ControlSetValue(check, 1) : checkoff = AUI::CheckboxCreate(view, 120, 70, 100, 30, "Haken") : AUI::ControlSetValue(checkoff, 1)
switch = AUI::SwitchCreate(view, 10, 110, 100, 30, "An") : AUI::ControlSetValue(switch, 1) : switchoff = AUI::SwitchCreate(view, 120, 110, 100, 30, "An") : AUI::ControlSetValue(switchoff, 1)
AUI::CheckboxCreate(view, 230, 70, 90, 30, "Leer") : AUI::SwitchCreate(view, 230, 110, 90, 30, "Aus") : AUI::OptionCreate(view, 230, 150, 90, 30, "Leer", 0)
option = AUI::OptionCreate(view, 10, 150, 100, 30, "Punkt", 0) : AUI::ControlSetValue(option, 1)
slider = AUI::SliderCreate(view, 10, 190, 100, 30, 0, 100) : AUI::ControlSetValue(slider, 50) : slideroff = AUI::SliderCreate(view, 120, 190, 100, 30, 0, 100) : AUI::ControlSetValue(slideroff, 50)
progress = AUI::ProgressCreate(view, 10, 230, 100, 20, 0, 100) : AUI::ControlSetValue(progress, 50) : progressoff = AUI::ProgressCreate(view, 120, 230, 100, 20, 0, 100) : AUI::ControlSetValue(progressoff, 50)
field = AUI::TextFieldCreate(view, 10, 260, 100, 30, "Text im Feld") : fieldoff = AUI::TextFieldCreate(view, 120, 260, 100, 30, "Text im Feld")
list = AUI::ListCreate(view, 330, 10, 100, 100) : listoff = AUI::ListCreate(view, 440, 10, 100, 100)
For i = 1 To 6 : AUI::ListAdd(list, "Zeile " + i) : AUI::ListAdd(listoff, "Zeile " + i) : Next : AUI::ControlSetValue(list, 1) : AUI::ControlSetValue(listoff, 1)
combo = AUI::ComboCreate(view, 330, 120, 100, 30) : AUI::ListAdd(combo, "Rot") : AUI::ListAdd(combo, "Grün") : AUI::ControlSetValue(combo, 1)
area = AUI::ScrollAreaCreate(view, 440, 120, 100, 100) : AUI::ButtonCreate(area, 10, 10, 70, 200, "Lang")
AUI::GroupCreate(view, 240, 230, 150, 70, "Rahmen") : knob = AUI::KnobCreate(view, 10, 300, 60, 60, 0, 100) : AUI::ControlSetValue(knob, 50) : knoboff = AUI::KnobCreate(view, 80, 300, 60, 60, 0, 100) : AUI::ControlSetValue(knoboff, 50)
number = AUI::NumberFieldCreate(view, 240, 310, 100, 30, 0, 100) : AUI::ControlSetValue(number, 42) : numberoff = AUI::NumberFieldCreate(view, 350, 310, 100, 30, 0, 100) : AUI::ControlSetValue(numberoff, 42)
tabs = AUI::TabsCreate(view, 400, 230, 220, 70) : AUI::TabsAdd(tabs, "Eins") : AUI::TabsAdd(tabs, "Zwei") : tabsoff = AUI::TabsAdd(tabs, "Drei")
AUI::ControlEnable(knoboff, 0) : AUI::ControlEnable(numberoff, 0) : AUI::ControlEnable(tabsoff, 0)
AUI::ControlEnable(off, 0) : AUI::ControlEnable(locked, 0) : AUI::ControlEnable(checkoff, 0) : AUI::ControlEnable(switchoff, 0) : AUI::ControlEnable(slideroff, 0) : AUI::ControlEnable(progressoff, 0) : AUI::ControlEnable(fieldoff, 0) : AUI::ControlEnable(listoff, 0)
Ground = AUI::ThemeBackground() : ShotAway() : CopyMemory(*Image, *Before, #Wide * #High * 4) : CheckPixel(200, 390, Red(Ground) << 16 | Green(Ground) << 8 | Blue(Ground), "vorher")
AUI::ThemeSet(AUI::#Theme_Dark) : ShotAway() : CopyMemory(*Image, *Dark, #Wide * #High * 4) : AUI::ThemeSet(AUI::#Theme_Light) : PumpThemes() : CheckQuad(Themes, 0, "ThemeSet meldet nichts, das Programm weiß es ja")

; --- Einschalten ---

SetColors(RGB(10, 30, 60), RGB(250, 240, 90), RGB(200, 60, 160), RGB(20, 250, 230), RGB(150, 90, 20))
Contrast(1) : CheckThemes(" " + Str(view) + "@0 " + Str(second) + "@0", "jede View meldet den Wechsel einmal") : Contrast(1) : CheckThemes("", "danach Ruhe")
CheckQuad(AUI::ThemeHighContrast(), 1, "ThemeHighContrast") : CheckQuad(AUI::ThemeBackground(), System\color[#Face], "ThemeBackground") : CheckQuad(AUI::ThemeGet(), AUI::#Theme_Light, "ThemeGet nennt weiter das gewählte Design")
ShotAway() : CheckAllowed(#Wide, #High, "alle Controls")
CheckInk(#Type, #Face, 10, 5, 110, 25, "Label") : CheckInk(#Dim, #Face, 120, 5, 220, 25, "Label gesperrt")
CheckInk(#Type, #Face, 14, 34, 106, 56, "Button") : CheckPixel(60, 30, Is(#Type), "sein Rahmen") : CheckInk(#Dim, #Face, 124, 34, 216, 56, "Button gesperrt") : CheckPixel(170, 30, Is(#Dim), "sein Rahmen")
CheckPixel(245, 45, Is(#Type), "einfarbiges Bild im Button") : CheckPixel(285, 45, Is(#Type), "Bild")
CheckInk(#OnChoice, #Choice, 16, 78, 30, 92, "Haken") : CheckInk(#Type, #Face, 36, 70, 110, 100, "Beschriftung daneben") : CheckInk(#Face, #Dim, 126, 78, 140, 92, "Haken gesperrt")
CheckPixel(20, 125, Is(#Choice), "Schalter ein") : CheckPixel(44, 125, Is(#OnChoice), "sein Knopf") : CheckPixel(130, 125, Is(#Dim), "Schalter gesperrt") : CheckPixel(154, 125, Is(#Face), "sein Knopf")
CheckPixel(16, 165, Is(#Choice), "Optionsfeld") : CheckPixel(23, 165, Is(#OnChoice), "sein Punkt")
CheckPixel(20, 205, Is(#Choice), "Slider bis zum Knopf") : CheckPixel(100, 205, Is(#Type), "dahinter") : CheckPixel(60, 205, Is(#Choice), "Kern des Knopfs") : CheckPixel(130, 205, Is(#Dim), "Slider gesperrt")
CheckPixel(30, 240, Is(#Choice), "Fortschritt") : CheckPixel(90, 240, Is(#Face), "Rest") : CheckPixel(90, 230, Is(#Type), "mit Rahmen") : CheckPixel(140, 240, Is(#Dim), "Fortschritt gesperrt") : CheckPixel(200, 240, Is(#Face), "Rest") : CheckPixel(200, 230, Is(#Dim), "mit Rahmen")
CheckInk(#Type, #Face, 14, 264, 106, 286, "Textfeld") : CheckInk(#Dim, #Face, 124, 264, 216, 286, "Textfeld gesperrt")
CheckInk(#Type, #Face, 334, 12, 415, 39, "Zeile einer Liste") : CheckInk(#OnChoice, #Choice, 335, 44, 415, 66, "gewählte Zeile") : CheckInk(#Dim, #Face, 444, 12, 525, 39, "Zeile gesperrt") : CheckInk(#Face, #Dim, 445, 44, 525, 66, "gewählte Zeile gesperrt")
CheckInk(#Type, #Face, 334, 124, 426, 146, "ComboBox und ihr Pfeil") : Check(CountColor(#Type, 530, 122, 540, 218), "Bildlaufleiste")
CheckInk(#Type, #Face, 246, 232, 300, 248, "Titel eines Rahmens") : Check(CountColor(#Type, 240, 260, 243, 290), "sein Rand")
CheckInk(#Type, #Face, 246, 314, 300, 336, "Zahlenfeld") : CheckInk(#Dim, #Face, 356, 314, 410, 336, "Zahlenfeld gesperrt")
Check(CountColor(#Choice, 10, 300, 70, 360), "Drehregler bis zum Wert") : CheckPixel(40, 330, Is(#Face), "sein Knopf") : Check(Bool(CountColor(#Choice, 80, 300, 140, 360) = 0 And CountColor(#Dim, 80, 300, 140, 360) > 50), "Drehregler gesperrt")
CheckInk(#Type, #Face, 404, 236, 446, 260, "gewählter Reiter") : Check(CountColor(#Choice, 404, 262, 446, 268), "sein Strich") : CheckInk(#Dim, #Face, 505, 236, 545, 260, "Reiter gesperrt")

; Maus darüber, gedrückt, Fokus, Auswahl
SetWindowsHookEx_(#WH_GETMESSAGE, @NoLeave(), 0, GetCurrentThreadId_()) : SetFocus_(window)
Mouse(view, #WM_MOUSEMOVE, 60, 45) : Shot() : CheckPixel(60, 30, Is(#Choice), "Maus über dem Button") : CheckInk(#Type, #Face, 14, 34, 106, 56, "die Fläche bleibt")
Mouse(view, #WM_LBUTTONDOWN, 60, 45) : Shot() : CheckPixel(60, 30, Is(#Choice), "gedrückt") : CheckAllowed(#Wide, #High, "gedrückt") : Mouse(view, #WM_LBUTTONUP, 60, 45)
Mouse(view, #WM_MOUSEMOVE, 380, 85) : Shot() : CheckInk(#Type, #Face, 334, 72, 415, 94, "Maus über einer Zeile: sie sieht nicht aus wie gewählt")
AUI::ControlFocus(field) : AUI::TextFieldSelect(field, 0, 4) : HideCaret_(window) : ShotAway() : CheckPixel(60, 261, Is(#Choice), "Textfeld mit Fokus") : Check(Bool(CountColor(#Choice, 18, 264, 40, 286) > 50 And CountColor(#OnChoice, 18, 264, 40, 286) > 3 And CountColor(#Type, 18, 264, 40, 286) = 0), "ausgewählter Text") : CheckAllowed(#Wide, #High, "mit Auswahl")
AUI::ControlFocus(button) : Key(#VK_TAB) : Key(#VK_TAB, #True) : ShotAway() : CheckPixel(60, 31, Is(#Type), "Fokus") : CheckAllowed(#Wide, #High, "mit Fokus")

; --- Aufklappfenster ---

AUI::ControlFocus(combo) : Key(#VK_F4) : GetClientRect_(Popup(), @box) : Capture(Popup(), box\right, box\bottom) : CheckAllowed(box\right, box\bottom, "Liste der ComboBox")
CheckInk(#Type, #Face, 4, 4, box\right - 4, 28, "Zeile", box\right) : CheckInk(#OnChoice, #Choice, 6, 34, box\right - 6, 54, "markierte Zeile", box\right) : CheckPixel(0, 0, Pixel(0, 0), "Aufklappfenster") : Key(#VK_ESCAPE)
menu = AUI::MenuCreate(view) : item = AUI::MenuAdd(menu, "Öffnen" + Chr(9) + "Strg+O") : AUI::ControlSetPicture(item, svg) : last = AUI::MenuAdd(menu, "Raster") : AUI::ControlSetValue(last, 1) : AUI::MenuAdd(menu, "") : last = AUI::MenuAdd(menu, "Drucken") : AUI::ControlEnable(last, 0)
AUI::MenuShow(menu, button) : Pump() : GetClientRect_(Popup(), @box) : w = box\right : h = box\bottom : Capture(Popup(), w, h) : CheckAllowed(w, h, "Menü")
n = AUI::TestGet(item, 2) : i = AUI::TestGet(item, 4) : CheckInk(#Type, #Face, 4, n + 2, w - 4, i - 2, "Eintrag mit Bild und Kürzel", w) : CheckInk(#Dim, #Face, 4, AUI::TestGet(last, 2) + 2, w - 4, AUI::TestGet(last, 4) - 2, "gesperrter Eintrag", w)
Key(#VK_DOWN) : Capture(Popup(), w, h) : CheckAllowed(w, h, "Menü mit markiertem Eintrag") : CheckInk(#OnChoice, #Choice, 8, n + 3, w - 8, i - 3, "markiert, auch Bild und Kürzel", w)
Key(#VK_UP) : Capture(Popup(), w, h) : If CountColor(#Dim, 8, AUI::TestGet(last, 2) + 3, w - 8, AUI::TestGet(last, 4) - 3, w) > 500 : CheckInk(#Face, #Dim, 8, AUI::TestGet(last, 2) + 3, w - 8, AUI::TestGet(last, 4) - 3, "gesperrt und markiert", w) : EndIf : Key(#VK_ESCAPE)
AUI::ControlSetTooltip(button, "Hinweis") : Mouse(view, #WM_MOUSEMOVE, 60, 45) : Send(#WM_TIMER, 1, 0) : Pump() : n = Popup(3) : Check(n, "Tooltip") : GetClientRect_(n, @box) : Capture(n, box\right, box\bottom) : CheckAllowed(box\right, box\bottom, "Tooltip") : CheckInk(#Type, #Face, 4, 4, box\right - 4, box\bottom - 4, "Tooltip", box\right) : Send(#WM_MOUSELEAVE, 0, 0)

; --- Andere Farben, dunkles Design, ausschalten ---

PumpThemes() : System\color[#Choice] = RGB(90, 200, 60) : AUI::TestContrast(1, @System) : SendMessage_(window, #WM_THEMECHANGED, 0, 0) : CheckThemes(" " + Str(view) + "@0 " + Str(second) + "@0", "eine andere Farbe für die Auswahl") : AUI::ControlFocus(label) : ShotAway() : CheckPixel(30, 240, Is(#Choice), "gilt sofort") : CheckAllowed(#Wide, #High, "andere Farbe")
System\color[#Dim] = RGB(90, 90, 200) : AUI::TestContrast(1, @System) : SendMessage_(window, #WM_SYSCOLORCHANGE, 0, 0) : PumpThemes() : CheckQuad(Themes, 2, "WM_SYSCOLORCHANGE")
System\color[#Face] = RGB(0, 0, 0) : AUI::TestContrast(1, @System) : CheckQuad(AUI::ThemeBackground(), 0, "ThemeBackground fragt selbst nach") : CheckThemes(" " + Str(view) + "@0 " + Str(second) + "@0", "und dann zeichnen sich alle neu") : ShotAway() : CheckPixel(200, 390, 0, "neuer Hintergrund")
AUI::ThemeSet(AUI::#Theme_Dark) : ShotAway() : CheckAllowed(#Wide, #High, "auch beim dunklen Design") : CheckQuad(AUI::ThemeBackground(), 0, "ThemeBackground beim dunklen Design") : SetColors(Ground, 1, 2, 3, 4) : Contrast(0) : CheckThemes(" " + Str(view) + "@0 " + Str(second) + "@0", "ausschalten")
SetFocus_(WindowID(0)) : ShotAway() : Check(CompareMemory(*Image, *Dark, #Wide * #High * 4), "danach ist das dunkle Design wieder da, Pixel für Pixel") : CheckQuad(AUI::ThemeHighContrast(), 0, "ThemeHighContrast") : CheckQuad(AUI::ThemeBackground(), RGB($20, $20, $20), "ThemeBackground")
AUI::ThemeSet(AUI::#Theme_Light) : ShotAway() : Check(CompareMemory(*Image, *Before, #Wide * #High * 4), "und das helle") : System\color[#Choice] = 77 : Contrast(0) : CheckThemes("", "ohne hohen Kontrast zählt die Farbe der Auswahl nicht")
System\color[#Face] = RGB(200, 210, 220) : Contrast(0) : PumpThemes() : CheckQuad(Themes, 2, "die der Fläche schon") : CheckQuad(AUI::ThemeBackground(), System\color[#Face], "neuer Hintergrund")

; Eine Oberfläche aus SVG verliert ihren gezeichneten Hintergrund, sonst stünde die Schrift auf fremden Farben
AUI::ObjectFree(view) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view)
Define surface = AUISvg::GuiParse(view, "<svg width='300' height='200'><rect width='300' height='200' fill='#fafafa'/><rect id='label-a' x='10' y='10' width='200' height='30'><title>Beschriftung</title></rect>" +
                                        "<rect id='image-b' x='10' y='60' width='40' height='40' fill='red'/><rect id='button-c' x='100' y='60' width='100' height='30'><title>Los</title></rect></svg>")
Check(surface, "Oberfläche aus SVG") : ShotAway() : CheckPixel(250, 150, $FAFAFA, "ohne hohen Kontrast ist der Hintergrund da")
SetColors(RGB(10, 30, 60), RGB(250, 240, 90), RGB(200, 60, 160), RGB(20, 250, 230), RGB(150, 90, 20)) : Contrast(1) : ShotAway()
CheckPixel(250, 150, Is(#Face), "mit ist er weg") : CheckInk(#Type, #Face, 10, 10, 210, 40, "Label darauf") : CheckInk(#Type, #Face, 104, 64, 196, 86, "Button darauf") : CheckPixel(30, 80, $FF0000, "ein Bild bleibt")
SetColors(Ground, 1, 2, 3, 4) : Contrast(0) : ShotAway() : CheckPixel(250, 150, $FAFAFA, "danach ist er wieder da")

; --- Farben des Designs in SVG ---

Define x, k, s$, name$

; Je Farbe ein Streifen, 10 hoch, auf verschiedene Arten geschrieben. Erst als Hintergrund, dann als Bild
Procedure.s Stripes(prefix$ = "")
  Protected i, name$, text$
  For i = 0 To 7
    name$ = "theme-" + StringField("background,surface,field,text,border,accent,accent-text,disabled-text", i + 1, ",")
    text$ + "<linearGradient id='" + name$ + "'><stop stop-color='#123456'/></linearGradient><linearGradient id='x" + Str(i) + "' inkscape:label='" + UCase(name$) + "'><stop stop-color='#123456'/></linearGradient>"
    text$ + "<rect y='" + Str(i * 10) + "' width='20' height='10' fill='var(--" + name$ + ", #123456)'/><rect x='20' y='" + Str(i * 10) + "' width='20' height='10' style='fill:url(#" + name$ + ")'/>"
    text$ + "<rect x='40' y='" + Str(i * 10) + "' width='20' height='10' fill='url(#x" + Str(i) + ")'/><path d='M60 " + Str(i * 10 + 5) + "h20' stroke-width='10' stroke='VAR( --" + name$ + " )'/>"
    text$ + "<g color='var(--" + name$ + ")'><rect x='80' y='" + Str(i * 10) + "' width='20' height='10' fill='currentColor'/></g>"
  Next
  ProcedureReturn "<svg xmlns:inkscape='x' width='600' height='400'>" + prefix$ + text$ + "<rect x='120' width='20' height='20' fill='#123456'/><rect x='150' width='20' height='20' fill='currentColor'/></svg>"
EndProcedure

Procedure CheckStripes(left, name$)
  Protected i, k, color, bad$
  For i = 0 To 7
    color = AUI::ThemeGetColor(i) : color = Red(color) << 16 | Green(color) << 8 | Blue(color)
    For k = 0 To 4
      If Pixel(left + k * 20 + 5, i * 10 + 5) <> color : bad$ + " " + Str(i) + "/" + Str(k) + "=$" + Hex(Pixel(left + k * 20 + 5, i * 10 + 5)) : EndIf
    Next
  Next
  Check(Bool(bad$ = ""), name$, ":" + bad$)
EndProcedure

SetColors(Ground, 1, 2, 3, 4) : Contrast(0) : AUI::ObjectFree(view) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
For n = 0 To 1
  If n = 0
    surface = AUISvg::GuiParse(view, Stripes()) : name$ = "Hintergrund, "
  Else
    svg = AUISvg::Parse(Stripes()) : surface = AUI::ImageCreate(view, 0, 0, 600, 400, svg) : AUI::ObjectFree(svg) : name$ = "Bild, "
  EndIf
  Check(Bool(surface And AUISvg::Report() = ""), name$ + "ohne Meldung", ": " + AUISvg::Report())
  AUI::ThemeSet(AUI::#Theme_Light) : ShotAway() : CheckStripes(0, name$ + "hell") : CheckPixel(130, 10, $123456, name$ + "feste Farbe")
  AUI::ThemeSet(AUI::#Theme_Dark) : ShotAway() : CheckStripes(0, name$ + "dunkel") : CheckPixel(130, 10, $123456, name$ + "feste Farbe auch dunkel")
  AUI::ThemeSetColor(AUI::#Theme_Dark, AUI::#Palette_Accent, RGB(255, 0, 128)) : ShotAway() : CheckStripes(0, name$ + "eigene Farbe") : CheckPixel(5, 55, $FF0080, name$ + "eigene Akzentfarbe") : AUI::ThemeSetColor(AUI::#Theme_Dark, AUI::#Palette_Accent, AUI::#Palette_Default)
  SetColors(RGB(10, 30, 60), RGB(250, 240, 90), RGB(200, 60, 160), RGB(20, 250, 230), RGB(150, 90, 20)) : Contrast(1) : ShotAway() : CheckStripes(0, name$ + "hoher Kontrast")
  If n = 0 : CheckPixel(130, 10, Is(#Face), "feste Farbe fehlt dann im Hintergrund") : Else : CheckPixel(130, 10, $123456, "ein Bild behält sie") : EndIf
  CheckPixel(160, 10, Is(#Type), name$ + "currentColor bei hohem Kontrast")
  SetColors(Ground, 1, 2, 3, 4) : Contrast(0) : AUI::ThemeSet(AUI::#Theme_Light) : ShotAway() : CheckStripes(0, name$ + "wieder hell") : AUI::ObjectFree(surface)
Next

; Icons in Button, Liste und eigenem Control wechseln mit
svg = AUISvg::Parse("<svg width='16' height='16'><rect width='16' height='16' fill='var(--theme-accent)'/></svg>")
Procedure.l IconPaint(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Shared svg
  If Event = AUI::#Custom_Paint : AUI::PaintPicture(0, 0, X, Y, svg, 0, 255) : EndIf
EndProcedure
button = AUI::ButtonCreate(view, 0, 0, 100, 40, "") : AUI::ControlSetPicture(button, svg) : list = AUI::ListCreate(view, 0, 50, 100, 100) : AUI::ListAdd(list, "a") : AUI::ListSetPicture(list, 0, svg) : AUI::CustomCreate(view, 0, 200, 40, 40, "", 0, @IconPaint(), 0)
For n = 0 To 1
  AUI::ThemeSet(n) : ShotAway() : k = AUI::ThemeGetColor(AUI::#Palette_Accent) : k = Red(k) << 16 | Green(k) << 8 | Blue(k)
  CheckPixel(50, 20, k, "Icon im Button, Design " + Str(n)) : CheckPixel(20, 220, k, "Bild im eigenen Control, Design " + Str(n)) : i = 0
  For x = 0 To 99 : i + Bool(Pixel(x, 66) = k) : Next : CheckQuad(Bool(i >= 14), 1, "Icon in der Liste, Design " + Str(n))
Next
AUI::ThemeSet(0) : AUI::ObjectFree(view) : AUI::ObjectFree(svg)

; Hoher Kontrast im Hintergrund: Durchsichtiges wird ganz deckend oder fällt weg, ein Verlauf zeigt seine erste Farbe
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
s$ = "<svg width='600' height='400'><linearGradient id='a'><stop stop-color='var(--theme-accent)'/><stop offset='1' stop-color='#fff'/></linearGradient><linearGradient id='b'><stop stop-color='#fff'/><stop offset='1' stop-color='var(--theme-accent)'/></linearGradient><linearGradient id='c'><stop stop-color='#fff'/><stop offset='1' stop-color='#000'/></linearGradient>"
For i = 0 To 11
  s$ + "<g transform='translate(" + Str(i * 30) + ")'>" + StringField("<rect width='20' height='20' fill='var(--theme-accent)' opacity='.5'/>|<rect width='20' height='20' fill='var(--theme-accent)' fill-opacity='.49'/>|<g opacity='.6'><rect width='20' height='20' fill='var(--theme-accent)'/></g>|" +
    "<g opacity='.4'><rect width='20' height='20' fill='var(--theme-accent)'/><g opacity='.9'><rect width='20' height='20' fill='var(--theme-text)'/></g></g>|<rect width='20' height='20' fill='url(#a)'/>|<rect width='20' height='20' fill='url(#b)'/>|<rect width='20' height='20' fill='url(#c)'/>|" +
    "<g opacity='.4'><g opacity='.4'><rect width='9' height='9' fill='var(--theme-text)'/></g></g><rect width='20' height='20' fill='var(--theme-text)'/>|<rect width='20' height='20' fill='#fff' stroke='var(--theme-text)' stroke-width='4'/>|<rect width='20' height='20' fill='var(--theme-text)' stroke='#fff' stroke-width='4'/>|<rect width='20' height='20'/>|<rect width='20' height='20' fill='currentColor' opacity='.7'/>", i + 1, "|") + "</g>"
Next
surface = AUISvg::GuiParse(view, s$ + "</svg>") : Check(Bool(surface And AUISvg::Report() = ""), "Durchsichtiges und Verläufe", ": " + AUISvg::Report())
SetColors(RGB(10, 30, 60), RGB(250, 240, 90), RGB(200, 60, 160), RGB(20, 250, 230), RGB(150, 90, 20)) : Contrast(1) : ShotAway()
For i = 0 To 11
  CheckPixel(i * 30 + 10, 10, Is(Val(Mid("202020010101", i + 1, 1))), "hoher Kontrast, Form " + Str(i) + ": " + StringField("halbe Deckkraft,darunter,Gruppe mit 60 %,Gruppe mit 40 %,Verlauf ab Akzentfarbe,Verlauf ab fester Farbe,fester Verlauf,nach verschachtelten Gruppen,feste Fläche mit Rand,Fläche mit festem Rand,ohne Farbe,currentColor", i + 1, ","))
Next
CheckPixel(8 * 30, 10, Is(#Type), "der Rand bleibt")
SetColors(Ground, 1, 2, 3, 4) : Contrast(0) : ShotAway() : Check(Bool(Pixel(190, 10) <> Ground And Pixel(100, 10) <> Ground), "ohne hohen Kontrast ist alles da") : CheckPixel(300 + 10, 10, 0, "auch Schwarz")
AUI::ObjectFree(surface)

; Nach Shutdown() antwortet nichts mehr, auch wenn zuletzt beides eingeschaltet war
SetColors(1, 2, 3, 4, 5) : Contrast(1) : AUI::ThemeSet(AUI::#Theme_Dark) : Check(Bool(AUI::ThemeGet() = 1 And AUI::ThemeHighContrast() = 1), "beides ein") : AUI::Shutdown()
Check(Bool(AUI::ThemeGet() = 0 And AUI::ThemeHighContrast() = 0), "nach Shutdown") : CheckError(AUI::#ErrorCode_NotInitialized, "nach Shutdown")

; Schon beim Start eingeschaltet
SetColors(RGB(10, 30, 60), RGB(250, 240, 90), RGB(200, 60, 160), RGB(20, 250, 230), RGB(150, 90, 20)) : AUI::TestContrast(1, @System) : AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view)
AUI::ProgressCreate(view, 10, 230, 100, 20, 0, 100) : AUI::ButtonCreate(view, 10, 30, 100, 30, "Speichern") : ShotAway() : CheckAllowed(#Wide, #High, "beim Start eingeschaltet") : CheckInk(#Type, #Face, 14, 34, 106, 56, "beim Start eingeschaltet") : CheckThemes("", "das ist kein Wechsel")
AUI::TestContrast(0, 0) : CheckQuad(AUI::Shutdown(), 0, "keine Lecks")
TestEnd()
