; Events.pbi - schreibt für die Tests mit, welche Ereignisse in welcher Reihenfolge kommen
;
; Vorher Window.pbi und Control.pbi einbinden, danach einmal ListenEvents() aufrufen.

Global Events$, NewMap Names.s()

; Läuft bei jedem WindowEvent(), gleich wer es aufruft
Procedure NoteEvent()
  Protected kind$ = StringField("Click,Change,Theme,Sort,Zoom,Close,Move,Drop,Drag,Menu,Submit,Focus", EventType() - #PB_EventType_FirstCustomValue, ","), name$ = Str(EventData())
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
