; TableBench.pb - misst Scrollen und Sortieren einer Tabelle mit wenigen und vielen Zeilen. Kein Test, nur
; Messwerte. Vorher tools\Build.ps1 ausführen, gemessen wird das ausgelieferte Objekt.
; Das Fenster ist durchsichtig, belegt aber seine volle Größe.
EnableExplicit
XIncludeFile "../build/AsmUI/AsmUI.pbi"

#W = 800 : #Rounds = 61

Global frequency.q, start.q, view, table, Dim times.d(#Rounds - 1)

Procedure.d Elapsed()
  Protected stop.q : QueryPerformanceCounter_(@stop)
  ProcedureReturn (stop - start) * 1000.0 / frequency
EndProcedure

Procedure Report(name$)
  SortArray(times(), #PB_Sort_Ascending)
  PrintN(LSet(name$, 48) + StrD(times(#Rounds / 2), 3) + " ms   (langsamstes " + StrD(times(#Rounds - 1), 3) + ")")
EndProcedure

Procedure Paint()
  UpdateWindow_(AUI::ViewWindow(view)) : GdiFlush_()
EndProcedure

; Eine Raste des Mausrads über den Zeilen, positiv = nach oben, mit Umschalt waagerecht
Procedure Wheel(notches, shift)
  Protected point.POINT
  point\x = 100 : point\y = 100 : ClientToScreen_(AUI::ViewWindow(view), @point)
  SendMessage_(AUI::ViewWindow(view), #WM_MOUSEWHEEL, (notches * 120) << 16 | shift * 4, (point\y & $FFFF) << 16 | point\x & $FFFF)
  Paint()
EndProcedure

Procedure Fill(count)
  Protected i
  RandomSeed(1)
  For i = 1 To count
    AUI::ListAdd(table, "Kunde " + Str(Random(999999)) + #LF$ + Chr(65 + Random(25)) + "-Stadt " + Str(i % 97) + #LF$ + StrD(Random(1000000) / 100, 2) + #LF$ + Str(i) + #LF$ + "Bemerkung " + Str(i % 1000))
  Next
EndProcedure

Procedure Sorted(name$, column, descending)
  QueryPerformanceCounter_(@start) : AUI::TableSort(table, column, descending)
  PrintN(LSet(name$, 48) + StrD(Elapsed(), 1) + " ms")
EndProcedure

Define i, count, height
OpenConsole()
QueryPerformanceFrequency_(@frequency)
OpenWindow(0, 0, 0, #W, 900, "AsmUI-Messung", #PB_Window_BorderLess | #PB_Window_Invisible | #PB_Window_NoActivate)
SetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE, GetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE) | #WS_EX_LAYERED | #WS_EX_TRANSPARENT | #WS_EX_TOOLWINDOW)
SetLayeredWindowAttributes_(WindowID(0), 0, 0, #LWA_ALPHA)
ShowWindow_(WindowID(0), #SW_SHOWNOACTIVATE)
If AUI::Init() = 0 : End 1 : EndIf
view = AUI::ViewCreate(WindowID(0), 0, 0, #W, 900)
For height = 200 To 900 Step 700 ; 6 oder 31 Zeilen zugleich, auch zehn haben darin etwas zu scrollen oder nicht
  For count = 10 To 100000 Step 99990
    If count = 10 And height = 900 : count = 40 : EndIf
    table = AUI::TableCreate(view, 0, 0, #W, height)
    For i = 0 To 4 : AUI::TableAddColumn(table, "Spalte " + Str(i), 250, (AUI::#Column_Number | AUI::#Column_Right) * Bool(i = 2 Or i = 3)) : Next
    QueryPerformanceCounter_(@start) : Fill(count) : PrintN(Str(count) + " Zeilen, Höhe " + Str(height) + ", füllen: " + StrD(Elapsed(), 1) + " ms") : Paint()
    For i = 0 To #Rounds - 1
      QueryPerformanceCounter_(@start) : Wheel((i & 1) * 2 - 1, 0) : times(i) = Elapsed()
    Next
    Report("  Mausrad hin und her")
    For i = 0 To #Rounds - 1
      QueryPerformanceCounter_(@start) : Wheel((i & 1) * 2 - 1, 1) : times(i) = Elapsed()
    Next
    Report("  waagerecht hin und her")
    If count = 100000
      For i = 0 To #Rounds - 1
        QueryPerformanceCounter_(@start) : AUI::ControlSetValue(table, i * 1600) : Paint() : times(i) = Elapsed()
      Next
      Report("  springen, alle Texte neu")
      For i = 0 To #Rounds - 1
        QueryPerformanceCounter_(@start) : Wheel(-1, 0) : times(i) = Elapsed()
      Next
      Report("  Mausrad immer weiter, neue Texte")
      If height = 900
        Sorted("  nach Text sortieren", 0, 0) : Sorted("  noch einmal, schon sortiert", 0, 0) : Sorted("  absteigend", 0, 1)
        Sorted("  nach viel gleichem Text", 1, 0) : Sorted("  nach Zahlen", 2, 0)
      EndIf
    Else
      count = 10
    EndIf
    AUI::ObjectFree(table)
  Next
Next
PrintN("Lecks: " + Str(AUI::Shutdown()))
