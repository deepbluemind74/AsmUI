; ExampleTests.pb - bedient zwei Beispiele mit der Maus, so wie sie ausgeliefert werden
;
; Test.ps1 übersetzt die übrigen Beispiele nur. Hier läuft das Beispiel selbst: Ein Timer von Windows ruft Drive() aus
; seiner Hauptschleife auf, prüft und schließt das Fenster. LISTE = 1 nimmt EigeneListe.pb, sonst EigeneControls.pb.

#GUARD = 0
XIncludeFile "Test.pbi"
XIncludeFile "../build/AsmUI/AsmUI.pbi"
XIncludeFile "Window.pbi"

CompilerIf Not Defined(LISTE, #PB_Constant)
  #LISTE = 0
CompilerEndIf

Declare Drive(window, message, id, time)
SetTimer_(0, 0, 300, @Drive())

CompilerIf #LISTE
  XIncludeFile "../examples/Deutsch/EigeneListe.pb"
CompilerElse
  XIncludeFile "../examples/Deutsch/EigeneControls.pb"
CompilerEndIf

; Mausnachricht an einer Stelle eines Controls, dessen linke obere Ecke in der View bei left, top liegt
Procedure At(message, left, top, x.f, y.f)
  Protected scale.f = GetDpiForWindow(AUI::ViewWindow(view)) / 96.0 * AUI::ViewGetZoom(view) / 100
  Mouse(view, message, Int((left + x) * scale), Int((top + y) * scale))
EndProcedure

CompilerIf #LISTE

  Procedure ListMouse(message, x.f, y.f)
    At(message, 12, 60, x, y)
  EndProcedure

  Procedure CheckNear(actual.f, expected.f, name$)
    Check(Bool(Abs(actual - expected) < 6), name$, ": " + StrF(actual, 1) + " statt " + StrF(expected, 1))
  EndProcedure

  Procedure TestList(name$)
    Protected w.f = AUI::CustomWidth(list), h.f = AUI::CustomHeight(list), total.f = count * #Row, most.f = total - h, x.f = w - 5
    AUI::ControlSetValue(list, 1) : ScrollTo(0)
    Check(Bool(most > 60), name$ + "es gibt etwas zu rollen")
    ListMouse(#WM_LBUTTONDOWN, x, 20) : CheckNear(scrolled, 0, name$ + "Griff anfassen rollt nicht")
    ListMouse(#WM_MOUSEMOVE, x, 20 + 30) : CheckNear(scrolled, 30 / h * total, name$ + "der Griff folgt der Maus")
    ListMouse(#WM_MOUSEMOVE, -40, 20 + 40) : CheckNear(scrolled, 40 / h * total, name$ + "auch neben der Leiste")
    ListMouse(#WM_MOUSEMOVE, x, h + 500) : CheckNear(scrolled, most, name$ + "bis zum Ende")
    ListMouse(#WM_MOUSEMOVE, x, -500) : CheckNear(scrolled, 0, name$ + "bis zum Anfang")
    ListMouse(#WM_LBUTTONUP, x, 20)
    ListMouse(#WM_MOUSEMOVE, x, 80) : CheckNear(scrolled, 0, name$ + "losgelassen")
    ListMouse(#WM_LBUTTONDOWN, x, h - 3) : CheckNear(scrolled, most, name$ + "ein Klick unter den Griff rollt dorthin")
    ListMouse(#WM_LBUTTONUP, x, h - 3)
    CheckQuad(AUI::ControlGetValue(list), 1, name$ + "die Leiste wählt keine Zeile")
    ScrollTo(0) : ListMouse(#WM_LBUTTONDOWN, x, 20) : SendMessage_(AUI::ViewWindow(view), #WM_CAPTURECHANGED, 0, 0)
    ListMouse(#WM_MOUSEMOVE, x, 80) : CheckNear(scrolled, 0, name$ + "abgebrochen")
    ListMouse(#WM_LBUTTONUP, x, 80)
    ListMouse(#WM_LBUTTONDOWN, 100, #Row * 2.5) : ListMouse(#WM_LBUTTONUP, 100, #Row * 2.5)
    CheckQuad(AUI::ControlGetValue(list), 2, name$ + "ein Klick auf eine Zeile wählt sie")
  EndProcedure

  Procedure RunTest()
    TestList("")
    AUI::ViewSetZoom(view, 150) : Arrange() : TestList("Zoom 150: ")
    AUI::ViewSetZoom(view, 100) : Arrange()
    AUI::ControlSetText(search, "Husum") : Find() ; nur noch eine Zeile, also keine Leiste
    ListMouse(#WM_LBUTTONDOWN, AUI::CustomWidth(list) - 5, 20) : ListMouse(#WM_LBUTTONUP, AUI::CustomWidth(list) - 5, 20)
    CheckQuad(AUI::ControlGetValue(list), 0, "ohne Leiste wählt auch der Rand")
  EndProcedure

CompilerElse

  Procedure RunTest()
    Shared colors
    Protected i, x
    For i = 0 To 4
      For x = 5 To 35 Step 10 ; links und rechts der Mitte jedes Feldes
        AUI::ControlSetValue(colors, (i + 2) % 5)
        At(#WM_LBUTTONDOWN, 20, 132, i * 40 + x, 20) : At(#WM_LBUTTONUP, 20, 132, i * 40 + x, 20)
        CheckQuad(AUI::ControlGetValue(colors), i, "Farbe " + Str(i + 1) + " bei " + Str(x))
      Next
    Next
    AUI::ControlSetValue(colors, 2) : At(#WM_LBUTTONDOWN, 20, 132, 205, 20) : At(#WM_LBUTTONUP, 20, 132, 205, 20)
    CheckQuad(AUI::ControlGetValue(colors), 2, "rechts neben den Feldern")
  EndProcedure

CompilerEndIf

Procedure Drive(window, message, id, time)
  KillTimer_(0, id)
  RunTest()
  PostEvent(#PB_Event_CloseWindow, 0, 0)
EndProcedure

TestEnd()
