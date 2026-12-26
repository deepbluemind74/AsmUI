; PhotoTests.pb - prüft Fotos: PictureLoad, PictureFromImage und das Vergrößern und Verkleinern
;
; Skaliert wird mit SSE2, das Modell RefScale rechnet dasselbe einfach und Pixel für Pixel. Beide müssen bitgleich sein. Die
; Dateien in tests\pictures hat ein fremdes Programm geschrieben, was darin zu sehen ist, steht in Drawn().

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 700
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261226
CompilerEndIf
#One = 16384 ; Summe der Gewichte, SCL_ONE
#CW = 80 : #CH = 70 : #Pad = 3 ; Zeichenfläche mit Schutzrand

Structure Canvas ; GFXCANVAS
  *bits
  stride.l
  left.l
  top.l
  right.l
  bottom.l
  reserved.l
EndStructure

Structure Axis
  first.i
  count.i
  Array weight.i(0)
EndStructure

UseJPEGImageEncoder() : UsePNGImageEncoder()
Global Folder$ = #PB_Compiler_FilePath + "pictures/", Temp$ = GetTemporaryDirectory() + "AsmUI-Foto-" + Str(GetCurrentProcessId_()) + ".tmp", ThreadResult
Global Dim Source.l(0), SourceW, SourceH ; vormultipliziert, wie sie im Foto stehen müssen
Global *Target = AllocateMemory((#CW + 2 * #Pad) * (#CH + 2 * #Pad) * 4), Dim Before.l((#CW + 2 * #Pad) * (#CH + 2 * #Pad))

; --- Modell ---

Procedure.l Premultiply(color.l) ; je Kanal rund(Farbe * Alpha / 255)
  Protected a = color >> 24 & 255, shift, result = a << 24
  For shift = 0 To 16 Step 8 : result | ((((color >> shift & 255) * a * 2 + 255) / 510) << shift) : Next
  ProcedureReturn result
EndProcedure

Procedure.l Over(target.l, color.l, alpha) ; wie gfx_SpanLayer
  Protected shift, result, a = ((color >> 24 & 255) * alpha * 2 + 255) / 510, s
  For shift = 0 To 24 Step 8 : s = ((color >> shift & 255) * alpha * 2 + 255) / 510 : result | ((s + ((target >> shift & 255) * (255 - a) * 2 + 255) / 510) << shift) : Next
  ProcedureReturn result
EndProcedure

; Was Pixel i von m im Ziel von n Pixeln des Fotos braucht
Procedure RefAxis(n, m, i, *axis.Axis)
  Protected k, a, b, t
  If m <= n ; der Anteil an der bedeckten Fläche
    *axis\first = i * n / m : *axis\count = ((i + 1) * n - 1) / m - *axis\first + 1 : ReDim *axis\weight(*axis\count)
    For k = 0 To *axis\count - 1
      a = (*axis\first + k) * m - i * n : b = a + m : If a < 0 : a = 0 : EndIf : If b > n : b = n : EndIf
      *axis\weight(k) = b * #One / n - a * #One / n
    Next
  Else ; zwischen den beiden nächsten Mitten
    t = (2 * i + 1) * n - m : ReDim *axis\weight(1) : *axis\count = 1 : *axis\weight(0) = #One : *axis\first = 0
    If t > 0
      *axis\first = t / (2 * m) : k = (t % (2 * m)) * #One / (2 * m)
      If *axis\first >= n - 1 : *axis\first = n - 1 : ElseIf k : *axis\count = 2 : *axis\weight(0) = #One - k : *axis\weight(1) = k : EndIf
    EndIf
  EndIf
EndProcedure

Procedure.l RefScale(*column.Axis, *row.Axis)
  Protected shift, i, k, sum, total, result
  For shift = 0 To 24 Step 8
    total = 0
    For k = 0 To *row\count - 1
      sum = 0
      For i = 0 To *column\count - 1 : sum + (Source((*row\first + k) * SourceW + *column\first + i) >> shift & 255) * *column\weight(i) : Next
      total + ((sum + 64) >> 7) * *row\weight(k)
    Next
    result | (((total + 1 << 20) >> 21) << shift)
  Next
  ProcedureReturn result
EndProcedure

; So groß wie möglich, mittig, auf ganzen Pixeln
Procedure RefFit(*x.Integer, *y.Integer, *w.Integer, *h.Integer)
  Protected w = *w\i, h = *h\i
  If w * SourceH <= h * SourceW : h = (SourceH * w + SourceW / 2) / SourceW : Else : w = (SourceW * h + SourceH / 2) / SourceH : EndIf
  If w < 1 : w = 1 : EndIf : If h < 1 : h = 1 : EndIf
  *x\i + (*w\i - w) / 2 : *y\i + (*h\i - h) / 2 : *w\i = w : *h\i = h
EndProcedure

; --- Hilfen ---

Procedure FromPixels(*pixels, w, h, depth = 32) ; Farben ohne Vormultiplikation, erste Zeile oben
  Protected bitmap = CreateBitmap_(w, h, 1, depth, *pixels), result = AUI::PictureFromImage(bitmap)
  DeleteObject_(bitmap) : ProcedureReturn result
EndProcedure

Procedure RandomPhoto(w, h, kind)
  Protected i, Dim pixels.l(w * h), c
  SourceW = w : SourceH = h : ReDim Source(w * h) : c = Random($FFFFFF) | $FF000000
  For i = 0 To w * h - 1
    Select kind
      Case 0 : c = Random($FFFFFF) | Random(255) << 24
      Case 1 : c = Random($FFFFFF) | $FF000000
      Case 2 : If Random(1) : c = -1 : Else : c = $FF000000 : EndIf
      Case 3 : If Random(2) = 0 : c = Random($FFFFFF) | Val(StringField("0,1,128,254,255", Random(5, 1), ",")) << 24 : EndIf
    EndSelect
    pixels(i) = c : Source(i) = Premultiply(c)
  Next
  If kind = 0 Or kind = 3 : pixels(0) = $80123456 : Source(0) = Premultiply(pixels(0)) : EndIf ; nicht überall Alpha 0
  ProcedureReturn FromPixels(@pixels(), w, h)
EndProcedure

; Zeichnet mit Clip in die Fläche und vergleicht jedes Pixel samt Rand mit dem Modell
Procedure CompareDraw(picture, *slot, x, y, w, h, alpha)
  Protected canvas.Canvas, i, k, n, expected.l, stride = #CW + 2 * #Pad, fx = x, fy = y, fw = w, fh = h, ok = #True
  Protected Dim columns.Axis(#CW), row.Axis
  For i = 0 To stride * (#CH + 2 * #Pad) - 1 : Before(i) = (Random($FFFFFF) & $7F7F7F) | $80000000 : PokeL(*Target + i * 4, Before(i)) : Next
  canvas\bits = *Target + (#Pad * stride + #Pad) * 4 : canvas\stride = stride * 4 : canvas\right = #CW : canvas\bottom = #CH
  If Random(2) = 0 : canvas\left = Random(#CW) : canvas\top = Random(#CH) : canvas\right = canvas\left + Random(#CW - canvas\left) : canvas\bottom = canvas\top + Random(#CH - canvas\top) : EndIf
  AUI::TestPictureDraw(*slot, picture, @canvas, x, y, w, h, 0, alpha) : RefFit(@fx, @fy, @fw, @fh)
  For i = 0 To #CW - 1 : If i >= fx And i < fx + fw : RefAxis(SourceW, fw, i - fx, @columns(i)) : EndIf : Next
  For k = -#Pad To #CH + #Pad - 1
    If k >= fy And k < fy + fh And k >= canvas\top And k < canvas\bottom : RefAxis(SourceH, fh, k - fy, @row) : EndIf
    For i = -#Pad To #CW + #Pad - 1
      n = (k + #Pad) * stride + i + #Pad : expected = Before(n)
      If i >= canvas\left And i < canvas\right And k >= canvas\top And k < canvas\bottom And i >= fx And i < fx + fw And k >= fy And k < fy + fh : expected = Over(expected, RefScale(@columns(i), @row), alpha) : EndIf
      If PeekL(*Target + n * 4) <> expected : ok = #False : EndIf
    Next
  Next
  ProcedureReturn ok
EndProcedure

Procedure Pixels(picture, Array result.l(1)) ; die Pixel eines Fotos, wie sie in ihm stehen. Ausgabe: Breite
  Protected w = AUI::PictureWidth(picture), h = AUI::PictureHeight(picture), canvas.Canvas, slot
  ReDim result(w * h) : FillMemory(@result(), w * h * 4) : canvas\bits = @result() : canvas\stride = w * 4 : canvas\right = w : canvas\bottom = h
  If w * h : AUI::TestPictureDraw(@slot, picture, @canvas, 0, 0, w, h, 0, 255) : AUI::TestSlotFree(@slot) : EndIf
  ProcedureReturn w
EndProcedure

; Farbe eines Pixels der Testdateien, siehe Kopf der Datei
Procedure.l Drawn(kind$, x, y)
  Protected n = (x + y) & 7, v
  Select kind$
    Case "rgb" : ProcedureReturn (x * 10) << 16 | (y * 15) << 8 | (255 - x * 10) | $FF000000
    Case "alpha" : ProcedureReturn Premultiply((x * 10) << 16 | (y * 15) << 8 | (255 - x * 10) | Val(StringField("255,128,64,1,0", x % 5 + 1, ",")) << 24)
    Case "gray" : v = x * 10 : ProcedureReturn (v * $10101) | $FF000000
    Case "bw" : v = 255 * (n & 1) : ProcedureReturn (v * $10101) | $FF000000
    Case "palette" : ProcedureReturn (n * 36) << 16 | (255 - n * 36) << 8 | (n * 20) | $FF000000
    Case "transparent" : If n : ProcedureReturn Drawn("palette", x, y) : EndIf : ProcedureReturn 0
    Case "corners" ; je Viertel eine Farbe
      Select Bool(x >= 24) + 2 * Bool(y >= 16) : Case 0 : ProcedureReturn $FFFF0000 : Case 1 : ProcedureReturn $FF00A000 : Case 2 : ProcedureReturn $FF0000FF : Case 3 : ProcedureReturn $FFFFDC00 : EndSelect
  EndSelect
EndProcedure

Procedure CheckFile(file$, kind$, w = 24, h = 16, limit = 0)
  Protected picture = AUI::PictureLoad(Folder$ + file$), error = AUI::LastError(), x, y, shift, worst, d, a.l, b.l, Dim result.l(0)
  Check(Bool(picture And error = 0 And AUI::PictureWidth(picture) = w And AUI::PictureHeight(picture) = h), file$ + ": Größe", " Fehlercode " + Str(error) + ", " + StrF(AUI::PictureWidth(picture)) + "x" + StrF(AUI::PictureHeight(picture)))
  If picture = 0 Or AUI::PictureWidth(picture) <> w Or AUI::PictureHeight(picture) <> h : ProcedureReturn : EndIf
  Pixels(picture, result())
  For y = 0 To h - 1 : For x = 0 To w - 1
    a = result(y * w + x) : b = Drawn(kind$, x, y)
    For shift = 0 To 24 Step 8 : d = (a >> shift & 255) - (b >> shift & 255) : If d < 0 : d = -d : EndIf : If d > worst : worst = d : EndIf : If (a >> shift & 255) > (a >> 24 & 255) : worst = 999 : EndIf : Next
  Next : Next
  Check(Bool(worst <= limit), file$ + ": Farben", ", Abweichung " + Str(worst)) : AUI::ObjectFree(picture)
EndProcedure

Procedure ReadAll(file$, *size.Integer)
  Protected file = ReadFile(#PB_Any, file$, #PB_File_SharedRead), *data ; derselbe Test läuft im anderen Backend zugleich
  If file = 0 : PrintN("FAIL  " + file$ + " lässt sich nicht lesen") : End 1 : EndIf
  *size\i = Lof(file) : *data = AllocateMemory(*size\i + 1) : ReadData(file, *data, *size\i) : CloseFile(file) : ProcedureReturn *data
EndProcedure

Procedure WriteAll(*data, size)
  Protected file = CreateFile(#PB_Any, Temp$)
  If size : WriteData(file, *data, size) : EndIf : CloseFile(file)
EndProcedure

; Öffnet eine Datei aus dem Speicher. Direkt dahinter liegt eine gesperrte Seite: Wer zu weit liest, stürzt ab
Procedure OpenBytes(*data, size)
  Static *pages, old.l
  If *pages = 0 : *pages = VirtualAlloc_(0, 65536 + 4096, #MEM_COMMIT | #MEM_RESERVE, #PAGE_READWRITE) : VirtualProtect_(*pages + 65536, 4096, #PAGE_NOACCESS, @old) : EndIf
  CopyMemory(*data, *pages + 65536 - size, size) : ProcedureReturn AUI::TestPictureOpen(*pages + 65536 - size, size)
EndProcedure

Global *Out, Reversed ; 1 = höchstes Byte zuerst
Procedure Put(value, bytes) ; in der Byte-Reihenfolge des TIFF
  Protected i
  For i = 0 To bytes - 1 : PokeA(*Out + i, value >> (8 * i) & 255) : If Reversed : PokeA(*Out + i, value >> (8 * (bytes - 1 - i)) & 255) : EndIf : Next : *Out + bytes
EndProcedure
Procedure Entry(tag, type, count, value) ; steht der Wert gleich hier, liegt er links
  Put(tag, 2) : Put(type, 2) : Put(count, 4) : If type = 3 And count = 1 : Put(value, 2) : Put(0, 2) : Else : Put(value, 4) : EndIf
EndProcedure

; Baut ein TIFF mit dem Bild "rgb" in Streifen. type = 3 für SHORT, 4 für LONG, front = Verzeichnis vor den Bilddaten
Procedure MakeTiff(*data, big, type, strips, front)
  Protected i, x, y, rows = 16 / strips, bytes = 24 * 3 * rows, list = type * 2 - 4, head, pixels, lists, c.l
  If front : head = 8 : lists = 8 + 2 + 9 * 12 + 4 : pixels = lists + 6 + 2 * strips * list : Else : pixels = 8 : lists = 8 + 1152 : head = lists + 6 + 2 * strips * list : EndIf
  Reversed = big : *Out = *data : If big : PokeW(*Out, $4D4D) : Else : PokeW(*Out, $4949) : EndIf : *Out + 2 : Put(42, 2) : Put(head, 4)
  *Out = *data + head : Put(9, 2) : Entry(256, 3, 1, 24) : Entry(257, 3, 1, 16) : Entry(258, 3, 3, lists) : Entry(259, 3, 1, 1) : Entry(262, 3, 1, 2)
  For i = 0 To 1
    If strips = 1 : x = pixels : If i : x = bytes : EndIf
    ElseIf strips * list <= 4 : If i : x = bytes << 16 | bytes : Else : x = pixels << 16 | (pixels + bytes) : If big = 0 : x = (pixels + bytes) << 16 | pixels : EndIf : EndIf ; zwei SHORT gleich im Eintrag
    Else : x = lists + 6 + i * strips * list : EndIf
    If i = 0 : Entry(273, type, strips, x) : Entry(277, 3, 1, 3) : Entry(278, 3, 1, rows) : Else : Entry(279, type, strips, x) : EndIf
  Next
  Put(0, 4) : *Out = *data + lists : For i = 0 To 2 : Put(8, 2) : Next : For i = 0 To strips - 1 : Put(pixels + i * bytes, list) : Next : For i = 0 To strips - 1 : Put(bytes, list) : Next
  *Out = *data + pixels : For y = 0 To 15 : For x = 0 To 23 : c = Drawn("rgb", x, y) : PokeA(*Out, c >> 16) : PokeA(*Out + 1, c >> 8) : PokeA(*Out + 2, c) : *Out + 3 : Next : Next
  If front : ProcedureReturn pixels + 1152 : EndIf : ProcedureReturn head + 2 + 9 * 12 + 4
EndProcedure

Procedure CheckLoadFails(file$, error, name$)
  CheckQuad(AUI::PictureLoad(file$), 0, name$) : CheckError(error, name$)
EndProcedure

Procedure CheckImageFails(image, error, name$)
  CheckQuad(AUI::PictureFromImage(image), 0, name$) : CheckError(error, name$)
EndProcedure

Procedure ForeignThread(image)
  ThreadResult = Bool(AUI::PictureLoad(Folder$ + "rgb.png")) + Bool(AUI::LastError() <> AUI::#ErrorCode_WrongThread) + Bool(AUI::PictureFromImage(image)) + Bool(AUI::LastError() <> AUI::#ErrorCode_WrongThread)
EndProcedure

Global Photo, Extra, PaintAlpha
Procedure.l Draw(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  If Event <> AUI::#Custom_Paint : ProcedureReturn 0 : EndIf
  If Extra : AUI::PaintBox(0, 0, 4, 4, RGB(1, 2, 3), 0, 0) : EndIf
  AUI::PaintPicture(10, 10, 24, 16, Photo, RGB(255, 0, 0), PaintAlpha) : AUI::PaintPicture(40, 10, 48, 32, Photo, Extra, 255)
EndProcedure

; --- Ablauf ---

RandomSeed(#SEED)
Define i, k, n, w, h, x, y, ok, slot, picture, before, error, image, control, list, button, detail$, *data, size, *copy, name$, color, allocations, Dim result.l(0), Dim other.l(0), Dim raw.l(64), bits

CheckLoadFails(Folder$ + "rgb.png", AUI::#ErrorCode_NotInitialized, "PictureLoad ohne Init") : CheckImageFails(1, AUI::#ErrorCode_NotInitialized, "PictureFromImage ohne Init")
AUI::Init()

; --- Skalieren gegen das Modell ---

ok = #True
For i = 1 To #ROUNDS
  Select Random(5)
    Case 0 : w = 1 : h = Random(60, 1) : Case 1 : w = Random(400, 100) : h = Random(20, 1) : Case 2 : w = Random(6, 1) : h = Random(6, 1) : Default : w = Random(90, 1) : h = Random(90, 1)
  EndSelect
  picture = RandomPhoto(w, h, Random(3)) : slot = 0
  For k = 1 To 2
    Select Random(6)
      Case 0 : x = w : y = h ; unverändert
      Case 1 : x = w + 1 : y = h + Random(1)
      Case 2 : x = Random(5000, 4000) : y = Random(5000, 4200) ; zu groß zum Aufheben, es zeichnet direkt
      Default : x = Random(120, 1) : y = Random(110, 1)
    EndSelect
    n = 255 : If x * y < 1 << 24 And Random(1) : n = Random(255) : EndIf
    If CompareDraw(picture, @slot, Random(#CW) - x / 2, Random(#CH) - y / 2, x, y, n) = 0 And ok : ok = #False : detail$ = ": " + Str(w) + "x" + Str(h) + " auf " + Str(x) + "x" + Str(y) + ", Deckkraft " + Str(n) + ", Runde " + Str(i) : EndIf
  Next
  AUI::TestSlotFree(@slot) : AUI::ObjectFree(picture)
Next
Check(ok, Str(2 * #ROUNDS) + " Größen bitgleich mit dem Modell, Schutzrand unberührt", detail$)

ok = #True ; sehr lange Zeilen, einfarbig: Es bleibt dieselbe Farbe
For i = 0 To 1
  n = 3000000 : *data = AllocateMemory(n * 4) : For k = 0 To n - 1 : PokeL(*data + k * 4, $FF6789AB) : Next : If i : x = 1 : y = n : Else : x = n : y = 1 : EndIf : picture = FromPixels(*data, x, y) : FreeMemory(*data) : SourceW = x : SourceH = y
  For k = 0 To 3 : slot = 0 : FillMemory(*Target, 80 * 70 * 4) : Define canvas.Canvas : canvas\bits = *Target : canvas\stride = 80 * 4 : canvas\right = 80 : canvas\bottom = 70 : AUI::TestPictureDraw(@slot, picture, @canvas, 0, 0, 1 + k * 26, 1 + k * 23, 0, 255) : x = 0 : y = 0 : w = 1 + k * 26 : h = 1 + k * 23 : RefFit(@x, @y, @w, @h) : If PeekL(*Target + (y * 80 + x) * 4) & $FFFFFFFF <> $FF6789AB : ok = #False : EndIf : AUI::TestSlotFree(@slot) : Next : AUI::ObjectFree(picture)
Next
Check(ok, "3 Millionen Pixel in einer Zeile oder Spalte")
AUI::ObjectFree(AUI::PictureLoad(Folder$ + "rgb.png")) : before = AUI::TestCounter(0) ; die Fabrik von WIC bleibt bis Shutdown

; --- PictureFromImage ---

image = CreateImage(#PB_Any, 20, 10, 24, RGB(10, 20, 30)) : StartDrawing(ImageOutput(image)) : Plot(3, 1, RGB(200, 100, 50)) : StopDrawing() : picture = AUI::PictureFromImage(ImageID(image)) : FreeImage(image) : CheckError(0, "PictureFromImage")
Check(Bool(Pixels(picture, result()) = 20 And AUI::PictureHeight(picture) = 10 And result(23) & $FFFFFFFF = $FFC86432 And result(0) & $FFFFFFFF = $FF0A141E), "Bild mit 24 Bit ist deckend, die erste Zeile oben", " " + Hex(result(23), #PB_Long)) : AUI::ObjectFree(picture)
image = CreateImage(#PB_Any, 20, 10, 32, #PB_Image_Transparent) : StartDrawing(ImageOutput(image)) : DrawingMode(#PB_2DDrawing_AllChannels) : Plot(3, 1, RGBA(200, 100, 50, 128)) : Plot(4, 1, RGBA(200, 100, 50, 255)) : StopDrawing() : picture = AUI::PictureFromImage(ImageID(image)) : Pixels(picture, result())
Check(Bool(result(23) = Premultiply($80C86432) And result(24) & $FFFFFFFF = $FFC86432 And result(0) = 0), "Bild mit 32 Bit und Alpha", " " + Hex(result(23), #PB_Long)) : AUI::ObjectFree(picture)
FreeImage(image)
For i = 0 To 63 : raw(i) = $00112233 + i : Next : picture = FromPixels(@raw(), 8, 8) : Pixels(picture, result()) : Check(Bool(result(9) & $FFFFFFFF = $FF112233 + 9), "überall Alpha 0 zählt als deckend", " " + Hex(result(9), #PB_Long)) : AUI::ObjectFree(picture)
raw(0) = $0000AA55 : picture = FromPixels(@raw(), 16, 1, 1) : Pixels(picture, result()) : ok = Bool(picture) : For i = 0 To 15 : color = $FF000000 : If Val("%0101010110101010") >> (15 - i) & 1 : color = $FFFFFFFF : EndIf : If result(i) & $FFFFFFFF <> color : ok = #False : EndIf : Next : Check(ok, "Bild mit einem Bit je Pixel") : AUI::ObjectFree(picture)
CheckImageFails(0, AUI::#ErrorCode_InvalidPicture, "Bild 0") : CheckImageFails(4711, AUI::#ErrorCode_InvalidPicture, "Bild 4711") : CheckImageFails(-1, AUI::#ErrorCode_InvalidPicture, "Bild -1") : CheckImageFails(LoadIcon_(0, 32512), AUI::#ErrorCode_InvalidPicture, "ein Icon") : CheckImageFails(GetStockObject_(#BLACK_BRUSH), AUI::#ErrorCode_InvalidPicture, "ein Pinsel")
bits = CreateBitmap_(8001, 8000, 1, 1, 0) : CheckImageFails(bits, AUI::#ErrorCode_PictureTooBig, "mehr als 64 Millionen Pixel") : DeleteObject_(bits)
bits = CreateBitmap_(8000, 8000, 1, 1, 0) : picture = AUI::PictureFromImage(bits) : Check(Bool(picture And AUI::PictureWidth(picture) = 8000 And AUI::PictureHeight(picture) = 8000), "genau 64 Millionen Pixel gehen noch") : AUI::ObjectFree(picture) : DeleteObject_(bits)
image = CreateImage(#PB_Any, 50, 50, 32) : n = GetGuiResources_(GetCurrentProcess_(), #GR_GDIOBJECTS) : For i = 1 To 200 : AUI::ObjectFree(AUI::PictureFromImage(ImageID(image))) : Next : Check(Bool(GetGuiResources_(GetCurrentProcess_(), #GR_GDIOBJECTS) <= n + 2), "200 Bilder lassen kein GDI-Objekt zurück")

; --- Dateien ---

CheckFile("rgb.png", "rgb") : CheckFile("rgb.bmp", "rgb") : CheckFile("rgb.tif", "rgb") : CheckFile("alpha.png", "alpha", 24, 16, 1) : CheckFile("gray.png", "gray") : CheckFile("gray16.png", "gray") : CheckFile("bw.png", "bw") : CheckFile("palette.png", "palette") : CheckFile("transparent.png", "transparent")
CheckFile("palette.gif", "palette") : CheckFile("transparent.gif", "transparent") : CheckFile("film.gif", "palette") : CheckFile("gray.jpg", "gray", 24, 16, 3) : CheckFile("cmyk.tif", "rgb", 24, 16, 160) : CheckFile("progressive.jpg", "corners", 48, 32, 6)
For i = 1 To 8 : CheckFile("turn" + Str(i) + ".tif", "rgb") : CheckFile("turn" + Str(i) + ".jpg", "corners", 48, 32, 6) : Next : CheckFile("turn6.png", "rgb") : CheckFile("turn99.jpg", "corners", 48, 32, 6)
; größer als die Streifen, in denen gedreht wird, dazu der andere Decoder als Gegenprobe
image = CreateImage(#PB_Any, 777, 555, 24) : StartDrawing(ImageOutput(image)) : For y = 0 To 554 : For x = 0 To 776 : Plot(x, y, Random($FFFFFF)) : Next : Next : StopDrawing() : SaveImage(image, Temp$, #PB_ImagePlugin_PNG) : picture = AUI::PictureLoad(Temp$) : Pixels(picture, result()) : AUI::ObjectFree(picture) : picture = AUI::PictureFromImage(ImageID(image)) : Pixels(picture, other()) : AUI::ObjectFree(picture) : FreeImage(image)
Check(Bool(CompareMemory(@result(), @other(), 777 * 555 * 4) And result(1234)), "PNG von PureBasic gleich PictureFromImage") : Check(DeleteFile(Temp$), "die Datei ist danach frei")

; --- Falsche und kaputte Dateien ---

CheckLoadFails("", AUI::#ErrorCode_FileNotFound, "leerer Name") : CheckLoadFails(Folder$ + "gibtesnicht.png", AUI::#ErrorCode_FileNotFound, "fehlende Datei") : CheckLoadFails(Folder$, AUI::#ErrorCode_FileNotFound, "ein Ordner") : CheckLoadFails("a<>|?*" + LSet("", 40000, "x"), AUI::#ErrorCode_FileNotFound, "unmöglicher Name")
n = OpenFile(#PB_Any, Temp$, #PB_File_NoBuffering) : If n : CloseFile(n) : EndIf : WriteAll(0, 0) : CheckLoadFails(Temp$, AUI::#ErrorCode_InvalidPicture, "leere Datei") : *data = AllocateMemory(5000) : For i = 0 To 4999 : PokeA(*data + i, Random(255)) : Next : PokeA(*data, 'x') : WriteAll(*data, 5000) : CheckLoadFails(Temp$, AUI::#ErrorCode_InvalidPicture, "irgendwelche Bytes") : FreeMemory(*data)
CheckLoadFails(#PB_Compiler_FilePath + "svg/logo-plain.svg", AUI::#ErrorCode_InvalidPicture, "ein SVG")
*data = ReadAll(Folder$ + "rgb.bmp", @size) : PokeL(*data + 18, 8001) : PokeL(*data + 22, 8000) : WriteAll(*data, size) : picture = AUI::PictureLoad(Temp$) : error = AUI::LastError() : Check(Bool(picture = 0 And (error = AUI::#ErrorCode_PictureTooBig Or error = AUI::#ErrorCode_InvalidPicture)), "BMP, das mehr verspricht, als es hat", " " + Str(error)) : FreeMemory(*data)
*data = ReadAll(Folder$ + "palette.gif", @size) : i = 0 : While PeekA(*data + i) <> ',' Or PeekW(*data + i + 5) <> 24 : i + 1 : Wend : PokeW(*data + 6, 8001) : PokeW(*data + 8, 8000) : PokeW(*data + i + 5, 8001) : PokeW(*data + i + 7, 8000) : WriteAll(*data, size) : CheckLoadFails(Temp$, AUI::#ErrorCode_PictureTooBig, "mehr als 64 Millionen Pixel in einer Datei") : FreeMemory(*data)

For k = 1 To 7 ; an jeder Stelle abgeschnitten: Entweder sagt es ein Fehlercode, oder es fehlte nichts, was zu sehen ist
  name$ = StringField("alpha.png,turn6.jpg,progressive.jpg,transparent.gif,film.gif,rgb.bmp,turn6.tif", k, ",") : *data = ReadAll(Folder$ + name$, @size) : picture = AUI::PictureLoad(Folder$ + name$) : w = Pixels(picture, result()) : h = AUI::PictureHeight(picture) : AUI::ObjectFree(picture) : ok = #True : n = 0
  For i = 0 To size - 1
    picture = OpenBytes(*data, i) : error = AUI::LastError()
    If picture : n + 1 : Pixels(picture, other()) : If CompareMemory(@result(), @other(), w * h * 4) = 0 : ok = #False : detail$ = ", nach " + Str(i) + " von " + Str(size) + " Bytes" : EndIf : AUI::ObjectFree(picture) : ElseIf error <> AUI::#ErrorCode_InvalidPicture : ok = #False : detail$ = ", Fehlercode " + Str(error) + " nach " + Str(i) : EndIf
  Next
  WriteAll(*data, size / 2) : CheckLoadFails(Temp$, AUI::#ErrorCode_InvalidPicture, name$ + ", halbe Datei")
  Check(ok, name$ + " abgeschnitten, " + Str(n) + " von " + Str(size) + " Längen vollständig", detail$) : FreeMemory(*data)
Next

; Selbst gebaute TIFF: beide Reihenfolgen der Bytes, Zahlen mit 16 und 32 Bit, 1 bis 8 Streifen, Verzeichnis vorn und hinten
*data = AllocateMemory(4000) : ok = #True : n = 0
For k = 0 To 31
  w = k & 1 : x = 3 + (k >> 1 & 1) : y = 1 << (k >> 2 & 3) : h = k >> 4 : size = MakeTiff(*data, w, x, y, h) : detail$ = "" : name$ = " " + StringField("II,MM", w + 1, ",") + ", Typ " + Str(x) + ", " + Str(y) + " Streifen, vorn " + Str(h)
  picture = OpenBytes(*data, size) : If picture = 0 : ok = #False : name$ + " lädt nicht" : Break : EndIf
  Pixels(picture, result()) : AUI::ObjectFree(picture) : For i = 0 To 383 : If result(i) <> Drawn("rgb", i % 24, i / 24) : ok = #False : detail$ = " falsche Farben" : EndIf : Next
  For i = 0 To size - 1 : If i < size - 120 And i > 140 : i + 6 : EndIf : picture = OpenBytes(*data, i) : If picture : AUI::ObjectFree(picture) : If h Or i < size - 4 : ok = #False : detail$ = " geht mit " + Str(i) + " von " + Str(size) + " Bytes" : EndIf : EndIf : n + 1 : Next
  If ok = #False : Break : EndIf
Next
Check(ok, "32 selbst gebaute TIFF, dazu " + Str(n) + " abgeschnittene", name$ + detail$) : FreeMemory(*data)

ok = #True ; veränderte Bytes: egal was herauskommt, kein Absturz und kein Leck.
For i = 1 To 1500
  name$ = StringField("alpha.png,turn6.jpg,progressive.jpg,transparent.gif,film.gif,rgb.bmp,turn7.tif,palette.png,cmyk.tif", Random(9, 1), ",") : *data = ReadAll(Folder$ + name$, @size)
  For k = 0 To Random(5) : n = Random(size - 1) : PokeA(*data + n, Random(255)) : Next : picture = OpenBytes(*data, size) : error = AUI::LastError() : FreeMemory(*data)
  If picture : AUI::ObjectFree(picture) : ElseIf error <> AUI::#ErrorCode_InvalidPicture And error <> AUI::#ErrorCode_PictureTooBig And error <> AUI::#ErrorCode_OutOfMemory : ok = #False : detail$ = ", " + name$ + " Fehlercode " + Str(error) : EndIf
Next
Check(ok, "1500 Dateien mit falschen Bytes", detail$) : DeleteFile(Temp$) : CheckQuad(AUI::TestCounter(0), before, "nichts bleibt belegt")

; --- Speichermangel und Fehler von WIC an jeder Stelle ---

image = CreateImage(#PB_Any, 9, 9, 32)
For k = 0 To 3
  ok = #True : i = 0
  Repeat
    i + 1 : before = AUI::TestCounter(0) : If k & 1 : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
    If k < 2 : picture = AUI::PictureLoad(Folder$ + "turn6.jpg") : Else : picture = AUI::PictureFromImage(ImageID(image)) : EndIf
    error = AUI::LastError() : n = AUI::TestFailCom(0) | AUI::TestFailAlloc(0)
    If picture : If error : ok = #False : EndIf : AUI::ObjectFree(picture) : ElseIf error <> AUI::#ErrorCode_OutOfMemory And (k & 1 = 0 Or (error <> AUI::#ErrorCode_System And error <> AUI::#ErrorCode_InvalidPicture)) : ok = #False : detail$ = ", Fehlercode " + Str(error) + " bei " + Str(i) : EndIf
    If AUI::TestCounter(0) <> before : ok = #False : detail$ = ", Leck bei " + Str(i) : EndIf
  Until n Or i > 60
  Check(Bool(ok And i <= 60 And (i > 3 Or k > 1)), StringField("PictureLoad,PictureFromImage", k / 2 + 1, ",") + ": " + StringField("Speichermangel,Fehler von WIC", (k & 1) + 1, ",") + " an " + Str(i - 1) + " Stellen", detail$)
Next
picture = RandomPhoto(30, 20, 1) : slot = 0 : ok = #True : canvas\bits = *Target : canvas\stride = 80 * 4 : canvas\right = 80 : canvas\bottom = 70
For i = 1 To 4 : FillMemory(*Target, 80 * 70 * 4) : AUI::TestFailAlloc(i) : AUI::TestPictureDraw(@slot, picture, @canvas, 0, 0, 60, 40, 0, 255) : AUI::TestFailAlloc(0) : If i > 1 And (slot Or PeekL(*Target)) And slot : ok = #False : EndIf : AUI::TestSlotFree(@slot) : Next : Check(ok, "Speichermangel beim Skalieren: Es wird nichts Halbes aufgehoben") : AUI::ObjectFree(picture)

; --- In Controls ---

OpenTestWindow(0, #Wide, #High) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : ShotAway() : Ground = Pixel(5, 5)
Photo = AUI::PictureLoad(Folder$ + "rgb.png") : control = AUI::ImageCreate(view, 20, 20, 24, 16, Photo) : button = AUI::ButtonCreate(view, 100, 20, 60, 60, "") : list = AUI::ListCreate(view, 200, 20, 150, 100) : AUI::ListAdd(list, "Eintrag") : CheckQuad(AUI::ControlSetPicture(button, Photo) + AUI::ListSetPicture(list, 0, Photo), 2, "ControlSetPicture und ListSetPicture mit einem Foto")
PaintAlpha = 255 : Define custom = AUI::CustomCreate(view, 20, 150, 200, 100, "", AUI::#Role_Image, @Draw(), 0) : ShotAway()
ok = #True : For y = 0 To 15 : For x = 0 To 23 : If Pixel(20 + x, 20 + y) <> Drawn("rgb", x, y) & $FFFFFF Or Pixel(30 + x, 160 + y) <> Drawn("rgb", x, y) & $FFFFFF : ok = #False : EndIf : Next : Next : Check(ok, "ImageCreate und PaintPicture zeigen jedes Pixel, die Farbe zählt nicht")
Check(Bool(Pixel(130, 50) <> $FDFDFD And Pixel(130, 50) <> Ground), "das Foto füllt den Button") : ok = #False : For x = 200 To 230 : If Pixel(x, 38) & $FF > 150 And Pixel(x, 38) >> 16 < 100 : ok = #True : EndIf : Next : Check(ok, "das Foto steht im Eintrag")
AUI::ControlEnable(control, 0) : ShotAway() : Check(Bool(Pixel(20, 20) <> Drawn("rgb", 0, 0) & $FFFFFF And Pixel(20, 20) <> Ground), "gesperrt nur schwach") : AUI::ControlEnable(control, 1)
AUI::ViewSetZoom(view, 200) : ShotAway() : Check(Bool(Pixel(40, 40) = Drawn("rgb", 0, 0) & $FFFFFF And Pixel(87, 71) = Drawn("rgb", 23, 15) & $FFFFFF), "mit Zoom größer") : AUI::ViewSetZoom(view, 100) : ShotAway()

; Zeichnet ein Control sich neu, bleiben fertig gerechnete Fotos. Gezählt wird, wie oft es Speicher holt
For i = 0 To 1 : Extra = i : AUI::TestFailAlloc(1 << 30) : AUI::CustomRedraw(custom) : ShotAway() : allocations = 1 << 30 - AUI::TestFailAlloc(0) : If i = 0 : n = allocations : EndIf : Next
Photo = AUI::PictureLoad(Folder$ + "turn1.tif") : AUI::TestFailAlloc(1 << 30) : AUI::CustomRedraw(custom) : ShotAway() : k = 1 << 30 - AUI::TestFailAlloc(0)
Check(Bool(k >= allocations + 4 And allocations = n + 1), "fertige Fotos überstehen CustomRedraw", " " + Str(n) + ", " + Str(allocations) + ", neu " + Str(k)) : CheckPixel(21, 151, $010203, "gezeichnet wurde trotzdem neu") : CheckPixel(30, 160, Drawn("rgb", 0, 0) & $FFFFFF, "das Foto auch")
PaintAlpha = 0 : AUI::CustomRedraw(custom) : ShotAway() : CheckPixel(30, 160, #Ground, "Deckkraft 0") : PaintAlpha = 128 : AUI::CustomRedraw(custom) : ShotAway() : Check(Bool(Pixel(30, 160) <> Ground And Pixel(30, 160) <> Drawn("rgb", 0, 0) & $FFFFFF), "Deckkraft 128")
CheckQuad(AUI::ObjectFree(Photo), 1, "ObjectFree eines Fotos") : InvalidateRect_(window, 0, 0) : ShotAway() : Check(Bool(Pixel(30, 160) <> Ground), "das Control zeigt es weiter") : CheckQuad(AUI::PictureWidth(Photo), 0, "das Handle gilt nicht mehr")

WaitThread(CreateThread(@ForeignThread(), ImageID(image))) : CheckQuad(ThreadResult, 0, "aus einem fremden Thread")
CheckQuad(AUI::Shutdown(), 0, "kein Leck") : CheckMask("PictureLoad", 0, "PictureLoad hält die ABI ein") : CheckMask("PictureFromImage", 0, "PictureFromImage hält die ABI ein")
TestEnd()
