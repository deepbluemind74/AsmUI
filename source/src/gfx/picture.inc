; gfx/picture.inc - Bilder aus Formen, in jeder Größe scharf, und Fotos
;
; Ein Bild ist eine Liste von Formen in eigenen Einheiten. src\AsmUI_Svg.pbi liest die Datei und baut die
; Liste mit PictureCreate und PictureAdd auf. Das Handle ist nur der Weg nach außen: Die Daten
; (PICDATA) zählen ihre Benutzer und bleiben, solange noch ein Control sie zeigt.
;
; Ein Foto aus photo.inc hat statt der Formen fertige Pixel, scale.inc bringt sie auf die Größe.
;
; Gezeichnet wird ein Bild je Größe nur einmal, danach liegen seine Pixel im PICRASTER des Controls.
;
; Farben des Designs (PIC_THEME) stehen erst beim Zeichnen fest. theme.inc legt sie nach pic_colors und zählt
; pic_epoch weiter, dann gelten fertige Pixel solcher Bilder nicht mehr.

PIC_POINTS_MAX = 1000000                         ; Punkte und Kommandos eines Bildes
PIC_DEPTH_MAX  = 16                              ; so tief lassen sich Ebenen schachteln
PIC_RASTER_MAX = 1 shl 24                        ; Pixel, die ein PICRASTER höchstens hat
PIC_DASHES_MAX = 256                             ; Striche und Lücken im Muster einer Kontur

PIC_SHAPE = 0                                    ; PICSHAPE.type
PIC_LAYER = 1                                    ; bis PIC_END gemeinsam auf einer Ebene mit opacity
PIC_END   = 2

PIC_NONE    = 0                                  ; PICPAINT.type
PIC_SOLID   = 1
PIC_CURRENT = 2                                  ; Farbe des Controls, von color zählt nur das Alpha
PIC_THEME   = 3                                  ; Farbe des Designs, color = Alpha und Stelle in pic_colors
PIC_LINEAR  = 4                                  ; ab hier Verläufe, colors zeigt auf PIC_TABLE Bytes
PIC_RADIAL  = 5
PIC_LINEAR_STOPS = 6                             ; dasselbe, nur stehen dort color PICSTOP statt fertiger Farben
PIC_RADIAL_STOPS = 7
assert PIC_LINEAR-3 = PTH_LINEAR & PIC_RADIAL-3 = PTH_RADIAL & PIC_RADIAL_STOPS-5 = PTH_RADIAL

PIC_TABLE = 1024
PIC_STOPS = 64                                   ; so viele passen hinein
PIC_ROLES = 8                                    ; Farben des Designs, Reihenfolge wie AUI_PALETTE_...
PIC_SOLID_FROM = 128                             ; siehe PICDRAW.plain

BRD_LEFT   = 1                                   ; Ränder in PICSHAPE.edges und BOARDITEM.edges
BRD_RIGHT  = 2
BRD_TOP    = 4
BRD_BOTTOM = 8
BRD_CENTER = 16                                  ; nur in PICSHAPE: rückt als Ganzes um die Hälfte mit, waagerecht
BRD_MIDDLE = 32                                  ; und senkrecht

struct PICPAINT
  type   dd ?
  color  dd ?
  colors dq ?                                    ; bei Verläufen 256 Farben 0xAARRGGBB
  matrix rd 6                                    ; Bild -> Verlauf
ends

; Eine Stelle in einem Verlauf, sie sind aufsteigend sortiert
struct PICSTOP
  offset dd ?                                    ; 0 bis 1
  type   dd ?                                    ; PIC_SOLID, PIC_CURRENT oder PIC_THEME
  color  dd ?                                    ; wie in PICPAINT
         dd ?
ends
assert PIC_STOPS*sizeof.PICSTOP = PIC_TABLE

; Eine Form, so kommt sie auch von src\AsmUI_Svg.pbi. Kommandos und Punkte siehe path.inc
struct PICSHAPE
  type     dd ?
  rule     dd ?                                  ; 0 = PTH_NONZERO, 1 = PTH_EVENODD
  matrix   rd 6                                  ; Pfad -> Bild
  clip     rd 4                                  ; links, oben, rechts, unten im Bild
  opacity  dd ?                                  ; nur PIC_LAYER
  behind   dd ?                                  ; 1 = Kontur unter der Fläche
  edges    dd ?                                  ; BRD_...: Ränder, an denen sie auf einem Brett haftet.
           dd ?                                  ; Haftet sie rechts oder unten, ist matrix die Einheitsmatrix
  box      rd 4                                  ; links, oben, rechts, unten: was dabei als Ganzes wächst
  fill     PICPAINT
  stroke   PICPAINT
  line     PTHSTROKE
  command_count dd ?
  point_count   dd ?
  commands dq ?
  points   dq ?
  dash     PTHDASH                               ; Kontur gestrichelt, wenn count nicht 0 ist
ends

struct PICITEM
  next  dq ?
  shape PICSHAPE                                 ; Zeiger darin zeigen hinter diese Struktur
ends

struct PICDATA
  users  dd ?
  depth  dd ?                                    ; offene Ebenen
  points dd ?                                    ; Punkte und Kommandos bisher
  width  dd ?
  height dd ?
  themed dd ?                                    ; 1 = enthält Farben des Designs
  first  dq ?
  last   dq ?
  photo  dq ?                                    ; PICPHOTO statt der Formen oder 0
ends

; Ein Foto, seine Pixel direkt dahinter: vormultipliziert, ohne Lücke zwischen den Zeilen, die erste oben
struct PICPHOTO
  width  dd ?
  height dd ?
         rd 2
ends

struct PICTURE
  base OBJECT
  data dq ?
ends

; Fertige Pixel, vormultipliziert, direkt dahinter
struct PICRASTER
  width  dd ?
  height dd ?
  color  dd ?
  epoch  dd ?                                    ; pic_epoch
ends

; Was beim Zeichnen für alle Formen gleich ist
struct PICDRAW
  scale dd ?
  x     dd ?                                     ; linke obere Ecke des Bildes in Pixeln
  y     dd ?
  color dd ?
  extra rd 2                                     ; Brett: so viel breiter und höher als das Bild, in dessen
                                                 ; Einheiten
  plain dd ?                                     ; 1 = hoher Kontrast: Nur PIC_CURRENT und PIC_THEME sind zu
ends                                             ; sehen, ab halber Deckkraft (PIC_SOLID_FROM) ganz, sonst gar nicht

; --- Öffentlich ---

; Nur für das Modul AUISvg: beginnt ein leeres Bild.
; Eingabe: width, height > 0 in Einheiten des Bildes, Ausgabe: Handle, bei Fehler 0
api PictureCreate:i uses rbx, width:f, height:f
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall obj_Create,addr pic_class,sizeof.PICTURE
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall mem_Alloc,sizeof.PICDATA
  test   rax,rax
  jz     .no_data
  mov    [rbx+PICTURE.data],rax
  mov    [rax+PICDATA.users],1
  mov    ecx,[width]
  mov    [rax+PICDATA.width],ecx
  mov    ecx,[height]
  mov    [rax+PICDATA.height],ecx
  mov    rax,[rbx+OBJECT.handle]
  ret
.no_data:
  fastcall obj_Free,[rbx+OBJECT.handle]
  xor    eax,eax
.failed:
  ret
endp

; Nur für das Modul AUISvg: hängt eine Form an. Alles, worauf shape zeigt, wird kopiert.
; Ausgabe: 1, bei Fehler 0
api PictureAdd:l uses rbx rsi rdi r12 r13, picture:i, shape:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall obj_Get,[picture],addr pic_class
  test   rax,rax
  jz     .failed
  mov    rbx,[rax+PICTURE.data]
  mov    rsi,[shape]
  mov    eax,[rsi+PICSHAPE.type]
  cmp    eax,PIC_LAYER
  jb     .shape
  je     .layer
  cmp    [rbx+PICDATA.depth],0
  je     .invalid
  dec    [rbx+PICDATA.depth]
  jmp    .counted
.layer:
  cmp    [rbx+PICDATA.depth],PIC_DEPTH_MAX
  jae    .too_big
  inc    [rbx+PICDATA.depth]
.counted:
  mov    [rsi+PICSHAPE.command_count],0
  mov    [rsi+PICSHAPE.point_count],0
  mov    [rsi+PICSHAPE.dash.count],0
  jmp    .size

.shape:                                          ; genau so viele Punkte, wie die Kommandos brauchen
  mov    ecx,[rsi+PICSHAPE.command_count]
  test   ecx,ecx
  jle    .invalid
  cmp    ecx,PIC_POINTS_MAX
  ja     .too_big
  mov    rdx,[rsi+PICSHAPE.commands]
  cmp    byte [rdx],PTH_MOVE
  jne    .invalid
  lea    r9,[pic_points]
  xor    r8d,r8d
.command:
  movzx  eax,byte [rdx]
  cmp    eax,PTH_CLOSE
  ja     .invalid
  movzx  eax,byte [r9+rax]
  add    r8d,eax
  inc    rdx
  dec    ecx
  jnz    .command
  cmp    r8d,[rsi+PICSHAPE.point_count]
  jne    .invalid
  lea    rcx,[rsi+PICSHAPE.fill]
  fastcall pic_Check,rcx
  mov    r12d,eax
  lea    rcx,[rsi+PICSHAPE.stroke]
  fastcall pic_Check,rcx
  or     r12d,eax                                ; Bit 0 = Farben des Designs, Bit 1 = ungültig
  test   r12d,2
  jnz    .invalid
  lea    rcx,[rsi+PICSHAPE.dash]
  fastcall pic_CheckDash,rcx
  test   eax,eax
  jz     .invalid
  or     [rbx+PICDATA.themed],r12d
.size:
  mov    eax,[rsi+PICSHAPE.command_count]
  add    eax,[rsi+PICSHAPE.point_count]
  add    eax,[rsi+PICSHAPE.dash.count]
  inc    eax                                     ; leere Ebenen sind auch nicht umsonst
  add    eax,[rbx+PICDATA.points]
  cmp    eax,PIC_POINTS_MAX
  ja     .too_big
  mov    r13d,eax

  mov    ecx,[rsi+PICSHAPE.point_count]
  lea    rcx,[rcx*8+sizeof.PICITEM]
  mov    eax,[rsi+PICSHAPE.dash.count]           ; gerade, die Bytes danach bleiben ausgerichtet
  lea    rcx,[rcx+rax*4]
  mov    eax,[rsi+PICSHAPE.command_count]
  add    rcx,rax
  lea    rax,[rcx+PIC_TABLE]
  cmp    [rsi+PICSHAPE.fill.type],PIC_LINEAR
  cmovae rcx,rax
  lea    rax,[rcx+PIC_TABLE]
  cmp    [rsi+PICSHAPE.stroke.type],PIC_LINEAR
  cmovae rcx,rax
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .failed
  mov    r12,rax
  lea    rdi,[rax+PICITEM.shape]
  mov    ecx,sizeof.PICSHAPE/8
  rep    movsq
  lea    rdi,[r12+sizeof.PICITEM]
  mov    ecx,[r12+PICITEM.shape.point_count]     ; Punkte, Muster, Farben, dann die Bytes
  mov    rsi,[r12+PICITEM.shape.points]
  mov    [r12+PICITEM.shape.points],rdi
  rep    movsq
  mov    ecx,[r12+PICITEM.shape.dash.count]
  mov    rsi,[r12+PICITEM.shape.dash.lengths]
  mov    [r12+PICITEM.shape.dash.lengths],rdi
  rep    movsd
  cmp    [r12+PICITEM.shape.fill.type],PIC_LINEAR
  jb     .plain_fill
  mov    rsi,[r12+PICITEM.shape.fill.colors]
  mov    [r12+PICITEM.shape.fill.colors],rdi
  mov    ecx,PIC_TABLE/8
  rep    movsq
.plain_fill:
  cmp    [r12+PICITEM.shape.stroke.type],PIC_LINEAR
  jb     .plain_stroke
  mov    rsi,[r12+PICITEM.shape.stroke.colors]
  mov    [r12+PICITEM.shape.stroke.colors],rdi
  mov    ecx,PIC_TABLE/8
  rep    movsq
.plain_stroke:
  mov    ecx,[r12+PICITEM.shape.command_count]
  mov    rsi,[r12+PICITEM.shape.commands]
  mov    [r12+PICITEM.shape.commands],rdi
  rep    movsb

  mov    [rbx+PICDATA.points],r13d
  mov    rax,[rbx+PICDATA.last]
  mov    [rbx+PICDATA.last],r12
  test   rax,rax
  jz     .first
  mov    [rax+PICITEM.next],r12
  jmp    .added
.first:
  mov    [rbx+PICDATA.first],r12
.added:
  mov    eax,1
  ret
.invalid:
  fastcall core_Fail,AUI_ERROR_INVALID_SVG
  ret
.too_big:
  fastcall core_Fail,AUI_ERROR_PICTURE_TOO_BIG
.failed:
  ret
endp

; Prüft eine Farbe, denn beim Zeichnen greift sie in Tabellen.
; Ausgabe: eax = 1, wenn Farben des Designs darin sind, 2, wenn sie ungültig ist, sonst 0
; Zerstört: rax, rcx, rdx, r8
func pic_Check, paint:i
  mov    edx,[rcx+PICPAINT.type]
  cmp    edx,PIC_RADIAL_STOPS
  ja     .invalid
  mov    eax,[rcx+PICPAINT.color]
  cmp    edx,PIC_LINEAR_STOPS
  jae    .stops
  cmp    edx,PIC_THEME
  jne    .plain
  and    eax,0FFFFFFh
  cmp    eax,PIC_ROLES
  jae    .invalid
  mov    eax,1
  ret
.stops:
  lea    edx,[rax-1]
  cmp    edx,PIC_STOPS
  jae    .invalid
  mov    rcx,[rcx+PICPAINT.colors]
.stop:
  mov    r8d,[rcx+PICSTOP.type]
  dec    r8d
  cmp    r8d,PIC_THEME-1
  ja     .invalid
  jb     .next
  mov    r8d,[rcx+PICSTOP.color]
  and    r8d,0FFFFFFh
  cmp    r8d,PIC_ROLES
  jae    .invalid
.next:
  add    rcx,sizeof.PICSTOP
  dec    eax
  jnz    .stop
  mov    eax,1
  ret
.plain:
  xor    eax,eax
  ret
.invalid:
  mov    eax,2
  ret
endp

; Prüft das Muster einer gestrichelten Kontur: count gerade, alle Zahlen endlich und nicht negativ.
; Ausgabe: eax = 1 oder 0, zerstört: rcx, rdx, xmm0, xmm1, xmm2
func pic_CheckDash, dash:i
  mov    edx,[rcx+PTHDASH.count]
  test   edx,edx
  jz     .valid
  test   edx,1
  jnz    .invalid
  cmp    edx,PIC_DASHES_MAX
  ja     .invalid
  xorps  xmm1,xmm1
  movss  xmm2,[pic_dash_max]
  movss  xmm0,[rcx+PTHDASH.offset]
  comiss xmm0,xmm1
  jb     .invalid                                ; auch NaN
  comiss xmm0,xmm2
  ja     .invalid
  movss  xmm0,[rcx+PTHDASH.path]
  comiss xmm0,xmm1
  jb     .invalid
  comiss xmm0,xmm2
  ja     .invalid
  mov    rcx,[rcx+PTHDASH.lengths]
.length:
  movss  xmm0,[rcx]
  comiss xmm0,xmm1
  jb     .invalid
  comiss xmm0,xmm2
  ja     .invalid
  add    rcx,4
  dec    edx
  jnz    .length
.valid:
  mov    eax,1
  ret
.invalid:
  xor    eax,eax
  ret
endp

; Breite eines Fotos in Pixeln, bei einem SVG die Breite, die darin steht, in Pixeln bei 100 % Skalierung.
; Ausgabe: Breite, bei Fehler 0
api PictureWidth:f, picture:i
  fastcall pic_Get,[picture]
  xorps  xmm0,xmm0
  test   rax,rax
  jz     .failed
  movss  xmm0,[rax+PICDATA.width]
.failed:
  ret
endp

; Höhe eines Fotos in Pixeln, bei einem SVG die Höhe, die darin steht, in Pixeln bei 100 % Skalierung.
; Ausgabe: Höhe, bei Fehler 0
api PictureHeight:f, picture:i
  fastcall pic_Get,[picture]
  xorps  xmm0,xmm0
  test   rax,rax
  jz     .failed
  movss  xmm0,[rax+PICDATA.height]
.failed:
  ret
endp

; --- Daten ---

; core_Enter und Handle prüfen.
; Ausgabe: rax = PICDATA, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func pic_Get, picture:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall obj_Get,[picture],addr pic_class
  test   rax,rax
  jz     .failed
  mov    rax,[rax+PICTURE.data]
.failed:
  ret
endp

; OBJCLASS.destroy. Zerstört: flüchtige Register
func pic_Destroy, picture:i
  fastcall pic_Release,[rcx+PICTURE.data]
  ret
endp

; Ein Benutzer weniger, der letzte gibt die Daten frei. 0 ist erlaubt.
; Zerstört: flüchtige Register
func pic_Release uses rbx rsi, data:i
  mov    rbx,rcx
  test   rcx,rcx
  jz     .done
  dec    [rbx+PICDATA.users]
  jnz    .done
  mov    rsi,[rbx+PICDATA.first]
.item:
  test   rsi,rsi
  jz     .empty
  mov    rcx,rsi
  mov    rsi,[rsi+PICITEM.next]
  fastcall mem_Free,rcx
  jmp    .item
.empty:
  fastcall mem_Free,[rbx+PICDATA.photo]
  fastcall mem_Free,rbx
.done:
  ret
endp

; --- Zeichnen ---

; Zeichnet ein Bild so groß wie möglich und mittig in ein Rechteck, das Seitenverhältnis bleibt.
; Fertige Pixel werden dabei wiederverwendet.
; Eingabe: slot = Adresse des Zeigers auf den PICRASTER, anfangs 0; mem_Free gibt ihn frei
;          color = Farbe für PIC_CURRENT, alpha = Deckkraft des ganzen Bildes, 0 bis 255
; Reicht der Speicher für die Pixel nicht, wird direkt gezeichnet, dann ohne alpha
; Zerstört: flüchtige Register
func pic_Draw uses rbx rsi rdi, slot:i, data:i, canvas:i, x:l, y:l, width:l, height:l, color:l, alpha:l
  locals
    .canvas GFXCANVAS
    .missed dd ?
  endl
  mov    esi,[width]
  mov    edi,[height]
  mov    eax,[mem_missed]
  mov    [.missed],eax
  test   esi,esi
  jle    .done
  test   edi,edi
  jle    .done
  mov    rax,[slot]
  mov    rbx,[rax]
  test   rbx,rbx
  jz     .render
  cmp    [rbx+PICRASTER.width],esi
  jne    .stale
  cmp    [rbx+PICRASTER.height],edi
  jne    .stale
  mov    rax,[data]
  cmp    [rax+PICDATA.photo],0                   ; ein Foto hat nur seine eigenen Farben
  jne    .show
  mov    ecx,[color]
  cmp    [rbx+PICRASTER.color],ecx
  jne    .stale
  cmp    [rax+PICDATA.themed],0
  je     .show
  mov    eax,[pic_epoch]
  cmp    [rbx+PICRASTER.epoch],eax
  je     .show
.stale:
  fastcall mem_Free,rbx
  mov    rax,[slot]
  mov    qword [rax],0
.render:
  mov    rcx,rsi
  imul   rcx,rdi
  cmp    rcx,PIC_RASTER_MAX
  ja     .direct
  lea    rcx,[rcx*4+sizeof.PICRASTER]
  fastcall mem_Alloc,rcx
  mov    rbx,rax
  test   rax,rax
  jz     .direct
  mov    rcx,[slot]
  mov    [rcx],rax
  mov    [rbx+PICRASTER.width],esi
  mov    [rbx+PICRASTER.height],edi
  mov    eax,[color]
  mov    [rbx+PICRASTER.color],eax
  mov    eax,[pic_epoch]
  mov    [rbx+PICRASTER.epoch],eax
  lea    r8d,[rsi*4]
  lea    rdx,[rbx+sizeof.PICRASTER]
  fastcall gfx_CanvasInit,addr .canvas,rdx,r8d,esi,edi
  fastcall pic_Render,[data],addr .canvas,0,0,esi,edi,[color]
.show:
  lea    rdx,[rbx+sizeof.PICRASTER]
  fastcall gfx_Image,[canvas],rdx,[x],[y],esi,edi,[alpha]
  mov    eax,[mem_missed]                        ; beim Rechnen ging der Speicher aus: Das halbe Bild nicht behalten
  cmp    eax,[.missed]
  jne    .drop
  ret
.drop:
  mov    rax,[slot]
  mov    qword [rax],0
  fastcall mem_Free,rbx
  ret
.direct:
  fastcall pic_Render,[data],[canvas],[x],[y],esi,edi,[color]
.done:
  ret
endp

; side = rund(product / divisor), mindestens 1. Zerstört rax und rdx
macro pic_fit side,product,divisor
{ mov    rdx,divisor
  shr    rdx,1
  lea    rax,[product+rdx]
  xor    edx,edx
  div    divisor
  cmp    eax,1
  adc    eax,0
  mov    side,eax }

; Rechnet ein Bild neu, Lage wie bei pic_Draw. Zerstört: flüchtige Register
func pic_Render uses rbx, data:i, canvas:i, x:l, y:l, width:l, height:l, color:l
  locals
    .draw PICDRAW
  endl
  mov    rbx,rcx
  cmp    [rbx+PICDATA.photo],0
  jne    .photo
  mov    eax,[color]
  mov    [.draw.color],eax
  cvtsi2ss xmm0,[width]
  cvtsi2ss xmm1,[height]
  movss  xmm2,[rbx+PICDATA.width]
  movss  xmm3,[rbx+PICDATA.height]
  movaps xmm4,xmm0
  divss  xmm4,xmm2
  movaps xmm5,xmm1
  divss  xmm5,xmm3
  minss  xmm4,xmm5                               ; Maßstab
  movss  [.draw.scale],xmm4
  mulss  xmm2,xmm4                               ; Größe in Pixeln
  mulss  xmm3,xmm4
  subss  xmm0,xmm2
  subss  xmm1,xmm3
  mulss  xmm0,[pth_half]
  mulss  xmm1,[pth_half]
  cvtsi2ss xmm4,[x]
  cvtsi2ss xmm5,[y]
  addss  xmm0,xmm4
  addss  xmm1,xmm5
  movss  [.draw.x],xmm0
  movss  [.draw.y],xmm1
  mov    qword [.draw.extra],0
  mov    [.draw.plain],0
  fastcall pic_Paint,addr .draw,rbx,[canvas]
  ret

  ; Auf ganzen Pixeln: Passt es genau, bleibt jedes Pixel, wie es ist
.photo:
  mov    rbx,[rbx+PICDATA.photo]
  mov    r8d,[rbx+PICPHOTO.width]
  mov    r9d,[rbx+PICPHOTO.height]
  mov    r10d,[width]
  mov    r11d,[height]
  mov    rax,r10
  imul   rax,r9
  mov    rcx,r11
  imul   rcx,r8
  cmp    rax,rcx
  ja     .high
  pic_fit r11d,rax,r8                            ; so breit wie das Rechteck, die Höhe folgt
  jmp    .fitted
.high:
  pic_fit r10d,rcx,r9
.fitted:
  mov    eax,[width]
  sub    eax,r10d
  shr    eax,1
  add    [x],eax
  mov    eax,[height]
  sub    eax,r11d
  shr    eax,1
  add    [y],eax
  mov    [width],r10d
  mov    [height],r11d
  fastcall scl_Draw,[canvas],addr rbx+sizeof.PICPHOTO,r8d,r9d,[x],[y],[width],[height]
  ret
endp

; Zeichnet den Hintergrund eines Bretts ohne Umweg über fertige Pixel. Eine Einheit des Bildes ist eine
; logische Einheit. data = 0 ist erlaubt.
; Eingabe: x, y = linke obere Ecke in Pixeln, extra_x, extra_y und plain = siehe PICDRAW
; Zerstört: flüchtige Register
func pic_DrawBoard, data:i, canvas:i, x:l, y:l, dpi:l, extra_x:l, extra_y:l, color:l, plain:l
  locals
    .draw PICDRAW
  endl
  test   rcx,rcx
  jz     .done
  mov    eax,[color]
  mov    [.draw.color],eax
  mov    eax,[plain]
  mov    [.draw.plain],eax
  cvtsi2ss xmm0,[x]
  movss  [.draw.x],xmm0
  cvtsi2ss xmm0,[y]
  movss  [.draw.y],xmm0
  cvtsi2ss xmm0,[extra_x]
  movss  [.draw.extra],xmm0
  cvtsi2ss xmm0,[extra_y]
  movss  [.draw.extra+4],xmm0
  cvtsi2ss xmm0,[dpi]
  mov    eax,WIN_DPI
  cvtsi2ss xmm1,eax
  divss  xmm0,xmm1
  movss  [.draw.scale],xmm0
  fastcall pic_Paint,addr .draw,[data],[canvas]
.done:
  ret
endp

; Zeichnet alle Formen. Was über das Bild hinausragt, ist nicht zu sehen. Zerstört: flüchtige Register
func pic_Paint uses rbx, draw:i, data:i, canvas:i
  locals
    .canvas GFXCANVAS
  endl
  mov    rbx,[data]
  movups xmm4,dqword [r8]
  movups dqword [.canvas],xmm4
  movups xmm4,dqword [r8+sizeof.GFXCANVAS-16]
  movups dqword [.canvas+sizeof.GFXCANVAS-16],xmm4
  movq   xmm0,qword [rcx+PICDRAW.x]
  movq   xmm1,qword [rbx+PICDATA.width]
  movq   xmm2,qword [rcx+PICDRAW.extra]
  addps  xmm1,xmm2
  movss  xmm2,[rcx+PICDRAW.scale]
  pshufd xmm2,xmm2,0
  mulps  xmm1,xmm2
  addps  xmm1,xmm0
  movlhps xmm0,xmm1
  fastcall pic_Clip,addr .canvas
  fastcall pic_Items,[draw],addr .canvas,[rbx+PICDATA.first]
  ret
endp

; Verkleinert den Clip einer Zeichenfläche auf ein Rechteck, gerundet auf ganze Pixel.
; Eingabe: xmm0 = links, oben, rechts, unten in Pixeln, zerstört: rax, rdx, xmm0
func pic_Clip, canvas:i
  macro pic_side side,keep
  { movd   eax,xmm0
     psrldq xmm0,4
     mov    edx,[rcx+GFXCANVAS.clip_#side]
     cmp    eax,edx
     keep   eax,edx
     mov    [rcx+GFXCANVAS.clip_#side],eax }
  minps  xmm0,dqword [pth_largest]
  maxps  xmm0,dqword [pth_smallest]
  cvtps2dq xmm0,xmm0
  pic_side left,cmovl
  pic_side top,cmovl
  pic_side right,cmovg
  pic_side bottom,cmovg
  ret
endp

; Zeichnet Formen bis zum Ende der Ebene.
; Eingabe: item = erstes PICITEM oder 0
; Ausgabe: rax = PICITEM hinter PIC_END oder 0, zerstört: flüchtige Register
func pic_Items uses rbx rsi rdi r12 r13, draw:i, canvas:i, item:i
  locals
    .layer GFXCANVAS
  endl
  mov    rbx,r8
.item:
  mov    rax,rbx
  test   rbx,rbx
  jz     .done
  mov    rbx,[rbx+PICITEM.next]
  cmp    [rax+PICITEM.shape.type],PIC_LAYER
  je     .layer_begin
  ja     .layer_end
  lea    r8,[rax+PICITEM.shape]
  fastcall pic_Shape,[draw],[canvas],r8
  jmp    .item
.layer_end:
  mov    rax,rbx
.done:
  ret

  ; Eigene Pixel für den sichtbaren Bereich, danach als Ganzes darüberlegen
.layer_begin:
  mov    r12,rax
  mov    rsi,[canvas]
  mov    rcx,[draw]
  cmp    [rcx+PICDRAW.plain],0
  jne    .plain
  mov    ecx,[rsi+GFXCANVAS.clip_right]
  sub    ecx,[rsi+GFXCANVAS.clip_left]
  mov    edx,[rsi+GFXCANVAS.clip_bottom]
  sub    edx,[rsi+GFXCANVAS.clip_top]
  xor    r13d,r13d                               ; r13 = Pixel der Ebene oder 0
  test   ecx,ecx
  jle    .invisible
  test   edx,edx
  jle    .invisible
  mov    edi,ecx
  imul   rcx,rdx
  shl    rcx,2
  fastcall mem_Alloc,rcx
  mov    r13,rax
  test   rax,rax
  jz     .invisible                              ; dann eben ohne Deckkraft
  lea    ecx,[rdi*4]
  mov    [.layer.stride],ecx
  movsxd rax,[rsi+GFXCANVAS.clip_top]
  imul   rax,rcx
  movsxd rdx,[rsi+GFXCANVAS.clip_left]
  lea    rax,[rax+rdx*4]
  neg    rax
  add    rax,r13
  mov    [.layer.bits],rax
  movups xmm0,dqword [rsi+GFXCANVAS.clip_left]
  movups dqword [.layer.clip_left],xmm0
  fastcall pic_Items,[draw],addr .layer,rbx
  mov    rbx,rax
  movss  xmm0,[r12+PICITEM.shape.opacity]
  minss  xmm0,[pth_one]
  xorps  xmm1,xmm1
  maxss  xmm0,xmm1
  mulss  xmm0,[pth_indices]
  cvtss2si r12d,xmm0
  mov    r10d,[rsi+GFXCANVAS.clip_bottom]
  sub    r10d,[rsi+GFXCANVAS.clip_top]
  fastcall gfx_Image,rsi,r13,[rsi+GFXCANVAS.clip_left],[rsi+GFXCANVAS.clip_top],edi,r10d,r12d
  fastcall mem_Free,r13
  jmp    .item
.invisible:
  fastcall pic_Items,[draw],rsi,rbx
  mov    rbx,rax
  jmp    .item
.plain:                                          ; ganz deckend oder gar nicht
  movss  xmm0,[r12+PICITEM.shape.opacity]
  comiss xmm0,[pth_half]
  jae    .invisible
  movups xmm0,dqword [rsi]
  movups dqword [.layer],xmm0
  movups xmm0,dqword [rsi+sizeof.GFXCANVAS-16]
  movups dqword [.layer+sizeof.GFXCANVAS-16],xmm0
  mov    eax,[.layer.clip_left]                  ; leerer Clip, auch für Ebenen darin
  mov    [.layer.clip_right],eax
  fastcall pic_Items,[draw],addr .layer,rbx
  mov    rbx,rax
  jmp    .item
endp

; Zeichnet eine Form. Zerstört: flüchtige Register
func pic_Shape uses rbx rsi rdi r12, draw:i, canvas:i, shape:i
  locals
    .pth    PTH
    .canvas GFXCANVAS
    .shape  PICSHAPE
    .moved  dq ?                                 ; Punkte auf einem gewachsenen Brett
  endl
  mov    [.moved],0
  test   [r8+PICSHAPE.edges],BRD_RIGHT+BRD_BOTTOM+BRD_CENTER+BRD_MIDDLE
  jz     .placed
  mov    ecx,[r8+PICSHAPE.point_count]
  shl    rcx,3
  fastcall mem_Alloc,rcx
  mov    [.moved],rax
  test   rax,rax
  jz     .done
  mov    rsi,[shape]
  lea    rdi,[.shape]
  mov    ecx,sizeof.PICSHAPE/8
  rep    movsq
  fastcall pic_Stretch,[draw],addr .shape,rax
  lea    r8,[.shape]
  mov    rcx,[draw]
  mov    rdx,[canvas]
.placed:
  mov    rsi,rcx
  mov    rbx,r8
  movups xmm0,dqword [rdx]
  movups dqword [.canvas],xmm0
  movups xmm0,dqword [rdx+sizeof.GFXCANVAS-16]
  movups dqword [.canvas+sizeof.GFXCANVAS-16],xmm0
  movss  xmm2,[rsi+PICDRAW.scale]
  pshufd xmm2,xmm2,0
  movq   xmm3,qword [rsi+PICDRAW.x]
  movlhps xmm3,xmm3
  movups xmm0,dqword [rbx+PICSHAPE.clip]
  mulps  xmm0,xmm2
  addps  xmm0,xmm3
  fastcall pic_Clip,addr .canvas
  mov    eax,[.canvas.clip_left]
  cmp    eax,[.canvas.clip_right]
  jge    .done
  mov    eax,[.canvas.clip_top]
  cmp    eax,[.canvas.clip_bottom]
  jge    .done

  fastcall pth_Begin,addr .pth,addr .canvas
  movss  xmm2,[rsi+PICDRAW.scale]                ; Pfad -> Bild -> 1/256 Pixel
  mulss  xmm2,[pth_subpixels]
  pshufd xmm2,xmm2,0
  movups xmm0,dqword [rbx+PICSHAPE.matrix]
  mulps  xmm0,xmm2
  movups dqword [.pth.matrix],xmm0
  movq   xmm0,qword [rbx+PICSHAPE.matrix+16]
  mulps  xmm0,xmm2
  movq   xmm1,qword [rsi+PICDRAW.x]
  movss  xmm2,[pth_subpixels]
  pshufd xmm2,xmm2,0
  mulps  xmm1,xmm2
  addps  xmm0,xmm1
  movups dqword [.pth.matrix+16],xmm0
  cmp    [rbx+PICSHAPE.dash.count],0
  setne  byte [.pth.fine]
  fastcall pth_Flatten,addr .pth,[rbx+PICSHAPE.commands],[rbx+PICSHAPE.command_count],[rbx+PICSHAPE.points]

  xor    r12d,r12d                               ; r12d = 1: .pth enthält gerade Striche statt des Pfads
  mov    edi,[rbx+PICSHAPE.behind]               ; Bit 0 = jetzt die Kontur, danach das andere
  and    edi,1
  or     edi,2
.part:
  test   edi,1
  jnz    .stroke
  cmp    [rbx+PICSHAPE.fill.type],PIC_NONE
  je     .next
  fastcall pth_FillEdges,addr .pth
  mov    r8d,PTH_NONZERO
  cmp    [rbx+PICSHAPE.rule],0
  je     .rule
  mov    r8d,PTH_EVENODD
.rule:
  lea    r9,[rbx+PICSHAPE.fill]
  jmp    .render
.stroke:
  cmp    [rbx+PICSHAPE.stroke.type],PIC_NONE
  je     .next
  movss  xmm0,[rbx+PICSHAPE.line.half]
  xorps  xmm1,xmm1
  ucomiss xmm0,xmm1
  jbe    .next
  cmp    [rbx+PICSHAPE.dash.count],0
  je     .solid
  lea    rdx,[rbx+PICSHAPE.dash]
  fastcall pth_Dash,addr .pth,rdx
  mov    r12d,eax
.solid:
  lea    rdx,[rbx+PICSHAPE.line]
  fastcall pth_StrokeEdges,addr .pth,rdx
  mov    r8d,PTH_NONZERO
  lea    r9,[rbx+PICSHAPE.stroke]
.render:
  fastcall pic_Fill,rsi,addr .pth,r8d,r9
  test   r12d,r12d
  jz     .next
  fastcall pth_Undash,addr .pth
  xor    r12d,r12d
.next:
  xor    edi,1
  sub    edi,2
  jns    .part
  fastcall pth_End,addr .pth
.done:
  fastcall mem_Free,[.moved]
  ret
endp

; Passt eine Form an ein Brett an, das größer ist als das Bild. Haftet sie nur rechts, rückt sie ganz
; mit, bei BRD_CENTER und BRD_MIDDLE um die Hälfte. Haftet sie links und rechts, rücken nur die Punkte rechts von der Mitte ihrer box mit: So wird ein
; Rechteck breiter, aber seine runden Ecken und seine Kontur bleiben, wie sie sind. Verläufe strecken
; sich mit. Senkrecht ebenso.
; Ein Punkt genau auf der Mitte kann zu beiden Hälften gehören, dann steht er zweimal da. Der für die
; hintere Hälfte liegt eine kleinste Stufe daneben, siehe SvgSplitMiddle in src\AsmUI_Svg.pbi.
; Eingabe: shape = Kopie der Form, die Punkte darin noch vom Original, points = Platz für die neuen
; Zerstört: flüchtige Register
func pic_Stretch uses rbx xmm6 xmm7, draw:i, shape:i, points:i
  locals
    .move   rd 4                                 ; Verschiebung in x und y
    .middle rd 4                                 ; was darüber liegt, rückt mit
    .beyond rd 4                                 ; die nächste Zahl dahinter
    .factor rd 4                                 ; neue Lage -> alte Lage für Verläufe
    .offset rd 4
  endl
  mov    rbx,rdx
  macro pic_axis index,near_edge,far_edge,half_edge
  { local .set,.whole,.edges
     xorps  xmm0,xmm0                            ; bleibt: nichts rückt, Verlauf unverändert
     xorps  xmm1,xmm1
     movss  xmm2,[pth_one]
     xorps  xmm3,xmm3
     test   [rbx+PICSHAPE.edges],half_edge
     jz     .edges
     movss  xmm0,[rcx+PICDRAW.extra+index*4]
     mulss  xmm0,[pth_half]
     movss  xmm1,dword [pth_smallest]
     subss  xmm3,xmm0
     jmp    .set
   .edges:
     test   [rbx+PICSHAPE.edges],far_edge
     jz     .set
     movss  xmm0,[rcx+PICDRAW.extra+index*4]
     movss  xmm1,dword [pth_smallest]
     subss  xmm3,xmm0
     test   [rbx+PICSHAPE.edges],near_edge
     jz     .set
     movss  xmm4,[rbx+PICSHAPE.box+index*4]
     movss  xmm5,[rbx+PICSHAPE.box+index*4+8]
     movaps xmm1,xmm4
     addss  xmm1,xmm5
     mulss  xmm1,[pth_half]
     subss  xmm5,xmm4                            ; alte und neue Breite
     xorps  xmm3,xmm3
     movaps xmm2,xmm5
     addss  xmm2,xmm0
     ucomiss xmm2,xmm3
     jbe    .whole
     divss  xmm5,xmm2
     movaps xmm2,xmm5
     movss  xmm3,[pth_one]
     subss  xmm3,xmm2
     mulss  xmm3,xmm4
     jmp    .set
   .whole:
     movss  xmm2,[pth_one]
   .set:
     movss  [.move+index*4],xmm0
     movss  [.middle+index*4],xmm1
     movss  [.factor+index*8],xmm2
     movss  [.factor+index*8+4],xmm2
     movss  [.offset+index*8],xmm3
     movss  [.offset+index*8+4],xmm3 }
  pic_axis 0,BRD_LEFT,BRD_RIGHT,BRD_CENTER
  pic_axis 1,BRD_TOP,BRD_BOTTOM,BRD_MIDDLE
  movq   xmm6,qword [.move]
  movlhps xmm6,xmm6
  movq   xmm7,qword [.middle]
  xorps  xmm0,xmm0                               ; -0 wird 0
  addps  xmm7,xmm0
  movlhps xmm7,xmm7
  movdqa xmm0,xmm7                               ; negative Zahlen wachsen, wenn die Bits kleiner werden
  psrad  xmm0,31
  pcmpeqd xmm1,xmm1
  psrld  xmm1,31
  por    xmm0,xmm1
  paddd  xmm0,xmm7
  movups dqword [.beyond],xmm0

  mov    rcx,[rbx+PICSHAPE.points]
  mov    rdx,[points]
  mov    [rbx+PICSHAPE.points],rdx
  mov    eax,[rbx+PICSHAPE.point_count]
.point:
  dec    eax
  js     .clip
  movq   xmm0,qword [rcx]
  movaps xmm1,xmm7
  cmpltps xmm1,xmm0
  andps  xmm1,xmm6
  movups xmm2,dqword [.beyond]
  cmpeqps xmm2,xmm0
  movaps xmm3,xmm2
  andps  xmm3,xmm7
  andnps xmm2,xmm0                               ; beyond -> middle, alles andere bleibt
  orps   xmm2,xmm3
  addps  xmm2,xmm1
  movq   qword [rdx],xmm2
  add    rcx,8
  add    rdx,8
  jmp    .point
.clip:
  movups xmm0,dqword [rbx+PICSHAPE.clip]
  movaps xmm1,xmm7
  cmpltps xmm1,xmm0
  andps  xmm1,xmm6
  addps  xmm0,xmm1
  movups dqword [rbx+PICSHAPE.clip],xmm0

  lea    rcx,[rbx+PICSHAPE.fill.matrix]
  mov    eax,2
.paint:
  movups xmm0,dqword [rcx]
  movups xmm1,dqword [.offset]
  mulps  xmm1,xmm0
  movhlps xmm2,xmm1
  addps  xmm1,xmm2
  movq   xmm2,qword [rcx+16]
  addps  xmm2,xmm1
  movq   qword [rcx+16],xmm2
  movups xmm1,dqword [.factor]
  mulps  xmm0,xmm1
  movups dqword [rcx],xmm0
  add    rcx,sizeof.PICPAINT
  dec    eax
  jnz    .paint
  ret
endp

; Füllt die Kanten mit einer Farbe des Bildes. Zerstört: flüchtige Register
func pic_Fill uses rbx, draw:i, pth:i, rule:l, paint:i
  locals
    .paint PTHPAINT
    .table rd 256
  endl
  mov    rbx,r9
  mov    r8d,[r9+PICPAINT.color]
  mov    edx,[r9+PICPAINT.type]
  cmp    edx,PIC_LINEAR
  jb     .solid
  cmp    [rcx+PICDRAW.plain],0
  jne    .plain
  mov    rax,[r9+PICPAINT.colors]
  cmp    edx,PIC_LINEAR_STOPS
  jb     .colors
  fastcall pic_Blend,rcx,rax,r8d,addr .table
  mov    rcx,[draw]
  mov    edx,[rbx+PICPAINT.type]
  sub    edx,PIC_LINEAR_STOPS-PIC_LINEAR
  lea    rax,[.table]
.colors:
  mov    [.paint.colors],rax
  sub    edx,PIC_LINEAR-PTH_LINEAR
  mov    [.paint.type],edx

  ; Pixel -> Bild -> Verlauf: Matrix durch den Maßstab teilen, dann die Ecke des Bildes abziehen
  movss  xmm2,[rcx+PICDRAW.scale]
  pshufd xmm2,xmm2,0
  movups xmm0,dqword [rbx+PICPAINT.matrix]
  divps  xmm0,xmm2
  movups dqword [.paint.matrix],xmm0
  movss  xmm1,[rcx+PICDRAW.x]
  movss  xmm2,[rcx+PICDRAW.y]
  movlhps xmm1,xmm2
  pshufd xmm1,xmm1,0A0h                          ; x, x, y, y
  mulps  xmm1,xmm0
  movhlps xmm2,xmm1
  addps  xmm1,xmm2
  movq   xmm0,qword [rbx+PICPAINT.matrix+16]
  subps  xmm0,xmm1
  movq   qword [.paint.matrix+16],xmm0
  jmp    .render
.plain:                                          ; von einem Verlauf gilt die erste Farbe
  cmp    edx,PIC_LINEAR_STOPS
  jb     .done
  mov    rax,[r9+PICPAINT.colors]
  mov    edx,[rax+PICSTOP.type]
  mov    r8d,[rax+PICSTOP.color]
.solid:
  fastcall pic_Color,rcx,edx,r8d
  cmp    eax,0FFFFFFh
  jbe    .done
  mov    [.paint.type],PTH_SOLID
  mov    [.paint.color],eax
.render:
  fastcall pth_Render,[pth],[rule],addr .paint
.done:
  ret
endp

; Eine Farbe, wie sie gerade zu zeichnen ist. Eingabe: type, color wie in PICPAINT, ohne Verläufe
; Ausgabe: eax = 0xAARRGGBB, zerstört: rcx, rdx, r8, r9
func pic_Color, draw:i, type:l, color:l
  mov    eax,r8d
  mov    r9d,[rcx+PICDRAW.color]
  cmp    edx,PIC_CURRENT
  jb     .solid
  je     .known
  and    r8d,0FFFFFFh
  lea    r9,[pic_colors]
  mov    r9d,[r9+r8*4]
.known:
  shr    eax,24
  cmp    [rcx+PICDRAW.plain],0
  jne    .plain
  mov    ecx,r9d                                 ; beide Alphawerte gelten
  shr    ecx,24
  imul   eax,ecx
  add    eax,128
  mov    ecx,eax
  shr    ecx,8
  add    eax,ecx
  shr    eax,8
  shl    eax,24
  and    r9d,0FFFFFFh
  or     eax,r9d
  ret
.plain:
  cmp    eax,PIC_SOLID_FROM
  jb     .nothing
  mov    eax,r9d
  or     eax,0FF000000h
  ret
.solid:
  cmp    [rcx+PICDRAW.plain],0
  je     .done
.nothing:
  xor    eax,eax
.done:
  ret
endp

; Berechnet die 256 Farben eines Verlaufs, wie es SvgResolve in src\AsmUI_Svg.pbi für feste Farben tut.
; Eingabe: stops = count PICSTOP, table = Platz für die Farben, zerstört: flüchtige Register
func pic_Blend uses rbx rsi rdi r12, draw:i, stops:i, count:l, table:i
  locals
    .place dd ?
    .right dd ?
  endl
  mov    rsi,rdx                                 ; rsi = erste Stelle hinter place, r12d = so viele kommen noch
  mov    r12d,r8d
  mov    rdi,r9
  xor    ebx,ebx
.color:
  cvtsi2ss xmm0,ebx
  divss  xmm0,[pth_indices]
  movss  [.place],xmm0
.skip:
  test   r12d,r12d
  jz     .last
  comiss xmm0,[rsi+PICSTOP.offset]
  jb     .found
  add    rsi,sizeof.PICSTOP
  dec    r12d
  jmp    .skip
.last:                                           ; dahinter gilt die letzte Farbe
  fastcall pic_Color,[draw],[rsi-sizeof.PICSTOP+PICSTOP.type],[rsi-sizeof.PICSTOP+PICSTOP.color]
  jmp    .store
.found:
  fastcall pic_Color,[draw],[rsi+PICSTOP.type],[rsi+PICSTOP.color]
  cmp    rsi,[stops]
  je     .store                                  ; davor die erste
  mov    [.right],eax
  fastcall pic_Color,[draw],[rsi-sizeof.PICSTOP+PICSTOP.type],[rsi-sizeof.PICSTOP+PICSTOP.color]
  movss  xmm2,[.place]
  movss  xmm3,[rsi+PICSTOP.offset]
  subss  xmm2,[rsi-sizeof.PICSTOP+PICSTOP.offset]
  subss  xmm3,[rsi-sizeof.PICSTOP+PICSTOP.offset]
  divss  xmm2,xmm3
  pshufd xmm2,xmm2,0
  pxor   xmm3,xmm3
  movd   xmm0,eax                                ; je Kanal: links + (rechts - links) * Anteil
  movd   xmm1,[.right]
  punpcklbw xmm0,xmm3
  punpcklbw xmm1,xmm3
  punpcklwd xmm0,xmm3
  punpcklwd xmm1,xmm3
  cvtdq2ps xmm0,xmm0
  cvtdq2ps xmm1,xmm1
  subps  xmm1,xmm0
  mulps  xmm1,xmm2
  addps  xmm0,xmm1
  cvtps2dq xmm0,xmm0
  packssdw xmm0,xmm0
  packuswb xmm0,xmm0
  movd   eax,xmm0
.store:
  mov    [rdi],eax
  add    rdi,4
  inc    ebx
  cmp    ebx,256
  jb     .color
  ret
endp

postpone
{
section '.data' data readable writeable align 16

pic_class      OBJCLASS pic_Destroy
pth_subpixels  dd 256.0
pic_dash_max   dd 1.0e30
pic_colors     dd PIC_ROLES dup 0                ; Farben des Designs als 0xAARRGGBB, setzt thm_Apply
pic_epoch      dd 0                              ; zählt, wie oft sie sich geändert haben
pic_points     db 1,1,3,0                        ; Punkte je Kommando PTH_...
}
