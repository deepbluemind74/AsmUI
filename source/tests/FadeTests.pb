; FadeTests.pb - prüft die weichen Übergänge: Beginn, Weg, Ende, Timer, abgeschaltete Animationen
;
; Die Uhr stellt der Test selbst, ein Übergang dauert darauf 150 Millisekunden. Am Ende muss jedes Bild Pixel für
; Pixel so aussehen wie ohne Übergänge.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#Timer = 6 ; FAD_TIMER
#Time = 150 ; FAD_TIME

Global clock.q = 1000000, ThreadResult, *Before = AllocateMemory(#Wide * #High * 4), *After = AllocateMemory(#Wide * #High * 4)
Global button, box, switch, slider, knob, bar, option1, option2, combo, tabs, page1, page2, area, inner

; Auf dem eigenen Desktop steht keine Maus über dem Fenster, Windows meldete deshalb gleich, sie sei wieder weg
Procedure NoLeave(code, wparam, *message.MSG)
  If code >= 0 And *message\message = #WM_MOUSELEAVE : *message\message = #WM_NULL : EndIf
  ProcedureReturn CallNextHookEx_(0, code, wparam, *message)
EndProcedure

Procedure ForeignThread(unused)
  ThreadResult = AUI::AnimationEnable(1) + AUI::AnimationIsActive()
EndProcedure

; Stellt die Uhr weiter und lässt den Timer einmal ablaufen
Procedure Advance(ms)
  clock + ms : AUI::TestAnimation(1, clock) : Send(#WM_TIMER, #Timer, 0)
EndProcedure

Procedure Keep(*target)
  Shot() : CopyMemory(*Image, *target, #Wide * #High * 4)
EndProcedure

Procedure Same(*other)
  ProcedureReturn CompareMemory(*Image, *other, #Wide * #High * 4)
EndProcedure

Procedure.s Difference(*other)
  Protected x, y, count, first$
  For y = 0 To #High - 1
    For x = 0 To #Wide - 1
      If PeekL(*Image + (y * #Wide + x) * 4) <> PeekL(*other + (y * #Wide + x) * 4)
        If count = 0 : first$ = Str(x) + "," + Str(y) + " $" + Hex(Pixel(x, y)) + " statt $" + Hex(PeekL(*other + (y * #Wide + x) * 4) & $FFFFFF) : EndIf
        count + 1
      EndIf
    Next
  Next
  ProcedureReturn ": " + Str(count) + " Pixel anders, zuerst " + first$
EndProcedure

; Farbe zwischen zweien, weight von 1024 zählt für die zweite
Procedure Between(first, second, weight)
  Protected shift, result
  For shift = 0 To 16 Step 8
    result | ((((first >> shift & $FF) * (1024 - weight) + (second >> shift & $FF) * weight + 512) >> 10) << shift)
  Next
  ProcedureReturn result
EndProcedure

; Legt überall dieselben Controls an
Procedure Build()
  button = AUI::ButtonCreate(view, 10, 10, 120, 40, "") : box = AUI::CheckboxCreate(view, 10, 60, 120, 30, "Kasten")
  switch = AUI::SwitchCreate(view, 10, 100, 120, 30, "Schalter") : slider = AUI::SliderCreate(view, 10, 140, 120, 30, 0, 10)
  knob = AUI::KnobCreate(view, 10, 180, 60, 60, 0, 10) : bar = AUI::ProgressCreate(view, 150, 10, 200, 8, 0, 100)
  option1 = AUI::OptionCreate(view, 150, 60, 100, 30, "Eins", 0) : option2 = AUI::OptionCreate(view, 150, 100, 100, 30, "Zwei", option1)
  combo = AUI::ComboCreate(view, 150, 140, 120, 30) : AUI::ListAdd(combo, "Rot") : AUI::ListAdd(combo, "Blau")
  tabs = AUI::TabsCreate(view, 300, 60, 200, 100) : page1 = AUI::TabsAdd(tabs, "Erste") : page2 = AUI::TabsAdd(tabs, "Zweite")
  inner = AUI::CheckboxCreate(page1, 5, 5, 100, 30, "Innen")
  area = AUI::ScrollAreaCreate(view, 300, 200, 200, 100) : AUI::SwitchCreate(area, 5, 5, 100, 30, "Oben") : AUI::SwitchCreate(area, 5, 400, 100, 30, "Unten")
EndProcedure

; Ändert auf eine von vielen Arten etwas; dieselbe Zahl macht immer dasselbe
Procedure Act(what, value)
  Select what
    Case 0 : Mouse(view, #WM_MOUSEMOVE, value % #Wide, (value >> 10) % #High)
    Case 1 : AUI::ControlSetValue(box, value & 1)
    Case 2 : AUI::ControlSetValue(switch, value & 1)
    Case 3 : AUI::ControlSetValue(bar, value % 101)
    Case 4 : If value & 1 : AUI::ControlSetValue(option1, 1) : Else : AUI::ControlSetValue(option2, 1) : EndIf
    Case 5 : AUI::ControlSetValue(tabs, value & 1)
    Case 6 : AUI::ControlEnable(button, value & 1) : AUI::ControlEnable(option1, value >> 1 & 1) : AUI::ControlEnable(combo, value >> 2 & 1)
    Case 7 : AUI::ControlShow(switch, value & 1)
    Case 8 : AUI::ControlSetScrollX(area, 0) : AUI::ControlSetValue(area, (value & 1) * 400)
    Case 9 : AUI::ControlSetValue(slider, value % 11) : AUI::ControlSetValue(knob, value % 11)
    Case 10 : AUI::ControlSetRange(bar, value & 31, 32 + (value >> 5 & 63))
    Case 11 : AUI::ControlSetValue(inner, value & 1)
    Case 12 : Send(#WM_MOUSELEAVE, 0, 0)
    Case 13 : AUI::ControlEnable(page2, value & 1)
  EndSelect
EndProcedure

Define i, j, k, a, b, ok, KnobLeft, start.q, thread, left, detail$, color, NewList Did.POINT()

; --- Fehler ---

SetWindowsHookEx_(#WH_GETMESSAGE, @NoLeave(), 0, GetCurrentThreadId_())
OpenTestWindow(0, #W, #H)
CheckQuad(AUI::AnimationEnable(1), 0, "Einschalten ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Einschalten ohne Init")
CheckQuad(AUI::AnimationIsActive(), 0, "Abfragen ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Abfragen ohne Init")
AUI::Init()
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
thread = CreateThread(@ForeignThread(), 0) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "nicht aus einem anderen Thread")
CheckQuad(AUI::AnimationIsActive(), 0, "am Anfang aus") : CheckError(0, "am Anfang aus")

; --- Ohne Übergänge ---

Build() : AUI::TestAnimation(1, clock) : ShotAway()
CheckPixel(70, 30, #Fill, "Button")
Mouse(view, #WM_MOUSEMOVE, 70, 30) : Shot()
CheckPixel(70, 30, #FillHover, "aus: springt") : CheckQuad(AUI::TestFades(view), 0, "aus: kein Übergang")
ShotAway()

; --- Ein- und ausschalten ---

CheckQuad(AUI::AnimationEnable(5), 1, "Einschalten") : CheckQuad(AUI::AnimationIsActive(), 1, "eingeschaltet")
AUI::TestAnimation(0, clock) : CheckQuad(AUI::AnimationIsActive(), 0, "in Windows abgeschaltet") : CheckError(0, "in Windows abgeschaltet")
AUI::ViewResize(view, 0, 0, #Wide, #High) : InvalidateRect_(window, 0, 0) : ShotAway()
Mouse(view, #WM_MOUSEMOVE, 70, 30) : AUI::ControlSetValue(box, 1) : AUI::ControlSetValue(bar, 50)
CheckQuad(AUI::TestFades(view), 0, "in Windows abgeschaltet: kein Übergang") : CheckQuad(KillTimer_(window, #Timer), 0, "und kein Timer")
Shot() : CheckPixel(70, 30, #FillHover, "und springt")
AUI::ControlSetValue(box, 0) : AUI::ControlSetValue(bar, 0) : ShotAway()
AUI::TestAnimation(1, clock)
AUI::TestAnimation(-1, clock) : SystemParametersInfo_($1042, 0, @i, 0) : CheckQuad(AUI::AnimationIsActive(), Bool(i & $FFFFFFFF), "die echte Einstellung von Windows")
AUI::TestAnimation(1, clock)

; --- Zustand ---

Mouse(view, #WM_MOUSEMOVE, 70, 30) : CheckQuad(AUI::TestFades(view), 1, "Maus darüber: ein Übergang")
Shot() : CheckPixel(70, 30, #Fill, "er beginnt beim alten Bild")
Advance(#Time / 2) : Shot() : CheckPixel(70, 30, Between(#Fill, #FillHover, 768), "nach der halben Zeit drei Viertel")
Send(#WM_MOUSELEAVE, 0, 0) : Shot() : CheckPixel(70, 30, Between(#Fill, #FillHover, 768), "zurück geht es von dort")
CheckQuad(AUI::TestFades(view), 1, "und bleibt derselbe")
Advance(#Time / 2) : Shot() : CheckPixel(70, 30, Between(#Fill, #FillHover, 192), "auch zurück drei Viertel")
Advance(#Time / 2) : Shot() : CheckPixel(70, 30, #Fill, "Ende") : CheckQuad(AUI::TestFades(view), 0, "danach keiner mehr")
CheckQuad(KillTimer_(window, #Timer), 0, "und kein Timer mehr")
Mouse(view, #WM_MOUSEMOVE, 70, 30) : Check(Bool(KillTimer_(window, #Timer) <> 0), "während eines Übergangs läuft er")
SetTimer_(window, #Timer, 10, 0)
Advance(-500) : Shot() : CheckPixel(70, 30, #Fill, "läuft die Uhr rückwärts, bleibt es beim Anfang")
Advance(500 + 5000) : Shot() : CheckPixel(70, 30, #FillHover, "lange danach ist er zu Ende") : CheckQuad(AUI::TestFades(view), 0, "auch dann")
Send(#WM_TIMER, #Timer, 0) : CheckQuad(AUI::TestFades(view), 0, "ein verspäteter Timer schadet nicht")
Mouse(view, #WM_LBUTTONDOWN, 70, 30) : Advance(#Time / 2) : Shot()
CheckPixel(70, 30, Between(#FillHover, #FillPressed, 768), "gedrückt")
AUI::ControlEnable(button, 0) : Advance(#Time / 2) : Shot() : ok = Pixel(70, 30)
Check(Bool(ok <> #FillDisabled And ok <> #FillPressed), "gesperrt mitten darin, aus drei Farben gemischt")
Advance(#Time) : Shot() : CheckPixel(70, 30, #FillDisabled, "und gesperrt")
AUI::ControlEnable(button, 1) : Advance(#Time) : Send(#WM_MOUSELEAVE, 0, 0) : Advance(#Time) : Clicks = 0

; --- Wert ---

AUI::ControlSetValue(bar, 50) : CheckQuad(AUI::ControlGetValue(bar), 50, "der Wert gilt sofort")
Shot() : CheckPixel(153, 14, #Rail, "Fortschritt beginnt bei 0")
Advance(#Time / 2) : Shot() ; drei Viertel von 50 % von 200 Pixeln
Check(Bool(Pixel(150 + 74, 14) = #Accent And Pixel(150 + 75, 14) = #Rail), "Fortschritt nach der halben Zeit")
AUI::ControlSetRange(bar, 0, 10) : CheckQuad(AUI::ControlGetValue(bar), 10, "ein kleinerer Bereich begrenzt den Wert")
Shot() : CheckPixel(340, 14, #Accent, "und das Bild auch") : AUI::ControlSetRange(bar, 90, 90) : Shot() : Advance(#Time) : Shot()
CheckPixel(160, 14, #Rail, "leerer Bereich")
AUI::ControlSetRange(bar, -2147483648, 2147483647) : AUI::ControlSetValue(bar, -2147483648) : Advance(#Time) : Shot()
AUI::ControlSetValue(bar, 2147483647) : Advance(#Time / 2) : Shot()
Check(Bool(Pixel(150 + 149, 14) = #Accent And Pixel(150 + 150, 14) = #Rail), "der größte Bereich")
AUI::ControlSetRange(bar, 0, 100) : AUI::ControlSetValue(bar, 0) : Advance(#Time)

Keep(*Before) : KnobLeft = 16 : While Pixel(KnobLeft, 115) <> #Mark : KnobLeft + 1 : Wend
AUI::ControlSetValue(switch, 1) : AUI::ControlSetValue(box, 1) : AUI::ControlSetValue(option1, 1) : AUI::ControlSetValue(inner, 1)
CheckQuad(AUI::TestFades(view), 4, "vier zugleich") : Shot() : Check(Same(*Before), "alle beginnen beim alten Bild", Difference(*Before))
Advance(#Time / 2) : Shot()
CheckPixel(10 + 4 + 5, 60 + 6 + 4, Between(#Fill, #Accent, 768), "Checkbox")
For i = 14 To 53 : If Pixel(i, 115) = Between(#Mark, #White, 768) : If left = 0 : left = i : EndIf : EndIf : Next
CheckQuad(left - 15, KnobLeft, "der Knopf des Schalters ist drei Viertel weit") ; 40 breit, 12 Knopf, 4 Rand: 20 Weg
Advance(#Time) : Shot() : CopyMemory(*Image, *After, #Wide * #High * 4) : CheckQuad(AUI::TestFades(view), 0, "alle zu Ende")
AUI::AnimationEnable(0) : InvalidateRect_(window, 0, 0) : Shot() : Check(Same(*After), "dasselbe wie ohne Übergänge", Difference(*After))
AUI::AnimationEnable(1) : InvalidateRect_(window, 0, 0) : Shot()
AUI::ControlSetValue(option2, 1) : CheckQuad(AUI::TestFades(view), 2, "das andere Optionsfeld geht dabei aus") : Advance(#Time)

; Reiter: Strich und Fläche
Shot() : CheckPixel(330, 94, #Accent, "Strich unter dem ersten")
AUI::ControlSetValue(tabs, 1) : Shot() : CheckPixel(330, 94, #Accent, "er bleibt zuerst") : CheckQuad(AUI::TestFades(view), 2, "beide Reiter")
Advance(#Time / 2) : Shot() : a = 0 : b = 0
For i = 300 To 340 : If Pixel(i, 94) = #Accent : a + 1 : EndIf : Next
For i = 350 To 420 : If Pixel(i, 94) = #Accent : b + 1 : EndIf : Next
Check(Bool(a > 0 And b > a), "einer schrumpft, der andere wächst", ": " + Str(a) + ", " + Str(b))
Advance(#Time) : AUI::ControlSetValue(tabs, 0) : Advance(#Time) : Shot()
Mouse(view, #WM_MOUSEMOVE, 380, 70) : Advance(#Time) : Shot() : CopyMemory(*Image, *After, #Wide * #High * 4)
AUI::AnimationEnable(0) : InvalidateRect_(window, 0, 0) : Shot() : Check(Same(*After), "Maus über einem Reiter: wie ohne", Difference(*After))
AUI::AnimationEnable(1) : ShotAway()

; Slider, Drehregler und ComboBox springen zum Wert und blenden nur ihre Farben über
Advance(#Time)
AUI::ControlSetValue(slider, 5) : AUI::ControlSetValue(knob, 5) : AUI::ControlSetValue(combo, 1) : CheckQuad(AUI::TestFades(view), 0, "was der Benutzer zieht, springt")
ShotAway()
For i = 1 To 3
  Select i : Case 1 : a = 70 : b = 155 : Case 2 : a = 40 : b = 210 : Case 3 : a = 200 : b = 155 : EndSelect
  Mouse(view, #WM_MOUSEMOVE, a, b) : CheckQuad(AUI::TestFades(view), 1, "Maus über " + StringField("Slider,Drehregler,ComboBox", i, ","))
  Advance(#Time / 2) : Shot() : Advance(#Time) : Send(#WM_MOUSELEAVE, 0, 0) : Advance(#Time)
Next

; --- Was nicht zu sehen ist ---

ShotAway()
AUI::ControlShow(box, 0) : AUI::ControlSetValue(box, 0) : CheckQuad(AUI::TestFades(view), 0, "versteckt: kein Übergang")
AUI::ControlShow(box, 1) : CheckQuad(AUI::TestFades(view), 0, "erscheint gleich richtig") : Shot()
AUI::ControlSetValue(box, 1) : CheckQuad(AUI::TestFades(view), 1, "danach wieder") : AUI::ControlShow(box, 0) : CheckQuad(AUI::TestFades(view), 0, "Verstecken beendet ihn")
CheckQuad(KillTimer_(window, #Timer), 0, "auch den Timer") : AUI::ControlShow(box, 1) : Shot()
AUI::ControlSetValue(tabs, 1) : Advance(#Time) : AUI::ControlSetValue(inner, 0) : CheckQuad(AUI::TestFades(view), 0, "auf einer verborgenen Seite")
AUI::ControlSetValue(tabs, 0) : Advance(#Time) : Shot()
AUI::ControlSetValue(inner, 1) : AUI::ControlSetValue(tabs, 1) : Advance(#Time) : Shot() : CheckQuad(AUI::TestFades(view), 0, "die Seite verschwindet mitten darin")
AUI::ControlSetValue(tabs, 0) : Advance(#Time) : Shot()
i = AUI::CheckboxCreate(area, 5, 300, 100, 30, "x") : AUI::ControlSetValue(i, 1) : CheckQuad(AUI::TestFades(view), 0, "aus dem Bereich gescrollt")
i = AUI::CheckboxCreate(view, 400, 330, 100, 30, "x") : AUI::ControlSetValue(i, 1) : CheckQuad(AUI::TestFades(view), 0, "noch nie gezeichnet")
Shot() : AUI::ControlSetValue(i, 0) : AUI::ObjectFree(i) : CheckQuad(AUI::TestFades(view), 0, "Freigeben beendet ihn") : CheckQuad(KillTimer_(window, #Timer), 0, "und den Timer")

; --- Wenig Speicher, hoher Kontrast, Ausschalten ---

Shot() : AUI::TestFailAlloc(1) : CheckQuad(AUI::ControlSetValue(box, 0), 1, "ohne Speicher geht es trotzdem") : CheckError(0, "ohne Speicher")
CheckQuad(AUI::TestFailAlloc(0), 0, "er hat wirklich gefehlt") : CheckQuad(AUI::TestFades(view), 0, "dann springt es") : Shot()
Dim high.l(4) : high(0) = 0 : high(1) = $FFFFFF : high(2) = $FF00 : high(3) = 0 : high(4) = $808080
AUI::TestContrast(1, @high(0)) : InvalidateRect_(window, 0, 0) : Shot()
CheckQuad(AUI::AnimationIsActive(), 0, "bei hohem Kontrast keine") : AUI::ControlSetValue(box, 1) : CheckQuad(AUI::TestFades(view), 0, "und kein Übergang")
AUI::TestContrast(0, 0) : InvalidateRect_(window, 0, 0) : Shot() : AUI::ControlSetValue(box, 0) : AUI::ControlSetValue(switch, 0) : CheckQuad(AUI::TestFades(view), 2, "danach wieder") : Shot()
CheckQuad(AUI::AnimationEnable(0), 1, "Ausschalten mitten darin") : CheckQuad(AUI::TestFades(view), 0, "beendet alle") : CheckQuad(KillTimer_(window, #Timer), 0, "auch den Timer")
Shot() : CopyMemory(*Image, *After, #Wide * #High * 4) : InvalidateRect_(window, 0, 0) : Shot() : Check(Same(*After), "zu sehen ist gleich das Ende", Difference(*After))
AUI::AnimationEnable(1)

; --- Die echte Uhr ---

AUI::TestAnimation(1, 0) : ShotAway() : Pump() : start = ElapsedMilliseconds()
Mouse(view, #WM_MOUSEMOVE, 70, 30)
While AUI::TestFades(view) And ElapsedMilliseconds() - start < 3000 : Pump(1) : Delay(1) : Wend
i = ElapsedMilliseconds() - start : Check(Bool(i >= 120 And i < 2000), "mit echter Uhr und echtem Timer", ": " + Str(i) + " ms")
CheckQuad(KillTimer_(window, #Timer), 0, "danach läuft keiner") : Shot() : CheckPixel(70, 30, #FillHover, "und das Bild stimmt")

; --- Zufall: am Ende dasselbe Bild wie ohne Übergänge ---

RandomSeed(23)
For i = 1 To 60
  ClearList(Did())
  For j = 1 To 12
    AddElement(Did()) : Did()\x = Random(13) : Did()\y = Random(2147483647)
    Act(Did()\x, Did()\y)
    If Random(2) = 0 : Pump(1) : EndIf
    If Random(1) : Advance(Random(100)) : EndIf
    If Random(9) = 0 : AUI::AnimationEnable(0) : AUI::AnimationEnable(1) : EndIf
  Next
  Advance(#Time) : Shot() : CopyMemory(*Image, *After, #Wide * #High * 4)
  If AUI::TestFades(view) : detail$ = ": es läuft noch einer" : Break : EndIf
  AUI::AnimationEnable(0) : InvalidateRect_(window, 0, 0) : Shot() : AUI::AnimationEnable(1)
  If Not Same(*After) : detail$ = Difference(*After) + " in Runde " + Str(i) : ForEach Did() : detail$ + " " + Str(Did()\x) + ":" + Str(Did()\y) : Next : Break : EndIf
Next
Check(Bool(detail$ = ""), "zufällige Änderungen enden beim richtigen Bild", detail$)

; Bei jedem fehlenden Block bleibt am Ende alles, wie es ohne Fehler wäre
For i = 1 To 40
  AUI::TestFailAlloc(1 + i % 3) : Act(1 + i % 4, i) : AUI::TestFailAlloc(0) : Advance(20)
Next
Advance(#Time) : CheckQuad(AUI::TestFades(view), 0, "auch mit Fehlern endet alles")

; --- Ende mitten im Übergang ---

Shot() : AUI::ControlSetValue(box, 1 - AUI::ControlGetValue(box)) : AUI::ControlSetValue(bar, 100 - AUI::ControlGetValue(bar)) : Check(AUI::TestFades(view), "Übergänge laufen")
CheckQuad(AUI::ObjectFree(view), 1, "View mitten darin freigeben")
Build() ; ohne View: nichts davon entsteht
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view) : Build() : ShotAway()
AUI::ControlSetValue(box, 1) : Check(AUI::TestFades(view), "neue View") : AUI::TestSetDpi(view, 144) : Shot() : Advance(#Time / 2) : Shot() : Advance(#Time) : AUI::TestSetDpi(view, 96) : Shot()
AUI::ControlSetValue(switch, 1) : DestroyWindow_(window) : CheckQuad(AUI::ControlSetValue(switch, 0), 0, "Windows zerstört das Fenster mitten darin")
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view) : Build() : ShotAway()
AUI::ControlSetValue(box, 1) : AUI::ControlSetValue(switch, 1)
CheckQuad(AUI::Shutdown(), 0, "Shutdown mitten darin, kein Leck")
AUI::Init() : CheckQuad(AUI::AnimationIsActive(), 0, "nach dem nächsten Init wieder aus") : CheckQuad(AUI::Shutdown(), 0, "Shutdown")
CheckMask("AnimationEnable", 0, "AnimationEnable hält die ABI ein") : CheckMask("AnimationIsActive", 0, "AnimationIsActive hält die ABI ein")
TestEnd()
