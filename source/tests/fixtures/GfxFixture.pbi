; Vorlage für die Deklarationen des Prüfkörpers, siehe GfxFixture.asm

DeclareModule Gfx
  #Solid = 0 : #Vertical = 1 : #Horizontal = 2
  #Fill = -1

  Structure Canvas ; GFXCANVAS
    *bits
    stride.l
    left.l
    top.l
    right.l
    bottom.l
    reserved.l
  EndStructure

  Structure Paint ; GFXPAINT
    type.l
    color1.l
    color2.l
  EndStructure

  Structure Edge ; GFXEDGE
    start.l
    count.l
    mask.a[192]
  EndStructure

  Import #PB_Compiler_FilePath + "GfxFixture.obj"
    @API@
  EndImport
EndDeclareModule

Module Gfx
EndModule
