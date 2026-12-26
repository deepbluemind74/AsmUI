; TextDemo.pb - zeigt das Textmodul zum Ansehen: Größen, Ausrichtung, Umbruch, Kürzung, Schriften.
; Vorher tools\Test.ps1 ausführen, das baut den Prüfkörper.
; Mit der Compiler-Konstante SAVE=1 entsteht stattdessen die Datei TextDemo.png.
EnableExplicit
XIncludeFile "../build/test/text0/TextFixture.pbi"

CompilerIf Not Defined(SAVE, #PB_Constant)
  #SAVE = 0
CompilerEndIf
#W = 900 : #H = 560

Global canvas.Text::Canvas

Procedure Show(family$, size.f, weight, italic, text$, x, y, w, h, flags, color = $FF1F2937)
  Protected *font = Text::FontCreate(family$, size, weight, italic)
  Protected *layout = Text::LayoutCreate(*font, text$, w, h, flags)
  Text::Draw(@canvas, *layout, x, y, color)
  Text::LayoutFree(*layout) : Text::FontFree(*font)
EndProcedure

Define image = CreateImage(#PB_Any, #W, #H, 32), pitch, i, x, y, name$
Define long$ = "Text bricht an Wortgrenzen um und bleibt in seinem Kasten. Größe, Straße, Übermut."
If image = 0 Or Text::Init() = 0 Or StartDrawing(ImageOutput(image)) = 0 : End 1 : EndIf
DrawingMode(#PB_2DDrawing_AllChannels)
Box(0, 0, #W, #H, RGBA(250, 251, 253, 255))
Box(0, 440, #W, 120, RGBA(32, 33, 36, 255))
DrawingMode(#PB_2DDrawing_AllChannels | #PB_2DDrawing_Outlined)
For i = 0 To 8 : Box(20 + i % 3 * 140, 210 + i / 3 * 70, 130, 60, RGBA(200, 206, 216, 255)) : Next
For i = 0 To 2 : Box(470, 210 + i * 70, 200, 60, RGBA(200, 206, 216, 255)) : Next
pitch = DrawingBufferPitch()
If DrawingBufferPixelFormat() & #PB_PixelFormat_ReversedY
  Text::CanvasInit(@canvas, DrawingBuffer() + (#H - 1) * pitch, -pitch, #W, #H)
Else
  Text::CanvasInit(@canvas, DrawingBuffer(), pitch, #W, #H)
EndIf

y = 15
For i = 0 To 5
  x = PeekL(?Sizes + i * 4)
  Show("Segoe UI", x, 400, 0, Str(x) + " px Übernehmen und schließen", 20, y, 0, 0, 0) : y + x * 1.45
Next
Show("Segoe UI", 15, 700, 0, "Fett: Einstellungen", 470, 15, 0, 0, 0)
Show("Segoe UI", 15, 400, 1, "Kursiv: Einstellungen", 470, 40, 0, 0, 0)
Show("Consolas", 15, 400, 0, "Consolas: a[i] = 0x1F;", 470, 65, 0, 0, 0)
Show("Times New Roman", 18, 400, 0, "Times New Roman: Straße", 470, 90, 0, 0, 0)
Show("Segoe UI", 15, 400, 0, "漢字かな Привет Ελληνικά שלום مرحبا 😀", 470, 120, 0, 0, 0)
Show("Segoe UI", 15, 400, 0, "Farbig und halbtransparent", 470, 150, 0, 0, 0, $FF2F6FE0)
Show("Segoe UI", 15, 400, 0, "Farbig und halbtransparent", 680, 150, 0, 0, 0, $802F6FE0)
For i = 0 To 8
  x = PeekL(?Horizontal + (i % 3) * 4) | PeekL(?Vertical + (i / 3) * 4)
  Show("Segoe UI", 14, 400, 0, StringField("links,Mitte,rechts", i % 3 + 1, ",") + " " + StringField("oben,mittig,unten", i / 3 + 1, ","), 20 + i % 3 * 140, 210 + i / 3 * 70, 130, 60, x)
Next
Show("Segoe UI", 14, 400, 0, long$, 470, 210, 200, 60, Text::#Wrap)
Show("Segoe UI", 14, 400, 0, long$, 470, 280, 200, 60, Text::#Ellipsis | Text::#Middle)
Text::ClipIntersect(@canvas, 470, 350, 200, 60)
Show("Segoe UI", 34, 600, 0, "Am Kasten beschnitten", 460, 335, 0, 0, 0)
Text::CanvasInit(@canvas, canvas\bits, canvas\stride, #W, #H)
Show("Segoe UI", 12, 400, 0, "12 px Heller Text auf dunklem Grund", 20, 450, 0, 0, 0, $FFFFFFFF)
Show("Segoe UI", 15, 400, 0, "15 px Heller Text auf dunklem Grund", 20, 475, 0, 0, 0, $FFFFFFFF)
Show("Segoe UI", 24, 400, 0, "24 px Heller Text auf dunklem Grund", 20, 505, 0, 0, 0, $FFFFFFFF)
Show("Segoe UI", 15, 400, 0, "Blau auf dunklem Grund", 470, 475, 0, 0, 0, $FF8AB4F8)
StopDrawing()
If Text::Shutdown() : End 1 : EndIf

CompilerIf #SAVE
  UsePNGImageEncoder()
  End Bool(SaveImage(image, "TextDemo.png", #PB_ImagePlugin_PNG) = 0)
CompilerElse
  OpenWindow(0, 0, 0, #W, #H, "AsmUI Text", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
  ImageGadget(0, 0, 0, 0, 0, ImageID(image))
  Repeat : Until WaitWindowEvent() = #PB_Event_CloseWindow
CompilerEndIf

DataSection
  Sizes: : Data.l 11, 13, 15, 18, 24, 28
  Horizontal: : Data.l Text::#Left, Text::#Center, Text::#Right
  Vertical: : Data.l Text::#Top, Text::#Middle, Text::#Bottom
EndDataSection
