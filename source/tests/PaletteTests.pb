; PaletteTests.pb - prüft das Design von Windows, eigene Farben, abfragbare Farben und die Titelleiste
;
; Der Prüfkörper ersetzt die Antworten von Windows, die Einstellungen des Benutzers bleiben unberührt. Den
; Kontrast rechnet dieses Programm zum Vergleich selbst aus, nach der Formel von WCAG 2.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#Light = AUI::#Theme_Light : #Dark = AUI::#Theme_Dark : #Both = AUI::#Theme_System
#Mode$ = "Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"

; Stellen in ctl_palette
#PFill = 0 : #PLine = 4 : #PMark = 8 : #PText = 12 : #PAccent = 16 : #PRail = 20 : #PKnob = 24 : #PField = 28 : #POnAccent = 32
#PRow = 36 : #PRowText = 40 : #PItem = 44 : #PItemText = 48 : #PStripe = 52 : #PGround = 53

Prototype.l GetAttribute(window, attribute.l, *value, size.l)
Prototype.l OverrideKey(root, key)
Prototype.l GetValue(root, key.s, name.s, flags.l, *type, *value, *size)
Structure FiveColors
  color.l[5]
EndStructure
Global Plain.FiveColors, High.FiveColors, Themes, ThemeHandles$, Listener, ThreadResult, second, Captions$

Procedure.d Curve(value)
  Protected x.d = value / 255
  If x <= 0.04045 : ProcedureReturn x / 12.92 : EndIf
  ProcedureReturn Pow((x + 0.055) / 1.055, 2.4)
EndProcedure

Procedure.d Luminance(color) ; $RRGGBB, bei Kontrast ist die Reihenfolge wichtig
  ProcedureReturn 0.2126 * Curve(color >> 16 & 255) + 0.7152 * Curve(color >> 8 & 255) + 0.0722 * Curve(color & 255)
EndProcedure

Procedure.d Ratio(a, b)
  Protected x.d = Luminance(a), y.d = Luminance(b)
  If x < y : Swap x, y : EndIf
  ProcedureReturn (x + 0.05) / (y + 0.05)
EndProcedure

; Eine Farbe wie von RGB() als $RRGGBB und umgekehrt
Procedure Turn(color)
  ProcedureReturn Red(color) << 16 | Green(color) << 8 | Blue(color)
EndProcedure

Procedure Palette(index)
  ProcedureReturn AUI::TestColor(index) & $FFFFFF
EndProcedure

; Der kleinste Kontrast der gezeigten Palette
Procedure.d Weakest()
  Protected state, least.d = Ratio(Palette(#PText), Palette(#PGround)), value.d
  value = Ratio(Palette(#PText), Palette(#PField)) : If value < least : least = value : EndIf
  For state = 0 To 2
    value = Ratio(Palette(#PText + state), Palette(#PFill + state)) : If value < least : least = value : EndIf
    value = Ratio(Palette(#PRowText + state), Palette(#PRow + state)) : If value < least : least = value : EndIf
    value = Ratio(Palette(#PItemText + state), Palette(#PItem + state)) : If value < least : least = value : EndIf
    value = Ratio(Palette(#POnAccent + state), Palette(#PAccent + state)) : If value < least : least = value : EndIf
  Next
  ProcedureReturn least
EndProcedure

Procedure CheckContrast(theme, name$)
  Protected value.d = AUI::ThemeContrast(theme), expected.d = Weakest()
  Check(Bool(Abs(value - expected) < 0.0001), name$ + ": Kontrast", ": " + StrD(value, 4) + " statt " + StrD(expected, 4))
EndProcedure

Procedure PumpThemes()
  Protected event, idle, message.MSG
  Themes = 0 : ThemeHandles$ = ""
  While idle < 3
    event = WindowEvent()
    If event = AUI::#Event And EventType() = AUI::#Event_Theme : Themes + 1 : ThemeHandles$ + " " + Str(EventData()) : EndIf
    If event Or PeekMessage_(@message, 0, 0, 0, #PM_NOREMOVE) : idle = 0 : Else : idle + 1 : Delay(1) : EndIf
  Wend
EndProcedure

Procedure CheckThemes(expected, name$)
  Protected expected$
  If expected : expected$ = " " + Str(view) + " " + Str(second) : EndIf
  PumpThemes() : Check(Bool(ThemeHandles$ = expected$), name$, ": '" + ThemeHandles$ + "' statt '" + expected$ + "'")
EndProcedure

; Windows ändert seine Einstellungen und sagt es allen Fenstern der obersten Ebene
Procedure System(mode, accent, message = #WM_SETTINGCHANGE)
  AUI::TestSystem(1, mode, accent) : SendMessage_(Listener, message, 0, 0)
EndProcedure

; Das Fenster, mit dem AsmUI Windows zuhört. FindWindowEx findet nur Fenster der obersten Ebene, und nur sie bekommen Rundrufe
Procedure FindListener()
  Protected found, process.l
  Repeat
    found = FindWindowEx_(0, found, "AsmUI_Theme", 0)
    If found = 0 : ProcedureReturn 0 : EndIf
    GetWindowThreadProcessId_(found, @process)
  Until process = GetCurrentProcessId_()
  ProcedureReturn found
EndProcedure

Procedure Registry(key$, name$, missing)
  Protected call.GetValue = GetProcAddress_(GetModuleHandle_("advapi32.dll"), ?RegGetValueName), value.l, size.l = 4
  If call(#HKEY_CURRENT_USER, key$, name$, $10, 0, @value, @size) : ProcedureReturn missing : EndIf
  ProcedureReturn value
EndProcedure

; Ist die Titelleiste dunkel? -1 = Windows sagt es nicht
Procedure DarkTitle(window)
  Protected call.GetAttribute = GetProcAddress_(LoadLibrary_("dwmapi.dll"), ?DwmGetName), value.l = -1
  If call(window, 20, @value, 4) < 0 : ProcedureReturn -1 : EndIf
  ProcedureReturn value
EndProcedure

; Schreibt mit, wie die Titelleiste aktiv und inaktiv gezeichnet wird
Procedure Caption(window, message, wParam, lParam)
  If message = #WM_NCACTIVATE : Captions$ + Str(wParam) : AUI::ThemeGetColor(99) : EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Procedure ForeignThread(window)
  ThreadResult = AUI::ThemeSetColor(0, 0, 0) + AUI::ThemeIsDark() + AUI::ThemeGetColor(3) + AUI::ThemeTitleBar(window) + AUI::ThemeContrast(0)
  If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

Procedure OwnerThread(*handle.Integer) ; ein Fenster, das einem anderen Thread gehört
  *handle\i = CreateWindowEx_(0, "STATIC", "", #WS_POPUP, 0, 0, 10, 10, 0, 0, 0, 0)
  Protected message.MSG
  While GetMessage_(@message, 0, 0, 0) > 0 : Wend
EndProcedure

; Verbietet Windows, in diesem Thread ein Fenster anzulegen
Procedure NoWindow(code, wParam, lParam)
  If code = #HCBT_CREATEWND : ProcedureReturn 1 : EndIf
  ProcedureReturn CallNextHookEx_(0, code, wParam, lParam)
EndProcedure

; Beide Wege, Windows zu folgen, müssen scheitern, ohne etwas zu ändern
Procedure CheckNoListener(name$)
  Protected a = AUI::ThemeSet(#Both), first = AUI::LastError(), b = AUI::ThemeSetColor(#Both, 5, AUI::#Palette_System), second = AUI::LastError()
  Check(Bool(a = 0 And b = 0 And first = AUI::#ErrorCode_System And second = first), name$, ": " + Str(a) + "," + Str(b) + ", Fehlercodes " + Str(first) + "," + Str(second))
  CheckQuad(AUI::ThemeGet(), #Light, name$ + ": das Design bleibt") : CheckQuad(AUI::ThemeGetColor(5), RGB(0, $67, $C0), name$ + ": die Akzentfarbe auch")
EndProcedure

Procedure Block(class$) ; belegt den Namen einer Fensterklasse
  Protected class.WNDCLASS : class\lpfnWndProc = GetProcAddress_(GetModuleHandle_("user32.dll"), ?DefWindowProcName) : class\hInstance = GetModuleHandle_(0) : class\lpszClassName = @class$
  Check(RegisterClass_(@class), class$ + " belegt")
EndProcedure

Procedure Reset()
  Protected i
  For i = 0 To 5 : AUI::ThemeSetColor(#Both, i, AUI::#Palette_Default) : Next
EndProcedure

DataSection
  DefWindowProcName: : Data.b 'D','e','f','W','i','n','d','o','w','P','r','o','c','W',0
  RegOverrideName: : Data.b 'R','e','g','O','v','e','r','r','i','d','e','P','r','e','d','e','f','K','e','y',0
  RegGetValueName: : Data.b 'R','e','g','G','e','t','V','a','l','u','e','W',0
  DwmGetName: : Data.b 'D','w','m','G','e','t','W','i','n','d','o','w','A','t','t','r','i','b','u','t','e',0
EndDataSection

Define i, n, r, g, b, k, color, error, before, title, thread, foreign.Integer, least.d, value.d, bad, low, worst$, other, base, on
Define *Light = AllocateMemory(#Wide * #High * 4), *DarkShot = AllocateMemory(#Wide * #High * 4)

; --- Ohne Init und vor der ersten View ---

CheckQuad(AUI::ThemeSetColor(0, 0, 0), 0, "ThemeSetColor ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ThemeSetColor ohne Init")
CheckQuad(AUI::ThemeGetColor(3), 0, "ThemeGetColor ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ThemeGetColor ohne Init")
CheckQuad(AUI::ThemeIsDark(), 0, "ThemeIsDark ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ThemeIsDark ohne Init")
Check(Bool(AUI::ThemeContrast(0) = 0), "ThemeContrast ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ThemeContrast ohne Init")
CheckQuad(AUI::ThemeTitleBar(0), 0, "ThemeTitleBar ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ThemeTitleBar ohne Init")
Plain\color[0] = GetSysColor_(#COLOR_3DFACE) : AUI::TestContrast(0, @Plain) : AUI::Init()
CheckQuad(AUI::ThemeGetColor(AUI::#Palette_Text), RGB($1B, $1B, $1B), "schon vor der ersten View gibt es Farben") : CheckQuad(AUI::ThemeGetColor(AUI::#Palette_Background), Plain\color[0], "auch den Hintergrund") : CheckQuad(AUI::ThemeIsDark(), 0, "hell")
AUI::ThemeSet(#Dark) : CheckQuad(AUI::ThemeGetColor(AUI::#Palette_Text), RGB($F3, $F3, $F3), "dunkel") : CheckQuad(AUI::ThemeIsDark(), 1, "ThemeIsDark") : AUI::Shutdown()
AUI::Init() : CheckQuad(AUI::ThemeGetColor(AUI::#Palette_Text), RGB($1B, $1B, $1B), "nach Shutdown und Init wieder hell") : CheckQuad(FindListener(), 0, "wer Windows nicht folgt, bekommt auch kein Fenster dafür") : CheckQuad(AUI::Shutdown(), 0, "kein Leck")

; --- Windows folgen ---

AUI::Init() : AUI::TestSystem(1, 0, $123456) : Block("AsmUI_View") : CheckNoListener("ohne Klasse für Views") : UnregisterClass_("AsmUI_View", GetModuleHandle_(0)) : Block("AsmUI_Theme") : CheckNoListener("ohne Klasse für das Fenster") : UnregisterClass_("AsmUI_Theme", GetModuleHandle_(0))
i = SetWindowsHookEx_(#WH_CBT, @NoWindow(), 0, GetCurrentThreadId_()) : CheckNoListener("ohne Fenster") : UnhookWindowsHookEx_(i) : AUI::ThemeSet(#Dark) : AUI::ThemeSetColor(#Both, 5, 0) : CheckQuad(FindListener(), 0, "eigene Farben allein brauchen kein Fenster") : CheckQuad(AUI::ThemeSet(#Both), 1, "danach klappt es") : Check(FindListener(), "und das Fenster ist da") : CheckQuad(AUI::Shutdown(), 0, "kein Leck")

AUI::Init() : before = AUI::TestCounter(0) : AUI::TestSystem(0, 0, 0)
CheckQuad(AUI::ThemeSet(#Both), 1, "ThemeSet mit #Theme_System vor der ersten View") : CheckQuad(AUI::ThemeGet(), #Both, "ThemeGet nennt die Wahl") : CheckQuad(AUI::ThemeIsDark(), Bool(Registry(#Mode$, "AppsUseLightTheme", 1) = 0), "hell oder dunkel, wie es in Windows eingestellt ist")
AUI::ThemeSetColor(#Both, AUI::#Palette_Accent, AUI::#Palette_System) : AUI::ThemeGetColor(5) : color = Registry("Software\Microsoft\Windows\DWM", "AccentColor", -1) : Check(Bool(color = -1 Or Ratio(Turn(color & $FFFFFF), Turn(AUI::ThemeGetColor(5))) < 21), "echte Akzentfarbe") : If color <> -1 And Ratio(Turn(color & $FFFFFF), 0) > 4.5 And AUI::ThemeIsDark() : CheckQuad(AUI::ThemeGetColor(5), color & $FFFFFF, "die von Windows, unverändert") : EndIf
CheckQuad(AUI::Shutdown(), 0, "ohne View: kein Leck") : CheckQuad(FindListener(), 0, "das Fenster ist weg") : AUI::Init() : CheckQuad(AUI::ThemeGet(), 0, "danach wieder hell") : CheckQuad(AUI::ThemeGetColor(5), RGB(0, $67, $C0), "auch die Akzentfarbe")

OpenTestWindow(0, #W, #H) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : second = AUI::ViewCreate(WindowID(0), #Wide, 0, 50, 50)
AUI::ButtonCreate(view, 10, 10, 100, 30, "") : AUI::ControlEnable(AUI::ButtonCreate(view, 120, 10, 100, 30, ""), 0) : k = AUI::CheckboxCreate(view, 10, 50, 100, 30, "") : AUI::ControlSetValue(k, 1) : AUI::CheckboxCreate(view, 120, 50, 100, 30, "")
k = AUI::SwitchCreate(view, 10, 90, 100, 30, "") : AUI::ControlSetValue(k, 1) : AUI::SliderCreate(view, 10, 130, 100, 30, 0, 10) : k = AUI::ProgressCreate(view, 10, 170, 100, 10, 0, 10) : AUI::ControlSetValue(k, 5)
AUI::TextFieldCreate(view, 10, 190, 200, 30, "Text") : AUI::LabelCreate(view, 10, 230, 200, 30, "Beschriftung", 0)
k = AUI::ListCreate(view, 330, 10, 100, 100) : AUI::ListAdd(k, "Eins") : AUI::ListAdd(k, "Zwei") : AUI::ControlSetValue(k, 0)
ShotAway() : CopyMemory(*Image, *Light, #Wide * #High * 4) : AUI::ThemeSet(#Dark) : ShotAway() : CopyMemory(*Image, *DarkShot, #Wide * #High * 4) : AUI::ThemeSet(#Light)

AUI::TestSystem(1, 1, -1) : CheckQuad(AUI::ThemeSet(#Both), 1, "ThemeSet mit #Theme_System") : Listener = FindListener() : Check(Listener, "AsmUI hört Windows zu") : CheckQuad(IsWindowVisible_(Listener), 0, "unsichtbar")
CheckThemes(0, "ThemeSet selbst meldet nichts") : ShotAway() : Check(CompareMemory(*Image, *Light, #Wide * #High * 4), "Windows ist hell")
System(0, -1) : CheckThemes(1, "Windows wird dunkel, jede View meldet es einmal") : ShotAway() : Check(CompareMemory(*Image, *DarkShot, #Wide * #High * 4), "dasselbe Bild wie beim dunklen Design") : CheckQuad(AUI::ThemeGet(), #Both, "ThemeGet bleibt") : CheckQuad(AUI::ThemeIsDark(), 1, "ThemeIsDark") : CheckQuad(AUI::ThemeBackground(), RGB($20, $20, $20), "ThemeBackground")
System(0, -1) : System(0, 1234) : System(0, -1, #WM_NULL) : CheckThemes(0, "ohne Änderung bleibt es still, auch wenn sich nur die Akzentfarbe ändert")
AUI::ThemeSetColor(9, 99, 0) : SendMessage_(Listener, #WM_SETTINGCHANGE, 0, 0) : CheckError(AUI::#ErrorCode_InvalidColor, "eine Nachricht von Windows lässt den Fehlercode stehen")
AUI::ThemeSet(#Dark) : System(1, -1) : CheckThemes(0, "wer dunkel wählt, folgt nicht mehr") : CheckQuad(AUI::ThemeIsDark(), 1, "es bleibt dunkel") : AUI::ThemeSet(#Both) : CheckQuad(AUI::ThemeIsDark(), 0, "ThemeSet fragt gleich nach") : CheckQuad(FindListener(), Listener, "ein Fenster genügt")
CheckThemes(0, "still")

; Fehlen die Einstellungen, gilt das helle Design mit der Akzentfarbe von AsmUI. RegOverridePredefKey lässt nur dieses Programm
; an der falschen Stelle suchen, geschrieben wird nichts
Define key, user = -$7FFFFFFF, override.OverrideKey = GetProcAddress_(GetModuleHandle_("advapi32.dll"), ?RegOverrideName) : CheckQuad(RegOpenKeyEx_(#HKEY_LOCAL_MACHINE, "HARDWARE", 0, #KEY_READ, @key), 0, "RegOpenKeyEx") : CheckQuad(override(user, key), 0, "RegOverridePredefKey") : CheckQuad(Registry(#Mode$, "AppsUseLightTheme", -5), -5, "die Einstellung fehlt") : AUI::TestSystem(0, 0, 0) : AUI::ThemeSet(#Dark) : AUI::ThemeSet(#Both)
CheckQuad(AUI::ThemeIsDark(), 0, "dann ist es hell") : AUI::ThemeSetColor(#Both, 5, AUI::#Palette_System) : CheckQuad(AUI::ThemeGetColor(5), RGB(0, $67, $C0), "und blau") : override(user, 0) : RegCloseKey_(key) : Reset() : AUI::TestSystem(1, 1, -1) : AUI::ThemeSet(#Both) : PumpThemes()

; Akzentfarbe von Windows
CheckQuad(AUI::ThemeSetColor(#Both, AUI::#Palette_Accent, AUI::#Palette_System), 1, "#Palette_System") : CheckQuad(AUI::ThemeGetColor(5), RGB(0, $67, $C0), "Windows kennt keine: die von AsmUI") : ShotAway() : Check(CompareMemory(*Image, *Light, #Wide * #High * 4), "dann ist auch das Bild gleich")
System(1, $FF106010) : CheckThemes(1, "neue Akzentfarbe in Windows") : CheckQuad(AUI::ThemeGetColor(5), $106010, "ThemeGetColor") : ShotAway() : CheckPixel(16, 60, $106010, "Checkbox") : CheckPixel(25, 105, $106010, "Schalter") : CheckPixel(30, 175, $106010, "Fortschritt") : CheckPixel(20, 25, #Fill, "der Rest bleibt")
System(1, $FF1010A0, #WM_DWMCOLORIZATIONCOLORCHANGED) : CheckThemes(1, "auch mit der anderen Nachricht") : CheckQuad(AUI::ThemeGetColor(5), RGB($A0, $10, $10), "Rot und Blau nicht vertauscht") : System(1, $001010A0) : CheckThemes(0, "die Deckkraft zählt nicht")
AUI::ThemeSet(#Light) : System(0, $FF106010) : CheckThemes(1, "nur der Akzentfarbe folgen") : CheckQuad(AUI::ThemeIsDark(), 0, "das Design bleibt hell") : AUI::ThemeSetColor(#Light, 5, AUI::#Palette_Default) : AUI::ThemeSet(#Dark) : System(0, $FF909010) : CheckQuad(AUI::ThemeGetColor(5), $909010, "nur im dunklen Design") : AUI::ThemeSet(#Light) : CheckQuad(AUI::ThemeGetColor(5), RGB(0, $67, $C0), "im hellen nicht") : AUI::ThemeSetColor(#Dark, 5, AUI::#Palette_Default) : AUI::ThemeSetColor(#Light, 5, AUI::#Palette_System) : System(0, $FF205010) : CheckQuad(AUI::ThemeGetColor(5), $205010, "nur im hellen Design") : PumpThemes()

; Jede Akzentfarbe ist brauchbar, die von Windows und eine eigene
For k = 0 To 3
  AUI::ThemeSet(k & 1) : bad = 0 : low = 0 : worst$ = "" : least = 21
  AUI::ThemeSetColor(#Both, 5, AUI::#Palette_System)
  For r = 0 To 255 Step 17 : For g = 0 To 255 Step 17 : For b = 0 To 255 Step 17
    color = RGB(r, g, b)
    If k < 2 : System(0, color) : Else : AUI::ThemeSetColor(k & 1, 5, color) : EndIf
    If AUI::ThemeContrast(k & 1) < 4.5 Or Weakest() < 4.5 : bad + 1 : If worst$ = "" : worst$ = " zuerst " + Hex(Turn(color)) : EndIf : EndIf
    If k < 2 And (Ratio(Palette(#PAccent), Palette(#PGround)) < 3) : low + 1 : EndIf
    If k > 1 And Palette(#PAccent) <> Turn(color) : low + 1 : EndIf
  Next : Next : Next
  Check(Bool(bad = 0), StringField("Windows hell,Windows dunkel,eigene hell,eigene dunkel", k + 1, ",") + ": mit jeder Akzentfarbe ist Schrift lesbar", ": " + Str(bad) + worst$)
  Check(Bool(low = 0), StringField("sie hebt sich vom Hintergrund ab,sie hebt sich vom Hintergrund ab,sie bleibt unverändert,sie bleibt unverändert", k + 1, ","), ": " + Str(low))
Next
AUI::ThemeSet(#Light) : Reset() : ShotAway() : Check(CompareMemory(*Image, *Light, #Wide * #High * 4), "#Palette_Default stellt alles wieder her") : AUI::TestSystem(1, 1, -1) : PumpThemes()

; --- Mitgelieferte Paletten ---

Check(Bool(AUI::ThemeContrast(#Light) >= 4.5), "hell: gut lesbar", ": " + StrF(AUI::ThemeContrast(#Light))) : Check(Bool(AUI::ThemeContrast(#Dark) >= 4.5), "dunkel: gut lesbar", ": " + StrF(AUI::ThemeContrast(#Dark)))
CheckContrast(#Light, "hell") : least = AUI::ThemeContrast(#Light) : AUI::ThemeSet(#Dark) : CheckContrast(#Dark, "dunkel") : value = AUI::ThemeContrast(#Dark) : If value < least : least = value : EndIf
Check(Bool(AUI::ThemeContrast(#Both) = least), "#Theme_System nennt den kleineren") : Check(Bool(AUI::ThemeContrast(-7) = value), "jeder andere Wert zählt wie dunkel") : CheckError(0, "ThemeContrast") : AUI::ThemeSet(#Light)

; --- Eigene Farben ---

Dim own(5) : own(0) = RGB(24, 26, 38) : own(1) = RGB(40, 44, 64) : own(2) = RGB(30, 33, 48) : own(3) = RGB(230, 232, 245) : own(4) = RGB(90, 96, 130) : own(5) = RGB(255, 170, 60)
AUI::ThemeSet(#Dark) : For i = 0 To 5 : CheckQuad(AUI::ThemeSetColor(#Dark, i, own(i)), 1, "ThemeSetColor " + i) : Next : For i = 0 To 5 : CheckQuad(AUI::ThemeGetColor(i), own(i), "ThemeGetColor " + i) : Next : CheckThemes(0, "das Programm weiß es ja")
CheckQuad(AUI::ThemeBackground(), own(0), "ThemeBackground") : CheckQuad(AUI::ThemeGetColor(AUI::#Palette_AccentText), 0, "Schwarz auf Orange") : CheckContrast(#Dark, "eigene Palette") : Check(Bool(AUI::ThemeContrast(#Dark) >= 4.5), "sie ist lesbar") : CheckQuad(AUI::ThemeIsDark(), 1, "dunkel")
ShotAway() : CheckPixel(300, 300, Turn(own(0)), "Hintergrund") : CheckPixel(20, 25, Turn(own(1)), "Button") : CheckPixel(60, 10, Turn(own(4)), "Rahmen") : CheckPixel(150, 205, Turn(own(2)), "Textfeld") : CheckPixel(16, 60, Turn(own(5)), "Checkbox") : CheckPixel(44, 105, 0, "Knopf im Schalter") : CheckPixel(380, 100, Turn(own(2)), "Liste") : CheckPixel(133, 65, Turn(own(1)), "leere Checkbox")

; Was abgeleitet ist, liegt zwischen den Farben, aus denen es entsteht. Ziel, a, b, Prozent
Restore Mixes : Read.l n
While n >= 0
  Read.l r : Read.l g : Read.l k : bad = 0
  For i = 0 To 16 Step 8 : base = Palette(r) >> i & 255 : on = Palette(g) >> i & 255 : color = Palette(n) >> i & 255 : base + (on - base) * k / 100 - color : If base < -1 Or base > 1 : bad = 1 : EndIf : Next
  Check(Bool(bad = 0), "Ableitung " + n, ": $" + Hex(Palette(n))) : Read.l n
Wend
DataSection
  Mixes:
  Data.l 1,0,16,8, 2,0,16,17, 3,0,53,60, 5,4,16,60, 6,16,16,0, 7,4,53,60, 8,12,53,42, 9,16,16,0, 10,16,16,0, 11,12,53,80, 13,12,12,0, 14,12,12,0, 15,12,53,60
  Data.l 19,12,53,75, 20,12,53,80, 21,12,53,80, 22,12,53,80, 23,12,53,90, 24,32,32,0, 25,32,32,0, 26,32,32,0, 27,53,53,0, 29,28,28,0, 30,28,28,0, 31,28,53,50, 33,32,32,0, 34,32,32,0, 35,53,53,0
  Data.l 36,0,0,0, 37,0,16,8, 38,0,16,17, 39,12,53,90, 40,12,12,0, 41,12,12,0, 42,12,12,0, 43,12,53,60, 44,0,0,0, 45,0,16,8, 46,0,16,17, 47,0,53,60, 48,12,12,0, 49,12,12,0, 50,12,12,0, 51,12,53,60, 52,16,16,0, -1
EndDataSection
Check(Bool(Ratio(Palette(17), 0) > Ratio(Palette(16), 0) And Ratio(Palette(18), 0) > Ratio(Palette(17), 0)), "Akzent unter der Maus und gedrückt: die Schrift bleibt darauf lesbar") : CheckQuad(AUI::ThemeGetColor(AUI::#Palette_DisabledText), Turn(Palette(15)), "gesperrte Schrift")
AUI::ThemeSet(#Light) : ShotAway() : Check(CompareMemory(*Image, *Light, #Wide * #High * 4), "das helle Design bleibt davon unberührt") : AUI::ThemeSetColor(#Light, 5, RGB(255, 255, 0)) : CheckQuad(AUI::ThemeGetColor(6), 0, "Schwarz auf Gelb") : AUI::ThemeSetColor(#Light, 5, RGB(90, 0, 120)) : CheckQuad(AUI::ThemeGetColor(6), $FFFFFF, "Weiß auf Lila") : Check(Bool(Ratio(Palette(18), $FFFFFF) > Ratio(Palette(17), $FFFFFF) And Ratio(Palette(17), $FFFFFF) > Ratio(Palette(16), $FFFFFF)), "auch das wird nur lesbarer")
AUI::ThemeSet(#Dark) : CheckQuad(AUI::ThemeGetColor(5), own(5), "das dunkle hat seine eigene") : AUI::ThemeSetColor(#Dark, 5, RGB(90, 0, 120)) : CheckQuad(AUI::ThemeGetColor(6), $FFFFFF, "Weiß auf Lila auch dort")

; Nur eine Farbe geändert: Was nicht davon abhängt, bleibt genau wie vorher
Reset() : AUI::ThemeSet(#Light) : Dim old(#PGround) : For i = 0 To #PGround : old(i) = Palette(i) : Next : AUI::ThemeSetColor(#Light, 5, RGB(200, 0, 0)) : bad = 0 : For i = 0 To #PGround
  Select i : Case #PFill, 3, #PLine, 7, #PMark, 11, 12 To 15, 19, 20 To 23, 27, 28 To 31, 35, 36, 39 To 44, 47 To 51, 53 : bad + Bool(old(i) <> Palette(i)) : EndSelect : Next : CheckQuad(bad, 0, "nur die Akzentfarbe") : CheckQuad(Palette(#PStripe), $C80000, "der Strich in der Liste geht mit")
Reset() : AUI::ThemeSetColor(#Light, 1, RGB(255, 230, 230)) : Check(Bool(Palette(16) = old(16) And Palette(17) = old(17) And Palette(32) = old(32) And Palette(24) = old(24)), "nur die Fläche: Akzentfarbe und ihre Schrift bleiben") : Check(Bool(Palette(1) <> old(1) And Palette(#PRow) = $FFE6E6), "Fläche unter der Maus")
Reset() : AUI::ThemeSetColor(#Light, 4, RGB(1, 2, 3)) : CheckQuad(AUI::ThemeGetColor(4), RGB(1, 2, 3), "nur der Rahmen") : CheckQuad(AUI::ThemeGetColor(3), RGB($1B, $1B, $1B), "der Text bleibt")
Reset() : AUI::ThemeSetColor(#Light, 0, RGB(200, 220, 255)) : CheckQuad(AUI::ThemeBackground(), RGB(200, 220, 255), "nur der Hintergrund") : CheckQuad(AUI::ThemeGetColor(1), RGB($FD, $FD, $FD), "die Fläche bleibt")

; Zu wenig Kontrast fällt auf, an jeder Stelle
Reset() : AUI::ThemeSetColor(#Light, 3, RGB(150, 150, 150)) : CheckContrast(#Light, "graue Schrift") : Check(Bool(AUI::ThemeContrast(#Light) < 4.5), "graue Schrift ist zu schwach")
For i = 0 To 2 : Reset() : AUI::ThemeSetColor(#Light, i, RGB(60, 60, 60)) : CheckContrast(#Light, "dunkler Grund " + i) : Check(Bool(AUI::ThemeContrast(#Light) < 4.5), "dunkler Grund " + i + " fällt auf") : Check(Bool(AUI::ThemeContrast(#Dark) >= 4.5), "das andere Design ist nicht gemeint") : Next
Reset() : AUI::ThemeSetColor(#Both, 3, RGB(120, 120, 120)) : Check(Bool(AUI::ThemeContrast(#Light) < 4.5 And AUI::ThemeContrast(#Dark) < 4.5), "#Theme_System setzt beide") : Reset()
AUI::ThemeSetColor(#Light, 0, 0) : AUI::ThemeSetColor(#Light, 1, 0) : AUI::ThemeSetColor(#Light, 2, 0) : AUI::ThemeSetColor(#Light, 3, 0) : Check(Bool(AUI::ThemeContrast(#Light) = 1), "Schwarz auf Schwarz") : Reset()
AUI::ThemeSetColor(#Light, 0, 0) : AUI::ThemeSetColor(#Light, 1, 0) : AUI::ThemeSetColor(#Light, 2, 0) : AUI::ThemeSetColor(#Light, 3, $FFFFFF) : CheckQuad(AUI::ThemeIsDark(), 1, "ThemeIsDark richtet sich nach den Farben") : CheckContrast(#Light, "Weiß auf Schwarz") : Reset()

; Falsche Werte ändern nichts
For i = 1 To 9
  Select i : Case 1 : n = AUI::ThemeSetColor(0, 6, 0) : Case 2 : n = AUI::ThemeSetColor(0, -1, 0) : Case 3 : n = AUI::ThemeSetColor(0, 0, $1000001) : Case 4 : n = AUI::ThemeSetColor(0, 0, -1)
    Case 5 : n = AUI::ThemeSetColor(0, 0, AUI::#Palette_System) : Case 6 : n = AUI::ThemeSetColor(0, 5, RGBA(1, 2, 3, 255)) : Case 7 : n = AUI::ThemeGetColor(8) : Case 8 : n = AUI::ThemeGetColor(-1) : Case 9 : n = AUI::ThemeSetColor(0, $7FFFFFFF, 0) : EndSelect
  error = AUI::LastError() : Check(Bool(n = 0 And error = AUI::#ErrorCode_InvalidColor), "falscher Wert " + i, ": " + Str(n) + ", Fehlercode " + Str(error))
Next
ShotAway() : Check(CompareMemory(*Image, *Light, #Wide * #High * 4), "danach ist alles wie vorher") : CheckQuad(AUI::ThemeSetColor(-9, 5, $FFFFFF), 1, "jeder andere Wert für theme zählt wie dunkel") : CheckQuad(AUI::ThemeGetColor(5), RGB(0, $67, $C0), "das helle bleibt") : AUI::ThemeSet(#Dark) : CheckQuad(AUI::ThemeGetColor(5), $FFFFFF, "das dunkle ändert sich") : Reset() : AUI::ThemeSet(#Light)
AUI::ThemeSet(#Dark) : thread = CreateThread(@ForeignThread(), WindowID(0)) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "Aufrufe aus einem fremden Thread") : AUI::ThemeSet(#Light)

; Der Hintergrund des hellen Designs kommt von Windows, der Rest der Ableitung auch
Plain\color[0] = RGB(200, 210, 220) : AUI::TestContrast(0, @Plain) : CheckQuad(AUI::ThemeGetColor(0), Plain\color[0], "Fläche von Windows") : AUI::ThemeSetColor(#Light, 0, RGB(1, 1, 1)) : CheckQuad(AUI::ThemeGetColor(0), RGB(1, 1, 1), "die eigene geht vor") : Reset() : Plain\color[0] = GetSysColor_(#COLOR_3DFACE) : AUI::TestContrast(0, @Plain) : AUI::ThemeBackground() : PumpThemes()

; --- Hoher Kontrast geht vor ---

value = AUI::ThemeContrast(#Light) : High\color[0] = RGB(10, 0, 20) : High\color[1] = RGB(255, 255, 1) : High\color[2] = RGB(0, 255, 2) : High\color[3] = RGB(0, 3, 0) : High\color[4] = RGB(4, 240, 0)
AUI::ThemeSet(#Both) : AUI::ThemeSetColor(#Both, 5, RGB(200, 0, 0)) : AUI::ThemeSetColor(#Both, 0, RGB(0, 0, 200)) : AUI::TestContrast(1, @High) : SendMessage_(Listener, #WM_SETTINGCHANGE, 0, 0) : CheckThemes(1, "Einschalten")
Dim role(7) : role(1) = 0 : role(3) = 1 : role(4) = 1 : role(5) = 2 : role(6) = 3 : role(7) = 4 : For i = 0 To 7 : CheckQuad(AUI::ThemeGetColor(i), High\color[role(i)], "hoher Kontrast, Farbe " + i) : Next : CheckQuad(AUI::ThemeIsDark(), 1, "ThemeIsDark")
ShotAway() : CheckPixel(300, 300, Turn(High\color[0]), "eigene Farben gelten nicht") : CheckPixel(16, 60, Turn(High\color[2]), "auch nicht für den Akzent") : AUI::ThemeSetColor(#Both, 0, RGB(9, 9, 9)) : CheckQuad(AUI::ThemeBackground(), High\color[0], "auch nicht, wenn sie erst jetzt kommen") : System(0, 0) : CheckQuad(AUI::ThemeBackground(), High\color[0], "und auch nicht nach einem Wechsel in Windows")
Reset() : Check(Bool(Abs(AUI::ThemeContrast(#Light) - Ratio($F0F0F0, $1B1B1B)) > 0 And AUI::ThemeContrast(#Light) >= 4.5), "ThemeContrast meint weiter die Palette", ": " + StrF(AUI::ThemeContrast(#Light))) : AUI::TestContrast(0, @Plain) : AUI::ThemeSet(#Light) : ShotAway() : Check(CompareMemory(*Image, *Light, #Wide * #High * 4), "ausgeschaltet ist alles wieder da") : PumpThemes()

; --- Titelleiste ---

OpenWindow(2, 0, 0, 200, 100, "Titel", #PB_Window_SystemMenu | #PB_Window_Invisible | #PB_Window_NoActivate) : ButtonGadget(1, 0, 0, 50, 20, "") : title = WindowID(2)
AUI::ThemeSet(#Dark) : other = AUI::ViewCreate(title, 0, 0, 50, 50) : Pump() : CheckQuad(DarkTitle(title), 0, "ohne ThemeTitleBar ändert sich kein Fenster")
CheckQuad(AUI::ThemeTitleBar(title), 1, "ThemeTitleBar") : CheckQuad(DarkTitle(title), 1, "dunkel") : AUI::ThemeSet(#Light) : Pump() : CheckQuad(DarkTitle(title), 1, "sie folgt nicht von selbst") : CheckQuad(AUI::ThemeTitleBar(title), 1, "ThemeTitleBar im hellen Design") : CheckQuad(DarkTitle(title), 0, "hell")
AUI::ThemeSet(#Dark) : AUI::ThemeTitleBar(title) : AUI::TestContrast(1, @High) : CheckQuad(AUI::ThemeTitleBar(title), 1, "bei hohem Kontrast") : CheckQuad(DarkTitle(title), 0, "überlässt sie AsmUI Windows") : AUI::TestContrast(0, @Plain)
; Windows 10 zeichnet sie erst neu, wenn das Fenster aktiv oder inaktiv wird. Beide Male muss der alte Zustand übrig bleiben
SetWindowCallback(@Caption(), 2) : For i = 0 To 1
  SendMessage_(title, #WM_NCACTIVATE, i, 0) : Captions$ = "" : CheckQuad(AUI::ThemeTitleBar(title), 1, "ThemeTitleBar") : CheckError(0, "auch wenn das Programm dabei etwas falsch macht")
  Check(Bool(Captions$ = Str(1 - i) + Str(i)), "die Titelleiste wird neu gezeichnet und ist wieder " + StringField("inaktiv,aktiv", i + 1, ","), ": " + Captions$)
Next : SetWindowCallback(0, 2)
CheckQuad(AUI::ThemeTitleBar(GadgetID(1)), 0, "ThemeTitleBar für ein Gadget") : CheckError(AUI::#ErrorCode_InvalidWindow, "Gadget") : CheckQuad(AUI::ThemeTitleBar(0), 0, "ThemeTitleBar(0)") : CheckError(AUI::#ErrorCode_InvalidWindow, "0") : CheckQuad(AUI::ThemeTitleBar(view), 0, "ThemeTitleBar mit Handle") : CheckError(AUI::#ErrorCode_InvalidWindow, "Handle")
thread = CreateThread(@OwnerThread(), @foreign) : While foreign\i = 0 : Delay(1) : Wend : CheckQuad(AUI::ThemeTitleBar(foreign\i), 0, "Fenster eines anderen Threads") : CheckError(AUI::#ErrorCode_WrongThread, "anderer Thread")
CheckQuad(DarkTitle(WindowID(0)), 0, "andere Fenster bleiben, wie sie sind") : CloseWindow(2)

; --- Ende ---

AUI::ThemeSetColor(#Both, 0, 0) : AUI::ThemeSetColor(#Both, 5, AUI::#Palette_System) : AUI::ThemeSet(#Both) : AUI::ThemeIsDark() : CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck") : CheckQuad(FindListener(), 0, "das Fenster ist weg") : CheckQuad(AUI::TestColor(#PGround), $FF000000 | Turn(Plain\color[0]) - $100000000, "die Palette ist zurückgesetzt")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : CheckQuad(AUI::ThemeGetColor(5), RGB(0, $67, $C0), "nach dem nächsten Init gelten wieder die Farben von AsmUI") : AUI::ThemeSet(#Dark) : CheckQuad(AUI::ThemeGetColor(5), RGB($60, $CD, $FF), "auch dunkel") : CheckQuad(AUI::ThemeGetColor(0), RGB($20, $20, $20), "Hintergrund")
CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : AUI::TestSystem(0, 0, 0) : AUI::TestContrast(0, 0)
CheckAllFunctions("Font,Animation,Drop,Drag,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,ThemeHighContrast,List,Combo,Menu,ScrollArea,Option,Board,Image,Picture,ErrorSet,Test,Version,Event,View,Label,Checkbox,Switch,Slider,Progress,Control,TextField,Row,Column,Layout,ObjectFree,Button,Table,Editor")
TestEnd()
