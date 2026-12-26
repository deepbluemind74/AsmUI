; Vorlage für die Deklarationen des Prüfkörpers, siehe TextFixture.asm

DeclareModule Text
  @CONSTANTS@

  #Left = 0 : #Right = 1 : #Center = 2
  #Top = 0 : #Bottom = 4 : #Middle = 8
  #Wrap = 16 : #Ellipsis = 32

  Structure Canvas ; GFXCANVAS
    *bits
    stride.l
    left.l
    top.l
    right.l
    bottom.l
    reserved.l
  EndStructure

  Structure TextSize ; TXTSIZE
    width.l
    height.l
    lines.l
  EndStructure

  Structure Layout ; TXTLAYOUT
    *layout.IUnknown
    *runs
    rendered.l
  EndStructure

  Structure Font ; TXTFONT
    *format.IUnknown
    *ellipsis.IUnknown
  EndStructure

  Import #PB_Compiler_FilePath + "TextFixture.obj"
    @API@
  EndImport
EndDeclareModule

Module Text
EndModule
