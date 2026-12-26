; GfxDemo.pb - zeigt, was der Rasterizer zeichnet, zum Ansehen. Links in Originalgröße, rechts ein
; Ausschnitt achtfach vergrößert. Vorher tools\Test.ps1 ausführen, das baut den Prüfkörper.
; Mit der Compiler-Konstante SAVE=1 entsteht stattdessen die Datei GfxDemo.png.
EnableExplicit
XIncludeFile "../build/test/gfx0/GfxFixture.pbi"

CompilerIf Not Defined(SAVE, #PB_Constant)
  #SAVE = 0
CompilerEndIf
#W = 560 : #H = 420 : #Zoom = 8 : #ZoomW = 52

Global canvas.Gfx::Canvas

Procedure Shape(type, color1, color2, x, y, w, h, radius, thickness = Gfx::#Fill)
  Protected paint.Gfx::Paint
  paint\type = type : paint\color1 = color1 : paint\color2 = color2
  Gfx::Shape(@canvas, x, y, w, h, radius, thickness, @paint)
EndProcedure

Procedure DrawScene()
  Protected i
  Shape(Gfx::#Vertical, $FFF6F8FB, $FFE3E8F0, 0, 0, #W, #H, 0)
  For i = 6 To 1 Step -1 ; weicher Schatten aus halbtransparenten Lagen
    Shape(Gfx::#Solid, $08000000, 0, 20 - i, 24 - i, 250 + 2 * i, 170 + 2 * i, 12 + i)
  Next
  Shape(Gfx::#Solid, $FFFFFFFF, 0, 20, 20, 250, 170, 12)
  Shape(Gfx::#Solid, $FFD0D7E2, 0, 20, 20, 250, 170, 12, 1)
  ; Buttons
  Shape(Gfx::#Vertical, $FF4C8DF6, $FF2F6FE0, 40, 40, 100, 32, 6)
  Shape(Gfx::#Solid, $FF2458B8, 0, 40, 40, 100, 32, 6, 1)
  Shape(Gfx::#Solid, $FFFFFFFF, 0, 150, 40, 100, 32, 6)
  Shape(Gfx::#Solid, $FFB4BECC, 0, 150, 40, 100, 32, 6, 1)
  ; Schalter, Auswahlpunkt, Kästchen
  Shape(Gfx::#Solid, $FF34A853, 0, 40, 90, 44, 24, 12) : Shape(Gfx::#Solid, $FFFFFFFF, 0, 62, 92, 20, 20, 10)
  Shape(Gfx::#Solid, $FFB4BECC, 0, 100, 90, 44, 24, 12) : Shape(Gfx::#Solid, $FFFFFFFF, 0, 102, 92, 20, 20, 10)
  Shape(Gfx::#Solid, $FF2F6FE0, 0, 160, 92, 20, 20, 10, 2) : Shape(Gfx::#Solid, $FF2F6FE0, 0, 165, 97, 10, 10, 5)
  Shape(Gfx::#Solid, $FF2F6FE0, 0, 196, 92, 20, 20, 4, 2)
  ; Fortschritt: waagerechter Verlauf, mit dem Clip abgeschnitten
  Shape(Gfx::#Solid, $FFE3E8F0, 0, 40, 135, 210, 10, 5)
  Protected saved.Gfx::Canvas : CopyStructure(@canvas, @saved, Gfx::Canvas)
  Gfx::ClipIntersect(@canvas, 40, 135, 140, 10)
  Shape(Gfx::#Horizontal, $FF34A853, $FF2F6FE0, 40, 135, 210, 10, 5)
  CopyStructure(@saved, @canvas, Gfx::Canvas)
  ; Rahmenbreiten, Radien, Überblendung
  For i = 0 To 5 : Shape(Gfx::#Solid, $FF303A4A, 0, 300 + i * 42, 30, 34, 34, i * 4, i + 1) : Next
  For i = 0 To 5 : Shape(Gfx::#Solid, $FF303A4A, 0, 300 + i * 42, 80, 34, 34, i * 4) : Next
  Shape(Gfx::#Solid, $80E04040, 0, 310, 130, 90, 90, 45)
  Shape(Gfx::#Solid, $8040A040, 0, 360, 130, 90, 90, 45)
  Shape(Gfx::#Solid, $804060E0, 0, 410, 130, 90, 90, 45)
  Shape(Gfx::#Horizontal, $FFE04040, $00E04040, 20, 220, 250, 40, 8)
  Shape(Gfx::#Vertical, $FF303A4A, $FF8FA0B8, 20, 280, 250, 120, 24, 12)
  Shape(Gfx::#Horizontal, $FFFFC107, $FFE91E63, 300, 250, 230, 150, 60, 20)
EndProcedure

Define image = CreateImage(#PB_Any, #W + #ZoomW * #Zoom, #H, 32), pitch, x, y
If image = 0 Or StartDrawing(ImageOutput(image)) = 0 : End 1 : EndIf
pitch = DrawingBufferPitch()
If DrawingBufferPixelFormat() & #PB_PixelFormat_ReversedY
  Gfx::CanvasInit(@canvas, DrawingBuffer() + (#H - 1) * pitch, -pitch, #W, #H)
Else
  Gfx::CanvasInit(@canvas, DrawingBuffer(), pitch, #W, #H)
EndIf
DrawScene()
DrawingMode(#PB_2DDrawing_AllChannels)
For y = 0 To #H / #Zoom
  For x = 0 To #ZoomW - 1
    Box(#W + x * #Zoom, y * #Zoom, #Zoom, #Zoom, Point(36 + x, 36 + y))
  Next
Next
StopDrawing()

CompilerIf #SAVE
  UsePNGImageEncoder()
  End Bool(SaveImage(image, "GfxDemo.png", #PB_ImagePlugin_PNG) = 0)
CompilerElse
  OpenWindow(0, 0, 0, ImageWidth(image), ImageHeight(image), "AsmUI Rasterizer", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
  ImageGadget(0, 0, 0, 0, 0, ImageID(image))
  Repeat : Until WaitWindowEvent() = #PB_Event_CloseWindow
CompilerEndIf
