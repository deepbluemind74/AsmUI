; Events.pbi - schreibt für die Tests mit, welche Ereignisse in welcher Reihenfolge kommen
;
; Vorher Window.pbi und Control.pbi einbinden, danach einmal ListenEvents() aufrufen.

Global Events$, NewMap Names.s()

; Läuft bei jedem WindowEvent(), gleich wer es aufruft
Procedure NoteEvent()
  Protected kind$ = StringField("Click,Change,Theme,Sort,Zoom,Close,Move,Drop,Drag,Menu,Submit,Focus,Leave", EventType() - #PB_EventType_FirstCustomValue, ","), name$ = Str(EventData())
  If FindMapElement(Names(), name$) : name$ = Names() : EndIf
  Events$ + "," + kind$ + " " + name$
EndProcedure

Procedure ListenEvents() : BindEvent(AUI::#Event, @NoteEvent()) : EndProcedure

Procedure Named(handle, name$)
  Check(handle, name$ + " anlegen") : Names(Str(handle)) = name$ : ProcedureReturn handle
EndProcedure

; Alles seit dem letzten Mal, zum Beispiel "Focus Feld,Change Feld"
Procedure.s TakeEvents()
  Protected all$ : Pump() : all$ = Mid(Events$, 2) : Events$ = "" : ProcedureReturn all$
EndProcedure

Procedure CheckAll(expected$, name$)
  Protected is$ = TakeEvents() : Check(Bool(is$ = expected$), name$, ": '" + is$ + "' statt '" + expected$ + "'")
EndProcedure

; Bis zu zwei gehaltene Tasten, ohne Angabe keine
Procedure Hold(first = 0, other = 0)
  Protected Dim board.a(255) : board(first) = $80 : board(other) = $80 : board(0) = 0 : SetKeyboardState_(@board(0))
EndProcedure

Procedure Post(message, key, flags = 1) : PostMessage_(GetFocus_(), message, key, flags) : Pump(1) : EndProcedure

Procedure AltKey(key)
  Hold(#VK_MENU) : Post(#WM_SYSKEYDOWN, #VK_MENU, 1 | 1 << 29) : Post(#WM_SYSKEYDOWN, key, 1 | 1 << 29) : Hold() : Post(#WM_KEYUP, #VK_MENU, 1 | 3 << 30)
EndProcedure

Procedure RightClick(x, y) : Mouse(view, #WM_RBUTTONDOWN, x, y) : Mouse(view, #WM_RBUTTONUP, x, y) : EndProcedure
