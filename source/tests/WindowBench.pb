; WindowBench.pb - misst Zeichenzeit und Speicher einer großen View. Kein Test, nur Messwerte.
; Vorher tools\Test.ps1 ausführen, das baut den Prüfkörper.
; Das Fenster ist durchsichtig, belegt aber seine volle Größe.
EnableExplicit
CompilerIf Not Defined(LIBRARY, #PB_Constant)
  #LIBRARY = "../build/test/window0/AsmUI.pbi"
CompilerEndIf
XIncludeFile #LIBRARY

#W = 2560 : #H = 1440 : #Rounds = 60

Structure PROCESS_MEMORY ; PROCESS_MEMORY_COUNTERS_EX
  cb.l
  PageFaultCount.l
  PeakWorkingSetSize.i
  WorkingSetSize.i
  QuotaPeakPagedPoolUsage.i
  QuotaPagedPoolUsage.i
  QuotaPeakNonPagedPoolUsage.i
  QuotaNonPagedPoolUsage.i
  PagefileUsage.i
  PeakPagefileUsage.i
  PrivateUsage.i
EndStructure

Import "psapi.lib"
  GetProcessMemoryInfo.l(process.i, *memory, size.l)
EndImport

Global window, frequency.q

Procedure PrivateKB()
  Protected memory.PROCESS_MEMORY
  memory\cb = SizeOf(PROCESS_MEMORY)
  GetProcessMemoryInfo(GetCurrentProcess_(), @memory, SizeOf(PROCESS_MEMORY))
  ProcedureReturn memory\PrivateUsage / 1024
EndProcedure

; Median in Millisekunden für ein Bild, *box = 0 zeichnet alles
Procedure Measure(name$, *box.RECT)
  Protected Dim times.d(#Rounds - 1), start.q, stop.q, i
  For i = 0 To #Rounds - 1
    InvalidateRect_(window, *box, 0)
    QueryPerformanceCounter_(@start)
    UpdateWindow_(window)
    GdiFlush_()
    QueryPerformanceCounter_(@stop)
    times(i) = (stop - start) * 1000.0 / frequency
  Next
  SortArray(times(), #PB_Sort_Ascending)
  PrintN(LSet(name$, 36) + StrD(times(#Rounds / 2), 3) + " ms   (schnellstes " + StrD(times(0), 3) + ")")
EndProcedure

Define view, x, y, before, created, painted, box.RECT
OpenConsole()
QueryPerformanceFrequency_(@frequency)
OpenWindow(0, 0, 0, #W, #H, "AsmUI-Messung", #PB_Window_BorderLess | #PB_Window_Invisible | #PB_Window_NoActivate)
SetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE, GetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE) | #WS_EX_LAYERED | #WS_EX_TRANSPARENT | #WS_EX_TOOLWINDOW)
SetLayeredWindowAttributes_(WindowID(0), 0, 0, #LWA_ALPHA)
SetWindowPos_(WindowID(0), 0, 0, 0, #W, #H, #SWP_NOACTIVATE | #SWP_NOZORDER | #SWP_NOSENDCHANGING)
ShowWindow_(WindowID(0), #SW_SHOWNOACTIVATE)
While WindowEvent() : Wend
If AUI::Init() = 0 : End 1 : EndIf
before = PrivateKB()
view = AUI::ViewCreate(WindowID(0), 0, 0, #W, #H)
window = AUI::ViewWindow(view)
For y = 0 To 19
  For x = 0 To 9 : AUI::TestCreate(view, 0, 20 + x * 250, 20 + y * 70, 200, 40, $FF2060C0, #False) : Next
Next
created = PrivateKB()
RedrawWindow_(window, 0, 0, #RDW_INVALIDATE | #RDW_UPDATENOW)
painted = PrivateKB()
GetClientRect_(window, @box)
PrintN("View " + Str(box\right) + " x " + Str(box\bottom) + ", 200 Controls")
PrintN("Speicher: View und Controls " + Str(created - before) + " KB, erstes Bild weitere " + Str(painted - created) + " KB")
Measure("alles neu", 0)
box\left = 520 : box\top = 160 : box\right = 720 : box\bottom = 200
Measure("ein Control, 200 x 40", @box)
box\left = 0 : box\top = 0 : box\right = 800 : box\bottom = 600
Measure("Ausschnitt 800 x 600", @box)
PrintN("nicht freigegeben: " + Str(AUI::Shutdown()))
CompilerIf #PB_Compiler_Debugger : Input() : CompilerEndIf
