; DllTests.pb - prüft asmui.dll so, wie sie ausgeliefert wird
;
; Dll.pbi erzeugt tools\Test.ps1: ein Modul AUI, dessen Funktionen aus der DLL kommen. Hier geht es um das, was die DLL
; anders macht als asmui.obj. Dass jede Funktion von außen erreichbar ist, prüft tests\dll\Binding.cs.

#GUARD = 0
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/Dll.pbi"
XIncludeFile "Window.pbi"

#Info = $123456789A ; braucht mehr als 32 Bit

Structure Report
  window.i
  type.l
  handle.i
  info.i
EndStructure
Global NewList Reports.Report(), Action, Target, Inside, WorstInside

; Wie ein Dialog, der im Rückruf Nachrichten abholt. WindowEvent() erlaubt PureBasic dort nicht
Procedure Drain()
  Protected message.MSG
  While PeekMessage_(@message, 0, 0, 0, #PM_REMOVE) : DispatchMessage_(@message) : Wend
EndProcedure

Procedure Note(window.i, type.l, handle.i, info.i)
  Inside + 1 : If Inside > WorstInside : WorstInside = Inside : EndIf
  AddElement(Reports())
  Reports()\window = window : Reports()\type = type : Reports()\handle = handle : Reports()\info = info
  Select Action
    Case 1 : AUI::ObjectFree(Target)
    Case 2 : Target = AUI::Shutdown()
    Case 3 : CloseWindow(1)
    Case 4 : Action = 0 : Drain()
  EndSelect
  Inside - 1
EndProcedure

Procedure Other(window.i, type.l, handle.i, info.i)
  Target + 1
EndProcedure

; So ruft es auch ein C-Programm auf: Nachrichten selbst abholen, Tasten erst durch IsDialogMessage
Procedure DialogKey(root, key)
  Protected message.MSG
  PostMessage_(GetFocus_(), #WM_KEYDOWN, key, 1) : PostMessage_(GetFocus_(), #WM_KEYUP, key, $C0000001)
  While PeekMessage_(@message, 0, 0, 0, #PM_REMOVE)
    If IsDialogMessage_(root, @message) = 0 : TranslateMessage_(@message) : DispatchMessage_(@message) : EndIf
  Wend
EndProcedure

Procedure Click(view, x, y)
  Mouse(view, #WM_LBUTTONDOWN, x, y) : Mouse(view, #WM_LBUTTONUP, x, y)
EndProcedure

Procedure Foreign(*result.Integer)
  *result\i = AUI::EventSetCallback(@Note(), 0) * 100 + AUI::LastError()
EndProcedure

Procedure Early(*result.Integer)
  *result\i = AUI::Shutdown()
EndProcedure

Procedure Hidden() ; das unsichtbare Fenster der DLL, nur aus diesem Prozess
  Protected window, process.l
  Repeat
    window = FindWindowEx_(#HWND_MESSAGE, window, "AsmUI.Events", 0)
    If window : GetWindowThreadProcessId_(window, @process) : EndIf
  Until window = 0 Or process = GetCurrentProcessId_()
  ProcedureReturn window
EndProcedure

Define view, button, slider, field, i, result, library, thread, text$, w0, gadget, old, stray.MSG, copy$

library = GetModuleHandle_("asmui.dll")
Check(library, "asmui.dll ist geladen")
CheckQuad(AUI::Version(), AUI::#Version, "Version")

; --- Rückruf ohne Init, mit falscher Adresse, aus fremdem Thread ---

CheckQuad(AUI::EventSetCallback(@Note(), 0), 0, "EventSetCallback ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init")
CheckQuad(AUI::Shutdown(), -1, "Shutdown ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Shutdown ohne Init")
CheckQuad(AUI::Init(), 1, "Init")
CheckQuad(AUI::EventSetCallback(1, 0), 0, "EventSetCallback mit Unsinn") : CheckError(AUI::#ErrorCode_InvalidCallback, "Unsinn")
CheckQuad(AUI::EventSetCallback(@i, 0), 0, "EventSetCallback mit Daten") : CheckError(AUI::#ErrorCode_InvalidCallback, "Daten")
CheckQuad(Hidden(), 0, "bis dahin kein Fenster")
CheckQuad(AUI::EventSetCallback(0, 0), 1, "EventSetCallback mit 0") : CheckError(0, "mit 0")
thread = CreateThread(@Foreign(), @result) : WaitThread(thread)
CheckQuad(result, AUI::#ErrorCode_WrongThread, "EventSetCallback aus fremdem Thread")
CheckQuad(AUI::EventSetCallback(@Note(), #Info), 1, "EventSetCallback") : CheckError(0, "EventSetCallback")
Check(Hidden(), "ein unsichtbares Fenster")

; --- Ereignisse ---

OpenTestWindow(0, 400, 200) : w0 = WindowID(0)
view = AUI::ViewCreate(w0, 0, 0, 400, 100)
Check(view, "ViewCreate")
CheckQuad(AUI::ViewCreate(4711, 0, 0, 9, 9), 0, "ViewCreate mit falschem Fenster") : CheckError(AUI::#ErrorCode_InvalidWindow, "falsches Fenster")
button = AUI::ButtonCreate(view, 0, 0, 100, 30, "Größe 🙂")
slider = AUI::SliderCreate(view, 0, 40, 100, 30, 0, 10)
Pump()
Click(view, 50, 15)
CheckQuad(ListSize(Reports()), 0, "kein Rückruf mitten im Aufruf")
Pump()
CheckQuad(ListSize(Reports()), 1, "ein Ereignis")
Check(Bool(Reports()\window = w0 And Reports()\type = 1 And Reports()\handle = button And Reports()\info = #Info), "Fenster, Typ, Handle und info")
ClearList(Reports())
Click(view, 50, 15) : Click(view, 80, 55) : Click(view, 50, 15) : Pump()
CheckQuad(ListSize(Reports()), 3, "drei Ereignisse")
text$ = "" : ForEach Reports() : text$ + Str(Reports()\type) : Next
Check(Bool(text$ = "121"), "in ihrer Reihenfolge", ": " + text$)

Click(view, 50, 15) : AUI::EventSetCallback(@Other(), 0) : Target = 0 : ClearList(Reports()) : Pump()
Check(Bool(Target = 1 And ListSize(Reports()) = 0), "es gilt der letzte Rückruf")
Click(view, 50, 15) : AUI::EventSetCallback(0, 0) : Pump() : Click(view, 50, 15) : Pump()
Check(Bool(Target = 1 And ListSize(Reports()) = 0), "ohne Rückruf geschieht nichts")

; --- Der Rückruf darf alles ---

AUI::EventSetCallback(@Note(), 0)
thread = CreateThread(@Early(), @result) : WaitThread(thread) : Click(view, 50, 15) : Pump()
Check(Bool(result = -1 And ListSize(Reports()) = 1), "ein gescheitertes Shutdown ändert nichts") : ClearList(Reports())
Click(view, 50, 15) : Click(view, 20, 55) : Click(view, 50, 15) : Action = 4 : WorstInside = 0 : Pump()
CheckQuad(ListSize(Reports()), 3, "Nachrichten im Rückruf abholen") : Check(Bool(WorstInside > 1), "der nächste kommt dann darin")
ClearList(Reports())
Action = 1 : Target = button : Click(view, 50, 15) : Pump()
CheckQuad(ListSize(Reports()), 1, "Control im Rückruf freigeben") : CheckQuad(AUI::ObjectFree(button), 0, "es ist weg")
Target = view : Click(view, 80, 55) : Pump()
CheckQuad(AUI::ViewWindow(view), 0, "View im Rückruf freigeben")
OpenTestWindow(1, 200, 100) : view = AUI::ViewCreate(WindowID(1), 0, 0, 200, 100) : button = AUI::ButtonCreate(view, 0, 0, 100, 30, "x")
Pump() : ClearList(Reports()) : Action = 3 : Click(view, 50, 15) : Pump()
Check(Bool(ListSize(Reports()) = 1 And AUI::ViewWindow(view) = 0), "Fenster im Rückruf schließen")
view = AUI::ViewCreate(w0, 0, 0, 400, 100) : button = AUI::ButtonCreate(view, 0, 0, 100, 30, "x")
Pump() : ClearList(Reports()) : Action = 2 : Target = -5 : Click(view, 50, 15) : Click(view, 50, 15) : Pump() : Action = 0
CheckQuad(Target, 0, "Shutdown im Rückruf, kein Leck")
CheckQuad(ListSize(Reports()), 1, "danach kommt nichts mehr")
CheckQuad(Hidden(), 0, "das unsichtbare Fenster ist weg")

; --- Neu beginnen ---

old = GetGuiResources_(GetCurrentProcess_(), 1)
For i = 1 To 50
  If AUI::Init() And AUI::EventSetCallback(@Note(), i) And AUI::ViewCreate(w0, 0, 0, 100, 50) And Hidden() And AUI::Shutdown() = 0 : result = i : EndIf
Next
CheckQuad(result, 50, "50-mal Init bis Shutdown")
Check(Bool(GetGuiResources_(GetCurrentProcess_(), 1) <= old + 5), "kein Fensterhandle bleibt übrig", ": " + Str(GetGuiResources_(GetCurrentProcess_(), 1) - old))
AUI::Init()
view = AUI::ViewCreate(w0, 0, 0, 400, 100) : button = AUI::ButtonCreate(view, 0, 0, 100, 30, "x") : ClearList(Reports())
Pump() : Click(view, 50, 15)
CheckQuad(PeekMessage_(@stray, -1, #WM_APP, #WM_APP, #PM_REMOVE), 0, "auch keine Nachricht ohne Fenster") : Pump()
CheckQuad(ListSize(Reports()), 0, "nach Shutdown gilt der Rückruf nicht mehr")
AUI::EventSetCallback(@Note(), 7) : Click(view, 50, 15) : Pump()
Check(Bool(ListSize(Reports()) = 1 And Reports()\info = 7), "neu gesetzt kommt wieder etwas an")

; --- Texte ---

field = AUI::TextFieldCreate(view, 200, 0, 100, 30, "Grüße 🙂 Ω")
Check(Bool(PeekS(AUI::ControlGetText(field)) = "Grüße 🙂 Ω"), "ControlGetText")
CheckQuad(AUI::ControlGetText(4711), 0, "ControlGetText mit falschem Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "ControlGetText")

; --- Tasten mit IsDialogMessage ---

slider = AUI::SliderCreate(view, 0, 40, 100, 30, 0, 10)
UseGadgetList(w0) : gadget = StringGadget(#PB_Any, 0, 120, 100, 25, "")
SetFocus_(AUI::ViewWindow(view)) : AUI::ControlFocus(slider) : Pump() : ClearList(Reports())
DialogKey(w0, #VK_RIGHT) : DialogKey(w0, #VK_UP)
CheckQuad(AUI::ControlGetValue(slider), 2, "Pfeiltasten kommen in der View an")
AUI::ControlFocus(button) : ClearList(Reports()) : DialogKey(w0, #VK_RETURN) : Pump()
CheckQuad(ListSize(Reports()), 1, "Eingabetaste auch")
DialogKey(w0, #VK_TAB) : DialogKey(w0, #VK_END) : DialogKey(w0, #VK_LEFT)
Check(Bool(AUI::ControlGetValue(slider) = 2 And AUI::TextFieldSelectionStart(field) = 9), "Tab geht zum Textfeld, Ende und Pfeil links wirken dort", ": " + Str(AUI::TextFieldSelectionStart(field)))
DialogKey(w0, #VK_TAB) : DialogKey(w0, #VK_LEFT)
CheckQuad(AUI::ControlGetValue(slider), 1, "Tab geht weiter zum Slider")
DialogKey(w0, #VK_TAB)
Check(Bool(GetFocus_() = GadgetID(gadget)), "am Rand gehört Tab dem Dialog")
DialogKey(w0, #VK_TAB)
Check(Bool(GetFocus_() = AUI::ViewWindow(view)), "und kommt wieder zurück")

; --- Entladen ---

; Dieses Programm hat asmui.dll fest eingebunden, deshalb geht es mit einer Kopie. Zwei AsmUI in einem Programm, zum
; Beispiel aus einem Plugin, stören sich dabei nicht
Prototype.i ProtoCall(a.i = 0, b.l = 0, c.l = 0, d.l = 0, e.l = 0)
Prototype.l ProtoConnect(callback.i, info.i)
Define twin, twinView, init.ProtoCall, create.ProtoCall, finish.ProtoCall, connect.ProtoConnect
copy$ = GetPathPart(ProgramFilename()) + GetFilePart(ProgramFilename(), #PB_FileSystem_NoExtension) + "_asmui.dll"
CopyFile(GetPathPart(ProgramFilename()) + "asmui.dll", copy$)
twin = LoadLibrary_(copy$)
Check(Bool(twin And twin <> library), "zweite DLL geladen")
init = GetProcAddress_(twin, Ascii("AUI_Init")) : create = GetProcAddress_(twin, Ascii("AUI_ViewCreate"))
finish = GetProcAddress_(twin, Ascii("AUI_Shutdown")) : connect = GetProcAddress_(twin, Ascii("AUI_EventSetCallback"))
FreeLibrary_(twin) : FreeLibrary_(twin)
Check(Bool(GetModuleHandle_(copy$) = twin), "FreeLibrary lässt die DLL im Speicher")
If GetModuleHandle_(copy$) = twin
  Check(Bool(init() And connect(@Other(), 0)), "beide zugleich gestartet")
  twinView = create(w0, 0, 150, 100, 40)
  Check(twinView, "View in beiden") : Pump()
  Target = 0 : ClearList(Reports()) : Click(view, 50, 15) : Pump()
  Check(Bool(Target = 0 And ListSize(Reports()) = 1), "jede meldet nur ihre Ereignisse")
  CheckQuad(finish() & $FFFFFFFF, 0, "zweite DLL, Shutdown ohne Leck")
  CheckQuad(AUI::ControlSetValue(slider, 5), 1, "die erste läuft weiter")
EndIf
CheckQuad(AUI::Shutdown(), 0, "Shutdown ohne Leck")
CheckQuad(AUI::Version(), AUI::#Version, "nach Shutdown noch aufrufbar")
TestEnd()
