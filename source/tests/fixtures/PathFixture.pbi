; Vorlage für die Deklarationen des Prüfkörpers, siehe PathFixture.asm

DeclareModule Path
  @CONSTANTS@

  #Move = 0 : #Line = 1 : #Cubic = 2 : #Close = 3
  #NonZero = -1 : #EvenOdd = 1
  #Butt = 0 : #Round = 1 : #Square = 2 : #Miter = 0 : #Bevel = 2
  #Solid = 0 : #Linear = 1 : #Radial = 2

  Structure Canvas ; GFXCANVAS
    *bits
    stride.l
    left.l
    top.l
    right.l
    bottom.l
    reserved.l
  EndStructure

  Structure Paint ; PTHPAINT
    type.l
    color.l
    *colors
    matrix.f[6]
  EndStructure

  Structure Stroke ; PTHSTROKE
    half.f
    miter.f
    cap.l
    join.l
  EndStructure

  Structure Dash ; PTHDASH
    *lengths
    count.l
    offset.f
    path.f
    reserved.l
  EndStructure

  Structure PicturePaint ; PICPAINT
    type.l
    color.l
    *colors
    matrix.f[6]
  EndStructure

  Structure Shape ; PICSHAPE
    type.l
    rule.l
    matrix.f[6]
    clip.f[4]
    opacity.f
    behind.l
    edges.l
    reserved.l
    box.f[4]
    fill.PicturePaint
    stroke.PicturePaint
    line.Stroke
    commandCount.l
    pointCount.l
    *commands
    *points
    dash.Dash
  EndStructure

  Import #PB_Compiler_FilePath + "PathFixture.obj"
    @API@
  EndImport
EndDeclareModule

Module Path
EndModule
