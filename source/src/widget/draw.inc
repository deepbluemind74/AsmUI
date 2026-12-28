; widget/draw.inc - Zeichenfunktionen für eigene Controls, siehe custom.inc
;
; Was die Prozedur des Programms zeichnet, landet zuerst in einer Liste (DRWITEM), nicht auf dem Bildschirm.
; Gemalt wird daraus, so oft es nötig ist: für jeden Streifen von win_Paint, beim Scrollen und wenn ein anderes
; Fenster zur Seite geht. Der fremde Code läuft dafür kein zweites Mal und nie mitten im Zeichnen.
;
; Maße kommen logisch als FLOAT, ab der linken oberen Ecke des Controls. In der Liste stehen Pixel ab dieser
; Ecke. Kanten werden so gerundet wie die der Controls selbst (wgt_Place): Ein Rechteck von 0,0 in der Größe des
; Controls füllt es bei jeder Skalierung genau aus.

; Öffentliche Flags für PaintText und PaintTextWidth
AUI_TEXT_LEFT   = 0                              ; linksbündig
AUI_TEXT_RIGHT  = 1                              ; rechtsbündig
AUI_TEXT_CENTER = 2                              ; zentriert
AUI_TEXT_TOP    = 4                              ; oben, sonst senkrecht mittig
AUI_TEXT_BOTTOM = 8                              ; unten
AUI_TEXT_WRAP   = 16                             ; mehrzeilig
AUI_TEXT_BOLD   = 32                             ; fett
assert AUI_TEXT_RIGHT = TXT_RIGHT & AUI_TEXT_CENTER = TXT_CENTER & AUI_TEXT_WRAP = TXT_WRAP

DRW_BOX     = 0                                  ; DRWITEM.type
DRW_PATH    = 1
DRW_TEXT    = 2
DRW_PICTURE = 3
DRW_CLIP    = 4

DRW_NEAR  = 256                                  ; so weit sucht drw_Keep ein Bild in der vorigen Aufzeichnung
DRW_BYTES = 1 shl 27                             ; so groß wird ein Pfad höchstens
DRW_BLEND = sizeof.PICPAINT+PIC_TABLE            ; Platz für einen Verlauf mit seinen Farben

struct DRWITEM
  next     dq ?
  type     dd ?
  color    dd ?                                  ; 0xAARRGGBB
  left     dd ?                                  ; Pixel ab der Ecke des Controls, beim Pfad sein Umriss
  top      dd ?
  right    dd ?
  bottom   dd ?
  radius   dd ?                                  ; Rechteck: Pixel, Bild: Deckkraft
  line     dd ?                                  ; Rechteck: Dicke des Rahmens oder GFX_FILL
  half     dd ?                                  ; Pfad: halbe Dicke der Linie als FLOAT, 0 = Fläche
  cap      dd ?                                  ; Pfad: PTH_BUTT oder PTH_ROUND
  count    dd ?                                  ; Pfad: Kommandos
           dd ?
  data     dq ?                                  ; Text: TXTLAYOUT, Bild: PICDATA, Pfad: Kommandos. Seine Punkte
  raster   dq ?                                  ; stehen direkt hinter dieser Struktur
  paint    dq ?                                  ; Pfad: PICPAINT seines Verlaufs oder 0
  dash     PTHDASH                               ; Pfad: Muster der Linie in Pixeln
ends

; Wächst bei Bedarf
struct DRWBUFFER
  data dq ?
  used dd ?                                      ; Bytes
  size dd ?
ends

struct DRWPATH
  points   DRWBUFFER                             ; je zwei FLOAT in Pixeln
  commands DRWBUFFER                             ; je ein Byte PTH_...
  done     dd ?                                  ; 1 = schon gezeichnet, der nächste Punkt beginnt neu
           dd ?
ends

; Eine laufende Aufzeichnung, sie liegt auf dem Stack von cst_Render
struct DRWTAPE
  control dq ?
  handle  dq ?
  first   dq ?                                   ; DRWITEM
  last    dq ?
  path    DRWPATH                                ; von PathMove und so weiter
  own     DRWPATH                                ; für PaintCircle und PaintLine
  stops   DRWBUFFER                              ; PICSTOP für das nächste PathFill oder PathStroke, siehe drw_Stops
  dashes  DRWBUFFER                              ; je zwei FLOAT in Pixeln für das nächste PathStroke: Strich, Lücke
  blend   dd ?                                   ; PIC_LINEAR, PIC_RADIAL oder 0 = kein Verlauf
  offset  dd ?                                   ; FLOAT in Pixeln: so weit ist das Muster am Anfang schon
  from    rd 2                                   ; FLOAT in Pixeln ab der Ecke des Controls: Anfang oder Mitte
  to      rd 2                                   ; Ende oder Radius
  font    dq ?                                   ; FNTDATA von PaintSetFont oder 0, die Aufzeichnung zählt als Benutzer
  dpi     dd ?
  scale   dd ?                                   ; FLOAT: Pixel je logische Einheit
  x       dd ?                                   ; logische Lage des Controls
  y       dd ?
  left    dd ?                                   ; dieselbe in Pixeln
  top     dd ?
  shift_x dd ?                                   ; FLOAT: was dabei durch Runden dazukam
  shift_y dd ?
  failed  dd ?                                   ; 1 = der Speicher hat nicht gereicht
          dd ?
ends

; --- Öffentlich: Formen ---

; Zeichnet ein Rechteck. Alle Paint- und Path-Funktionen gehen nur in der Prozedur eines eigenen Controls, während
; diese #Custom_Paint bekommt, siehe CustomCreate. Was über das Control hinausragt, ist nicht zu sehen.
; Eingabe: x bis height wie bei Controls, ab der linken oberen Ecke des eigenen; color = Farbe von RGB(), mit RGBA()
; auch halb durchsichtig, nur Deckkraft 0 zählt als deckend; radius = runde Ecken oder 0; line = Dicke eines Rahmens
; nach innen, 0 = gefüllt
; Ausgabe: 1, bei Fehler 0
api PaintBox:l uses rbx rsi, x:f, y:f, width:f, height:f, color:l, radius:f, line:f
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall drw_Add,rbx,DRW_BOX,[color],0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  fastcall drw_Place,rbx,rsi,[x],[y],[width],[height]
  fastcall drw_Size,rbx,[radius]
  mov    [rsi+DRWITEM.radius],eax
  mov    [rsi+DRWITEM.line],GFX_FILL
  xorps  xmm1,xmm1
  movss  xmm0,[line]
  comiss xmm0,xmm1
  jbe    .done                                   ; auch, wenn es keine Zahl ist
  fastcall drw_Line,rbx,[line]
  mov    [rsi+DRWITEM.line],eax
.done:
  mov    eax,1
.failed:
  ret
endp

; Zeichnet einen Kreis.
; Eingabe: x, y = Mitte, color wie bei PaintBox, line = Dicke eines Rahmens nach innen, 0 = gefüllt
; Ausgabe: 1, bei Fehler 0
api PaintCircle:l uses rbx rsi, x:f, y:f, radius:f, color:l, line:f
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  xorps  xmm2,xmm2
  movss  xmm0,[radius]
  comiss xmm0,xmm2
  jbe    .empty
  movss  xmm1,[line]
  comiss xmm1,xmm2
  ja     .outline
  mov    [line],0
  jmp    .draw
.outline:                                        ; ist er dicker als der Radius, füllt er den Kreis
  comiss xmm1,xmm0
  jb     .thin
  mov    [line],0
  jmp    .draw
.thin:
  mulss  xmm1,[drw_half]
  subss  xmm0,xmm1
  movss  [radius],xmm0
.draw:
  lea    rsi,[rbx+DRWTAPE.own]
  fastcall drw_Clear,rsi
  mov    r10d,360.0
  fastcall drw_Arc,rbx,rsi,[x],[y],[radius],0,r10d
  test   eax,eax
  jz     .failed
  fastcall drw_Command,rbx,rsi,PTH_CLOSE
  test   eax,eax
  jz     .failed
  fastcall drw_PathItem,rbx,rsi,[color],[line],PTH_BUTT,0
  ret
.empty:
  mov    eax,1
.failed:
  ret
endp

; Zeichnet eine gerade Linie. Waagerechte und senkrechte liegen auf ganzen Pixeln, sind also immer scharf.
; Eingabe: x1, y1, x2, y2 = Anfang und Ende, color wie bei PaintBox, width = Dicke
; Ausgabe: 1, bei Fehler 0
api PaintLine:l uses rbx rsi rdi, x1:f, y1:f, x2:f, y2:f, color:l, width:f
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  xorps  xmm1,xmm1
  movss  xmm0,[width]
  comiss xmm0,xmm1
  jbe    .empty
  movss  xmm0,[x1]
  movss  xmm1,[y1]
  comiss xmm0,[x2]
  jp     .empty
  je     .straight
  comiss xmm1,[y2]
  jp     .empty
  je     .straight
  lea    rsi,[rbx+DRWTAPE.own]
  fastcall drw_Clear,rsi
  fastcall drw_Point,rbx,rsi,PTH_MOVE,[x1],[y1]
  test   eax,eax
  jz     .failed
  fastcall drw_Point,rbx,rsi,PTH_LINE,[x2],[y2]
  test   eax,eax
  jz     .failed
  fastcall drw_PathItem,rbx,rsi,[color],[width],PTH_BUTT,0
  ret

.straight:                                       ; ein Rechteck, eine Seite wird gleich so lang wie die Dicke
  minss  xmm0,[x2]
  movss  xmm2,[x1]
  maxss  xmm2,[x2]
  subss  xmm2,xmm0
  movss  [x1],xmm0
  movss  [x2],xmm2
  movss  xmm0,[y1]
  minss  xmm0,[y2]
  movss  xmm2,[y1]
  maxss  xmm2,[y2]
  subss  xmm2,xmm0
  movss  [y1],xmm0
  movss  [y2],xmm2
  fastcall drw_Add,rbx,DRW_BOX,[color],0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  mov    [rsi+DRWITEM.line],GFX_FILL
  fastcall drw_Place,rbx,rsi,[x1],[y1],[x2],[y2]
  fastcall drw_Line,rbx,[width]
  mov    ecx,eax
  shr    ecx,1
  cmp    dword [x2],0
  jne    .flat
  sub    [rsi+DRWITEM.left],ecx
  mov    edx,[rsi+DRWITEM.left]
  add    edx,eax
  mov    [rsi+DRWITEM.right],edx
  cmp    dword [y2],0
  jne    .empty
  mov    [rsi+DRWITEM.right],0                   ; Anfang und Ende sind gleich
  mov    [rsi+DRWITEM.left],0
  jmp    .empty
.flat:
  sub    [rsi+DRWITEM.top],ecx
  mov    edx,[rsi+DRWITEM.top]
  add    edx,eax
  mov    [rsi+DRWITEM.bottom],edx
.empty:
  mov    eax,1
.failed:
  ret
endp

; --- Öffentlich: Text, Bild und Fokus ---

; Ab jetzt zeichnen PaintText und PaintTextWidth in dieser Schrift, bis zum nächsten Aufruf oder bis #Custom_Paint endet.
; Beim nächsten Mal beginnt es wieder mit der Schrift der Controls. #Text_Bold geht vor der Stärke der Schrift.
; Eingabe: font = Handle von FontCreate, 0 = wieder die Schrift der Controls
; Ausgabe: 1, bei Fehler 0
api PaintSetFont:l uses rbx, font:i
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  xor    eax,eax
  cmp    [font],0
  je     .set
  fastcall fnt_Get,[font]
  test   rax,rax
  jz     .failed
  inc    [rax+FNTDATA.users]                     ; zuerst, es kann dieselbe Schrift sein
.set:
  mov    rcx,[rbx+DRWTAPE.font]
  mov    [rbx+DRWTAPE.font],rax
  fastcall fnt_Release,rcx
  mov    eax,1
.failed:
  ret
endp

; Zeichnet Text in der Schrift der Controls oder der von PaintSetFont. Ist er zu lang für seinen Kasten, endet er mit "…".
; Eingabe: x bis height = Kasten, color wie bei PaintBox, flags = AUI::#Text_..., size = Schriftgröße in
; denselben Einheiten wie die Maße, 0 = wie bei den Controls (12)
; Ausgabe: 1, bei Fehler 0
api PaintText:l uses rbx rsi rdi, x:f, y:f, width:f, height:f, text:s, color:l, flags:l, size:f
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall drw_Font,rbx,[size],[flags]
  mov    rdi,rax
  test   rax,rax
  jz     .no_memory
  fastcall drw_Add,rbx,DRW_TEXT,[color],0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  fastcall drw_Place,rbx,rsi,[x],[y],[width],[height]
  fastcall drw_Style,[flags]
  mov    r8d,[rsi+DRWITEM.right]
  sub    r8d,[rsi+DRWITEM.left]
  mov    r9d,[rsi+DRWITEM.bottom]
  sub    r9d,[rsi+DRWITEM.top]
  fastcall txt_LayoutCreate,rdi,[text],r8d,r9d,eax
  mov    [rsi+DRWITEM.data],rax
  test   rax,rax
  jz     .no_memory
  mov    eax,1
  ret
.no_memory:
  mov    [rbx+DRWTAPE.failed],1
  xor    eax,eax
.failed:
  ret
endp

; Breite eines einzeiligen Texts, so wie PaintText ihn zeichnet.
; Eingabe: size und flags wie bei PaintText, von flags zählt nur AUI::#Text_Bold
; Ausgabe: Breite, bei Fehler 0
api PaintTextWidth:f uses rbx rsi rdi, text:s, flags:l, size:f
  locals
    .size TXTSIZE
  endl
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall drw_Font,rbx,[size],[flags]
  test   rax,rax
  jz     .no_memory
  fastcall txt_LayoutCreate,rax,[text],1 shl 20,100,0
  mov    rsi,rax
  test   rax,rax
  jz     .no_memory
  mov    [.size.width],0
  fastcall txt_Measure,rsi,addr .size
  mov    edi,eax
  fastcall txt_LayoutFree,rsi
  test   edi,edi
  jz     .failed
  cvtsi2ss xmm0,[.size.width]
  xorps  xmm1,xmm1
  comiss xmm0,xmm1
  je     .done
  addss  xmm0,[drw_little]                       ; damit ein Kasten dieser Breite nach dem Runden nicht kürzer ist
  divss  xmm0,[rbx+DRWTAPE.scale]
.done:
  ret
.no_memory:
  mov    [rbx+DRWTAPE.failed],1
.failed:
  xorps  xmm0,xmm0
  ret
endp

; Zeichnet ein Bild so groß, wie es in den Kasten passt, mittig und ohne es zu verzerren.
; Eingabe: picture = Handle von PictureLoad(), PictureFromImage(), AUISvg::Load() oder AUISvg::Parse(), es
; darf danach freigegeben werden; color = Farbe für Formen mit currentColor; alpha = Deckkraft von 0 bis 255
; Ausgabe: 1, bei Fehler 0
api PaintPicture:l uses rbx rsi rdi, x:f, y:f, width:f, height:f, picture:i, color:l, alpha:l
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall pic_Get,[picture]
  mov    rdi,rax
  test   rax,rax
  jz     .failed
  fastcall drw_Add,rbx,DRW_PICTURE,[color],0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  mov    [rsi+DRWITEM.data],rdi
  inc    [rdi+PICDATA.users]
  fastcall drw_Place,rbx,rsi,[x],[y],[width],[height]
  mov    eax,[alpha]
  xor    ecx,ecx
  test   eax,eax
  cmovs  eax,ecx
  mov    ecx,255
  cmp    eax,ecx
  cmovg  eax,ecx
  mov    [rsi+DRWITEM.radius],eax
  mov    eax,1
.failed:
  ret
endp

; Zeichnet den Fokusrahmen um das ganze Control, wenn es den Fokus hat und zuletzt die Tastatur benutzt wurde. So
; machen es alle Controls, am besten steht der Aufruf am Ende.
; Ausgabe: 1, bei Fehler 0
api PaintFocus:l uses rbx rsi
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall ctl_ShowFocus,[rbx+DRWTAPE.control]
  test   eax,eax
  jz     .done
  fastcall drw_Add,rbx,DRW_BOX,0,0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  mov    eax,[ctl_colors_text]
  mov    [rsi+DRWITEM.color],eax
  mov    rcx,[rbx+DRWTAPE.control]
  mov    eax,[rcx+WIDGET.rect.right]
  sub    eax,[rcx+WIDGET.rect.left]
  mov    [rsi+DRWITEM.right],eax
  mov    eax,[rcx+WIDGET.rect.bottom]
  sub    eax,[rcx+WIDGET.rect.top]
  mov    [rsi+DRWITEM.bottom],eax
  fastcall ctl_Px,rcx,4
  mov    [rsi+DRWITEM.radius],eax
  fastcall ctl_Px,[rbx+DRWTAPE.control],2
  mov    [rsi+DRWITEM.line],eax
.done:
  mov    eax,1
.failed:
  ret
endp

; Ab jetzt ist nur noch zu sehen, was in diesem Rechteck liegt. Der nächste Aufruf ersetzt es, mit der Größe
; des Controls gilt wieder die ganze Fläche.
; Ausgabe: 1, bei Fehler 0
api PaintClip:l uses rbx, x:f, y:f, width:f, height:f
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall drw_Add,rbx,DRW_CLIP,0,0
  test   rax,rax
  jz     .failed
  mov    rdx,rax
  fastcall drw_Place,rbx,rdx,[x],[y],[width],[height]
  mov    eax,1
.failed:
  ret
endp

; --- Öffentlich: Pfade ---

; Beginnt eine Linie oder Fläche an einer Stelle. Ein Pfad darf aus mehreren solchen Teilen bestehen. Gezeichnet
; wird er erst mit PathFill und PathStroke; was danach kommt, beginnt einen neuen.
; Ausgabe: 1, bei Fehler 0
api PathMove:l, x:f, y:f
  fastcall drw_Enter
  test   rax,rax
  jz     .failed
  lea    rdx,[rax+DRWTAPE.path]
  fastcall drw_Point,rax,rdx,PTH_MOVE,[x],[y]
.failed:
  ret
endp

; Gerade Linie von der letzten Stelle bis hierher. Ganz am Anfang wirkt es wie PathMove.
; Ausgabe: 1, bei Fehler 0
api PathLine:l, x:f, y:f
  fastcall drw_Enter
  test   rax,rax
  jz     .failed
  lea    rdx,[rax+DRWTAPE.path]
  fastcall drw_Point,rax,rdx,PTH_LINE,[x],[y]
.failed:
  ret
endp

; Bézierkurve von der letzten Stelle bis x, y.
; Eingabe: x1, y1 und x2, y2 = Kontrollpunkte am Anfang und am Ende
; Ausgabe: 1, bei Fehler 0
api PathCurve:l uses rbx rsi, x1:f, y1:f, x2:f, y2:f, x:f, y:f
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  lea    rsi,[rbx+DRWTAPE.path]
  fastcall drw_IsOpen,rsi
  test   eax,eax
  jnz    .open
  fastcall drw_Point,rbx,rsi,PTH_MOVE,[x1],[y1]
  test   eax,eax
  jz     .failed
.open:
  fastcall drw_Point,rbx,rsi,PTH_CUBIC,[x1],[y1]
  test   eax,eax
  jz     .failed
  fastcall drw_Put,rbx,rsi,[x2],[y2]
  test   eax,eax
  jz     .failed
  fastcall drw_Put,rbx,rsi,[x],[y]
.failed:
  ret
endp

; Kreisbogen. Hat der Teil schon einen Anfang, führt eine gerade Linie zum Bogen: Mit PathMove in die Mitte, PathArc
; und PathClose entsteht ein Tortenstück.
; Eingabe: x, y = Mitte; start = Winkel in Grad, 0 ist oben, 90 rechts; sweep = Länge in Grad, negativ gegen den
; Uhrzeigersinn, höchstens ein ganzer Kreis
; Ausgabe: 1, bei Fehler 0
api PathArc:l, x:f, y:f, radius:f, start:f, sweep:f
  fastcall drw_Enter
  test   rax,rax
  jz     .failed
  lea    rdx,[rax+DRWTAPE.path]
  fastcall drw_Arc,rax,rdx,[x],[y],[radius],[start],[sweep]
.failed:
  ret
endp

; Schließt den Teil mit einer geraden Linie zu seinem Anfang.
; Ausgabe: 1, bei Fehler 0
api PathClose:l
  fastcall drw_Enter
  test   rax,rax
  jz     .failed
  lea    rdx,[rax+DRWTAPE.path]
  fastcall drw_Command,rax,rdx,PTH_CLOSE
.failed:
  ret
endp

; Gibt dem nächsten PathFill oder PathStroke einen Farbverlauf entlang einer Strecke. Er beginnt mit der Farbe, die dort
; steht, und endet mit color2. Davor und dahinter geht es mit diesen beiden Farben weiter.
; Eingabe: x1, y1, x2, y2 = Anfang und Ende der Strecke; color2 wie color bei PaintBox
; Ausgabe: 1, bei Fehler 0
api PathGradient:l uses rbx, x1:f, y1:f, x2:f, y2:f, color2:l
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall drw_Blend,rbx,PIC_LINEAR,[x1],[y1],[color2]
  test   eax,eax
  jz     .failed
  movss  xmm0,[x2]
  mulss  xmm0,[rbx+DRWTAPE.scale]
  addss  xmm0,[rbx+DRWTAPE.shift_x]
  movss  [rbx+DRWTAPE.to],xmm0
  movss  xmm0,[y2]
  mulss  xmm0,[rbx+DRWTAPE.scale]
  addss  xmm0,[rbx+DRWTAPE.shift_y]
  movss  [rbx+DRWTAPE.to+4],xmm0
.failed:
  ret
endp

; Wie PathGradient, aber von einer Mitte aus in alle Richtungen, zum Beispiel für ein Glanzlicht.
; Eingabe: x, y = Mitte, dort gilt die Farbe aus PathFill oder PathStroke; radius = Abstand, ab dem color2 gilt
; Ausgabe: 1, bei Fehler 0
api PathGradientRadial:l uses rbx, x:f, y:f, radius:f, color2:l
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall drw_Blend,rbx,PIC_RADIAL,[x],[y],[color2]
  test   eax,eax
  jz     .failed
  movss  xmm0,[radius]
  mulss  xmm0,[rbx+DRWTAPE.scale]
  xorps  xmm1,xmm1
  maxss  xmm0,xmm1                               ; ohne Ausdehnung gilt überall color2
  movss  [rbx+DRWTAPE.to],xmm0
.failed:
  ret
endp

; Eine weitere Farbe mitten im Verlauf, beliebig viele in beliebiger Reihenfolge. Zwei an derselben Stelle ergeben eine
; scharfe Kante.
; Eingabe: position = Stelle von 0 (Anfang) bis 1 (Ende), color wie bei PaintBox
; Ausgabe: 1, bei Fehler 0
api PathGradientColor:l uses rbx rsi, position:f, color:l
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall drw_Stops,rbx
  test   eax,eax
  jz     .failed
  lea    rcx,[rbx+DRWTAPE.stops]
  fastcall drw_Space,rcx,sizeof.PICSTOP
  test   rax,rax
  jz     .no_memory
  mov    rsi,rax
  xorps  xmm1,xmm1
  movss  xmm0,[position]
  maxss  xmm0,xmm1                               ; auch 0, wenn es keine Zahl ist
  minss  xmm0,[drw_one]
  movss  [position],xmm0
.shift:                                          ; das Ende bleibt hinten, die übrigen sind nach ihrer Stelle sortiert
  movups xmm1,dqword [rsi-sizeof.PICSTOP]
  movups dqword [rsi],xmm1
  sub    rsi,sizeof.PICSTOP
  comiss xmm0,[rsi-sizeof.PICSTOP+PICSTOP.offset]
  jb     .shift                                  ; der Anfang steht auf 0
  movss  [rsi+PICSTOP.offset],xmm0
  fastcall drw_Color,[color]
  mov    [rsi+PICSTOP.color],eax
  mov    [rsi+PICSTOP.type],PIC_SOLID
  mov    eax,1
  ret
.no_memory:
  mov    [rbx+DRWTAPE.failed],1
.failed:
  xor    eax,eax
  ret
endp

; Zeichnet das nächste PathStroke gestrichelt. Mehrere Aufrufe hintereinander ergeben zusammen ein Muster, zum Beispiel
; Strich und Punkt. In jedem Teil des Pfads beginnt es von vorn.
; Eingabe: dash = Länge der Striche, gap = der Lücken danach; mit dash 0 entstehen runde Punkte, so breit wie die Linie, dann
; enden alle Striche rund; offset = so weit ist das Muster am Anfang schon, sonst 0. Wer ihn laufend ändert, lässt die
; Striche wandern. Bei mehreren Aufrufen zählt die Summe
; Ausgabe: 1, bei Fehler 0
api PathDash:l uses rbx, dash:f, gap:f, offset:f
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  lea    rcx,[rbx+DRWTAPE.dashes]
  fastcall drw_Space,rcx,8
  test   rax,rax
  jz     .no_memory
  movss  xmm0,[dash]
  movss  xmm1,[gap]
  unpcklps xmm0,xmm1
  movss  xmm1,[rbx+DRWTAPE.scale]
  pshufd xmm1,xmm1,0
  mulps  xmm0,xmm1
  xorps  xmm1,xmm1
  maxps  xmm0,xmm1                               ; auch 0, wenn es keine Zahl ist
  minps  xmm0,dqword [drw_bounds]
  movlps qword [rax],xmm0
  movss  xmm0,[offset]
  mulss  xmm0,[rbx+DRWTAPE.scale]
  addss  xmm0,[rbx+DRWTAPE.offset]
  movss  [rbx+DRWTAPE.offset],xmm0
  mov    eax,1
  ret
.no_memory:
  mov    [rbx+DRWTAPE.failed],1
.failed:
  xor    eax,eax
  ret
endp

; Füllt den Pfad. Offene Teile zählen dabei als geschlossen.
; Eingabe: color wie bei PaintBox, nach PathGradient der Anfang des Verlaufs
; Ausgabe: 1, bei Fehler 0
api PathFill:l uses rbx, color:l
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  lea    rdx,[rbx+DRWTAPE.path]
  mov    [rdx+DRWPATH.done],1
  fastcall drw_PathItem,rbx,rdx,[color],0,0,1
  mov    [rbx+DRWTAPE.blend],0
  mov    [rbx+DRWTAPE.stops.used],0
.failed:
  ret
endp

; Zeichnet den Pfad als Linie mit runden Ecken und Enden. Striche von PathDash enden gerade.
; Eingabe: color wie bei PaintBox, nach PathGradient der Anfang des Verlaufs; width = Dicke
; Ausgabe: 1, bei Fehler 0
api PathStroke:l uses rbx, color:l, width:f
  fastcall drw_Enter
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  lea    rdx,[rbx+DRWTAPE.path]
  mov    [rdx+DRWPATH.done],1
  xorps  xmm1,xmm1
  movss  xmm0,[width]
  comiss xmm0,xmm1
  jbe    .empty
  fastcall drw_PathItem,rbx,rdx,[color],[width],PTH_ROUND,1
  jmp    .drawn
.empty:
  mov    eax,1
.drawn:                                          ; Verlauf und Muster sind verbraucht
  xor    ecx,ecx
  mov    [rbx+DRWTAPE.blend],ecx
  mov    [rbx+DRWTAPE.stops.used],ecx
  mov    [rbx+DRWTAPE.dashes.used],ecx
  mov    [rbx+DRWTAPE.offset],ecx
.failed:
  ret
endp

; --- Aufzeichnen ---

; core_Enter, dazu: Zeichnet gerade ein eigenes Control, das es noch gibt?
; Ausgabe: rax = DRWTAPE, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func drw_Enter
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  mov    rax,[drw_tape]
  test   rax,rax
  jz     .no_tape
  fastcall obj_Get,[rax+DRWTAPE.handle],0
  test   rax,rax
  jz     .no_tape
  mov    rax,[drw_tape]
  ret
.no_tape:
  fastcall core_Fail,AUI_ERROR_NOT_PAINTING
.failed:
  ret
endp

; Hängt einen genullten Eintrag an.
; Eingabe: color wie von RGBA(), extra = Bytes dahinter
; Ausgabe: rax = DRWITEM, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func drw_Add uses rbx, tape:i, type:l, color:l, extra:l
  mov    rbx,[tape]
  mov    ecx,[extra]
  add    rcx,sizeof.DRWITEM
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .failed
  mov    ecx,[type]
  mov    [rax+DRWITEM.type],ecx
  mov    r8,rax
  fastcall drw_Color,[color]
  mov    [r8+DRWITEM.color],eax
  mov    rax,r8
  mov    rdx,[rbx+DRWTAPE.last]
  mov    [rbx+DRWTAPE.last],rax
  test   rdx,rdx
  jz     .first
  mov    [rdx+DRWITEM.next],rax
  ret
.first:
  mov    [rbx+DRWTAPE.first],rax
  ret
.failed:
  mov    [rbx+DRWTAPE.failed],1
  ret
endp

; Macht aus einer Farbe von RGB() oder RGBA() 0xAARRGGBB. Ausgabe: eax, zerstört: nichts weiter
func drw_Color, color:l
  mov    eax,ecx                                 ; 0xAABBGGRR
  test   eax,0FF000000h
  jnz    .alpha
  or     eax,0FF000000h                          ; von RGB()
.alpha:
  bswap  eax
  ror    eax,8
  ret
endp

; Sorgt dafür, dass die Liste der Stellen eines Verlaufs einen Anfang und ein Ende hat.
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func drw_Stops uses rbx, tape:i
  mov    rbx,[tape]
  cmp    [rbx+DRWTAPE.stops.used],0
  jne    .done
  lea    rcx,[rbx+DRWTAPE.stops]
  fastcall drw_Space,rcx,2*sizeof.PICSTOP
  test   rax,rax
  jz     .failed
  xor    ecx,ecx
  mov    [rax+PICSTOP.offset],ecx
  mov    [rax+PICSTOP.type],PIC_SOLID
  mov    [rax+PICSTOP.color],ecx
  mov    [rax+sizeof.PICSTOP+PICSTOP.offset],1.0
  mov    [rax+sizeof.PICSTOP+PICSTOP.type],PIC_SOLID
  mov    [rax+sizeof.PICSTOP+PICSTOP.color],ecx
.done:
  mov    eax,1
  ret
.failed:
  mov    [rbx+DRWTAPE.failed],1
  ret
endp

; Merkt sich Art, Anfang und letzte Farbe eines Verlaufs. Eingabe: x, y = FLOAT, color wie von RGBA()
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func drw_Blend uses rbx, tape:i, type:l, x:l, y:l, color:l
  mov    rbx,[tape]
  fastcall drw_Stops,rbx
  test   eax,eax
  jz     .failed
  mov    eax,[type]
  mov    [rbx+DRWTAPE.blend],eax
  movss  xmm0,[x]
  mulss  xmm0,[rbx+DRWTAPE.scale]
  addss  xmm0,[rbx+DRWTAPE.shift_x]
  movss  [rbx+DRWTAPE.from],xmm0
  movss  xmm0,[y]
  mulss  xmm0,[rbx+DRWTAPE.scale]
  addss  xmm0,[rbx+DRWTAPE.shift_y]
  movss  [rbx+DRWTAPE.from+4],xmm0
  fastcall drw_Color,[color]
  mov    edx,[rbx+DRWTAPE.stops.used]
  add    rdx,[rbx+DRWTAPE.stops.data]
  mov    [rdx-sizeof.PICSTOP+PICSTOP.color],eax
  mov    eax,1
.failed:
  ret
endp

; Rechnet den Verlauf der Aufzeichnung für einen Pfad aus. Ohne Ausdehnung teilt er durch 0. Daraus wird überall eine
; Stelle hinter dem Ende, denn pth_GradientRow macht aus NaN eine 1.
; Eingabe: item = DRWITEM mit seiner Farbe, paint = Platz für DRW_BLEND Bytes, zerstört: flüchtige Register
func drw_SetBlend uses rbx rsi rdi, tape:i, item:i, paint:i
  locals
    .draw PICDRAW
  endl
  mov    rbx,[tape]
  mov    rsi,[item]
  mov    rdi,[paint]
  mov    [rsi+DRWITEM.paint],rdi
  mov    eax,[rbx+DRWTAPE.blend]
  mov    [rdi+PICPAINT.type],eax
  lea    r9,[rdi+sizeof.PICPAINT]
  mov    [rdi+PICPAINT.colors],r9
  mov    rdx,[rbx+DRWTAPE.stops.data]
  mov    ecx,[rsi+DRWITEM.color]
  mov    [rdx+PICSTOP.color],ecx
  mov    r8d,[rbx+DRWTAPE.stops.used]
  shr    r8d,4
  assert sizeof.PICSTOP = 16
  mov    [.draw.plain],0
  fastcall pic_Blend,addr .draw,rdx,r8d,r9
  movss  xmm4,[rbx+DRWTAPE.from]
  movss  xmm5,[rbx+DRWTAPE.from+4]
  cmp    [rbx+DRWTAPE.blend],PIC_RADIAL
  je     .radial
  movss  xmm0,[rbx+DRWTAPE.to]                   ; Strecke geteilt durch das Quadrat ihrer Länge
  movss  xmm1,[rbx+DRWTAPE.to+4]
  subss  xmm0,xmm4
  subss  xmm1,xmm5
  movaps xmm2,xmm0
  mulss  xmm2,xmm2
  movaps xmm3,xmm1
  mulss  xmm3,xmm3
  addss  xmm2,xmm3
  divss  xmm0,xmm2
  divss  xmm1,xmm2
  movss  [rdi+PICPAINT.matrix],xmm0
  movss  [rdi+PICPAINT.matrix+8],xmm1
  mulss  xmm4,xmm0
  mulss  xmm5,xmm1
  addss  xmm4,xmm5
  xorps  xmm0,xmm0
  subss  xmm0,xmm4
  movss  [rdi+PICPAINT.matrix+16],xmm0
  ret
.radial:
  movss  xmm0,[drw_one]
  divss  xmm0,[rbx+DRWTAPE.to]
  movss  [rdi+PICPAINT.matrix],xmm0
  movss  [rdi+PICPAINT.matrix+12],xmm0
  xorps  xmm1,xmm1
  subss  xmm1,xmm0
  mulss  xmm4,xmm1
  mulss  xmm5,xmm1
  movss  [rdi+PICPAINT.matrix+16],xmm4
  movss  [rdi+PICPAINT.matrix+20],xmm5
  ret
endp

; Bringt das Muster eines Pfads in Form. Ohne Lücken oder zu fein bleibt die Linie durchgezogen.
; Eingabe: lengths = seine Kopie, zerstört: flüchtige Register
func drw_SetDash, tape:i, item:i, lengths:i
  mov    r9d,[rcx+DRWTAPE.dashes.used]
  shr    r9d,3                                   ; r9d = Paare
  mov    [rdx+DRWITEM.dash.lengths],r8
  lea    r11d,[r9*2]
  xorps  xmm0,xmm0                               ; Summe der Striche und der Lücken
  xorps  xmm1,xmm1
  xorps  xmm2,xmm2
  mov    r10d,PTH_BUTT
  mov    eax,PTH_ROUND
.pair:
  cvtss2sd xmm3,[r8]
  comisd xmm3,xmm2
  cmove  r10d,eax                                ; ein Punkt ist nur mit runden Enden zu sehen
  addsd  xmm0,xmm3
  cvtss2sd xmm3,[r8+4]
  addsd  xmm1,xmm3
  add    r8,8
  dec    r9d
  jnz    .pair
  comisd xmm1,[drw_finest]
  jb     .done
  addsd  xmm0,xmm1                               ; xmm0 = Länge des Musters
  mov    [rdx+DRWITEM.dash.count],r11d
  mov    [rdx+DRWITEM.cap],r10d
  movss  xmm1,[rcx+DRWTAPE.offset]               ; der Rest von offset, auch bei negativem ab 0
  ucomiss xmm1,xmm1
  jp     .done
  minss  xmm1,[drw_longest]
  maxss  xmm1,[drw_bounds+16]
  cvtss2sd xmm1,xmm1
  movaps xmm3,xmm1
  divsd  xmm3,xmm0
  cvttsd2si rax,xmm3
  cvtsi2sd xmm3,rax
  mulsd  xmm3,xmm0
  subsd  xmm1,xmm3
  comisd xmm1,xmm2
  jae    .positive
  addsd  xmm1,xmm0
.positive:
  cvtsd2ss xmm1,xmm1
  movss  [rdx+DRWITEM.dash.offset],xmm1
.done:
  ret
endp

; Rechnet eine Kante in Pixel ab der Ecke des Controls um.
; Eingabe: value = FLOAT ab dieser Ecke, base = ihre logische Lage, origin = dieselbe in Pixeln
; Ausgabe: eax, zerstört: xmm0, xmm1
func drw_Edge, tape:i, value:l, base:l, origin:l
  movd   xmm0,edx
  cvtss2sd xmm0,xmm0
  cvtsi2sd xmm1,r8d
  addsd  xmm0,xmm1
  cvtsi2sd xmm1,[rcx+DRWTAPE.dpi]
  mulsd  xmm0,xmm1
  addsd  xmm0,[drw_round]
  divsd  xmm0,[drw_unit]
  minsd  xmm0,[drw_most]                         ; MINSD liefert die Grenze, wenn es keine Zahl ist
  maxsd  xmm0,[drw_least]
  cvttsd2si eax,xmm0
  cvtsi2sd xmm1,eax
  comisd xmm0,xmm1
  jae    .floor
  dec    eax
.floor:
  sub    eax,r9d
  ret
endp

; Setzt left bis bottom eines Eintrags. Eingabe: x bis height = FLOAT, zerstört: flüchtige Register
func drw_Place uses rbx rsi, tape:i, item:i, x:l, y:l, width:l, height:l
  mov    rbx,[tape]
  mov    rsi,[item]
  fastcall drw_Edge,rbx,[x],[rbx+DRWTAPE.x],[rbx+DRWTAPE.left]
  mov    [rsi+DRWITEM.left],eax
  fastcall drw_Edge,rbx,[y],[rbx+DRWTAPE.y],[rbx+DRWTAPE.top]
  mov    [rsi+DRWITEM.top],eax
  movss  xmm0,[x]
  addss  xmm0,[width]
  movd   edx,xmm0
  fastcall drw_Edge,rbx,edx,[rbx+DRWTAPE.x],[rbx+DRWTAPE.left]
  mov    [rsi+DRWITEM.right],eax
  movss  xmm0,[y]
  addss  xmm0,[height]
  movd   edx,xmm0
  fastcall drw_Edge,rbx,edx,[rbx+DRWTAPE.y],[rbx+DRWTAPE.top]
  mov    [rsi+DRWITEM.bottom],eax
  ret
endp

; Rechnet eine Länge in Pixel um, gerundet und nicht negativ. Eingabe: value = FLOAT
; Ausgabe: eax, zerstört: xmm0, xmm1
func drw_Size, tape:i, value:l
  movd   xmm0,edx
  mulss  xmm0,[rcx+DRWTAPE.scale]
  xorps  xmm1,xmm1
  maxss  xmm0,xmm1                               ; auch 0, wenn es keine Zahl ist
  minss  xmm0,[drw_longest]
  addss  xmm0,[drw_half]
  cvttss2si eax,xmm0
  ret
endp

; Ebenso die Dicke einer Linie, mindestens ein Pixel
func drw_Line, tape:i, value:l
  fastcall drw_Size,rcx,edx
  cmp    eax,1
  adc    eax,0
  ret
endp

; Macht aus AUI_TEXT_... die Flags für txt_LayoutCreate. Ausgabe: eax, zerstört: rcx
func drw_Style, flags:l
  mov    eax,ecx
  and    eax,TXT_RIGHT+TXT_CENTER+TXT_WRAP
  or     eax,TXT_ELLIPSIS
  test   ecx,AUI_TEXT_TOP
  jnz    .top
  test   ecx,AUI_TEXT_BOTTOM
  jnz    .bottom
  or     eax,TXT_MIDDLE
  ret
.bottom:
  or     eax,TXT_BOTTOM
  ret
.top:
  or     eax,TXT_TOP
  ret
endp

; Eingabe: size = FLOAT, flags = AUI_TEXT_...
; Ausgabe: rax = TXTFONT, gilt nur bis zum nächsten Aufruf, bei Fehler 0 mit Fehlercode
; Zerstört: flüchtige Register
func drw_Font uses rbx, tape:i, size:l, flags:l
  mov    rbx,[tape]
  fastcall fnt_Size,edx
  mov    edx,eax
  mov    r8d,[flags]
  and    r8d,AUI_TEXT_BOLD
  setnz  r8b
  mov    rcx,[rbx+DRWTAPE.font]
  test   rcx,rcx
  jnz    .own
  lea    rcx,[fnt_usual]
.own:
  fastcall fnt_Sized,rcx,edx,r8d,[rbx+DRWTAPE.dpi]
  ret
endp

; Platz am Ende eines Puffers, danach zählt er als benutzt.
; Eingabe: bytes <= 512, Ausgabe: rax = Adresse, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func drw_Space uses rbx rsi rdi, buffer:i, bytes:l
  mov    rbx,[buffer]
  mov    eax,[rbx+DRWBUFFER.used]
  add    eax,[bytes]
  cmp    eax,[rbx+DRWBUFFER.size]
  jbe    .fits
  mov    eax,[rbx+DRWBUFFER.size]
  add    eax,eax
  jnz    .sized
  mov    eax,512
.sized:
  cmp    eax,DRW_BYTES
  ja     .full
  mov    dword [buffer],eax
  fastcall mem_Alloc,rax
  test   rax,rax
  jz     .failed
  mov    rsi,[rbx+DRWBUFFER.data]
  mov    rdi,rax
  mov    ecx,[rbx+DRWBUFFER.used]
  rep    movsb
  mov    rcx,[rbx+DRWBUFFER.data]
  mov    [rbx+DRWBUFFER.data],rax
  mov    eax,dword [buffer]
  mov    [rbx+DRWBUFFER.size],eax
  fastcall mem_Free,rcx
.fits:
  mov    eax,[rbx+DRWBUFFER.used]
  mov    ecx,[bytes]
  add    [rbx+DRWBUFFER.used],ecx
  add    rax,[rbx+DRWBUFFER.data]
  ret
.full:
  fastcall core_Fail,AUI_ERROR_OUT_OF_MEMORY
.failed:
  xor    eax,eax
  ret
endp

; Beginnt einen Pfad von vorn, der Speicher bleibt. Zerstört: nichts
func drw_Clear, path:i
  mov    [rcx+DRWPATH.points.used],0
  mov    [rcx+DRWPATH.commands.used],0
  mov    [rcx+DRWPATH.done],0
  ret
endp

; Gibt den Speicher eines Pfads frei. Zerstört: flüchtige Register
func drw_PathFree uses rbx, path:i
  mov    rbx,rcx
  fastcall mem_Free,[rbx+DRWPATH.points.data]
  fastcall mem_Free,[rbx+DRWPATH.commands.data]
  ret
endp

; Hat der Pfad schon einen Teil, an dem es weitergeht? Ausgabe: eax = 1 oder 0, zerstört: rcx
func drw_IsOpen, path:i
  xor    eax,eax
  cmp    [rcx+DRWPATH.done],0
  jne    .done
  cmp    [rcx+DRWPATH.commands.used],0
  setne  al
.done:
  ret
endp

; Hängt ein Kommando ohne Punkte an. Schließen geht erst, wenn etwas da ist.
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode und leerem Pfad, zerstört: flüchtige Register
func drw_Command, tape:i, path:i, command:l
  cmp    [rdx+DRWPATH.done],0
  je     .open
  fastcall drw_Clear,[path]
.open:
  mov    rcx,[path]
  cmp    [command],PTH_CLOSE
  jne    .append
  cmp    [rcx+DRWPATH.commands.used],0
  je     .done
.append:
  add    rcx,DRWPATH.commands
  fastcall drw_Space,rcx,1
  test   rax,rax
  jz     .failed
  mov    ecx,[command]
  mov    [rax],cl
.done:
  mov    eax,1
  ret
.failed:
  fastcall drw_Clear,[path]
  mov    rcx,[tape]
  mov    [rcx+DRWTAPE.failed],1
  ret
endp

; Hängt ein Kommando mit einem Punkt an, das erste ist immer PTH_MOVE.
; Eingabe: x, y = FLOAT, Ausgabe und zerstört wie bei drw_Command
func drw_Point uses rbx, tape:i, path:i, command:l, x:l, y:l
  mov    rbx,[path]
  fastcall drw_IsOpen,rbx
  mov    r8d,[command]
  test   eax,eax
  cmovz  r8d,eax
  assert PTH_MOVE = 0
  fastcall drw_Command,[tape],rbx,r8d
  test   eax,eax
  jz     .failed
  fastcall drw_Put,[tape],rbx,[x],[y]
.failed:
  ret
endp

; Hängt nur einen Punkt an, sonst wie drw_Point
func drw_Put, tape:i, path:i, x:l, y:l
  mov    rcx,[path]
  add    rcx,DRWPATH.points
  fastcall drw_Space,rcx,8
  mov    rdx,[tape]
  test   rax,rax
  jz     .failed
  movss  xmm0,[x]
  mulss  xmm0,[rdx+DRWTAPE.scale]
  addss  xmm0,[rdx+DRWTAPE.shift_x]
  movss  [rax],xmm0
  movss  xmm0,[y]
  mulss  xmm0,[rdx+DRWTAPE.scale]
  addss  xmm0,[rdx+DRWTAPE.shift_y]
  movss  [rax+4],xmm0
  mov    eax,1
  ret
.failed:
  mov    [rdx+DRWTAPE.failed],1
  fastcall drw_Clear,[path]
  xor    eax,eax
  ret
endp

; Hängt einen Bogen an, je Viertelkreis eine Kurve. Alle Zahlen sind FLOAT, Winkel wie bei PathArc.
; Ausgabe und zerstört wie bei drw_Command
func drw_Arc uses rbx rsi rdi, tape:i, path:i, x:l, y:l, radius:l, start:l, sweep:l
  locals
    .step   dd ?                                 ; Grad je Kurve
    .reach  dd ?                                 ; Abstand der Kontrollpunkte
    .angle  dd ?
    .sine   dd ?
    .cosine dd ?
    .point  rd 2                                 ; Punkt auf dem Kreis
    .before rd 2                                 ; Kontrollpunkt am Anfang der Kurve
  endl
  mov    rbx,[path]
  movss  xmm0,[start]
  minss  xmm0,[drw_far]
  maxss  xmm0,[drw_far+4]
  movss  [start],xmm0
  movss  xmm0,[sweep]
  minss  xmm0,[drw_whole]
  maxss  xmm0,[drw_whole+4]
  movd   eax,xmm0
  and    eax,7FFFFFFFh
  movd   xmm1,eax
  divss  xmm1,[drw_quarter]
  cvttss2si esi,xmm1                             ; esi = Kurven, aufgerundet
  cvtsi2ss xmm2,esi
  comiss xmm1,xmm2
  je     .counted
  inc    esi
.counted:
  test   esi,esi
  jnz    .some
  inc    esi
.some:
  cvtsi2ss xmm1,esi
  divss  xmm0,xmm1
  movss  [.step],xmm0
  fld    [.step]                                 ; 4/3 * tan(Schritt / 4) * Radius
  fdiv   [knb_degrees]
  fmul   [drw_part]
  fptan
  fstp   st0
  fmul   [drw_reach]
  fmul   [radius]
  fstp   [.reach]
  xor    edi,edi
.next:
  cvtsi2ss xmm0,edi
  mulss  xmm0,[.step]
  addss  xmm0,[start]
  movss  [.angle],xmm0
  fld    [.angle]
  fdiv   [knb_degrees]
  fsincos
  fstp   [.cosine]
  fstp   [.sine]
  movss  xmm0,[.sine]
  mulss  xmm0,[radius]
  addss  xmm0,[x]
  movss  [.point],xmm0
  movss  xmm0,[y]
  movss  xmm1,[.cosine]
  mulss  xmm1,[radius]
  subss  xmm0,xmm1
  movss  [.point+4],xmm0
  test   edi,edi
  jnz    .curve
  mov    r8d,PTH_LINE
  mov    eax,[rbx+DRWPATH.commands.used]
  test   eax,eax
  jz     .begin
  mov    rcx,[rbx+DRWPATH.commands.data]
  cmp    byte [rcx+rax-1],PTH_CLOSE
  jne    .begin
  mov    r8d,PTH_MOVE                            ; der vorige Teil ist fertig
.begin:
  fastcall drw_Point,[tape],rbx,r8d,[.point],[.point+4]
  jmp    .added
.curve:
  fastcall drw_Point,[tape],rbx,PTH_CUBIC,[.before],[.before+4]
  test   eax,eax
  jz     .failed
  movss  xmm0,[.cosine]
  mulss  xmm0,[.reach]
  movss  xmm1,[.point]
  subss  xmm1,xmm0
  movd   r8d,xmm1
  movss  xmm0,[.sine]
  mulss  xmm0,[.reach]
  movss  xmm1,[.point+4]
  subss  xmm1,xmm0
  movd   r9d,xmm1
  fastcall drw_Put,[tape],rbx,r8d,r9d
  test   eax,eax
  jz     .failed
  fastcall drw_Put,[tape],rbx,[.point],[.point+4]
.added:
  test   eax,eax
  jz     .failed
  movss  xmm0,[.cosine]
  mulss  xmm0,[.reach]
  addss  xmm0,[.point]
  movss  [.before],xmm0
  movss  xmm0,[.sine]
  mulss  xmm0,[.reach]
  addss  xmm0,[.point+4]
  movss  [.before+4],xmm0
  inc    edi
  cmp    edi,esi
  jbe    .next
  mov    eax,1
.failed:
  ret
endp

; Macht aus einem Pfad einen Eintrag, der Pfad bleibt.
; Eingabe: width = FLOAT, Dicke der Linie, 0 = Fläche, cap = PTH_BUTT oder PTH_ROUND
; styled = 1: mit Verlauf und Muster der Aufzeichnung
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func drw_PathItem uses rbx rsi rdi r12 r13 r14, tape:i, path:i, color:l, width:l, cap:l, styled:l
  mov    rbx,[path]
  mov    r12d,[rbx+DRWPATH.points.used]
  test   r12d,r12d
  jz     .done
  xor    r13d,r13d                               ; r13d, r14d = Bytes für das Muster und für den Verlauf
  xor    r14d,r14d
  cmp    [styled],0
  je     .sized
  mov    rax,[tape]
  cmp    [rax+DRWTAPE.blend],0
  je     .no_blend
  mov    r14d,DRW_BLEND
.no_blend:
  cmp    [width],0
  je     .sized
  mov    r13d,[rax+DRWTAPE.dashes.used]
.sized:
  lea    r9d,[r12+r13]
  add    r9d,r14d
  add    r9d,[rbx+DRWPATH.commands.used]
  fastcall drw_Add,[tape],DRW_PATH,[color],r9d
  test   rax,rax
  jz     .failed
  mov    rdx,rax
  lea    rdi,[rdx+sizeof.DRWITEM]
  mov    rsi,[rbx+DRWPATH.points.data]
  mov    ecx,r12d
  rep    movsb
  add    rdi,r14
  mov    rax,[tape]
  mov    rsi,[rax+DRWTAPE.dashes.data]
  mov    ecx,r13d
  rep    movsb
  mov    [rdx+DRWITEM.data],rdi
  mov    rsi,[rbx+DRWPATH.commands.data]
  mov    ecx,[rbx+DRWPATH.commands.used]
  mov    [rdx+DRWITEM.count],ecx
  rep    movsb
  mov    eax,[cap]
  mov    [rdx+DRWITEM.cap],eax
  mov    rbx,rdx
  test   r13d,r13d
  jz     .no_dash
  lea    r8,[rbx+r12+sizeof.DRWITEM]
  add    r8,r14
  fastcall drw_SetDash,[tape],rbx,r8
.no_dash:
  test   r14d,r14d
  jz     .no_colors
  lea    r8,[rbx+r12+sizeof.DRWITEM]
  fastcall drw_SetBlend,[tape],rbx,r8
.no_colors:
  mov    rdx,rbx
  mov    rax,[tape]
  movss  xmm0,[width]
  mulss  xmm0,[rax+DRWTAPE.scale]
  mulss  xmm0,[drw_half]
  movss  [rdx+DRWITEM.half],xmm0

  ; Umriss aller Punkte, die Kurven liegen darin. Steht eine Zahl im ersten Operanden, die keine ist, liefern
  ; MINPS und MAXPS den zweiten
  lea    rsi,[rdx+sizeof.DRWITEM]
  shr    r12d,3
  movaps xmm1,dqword [drw_bounds]
  movaps xmm2,dqword [drw_bounds+16]
.point:
  movq   xmm3,[rsi]
  movaps xmm4,xmm3
  minps  xmm3,xmm1
  movaps xmm1,xmm3
  maxps  xmm4,xmm2
  movaps xmm2,xmm4
  add    rsi,8
  dec    r12d
  jnz    .point
  addss  xmm0,[drw_one]                          ; dazu ein Pixel für die geglättete Kante
  pshufd xmm0,xmm0,0
  subps  xmm1,xmm0
  addps  xmm2,xmm0
  maxps  xmm1,dqword [drw_bounds+16]             ; -2^28
  minps  xmm2,dqword [drw_bounds]
  cvtps2dq xmm1,xmm1
  cvtps2dq xmm2,xmm2
  movq   qword [rdx+DRWITEM.left],xmm1
  movq   qword [rdx+DRWITEM.right],xmm2
.done:
  mov    eax,1
.failed:
  ret
endp

; Übernimmt fertige Pixel von Bildern aus der vorigen Aufzeichnung, sonst entstünde ein Foto bei jeder Änderung des Controls
; neu. Ob sie noch stimmen, prüft pic_Draw.
; Eingabe: item, old = erster DRWITEM oder 0, zerstört: rax, rcx, rdx, r8-r10
func drw_Keep, item:i, old:i
.next:
  test   rcx,rcx
  jz     .done
  cmp    [rcx+DRWITEM.type],DRW_PICTURE
  jne    .step
  mov    r8,[rcx+DRWITEM.data]
  mov    r9d,DRW_NEAR
  mov    rax,rdx                                 ; rdx = ab hier ist die alte Liste noch nicht verbraucht
.look:
  test   rax,rax
  jz     .step
  cmp    [rax+DRWITEM.type],DRW_PICTURE
  jne    .other
  cmp    [rax+DRWITEM.data],r8
  jne    .other
  mov    r10,[rax+DRWITEM.raster]
  mov    [rax+DRWITEM.raster],0
  mov    [rcx+DRWITEM.raster],r10
  mov    rdx,[rax+DRWITEM.next]
  jmp    .step
.other:
  mov    rax,[rax+DRWITEM.next]
  dec    r9d
  jnz    .look
.step:
  mov    rcx,[rcx+DRWITEM.next]
  jmp    .next
.done:
  ret
endp

; Gibt eine Liste frei. Eingabe: item = erster DRWITEM oder 0, zerstört: flüchtige Register
func drw_Free uses rbx rsi, item:i
  mov    rbx,[item]
.next:
  test   rbx,rbx
  jz     .done
  mov    rsi,[rbx+DRWITEM.next]
  cmp    [rbx+DRWITEM.type],DRW_TEXT
  jne    .no_text
  fastcall txt_LayoutFree,[rbx+DRWITEM.data]
.no_text:
  cmp    [rbx+DRWITEM.type],DRW_PICTURE
  jne    .no_picture
  fastcall mem_Free,[rbx+DRWITEM.raster]
  fastcall pic_Release,[rbx+DRWITEM.data]
.no_picture:
  fastcall mem_Free,rbx
  mov    rbx,rsi
  jmp    .next
.done:
  ret
endp

; --- Malen ---

; Malt eine Liste. Den Clip stellt win_Paint danach wieder her.
; Eingabe: item = erster DRWITEM oder 0, x, y = Ecke des Controls in Pixeln der View
; Zerstört: flüchtige Register
func drw_Play uses rbx rsi rdi r12 r13 r14, item:i, canvas:i, x:l, y:l
  locals
    .clip  rd 4
    .paint GFXPAINT
  endl
  mov    rbx,[item]
  mov    rsi,[canvas]
  movups xmm0,dqword [rsi+GFXCANVAS.clip_left]
  movups dqword [.clip],xmm0
.next:
  test   rbx,rbx
  jz     .done
  mov    edi,[rbx+DRWITEM.left]                  ; edi, r12d = Ecke, r13d, r14d = Größe
  mov    r13d,[rbx+DRWITEM.right]
  sub    r13d,edi
  add    edi,[x]
  mov    r12d,[rbx+DRWITEM.top]
  mov    r14d,[rbx+DRWITEM.bottom]
  sub    r14d,r12d
  add    r12d,[y]
  mov    ecx,[rbx+DRWITEM.type]
  cmp    ecx,DRW_CLIP
  je     .set_clip
  cmp    ecx,DRW_TEXT                            ; der kann über seinen Kasten hinausragen
  je     .text
  mov    eax,edi                                 ; was der Streifen nicht zeigt, kostet keine Zeit
  cmp    eax,[rsi+GFXCANVAS.clip_right]
  jge    .step
  add    eax,r13d
  cmp    eax,[rsi+GFXCANVAS.clip_left]
  jle    .step
  mov    eax,r12d
  cmp    eax,[rsi+GFXCANVAS.clip_bottom]
  jge    .step
  add    eax,r14d
  cmp    eax,[rsi+GFXCANVAS.clip_top]
  jle    .step
  mov    eax,[rsi+GFXCANVAS.clip_left]
  cmp    eax,[rsi+GFXCANVAS.clip_right]
  jge    .step
  mov    eax,[rsi+GFXCANVAS.clip_top]
  cmp    eax,[rsi+GFXCANVAS.clip_bottom]
  jge    .step
  cmp    ecx,DRW_PATH
  je     .path
  ja     .picture
  mov    [.paint.type],GFX_SOLID
  mov    eax,[rbx+DRWITEM.color]
  mov    [.paint.color1],eax
  fastcall gfx_Shape,rsi,edi,r12d,r13d,r14d,[rbx+DRWITEM.radius],[rbx+DRWITEM.line],addr .paint
  jmp    .step
.path:
  fastcall drw_PlayPath,rbx,rsi,[x],[y]
  jmp    .step
.picture:
  lea    rcx,[rbx+DRWITEM.raster]
  fastcall pic_Draw,rcx,[rbx+DRWITEM.data],rsi,edi,r12d,r13d,r14d,[rbx+DRWITEM.color],[rbx+DRWITEM.radius]
  jmp    .step
.text:
  cmp    [rbx+DRWITEM.data],0                    ; dafür hat der Speicher nicht gereicht
  je     .step
  fastcall txt_Draw,rsi,[rbx+DRWITEM.data],edi,r12d,[rbx+DRWITEM.color]
  jmp    .step
.set_clip:
  movups xmm0,dqword [.clip]
  movups dqword [rsi+GFXCANVAS.clip_left],xmm0
  xor    eax,eax
  test   r13d,r13d
  cmovs  r13d,eax
  test   r14d,r14d
  cmovs  r14d,eax
  fastcall gfx_ClipIntersect,rsi,edi,r12d,r13d,r14d
.step:
  mov    rbx,[rbx+DRWITEM.next]
  jmp    .next
.done:
  ret
endp

; Malt einen Pfad. Eingabe wie bei drw_Play, zerstört: flüchtige Register
func drw_PlayPath uses rbx, item:i, canvas:i, x:l, y:l
  locals
    .pth    PTH
    .stroke PTHSTROKE
    .paint  PTHPAINT
    .draw   PICDRAW
    .dashed dd ?                                 ; 1 = .pth enthält gerade Striche statt des Pfads
  endl
  mov    rbx,[item]
  fastcall pth_Begin,addr .pth,[canvas]
  mov    eax,256.0
  mov    [.pth.matrix],eax
  mov    [.pth.matrix+12],eax
  movd   xmm1,eax
  cvtsi2ss xmm0,[x]
  mulss  xmm0,xmm1
  movss  [.pth.matrix+16],xmm0
  cvtsi2ss xmm0,[y]
  mulss  xmm0,xmm1
  movss  [.pth.matrix+20],xmm0
  xor    eax,eax
  mov    [.dashed],eax
  cmp    [rbx+DRWITEM.dash.count],eax
  setne  byte [.pth.fine]
  lea    r9,[rbx+sizeof.DRWITEM]
  fastcall pth_Flatten,addr .pth,[rbx+DRWITEM.data],[rbx+DRWITEM.count],r9
  mov    eax,[rbx+DRWITEM.half]
  test   eax,eax
  jz     .fill
  mov    [.stroke.half],eax
  mov    [.stroke.miter],1.0
  mov    eax,[rbx+DRWITEM.cap]
  mov    [.stroke.cap],eax
  mov    [.stroke.join],PTH_ROUND
  cmp    [rbx+DRWITEM.dash.count],0
  je     .solid
  fastcall pth_Dash,addr .pth,addr rbx+DRWITEM.dash
  mov    [.dashed],eax
.solid:
  fastcall pth_StrokeEdges,addr .pth,addr .stroke
  jmp    .render
.fill:
  fastcall pth_FillEdges,addr .pth
.render:
  cmp    [rbx+DRWITEM.paint],0
  jne    .blend
  mov    [.paint.type],PTH_SOLID
  mov    eax,[rbx+DRWITEM.color]
  mov    [.paint.color],eax
  fastcall pth_Render,addr .pth,PTH_NONZERO,addr .paint
  jmp    .drawn
.blend:
  mov    [.draw.scale],1.0
  cvtsi2ss xmm0,[x]
  movss  [.draw.x],xmm0
  cvtsi2ss xmm0,[y]
  movss  [.draw.y],xmm0
  mov    [.draw.plain],0
  fastcall pic_Fill,addr .draw,addr .pth,PTH_NONZERO,[rbx+DRWITEM.paint]
.drawn:
  cmp    [.dashed],0
  je     .whole
  fastcall pth_Undash,addr .pth
.whole:
  fastcall pth_End,addr .pth
  ret
endp

postpone
{
section '.data' data readable writeable align 16

drw_bounds  dd 268435456.0,268435456.0,268435456.0,268435456.0 ; 2^28, weiter hinaus gibt es nichts zu zeichnen
            dd -268435456.0,-268435456.0,-268435456.0,-268435456.0
drw_tape    dq 0                                 ; DRWTAPE, solange ein eigenes Control zeichnet
drw_round   dq 4800.0                            ; WIN_DPI/2
drw_unit    dq 9600.0
drw_most    dq 268435456.0
drw_least   dq -268435456.0
drw_finest  dq 0.01                              ; Pixel: weniger Lücke im Muster ist nicht zu sehen
drw_far     dd 1000000.0,-1000000.0
drw_whole   dd 360.0,-360.0
drw_quarter dd 90.0
drw_part    dd 0.25
drw_reach   dd 1.3333333
drw_half    dd 0.5
drw_one     dd 1.0
drw_little  dd 0.02
drw_longest dd 268435456.0
assert WIN_DPI = 9600 & WIN_MAX <= 1 shl 28
}
