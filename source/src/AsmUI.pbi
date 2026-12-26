; AsmUI - GUI-Framework für PureBasic 6.50 x64
;
; Vorlage: tools\Build.ps1 setzt Version und Funktionen ein und legt das Ergebnis zusammen mit
; asmui.obj in build\AsmUI ab. Diesen Ordner einbinden:
;
;   XIncludeFile "AsmUI\AsmUI.pbi"

CompilerIf #PB_Compiler_OS <> #PB_OS_Windows Or #PB_Compiler_Processor <> #PB_Processor_x64
  CompilerError "AsmUI gibt es nur für Windows x64."
CompilerEndIf

DeclareModule AUI
  #Version = @VERSION@ ; muss zu AUI::Version() passen, sonst stammen .pbi und .obj aus verschiedenen Builds

  ; Ergebnis von AUI::LastError()
  @CONSTANTS@

  #Event = #PB_Event_FirstCustomValue + $4155 ; meldet WaitWindowEvent(), EventData() ist das Handle

  ; EventType() dazu
  @EVENTS@

  ; Flags für LabelCreate() und TableAddColumn(), Werte für ThemeSet(), ThemeSetColor() und ThemeGetColor()
  @FLAGS@

  Import #PB_Compiler_FilePath + "asmui.obj"
    @API@
  EndImport

  ; Beschriftung eines Controls oder Inhalt eines Textfelds, bei einem Fehler leer
  Declare.s ControlGetText(control.i)

  ; Text eines Eintrags von Liste oder ComboBox, bei einem Fehler leer
  Declare.s ListGetText(list.i, index.l)

  ; Text einer Zelle, bei einem Fehler leer
  Declare.s TableGetText(table.i, row.l, column.l)

  ; Zuletzt abgelegter Text, bei Dateien ihre vollen Pfade, getrennt durch Chr(10); leer, wenn noch nichts abgelegt wurde
  Declare.s DropText()
EndDeclareModule

Module AUI
  EnableExplicit

  ; Diese Funktionen stehen nur hier, in AsmUI_Svg.pbi und in AsmUI_Chart.pbi, die meisten arbeiten mit Zeigern
  Import #PB_Compiler_FilePath + "asmui.obj"
    @PRIVATE EventConnect ControlTextPointer ListTextPointer TableTextPointer DropTextPointer ErrorSet PictureCreate PictureAdd BoardCreate BoardAdd BoardName BoardFind BoardSize BoardText BoardTextWidth OutlineCreate OutlineFree OutlineFamily CustomKeep CustomPost@
  EndImport

  ; Läuft im UI-Thread, wenn ein Control etwas meldet. parent ist das Fenster oder der Container,
  ; in dem die View liegt; EventWindow() liefert die Nummer des Fensters oder -1.
  Procedure Post(parent, type.l, handle)
    Protected root = GetAncestor_(parent, #GA_ROOT), window = GetProp_(root, "PB_WindowID") - 1
    PostEvent(#Event, window, 0, #PB_EventType_FirstCustomValue + type, handle)
  EndProcedure

  Procedure.s ControlGetText(control.i)
    Protected *text = ControlTextPointer(control)
    If *text = 0 : ProcedureReturn "" : EndIf
    ProcedureReturn PeekS(*text)
  EndProcedure

  Procedure.s ListGetText(list.i, index.l)
    Protected *text = ListTextPointer(list, index)
    If *text = 0 : ProcedureReturn "" : EndIf
    ProcedureReturn PeekS(*text)
  EndProcedure

  Procedure.s TableGetText(table.i, row.l, column.l)
    Protected *text = TableTextPointer(table, row, column)
    If *text = 0 : ProcedureReturn "" : EndIf
    ProcedureReturn PeekS(*text)
  EndProcedure

  Procedure.s DropText()
    Protected *text = DropTextPointer()
    If *text = 0 : ProcedureReturn "" : EndIf
    ProcedureReturn PeekS(*text)
  EndProcedure

  EventConnect(@Post())
EndModule
