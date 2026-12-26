; asmui_svg.pb - asmui_svg.dll: AsmUI_Svg.pbi für andere Sprachen
;
; Vorlage: tools\Build.ps1 legt sie neben AsmUI_Svg.pbi und eine AsmUI.pbi, deren Funktionen aus asmui.dll kommen, und
; setzt für jede Funktion aus dem Modul AUISvg eine Prozedur ein. Hier steht nur, was andere Sprachen zusätzlich brauchen:
;   - Texte kommen und gehen als Zeiger
;   - PureBasic verträgt Texte nur in einem Thread. Ob es der richtige ist, steht deshalb fest, bevor ein Text entsteht
;   - beide DLLs müssen aus derselben Version stammen, sie tauschen Strukturen aus, die sich ändern dürfen

EnableExplicit
XIncludeFile "AsmUI_Svg.pbi"

Import #PB_Compiler_FilePath + "asmui.obj"
  @PRIVATE ErrorSet@
EndImport

Global Thread, Kept$, Nothing.q ; Nothing ist auch ein leerer Text

; Darf es losgehen? Sonst steht der Grund in LastError()
Procedure Ready()
  If AUI::Version() <> AUI::#Version : ErrorSet(AUI::#ErrorCode_WrongVersion) : ProcedureReturn #False : EndIf
  If ErrorSet(AUI::#ErrorCode_None) = 0 : ProcedureReturn #False : EndIf
  Thread = GetCurrentThreadId_()
  ProcedureReturn #True
EndProcedure

; Dieselbe Frage für Report(): Es lässt den Fehlercode stehen, denn oft folgt es auf einen Fehler
Procedure Here()
  ProcedureReturn Bool(Thread = GetCurrentThreadId_())
EndProcedure

Procedure.s Text(*text)
  If *text : ProcedureReturn PeekS(*text) : EndIf
EndProcedure

Procedure Keep(text$)
  Kept$ = text$
  If Kept$ = "" : ProcedureReturn @Nothing : EndIf
  ProcedureReturn @Kept$
EndProcedure

@EXPORTS@
