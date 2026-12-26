; WindowDemo.pb - View zum Ausprobieren: Maus, Tab-Reihenfolge, Fokus, Größe und Skalierung.
; Vorher tools\Test.ps1 ausführen, das baut den Prüfkörper. Die farbigen Flächen sind Test-Controls,
; echte Buttons kommen mit M5.
;
; Für den Wechsel zwischen Bildschirmen mit verschiedener Skalierung in den Compiler-Optionen
; "Enable DPI aware executable" einschalten und als Modus den Bildschirm (per monitor) wählen.
EnableExplicit
XIncludeFile "../build/test/window0/AsmUI.pbi"

#W = 560 : #H = 330
Enumeration ; TestSet
  #SetColor : #SetEats : #SetGrow : #SetVisible : #SetEnabled : #SetFocus : #SetShow
EndEnumeration

Define view, i, clicks, handle, NewMap names.s()

If AUI::Init() = 0 : MessageRequester("AsmUI", "Init: Fehler " + Str(AUI::LastError())) : End 1 : EndIf
OpenWindow(0, 0, 0, #W, #H, "AsmUI Fenster und Eingabe", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_ScreenCentered)
StringGadget(1, 20, 15, 200, 24, "PureBasic-Feld davor")
view = AUI::ViewCreate(WindowID(0), 0, 55, #W, 175)
For i = 0 To 3
  handle = AUI::TestCreate(view, i, 20 + i * 130, 10, 115, 60, $FF2F6FDE, #True)
  AUI::TestSet(handle, #SetShow, 12)
  names(Str(handle)) = "Fläche " + Str(i + 1)
  If i = 2 : AUI::TestSet(handle, #SetEnabled, 0) : EndIf
Next
For i = 0 To 1 ; überlappend, die zweite liegt oben
  handle = AUI::TestCreate(view, 4 + i, 20 + i * 90, 90 + i * 15, 180, 55, $FF2FA36B + i * $00B02000, #True)
  AUI::TestSet(handle, #SetShow, 28)
  names(Str(handle)) = "Pille " + Str(i + 1)
Next
StringGadget(2, 20, 240, 200, 24, "PureBasic-Feld danach")
TextGadget(3, 20, 280, #W - 40, 40, "Tab wandert durch Felder und Flächen, die graue ist gesperrt. Klick auf eine Fläche:")

Repeat
  Select WaitWindowEvent()
    Case AUI::#Event
      If EventType() = AUI::#Event_Click
        clicks + 1
        SetGadgetText(3, "Klick " + Str(clicks) + " auf " + names(Str(EventData())))
      EndIf
    Case #PB_Event_SizeWindow
      AUI::ViewResize(view, 0, 55, WindowWidth(0), 175)
    Case #PB_Event_CloseWindow
      Break
  EndSelect
ForEver
i = AUI::Shutdown()
Debug "nicht freigegeben: " + Str(i)
