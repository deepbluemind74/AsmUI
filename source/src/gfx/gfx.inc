; gfx/gfx.inc - Rasterizer: Flächen, Rahmen, runde Ecken und Verläufe
;
; Pixel sind DWORDs 0xAARRGGBB, mit Alpha vormultipliziert (wie ein 32-Bit-DIB). Farben, die
; hineingehen, sind 0xAARRGGBB und nicht vormultipliziert.
;
; gfx_Shape zerlegt jede Zeile einer Form in Läufe: geglättete Kante, volle Fläche, gespiegelte
; Kante. Die Läufe zeichnen die SSE2-Routinen in span.inc.

GFX_RADIUS_MAX = 16384                           ; größere Radien werden darauf begrenzt
GFX_EDGE_MAX   = 192                             ; längste geglättete Kante einer Zeile, bei
                                                 ; GFX_RADIUS_MAX sind es 148 Pixel
GFX_CHUNK      = 256                             ; Pixel je Schritt bei waagerechten Verläufen
GFX_FILL       = -1                              ; thickness für eine gefüllte Form

GFX_SOLID      = 0                               ; color1
GFX_VERTICAL   = 1                               ; color1 oben, color2 unten
GFX_HORIZONTAL = 2                               ; color1 links, color2 rechts

; Zeichenziel. bits zeigt auf Pixel (0,0), stride darf negativ sein (Bild steht auf dem Kopf).
; clip_right und clip_bottom gehören nicht mehr dazu.
struct GFXCANVAS
  bits        dq ?
  stride      dd ?
  clip_left   dd ?
  clip_top    dd ?
  clip_right  dd ?
  clip_bottom dd ?
ends

struct GFXPAINT
  type   dd ?
  color1 dd ?
  color2 dd ?
ends

; Verlauf je Kanal in 16.16: Farbe an Stelle i = (base + i*step) >> 16. Reihenfolge B, G, R, A
struct GFXGRADIENT
  base rd 4
  step rd 4
ends

; Linke Kante einer Zeile: vor start liegt nichts, ab start+count ist die Form voll gedeckt
struct GFXEDGE
  start dd ?
  count dd ?
  mask  rb GFX_EDGE_MAX
ends

; Was für alle Läufe einer Zeile gleich ist
struct GFXRUN
  row        dq ?                                ; Adresse von Pixel 0 der Zeile
  x          dq ?                                ; linker Rand der Form
  clip_left  dq ?
  clip_right dq ?
  gradient   dq ?                                ; waagerechter Verlauf oder 0
  color      dd ?                                ; sonst diese Farbe
             dd ?
ends

include 'span.inc'

; Beschreibt ein Zeichenziel, der Clip umfasst danach das ganze Bild.
; Zerstört: flüchtige Register
func gfx_CanvasInit, canvas:i, bits:i, stride:l, width:l, height:l
  mov    rcx,[canvas]
  mov    rax,[bits]
  mov    [rcx+GFXCANVAS.bits],rax
  mov    eax,[stride]
  mov    [rcx+GFXCANVAS.stride],eax
  mov    [rcx+GFXCANVAS.clip_left],0
  mov    [rcx+GFXCANVAS.clip_top],0
  mov    eax,[width]
  mov    [rcx+GFXCANVAS.clip_right],eax
  mov    eax,[height]
  mov    [rcx+GFXCANVAS.clip_bottom],eax
  ret
endp

; Verkleinert den Clip auf die Schnittmenge mit einem Rechteck; er kann leer werden. Zum
; Wiederherstellen sichert der Aufrufer die vier Clip-Werte vorher.
; Zerstört: flüchtige Register
func gfx_ClipIntersect, canvas:i, x:l, y:l, width:l, height:l
  mov    rcx,[canvas]
  movsxd rax,[x]
  movsxd rdx,[width]
  add    rdx,rax
  movsxd r8,[rcx+GFXCANVAS.clip_left]
  movsxd r9,[rcx+GFXCANVAS.clip_right]
  cmp    rax,r8
  cmovl  rax,r8
  cmp    rdx,r9
  cmovg  rdx,r9
  cmp    rdx,rax
  jl     .empty
  mov    [rcx+GFXCANVAS.clip_left],eax
  mov    [rcx+GFXCANVAS.clip_right],edx
  movsxd rax,[y]
  movsxd rdx,[height]
  add    rdx,rax
  movsxd r8,[rcx+GFXCANVAS.clip_top]
  movsxd r9,[rcx+GFXCANVAS.clip_bottom]
  cmp    rax,r8
  cmovl  rax,r8
  cmp    rdx,r9
  cmovg  rdx,r9
  cmp    rdx,rax
  jl     .empty
  mov    [rcx+GFXCANVAS.clip_top],eax
  mov    [rcx+GFXCANVAS.clip_bottom],edx
  ret
.empty:
  mov    eax,[rcx+GFXCANVAS.clip_left]
  mov    [rcx+GFXCANVAS.clip_right],eax
  ret
endp

; Bereitet einen Verlauf über count Pixel vor (count > 0). Pixel i bekommt die Farbe an der
; Stelle (i + 1/2) / count.
; Zerstört: flüchtige Register
func gfx_GradientInit uses rbx, gradient:i, color1:l, color2:l, count:l
  mov    r8,[gradient]
  xor    ebx,ebx
.channel:
  movzx  r9d,byte [color1+rbx]
  movzx  eax,byte [color2+rbx]
  sub    eax,r9d
  shl    eax,16
  cdq
  idiv   [count]
  mov    [r8+rbx*4+GFXGRADIENT.step],eax
  sar    eax,1
  shl    r9d,16
  lea    eax,[rax+r9+8000h]
  mov    [r8+rbx*4+GFXGRADIENT.base],eax
  inc    ebx
  cmp    ebx,4
  jb     .channel
  ret
endp

; Berechnet die linke Kante einer runden Ecke. Die Zeile wird in 16 Unterzeilen geteilt; je
; Unterzeile ist der Schnitt mit dem Kreis auf 1/256 Pixel genau. count = 0, wenn row negativ ist.
; Eingabe: row = Abstand der Zeile vom oberen Rand (< radius), radius bis GFX_RADIUS_MAX
; Zerstört: flüchtige Register
func gfx_EdgeRow uses rbx rsi rdi, edge:i, row:l, radius:l
  locals
    delta rd GFX_EDGE_MAX+2                      ; Änderung der Deckung je Pixel, 4096 = voll
  endl
  mov    rbx,[edge]
  mov    [rbx+GFXEDGE.start],0
  mov    [rbx+GFXEDGE.count],0
  cmp    [row],0
  jl     .done

  lea    rdi,[delta]
  xor    eax,eax
  mov    ecx,(GFX_EDGE_MAX+2)/2
  rep    stosq

  mov    esi,[radius]
  mov    r9d,esi
  shl    rsi,8                                   ; Radius in 1/256
  sub    r9d,[row]
  shl    r9,8
  sub    r9,16*15+8                              ; Mitte der untersten Unterzeile über dem Zentrum
  mov    r10,rsi
  imul   r10,rsi
  mov    r8d,-1                                  ; erster Pixel, noch unbekannt
  lea    rdi,[delta]
  mov    r11d,16
.subline:                                        ; von unten nach oben, der Einzug wächst
  mov    rax,r9
  imul   rax,r9
  neg    rax
  add    rax,r10
  cvtsi2sd xmm0,rax
  sqrtsd xmm0,xmm0
  cvttsd2si rax,xmm0
  neg    rax
  add    rax,rsi                                 ; Einzug in 1/256
  movzx  edx,al
  shr    eax,8
  cmp    r8d,-1
  cmove  r8d,eax
  mov    ecx,eax
  sub    ecx,r8d
  add    [rdi+rcx*4+4],edx
  neg    edx
  add    edx,256
  add    [rdi+rcx*4],edx
  add    r9,16
  dec    r11d
  jnz    .subline

  mov    [rbx+GFXEDGE.start],r8d
  inc    ecx
  mov    [rbx+GFXEDGE.count],ecx
  xor    edx,edx
  xor    r8d,r8d
.sum:
  add    edx,[rdi+r8*4]
  imul   eax,edx,255
  add    eax,2048
  shr    eax,12
  mov    [rbx+r8+GFXEDGE.mask],al
  inc    r8d
  cmp    r8d,ecx
  jb     .sum
.done:
  ret
endp

; Zeichnet einen Lauf und beschneidet ihn.
; Eingabe: run = GFXRUN, offset = Abstand vom linken Rand der Form, mask = Deckung je Pixel oder
; 0 für volle Deckung
; Zerstört: flüchtige Register
func gfx_Run uses rbx rsi rdi r12 r13, run:i, offset:i, count:i, mask:i
  locals
    colors rd GFX_CHUNK
  endl
  mov    rbx,[run]
  mov    rsi,[offset]
  add    rsi,[rbx+GFXRUN.x]                      ; rsi = erster, rdi = letzter Pixel + 1
  mov    rdi,rsi
  add    rdi,[count]
  mov    r12,[mask]
  mov    rax,[rbx+GFXRUN.clip_left]
  sub    rax,rsi
  jle    .left_ok
  add    rsi,rax
  test   r12,r12
  jz     .left_ok
  add    r12,rax
.left_ok:
  mov    rax,[rbx+GFXRUN.clip_right]
  cmp    rdi,rax
  cmovg  rdi,rax
  sub    rdi,rsi                                 ; rdi = Anzahl
  jle    .done
  mov    rax,[rbx+GFXRUN.row]
  lea    rcx,[rax+rsi*4]
  cmp    [rbx+GFXRUN.gradient],0
  jne    .gradient
  test   r12,r12
  jnz    .masked
  fastcall gfx_SpanSolid,rcx,edi,[rbx+GFXRUN.color]
  ret
.masked:
  fastcall gfx_SpanMask,rcx,r12,edi,[rbx+GFXRUN.color]
  ret

.gradient:
  mov    r13,rcx
  sub    rsi,[rbx+GFXRUN.x]                      ; rsi = Stelle im Verlauf
.chunk:
  mov    ebx,GFX_CHUNK
  cmp    rdi,rbx
  cmovl  ebx,edi
  mov    rcx,[run]
  mov    rdx,[rcx+GFXRUN.gradient]
  fastcall gfx_GradientRow,addr colors,rdx,esi,ebx
  test   r12,r12
  jz     .unmasked
  fastcall gfx_MaskColors,addr colors,r12,ebx
  add    r12,rbx
.unmasked:
  fastcall gfx_SpanPixels,r13,addr colors,ebx
  lea    r13,[r13+rbx*4]
  add    rsi,rbx
  sub    rdi,rbx
  jnz    .chunk
.done:
  ret
endp

; Rechnet die Deckung in das Alpha von Farben ein.
; Eingabe: count > 0, zerstört: rax, rcx, rdx, r8, r9
func gfx_MaskColors, colors:i, mask:i, count:l
.pixel:
  movzx  eax,byte [rcx+3]
  movzx  r9d,byte [rdx]
  imul   eax,r9d
  add    eax,128
  mov    r9d,eax
  shr    r9d,8
  add    eax,r9d
  mov    [rcx+3],ah
  add    rcx,4
  inc    rdx
  dec    r8d
  jnz    .pixel
  ret
endp

; Zeichnet einen Lauf und sein Spiegelbild am rechten Rand der Form.
; Eingabe: wie gfx_Run, width = Breite der Form; mit mask ist count höchstens 2*GFX_EDGE_MAX
; Zerstört: flüchtige Register
func gfx_RunPair, run:i, width:i, offset:i, count:i, mask:i
  locals
    mirrored rb 2*GFX_EDGE_MAX
  endl
  cmp    [count],0
  jle    .done
  fastcall gfx_Run,[run],[offset],[count],[mask]
  mov    r8,[count]
  mov    r9,[mask]
  test   r9,r9
  jz     .draw
  xor    ecx,ecx
  lea    rdx,[mirrored+r8-1]
.reverse:
  mov    al,[r9+rcx]
  mov    [rdx],al
  dec    rdx
  inc    ecx
  cmp    ecx,r8d
  jb     .reverse
  lea    r9,[mirrored]
.draw:
  mov    rdx,[width]
  sub    rdx,[offset]
  sub    rdx,r8
  fastcall gfx_Run,[run],rdx,r8,r9
.done:
  ret
endp

; Zeichnet ein Rechteck mit runden Ecken, gefüllt oder als Rahmen.
; Eingabe: radius wird auf die halbe kürzere Seite begrenzt, 0 = eckig
;          thickness = Rahmenbreite nach innen, 0 = nichts, GFX_FILL = gefüllt
;          paint = GFXPAINT
; Leere und vollständig beschnittene Formen sind erlaubt. Zerstört: flüchtige Register
func gfx_Shape uses rbx rsi rdi r12 r13 r14 r15, canvas:i, x:l, y:l, width:l, height:l,\
                                                  radius:l, thickness:l, paint:i
  locals
    .gradient GFXGRADIENT                        ; zuerst, braucht 16 Byte Ausrichtung
    .run      GFXRUN
    .outer    GFXEDGE
    .inner    GFXEDGE
    .mask     rb 2*GFX_EDGE_MAX
    .bottom   dq ?
    .stride   dq ?
    .vertical dd ?
  endl
  ; r12 = Breite, r13 = Höhe, r14 = Radius, r15 = Rahmenbreite, rsi = Zeile in der Form
  movsxd r12,[width]
  movsxd r13,[height]
  test   r12,r12
  jle    .done
  test   r13,r13
  jle    .done
  movsxd r14,[radius]
  mov    rax,r12
  cmp    rax,r13
  cmovg  rax,r13
  shr    rax,1
  cmp    r14,rax
  cmovg  r14,rax
  mov    eax,GFX_RADIUS_MAX
  cmp    r14,rax
  cmovg  r14,rax
  xor    eax,eax
  test   r14,r14
  cmovs  r14,rax

  movsxd r15,[thickness]
  test   r15,r15
  jz     .done
  js     .filled
  lea    rax,[r15*2]
  cmp    rax,r12
  jge    .filled
  cmp    rax,r13
  jl     .thickness_ok
.filled:
  mov    r15,r13                                 ; jede Zeile gehört zum oberen Rand
.thickness_ok:

  mov    rbx,[canvas]
  movsxd rcx,[y]
  movsxd rsi,[rbx+GFXCANVAS.clip_top]
  sub    rsi,rcx
  xor    eax,eax
  test   rsi,rsi
  cmovs  rsi,rax
  movsxd rax,[rbx+GFXCANVAS.clip_bottom]
  sub    rax,rcx
  cmp    rax,r13
  cmovg  rax,r13
  cmp    rsi,rax
  jge    .done
  mov    [.bottom],rax
  add    rcx,rsi
  movsxd rax,[rbx+GFXCANVAS.stride]
  mov    [.stride],rax
  imul   rcx,rax
  add    rcx,[rbx+GFXCANVAS.bits]
  mov    [.run.row],rcx
  movsxd rax,[x]
  mov    [.run.x],rax
  movsxd rax,[rbx+GFXCANVAS.clip_left]
  mov    [.run.clip_left],rax
  movsxd rax,[rbx+GFXCANVAS.clip_right]
  mov    [.run.clip_right],rax

  mov    rbx,[paint]
  mov    eax,[rbx+GFXPAINT.color1]
  mov    [.run.color],eax
  mov    [.run.gradient],0
  mov    [.vertical],0
  cmp    [rbx+GFXPAINT.type],GFX_SOLID
  je     .row
  mov    eax,r12d
  cmp    [rbx+GFXPAINT.type],GFX_VERTICAL
  jne    .horizontal
  mov    eax,r13d
  mov    [.vertical],1
.horizontal:
  fastcall gfx_GradientInit,addr .gradient,[rbx+GFXPAINT.color1],[rbx+GFXPAINT.color2],eax
  cmp    [.vertical],0
  jne    .row
  lea    rax,[.gradient]
  mov    [.run.gradient],rax

.row:
  cmp    [.vertical],0
  je     .color_ok
  fastcall gfx_GradientRow,addr .run.color,addr .gradient,esi,1
.color_ok:
  fastcall gfx_RowInCorner,rsi,r13,r14
  fastcall gfx_EdgeRow,addr .outer,eax,r14d
  mov    edi,[.outer.start]
  add    edi,[.outer.count]                      ; rdi = ab hier volle Deckung
  mov    ebx,[.outer.start]

  cmp    rsi,r15
  jl     .full_row
  mov    rax,r13
  sub    rax,r15
  cmp    rsi,rax
  jl     .ring_row
.full_row:
  mov    eax,[.outer.count]
  fastcall gfx_RunPair,addr .run,r12,rbx,rax,addr .outer.mask
  mov    r8,r12
  sub    r8,rdi
  sub    r8,rdi
  fastcall gfx_Run,addr .run,rdi,r8,0
  jmp    .next

  ; Links vom Rahmen die äußere Kante, rechts davon die innere mit umgekehrter Deckung
.ring_row:
  mov    rcx,rsi
  sub    rcx,r15
  lea    rdx,[r15*2]
  neg    rdx
  add    rdx,r13
  mov    r8,r14
  sub    r8,r15
  jns    .inner_radius
  xor    r8d,r8d
.inner_radius:
  mov    [.inner.count],r8d                      ; kurz geparkt, gfx_EdgeRow überschreibt es
  fastcall gfx_RowInCorner,rcx,rdx,r8
  fastcall gfx_EdgeRow,addr .inner,eax,[.inner.count]
  mov    eax,[.inner.start]
  add    rax,r15                                 ; rax = Beginn der inneren Kante
  cmp    rax,rdi
  jl     .overlap

  xor    ecx,ecx
.invert:
  cmp    ecx,[.inner.count]
  jae    .inverted
  not    byte [.inner.mask+rcx]
  inc    ecx
  jmp    .invert
.inverted:
  mov    eax,[.outer.count]
  fastcall gfx_RunPair,addr .run,r12,rbx,rax,addr .outer.mask
  mov    ebx,[.inner.start]
  add    rbx,r15
  mov    r9,rbx
  sub    r9,rdi
  fastcall gfx_RunPair,addr .run,r12,rdi,r9,0
  mov    eax,[.inner.count]
  fastcall gfx_RunPair,addr .run,r12,rbx,rax,addr .inner.mask
  jmp    .next

  ; Beide Kanten überlappen sich: Deckung = außen - innen
.overlap:
  sub    rax,rbx
  mov    r9,rax                                  ; Beginn der inneren Kante, ab der äußeren gezählt
  mov    r8d,[.inner.count]
  add    r8,r9                                   ; Länge
  xor    ecx,ecx
.subtract:
  mov    eax,255
  cmp    ecx,[.outer.count]
  jae    .outer_full
  movzx  eax,byte [.outer.mask+rcx]
.outer_full:
  mov    r10,rcx
  sub    r10,r9
  js     .outside
  movzx  edx,byte [.inner.mask+r10]
  sub    eax,edx
.outside:
  mov    [.mask+rcx],al
  inc    rcx
  cmp    rcx,r8
  jb     .subtract
  mov    rax,r8
  fastcall gfx_RunPair,addr .run,r12,rbx,rax,addr .mask

.next:
  mov    rax,[.stride]
  add    [.run.row],rax
  inc    rsi
  cmp    rsi,[.bottom]
  jl     .row
.done:
  ret
endp

; Ausgabe: eax = Abstand der Zeile vom näheren waagerechten Rand, wenn sie durch die Ecken geht,
; sonst -1. Zerstört: rcx, rdx
func gfx_RowInCorner, row:i, height:i, radius:i
  mov    rax,rdx
  sub    rax,rcx
  dec    rax                                     ; Abstand vom unteren Rand
  cmp    rax,rcx
  cmovg  rax,rcx
  mov    rcx,-1
  cmp    rax,r8
  cmovge rax,rcx
  ret
endp

; Zeichnet ein fertiges Bild mit Clip.
; Eingabe: pixels = vormultiplizierte Pixel ohne Lücke zwischen den Zeilen, die erste oben
;          alpha = Deckkraft des ganzen Bildes, 0 bis 255
; Zerstört: flüchtige Register
func gfx_Image uses rbx rsi rdi r12 r13, canvas:i, pixels:i, x:l, y:l, width:l, height:l, alpha:l
  mov    rbx,rcx
  mov    rsi,rdx
  movsxd r10,[x]                                 ; r10 = links, rdi = Anzahl, r12 = Zeile, r13 = Zeilen
  movsxd rdi,[width]
  movsxd rax,[rbx+GFXCANVAS.clip_left]
  sub    rax,r10
  jle    .left_ok
  add    r10,rax
  sub    rdi,rax
  lea    rsi,[rsi+rax*4]
.left_ok:
  movsxd rax,[rbx+GFXCANVAS.clip_right]
  sub    rax,r10
  cmp    rdi,rax
  cmovg  rdi,rax
  test   rdi,rdi
  jle    .done
  movsxd r12,[y]
  movsxd r13,[height]
  movsxd rax,[rbx+GFXCANVAS.clip_top]
  sub    rax,r12
  jle    .top_ok
  add    r12,rax
  sub    r13,rax
  movsxd rcx,[width]
  imul   rcx,rax
  lea    rsi,[rsi+rcx*4]
.top_ok:
  movsxd rax,[rbx+GFXCANVAS.clip_bottom]
  sub    rax,r12
  cmp    r13,rax
  cmovg  r13,rax
  test   r13,r13
  jle    .done
  movsxd rax,[rbx+GFXCANVAS.stride]
  imul   r12,rax
  add    r12,[rbx+GFXCANVAS.bits]
  lea    r12,[r12+r10*4]
.row:
  fastcall gfx_SpanLayer,r12,rsi,edi,[alpha]
  movsxd rax,[rbx+GFXCANVAS.stride]
  add    r12,rax
  movsxd rax,[width]
  lea    rsi,[rsi+rax*4]
  dec    r13
  jnz    .row
.done:
  ret
endp
