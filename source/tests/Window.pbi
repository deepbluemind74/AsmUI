; Window.pbi - gemeinsame Hilfen der Tests mit Fenster: eigener Desktop, Eingaben, Bilder
;
; Die Fenster liegen auf einem eigenen, unsichtbaren Desktop. So nehmen sich parallele Testläufe und
; die Arbeit am Rechner nicht gegenseitig den Fokus weg, und die echte Maus verfälscht nichts. Maus
; und Tasten kommen als Fensternachrichten. Tasten laufen durch WaitWindowEvent(), so wie echte auch.
; Vorher Test.pbi und die zu prüfende AsmUI.pbi einbinden.

#W = 1100 : #H = 700

Import "user32.lib"
  GetDpiForWindow.l(window.i)
  GetThreadDpiAwarenessContext.i()
  GetAwarenessFromDpiAwarenessContext.l(context.i)
EndImport

Global Clicks, ClickHandle, ClickType, ClickWindow, *Image = AllocateMemory(#W * #H * 4)

Procedure CheckError(expected, name$)
  CheckQuad(AUI::LastError(), expected, name$ + ", Fehlercode")
EndProcedure

; Arbeitet alle Nachrichten ab und merkt sich Klicks. WindowEvent() liefert auch für WM_NULL
; eine 0, das andere Programme jederzeit schicken können. Leer ist die Warteschlange deshalb erst,
; wenn Windows keine Nachricht mehr hat. WM_PAINT kommt immer zuletzt.
Procedure Pump(rounds = 3)
  Protected event, idle, message.MSG
  While idle < rounds
    event = WindowEvent()
    If event = AUI::#Event
      Clicks + 1 : ClickHandle = EventData() : ClickType = EventType() : ClickWindow = EventWindow()
    EndIf
    If event Or PeekMessage_(@message, 0, 0, 0, #PM_NOREMOVE) : idle = 0 : Else : idle + 1 : If rounds > 1 : Delay(1) : EndIf : EndIf
  Wend
EndProcedure

Procedure Mouse(view, message, x, y)
  SendMessage_(AUI::ViewWindow(view), message, 0, (x & $FFFF) | (y & $FFFF) << 16)
EndProcedure

; Schickt eine Taste an das Fenster mit dem Fokus, wie eine echte durch die Warteschlange
Procedure Key(key, shift = #False, control = #False)
  Protected Dim state.a(255), Dim old.a(255)
  GetKeyboardState_(@old(0)) : CopyArray(old(), state())
  state(#VK_SHIFT) = shift * $80 : state(#VK_CONTROL) = control * $80 : state(key) = $80
  SetKeyboardState_(@state(0))
  PostMessage_(GetFocus_(), #WM_KEYDOWN, key, 1)
  Pump()
  SetKeyboardState_(@old(0))
EndProcedure

; Kopiert den Inhalt eines Fensters nach *Image, erste Zeile oben
Procedure Capture(window, w, h, print = #False)
  Protected dc = GetDC_(window), memory = CreateCompatibleDC_(dc), bitmap, old, *bits, info.BITMAPINFO
  info\bmiHeader\biSize = SizeOf(BITMAPINFOHEADER)
  info\bmiHeader\biWidth = w : info\bmiHeader\biHeight = -h : info\bmiHeader\biPlanes = 1 : info\bmiHeader\biBitCount = 32
  bitmap = CreateDIBSection_(dc, @info, #DIB_RGB_COLORS, @*bits, 0, 0)
  old = SelectObject_(memory, bitmap)
  If print
    SendMessage_(window, #WM_PRINTCLIENT, memory, #PRF_CLIENT)
  Else
    BitBlt_(memory, 0, 0, w, h, dc, 0, 0, #SRCCOPY)
  EndIf
  GdiFlush_()
  CopyMemory(*bits, *Image, w * h * 4)
  SelectObject_(memory, old) : DeleteObject_(bitmap) : DeleteDC_(memory) : ReleaseDC_(window, dc)
EndProcedure

Procedure OpenTestWindow(number, w, h)
  Protected result = OpenWindow(number, 40, 40, w, h, "AsmUI-Test", #PB_Window_BorderLess | #PB_Window_Invisible | #PB_Window_NoActivate)
  Protected window
  If number = #PB_Any : window = WindowID(result) : Else : window = WindowID(number) : EndIf
  SetWindowLongPtr_(window, #GWL_EXSTYLE, GetWindowLongPtr_(window, #GWL_EXSTYLE) | #WS_EX_LAYERED | #WS_EX_TRANSPARENT | #WS_EX_TOOLWINDOW)
  SetLayeredWindowAttributes_(window, 0, 0, #LWA_ALPHA)
  ShowWindow_(window, #SW_SHOWNOACTIVATE)
  ProcedureReturn result
EndProcedure

; Startet das Programm auf einem neuen Desktop noch einmal und beendet sich mit dessen Rückgabewert.
; Mit dem Debugger der IDE geht das nicht, dort laufen die Tests auf dem normalen Desktop.
Procedure RunOnOwnDesktop()
  Protected name$ = "AsmUI-Test-" + Str(GetCurrentProcessId_()), command$ = #DQUOTE$ + ProgramFilename() + #DQUOTE$ + " desktop"
  Protected desktop = CreateDesktop_(name$, 0, 0, 0, #GENERIC_ALL, 0), start.STARTUPINFO, process.PROCESS_INFORMATION, code.l = 1
  start\cb = SizeOf(STARTUPINFO) : start\lpDesktop = @name$
  If desktop And CreateProcess_(0, @command$, 0, 0, #True, 0, 0, 0, @start, @process)
    If WaitForSingleObject_(process\hProcess, 60000) <> #WAIT_OBJECT_0
      TerminateProcess_(process\hProcess, 1) : WaitForSingleObject_(process\hProcess, 5000)
      PrintN("FAIL  Test antwortet nicht")
    EndIf
    GetExitCodeProcess_(process\hProcess, @code)
  Else
    PrintN("FAIL  eigener Desktop für den Test")
  EndIf
  End code
EndProcedure

CompilerIf Not #PB_Compiler_Debugger
  If ProgramParameter(0) <> "desktop" : RunOnOwnDesktop() : EndIf
CompilerEndIf
