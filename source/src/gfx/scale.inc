; gfx/scale.inc - Fotos in jeder Größe zeichnen
;
; Verkleinert wird mit dem Mittel der ganzen Fläche, die ein Pixel des Ziels im Foto bedeckt, vergrößert bilinear.
; Beides läuft getrennt je Richtung: Jede Spalte und jede Zeile des Ziels hat ihre Gewichte (SCLSPAN), sie ergeben zusammen
; genau SCL_ONE. Eine einfarbige Fläche behält so ihre Farbe, und kein Kanal wird größer als sein Alpha.
;
; Zuerst entsteht aus einer Zeile des Fotos eine in der Breite des Ziels, acht Bit und sieben dahinter je Kanal. Die
; Zeilen zusammen ergeben die Pixel. Die einfache Referenzversion steht in tests\PhotoTests.pb.

SCL_ONE   = 1 shl 14                             ; passt in ein Wort mit Vorzeichen, für PMADDWD
SCL_SHIFT = 7+14                                 ; Summe -> Pixel

; Was eine Spalte oder Zeile des Ziels vom Foto braucht. Ihre Gewichte (WORD) stehen nacheinander hinter allen SCLSPAN
struct SCLSPAN
  first dd ?
  count dd ?
ends

; Zeichnet ein Foto in ein Rechteck, mit Clip.
; Eingabe: pixels = vormultiplizierte Pixel ohne Lücke zwischen den Zeilen, die erste oben; source_width,
; source_height = seine Größe, x bis height = Rechteck in Pixeln
; Reicht der Speicher nicht, fehlt das Foto. Zerstört: flüchtige Register
func scl_Draw uses rbx rsi rdi r12 r13 r14 r15, canvas:i, pixels:i, source_width:l, source_height:l, x:l, y:l, width:l, height:l
  locals
    .columns dq ?                                ; SCLSPAN der Spalten und der Zeilen
    .rows    dq ?
    .cache   rq 2                                ; Zeilen des Fotos in der Breite des Ziels, gerade und ungerade
    .sum     dq ?
    .line    dq ?                                ; fertige Pixel einer Zeile
    .weights dq ?                                ; der nächsten Zeile
    .target  dq ?
    .cached  rd 2                                ; welche Zeilen in .cache stehen
    .left    dd ?                                ; sichtbarer Teil des Rechtecks
    .top     dd ?
    .right   dd ?
    .bottom  dd ?
    .padded  dd ?                                ; Pixel je Zeile, auf vier aufgerundet
  endl
  mov    eax,[width]
  cmp    eax,[source_width]
  jne    .scale
  mov    eax,[height]
  cmp    eax,[source_height]
  jne    .scale
  fastcall gfx_Image,[canvas],[pixels],[x],[y],[width],[height],255
  ret

.scale:
  xor    esi,esi                                 ; rsi = alles, was hier belegt ist
  mov    [.columns],rsi
  mov    [.rows],rsi
  mov    rbx,[canvas]
  macro scl_side place,size,near,far
  { movsxd rax,[rbx+GFXCANVAS.clip_#near]
     movsxd rdx,[rbx+GFXCANVAS.clip_#far]
     movsxd rcx,[place]
     sub    rax,rcx
     sub    rdx,rcx
     xor    ecx,ecx
     test   rax,rax
     cmovs  rax,rcx
     movsxd rcx,[size]
     cmp    rdx,rcx
     cmovg  rdx,rcx
     cmp    rax,rdx
     jge    .done
     mov    [.#near],eax
     mov    [.#far],edx }
  scl_side x,width,left,right
  scl_side y,height,top,bottom

  fastcall scl_Axis,[source_width],[width],[.left],[.right]
  mov    [.columns],rax
  test   rax,rax
  jz     .done
  fastcall scl_Axis,[source_height],[height],[.top],[.bottom]
  mov    [.rows],rax
  test   rax,rax
  jz     .done
  mov    r12d,[.right]                           ; r12d = Pixel je Zeile
  sub    r12d,[.left]
  lea    eax,[r12+3]
  and    eax,-4
  mov    [.padded],eax
  imul   rcx,rax,2*8+16+4
  fastcall mem_Alloc,rcx
  mov    rsi,rax
  test   rax,rax
  jz     .done
  mov    ecx,[.padded]
  mov    [.sum],rax
  shl    rcx,3
  lea    rax,[rax+rcx*2]
  mov    [.cache],rax
  add    rax,rcx
  mov    [.cache+8],rax
  add    rax,rcx
  mov    [.line],rax
  mov    [.cached],-1
  mov    [.cached+4],-1

  movsxd rax,[.top]
  movsxd rcx,[y]
  add    rax,rcx
  movsxd rcx,[rbx+GFXCANVAS.stride]
  imul   rax,rcx
  add    rax,[rbx+GFXCANVAS.bits]
  movsxd rcx,[.left]
  movsxd rdx,[x]
  add    rcx,rdx
  lea    rax,[rax+rcx*4]
  mov    [.target],rax
  mov    r13,[.rows]                             ; r13 = SCLSPAN der Zeile, r14d = so viele Zeilen noch
  mov    r14d,[.bottom]
  sub    r14d,[.top]
  lea    rax,[r13+r14*sizeof.SCLSPAN]
  mov    [.weights],rax
.row:
  mov    r15d,[r13+SCLSPAN.first]                ; r15d = Zeile im Foto, edi = so viele davon noch
  mov    edi,[r13+SCLSPAN.count]
.source:
  mov    ebx,r15d
  and    ebx,1
  cmp    [.cached+rbx*4],r15d                    ; benachbarte Zeilen brauchen oft dieselbe noch einmal
  je     .ready
  mov    [.cached+rbx*4],r15d
  mov    eax,[source_width]
  imul   rax,r15
  mov    rcx,[pixels]
  lea    rdx,[rcx+rax*4]
  mov    r8,[.columns]
  lea    rax,[r8+r12*sizeof.SCLSPAN]
  fastcall scl_Columns,[.cache+rbx*8],rdx,r8,r12d,rax
.ready:
  mov    rax,[.weights]
  movzx  r8d,word [rax]
  add    rax,2
  mov    [.weights],rax
  fastcall scl_Add,[.sum],[.cache+rbx*8],r8d,[.padded]
  inc    r15d
  dec    edi
  jnz    .source
  fastcall scl_Pack,[.line],[.sum],[.padded]
  fastcall gfx_SpanLayer,[.target],[.line],r12d,255
  mov    rax,[canvas]
  movsxd rax,[rax+GFXCANVAS.stride]
  add    [.target],rax
  add    r13,sizeof.SCLSPAN
  dec    r14d
  jnz    .row
.done:
  fastcall mem_Free,rsi
  fastcall mem_Free,[.columns]
  fastcall mem_Free,[.rows]
  ret
endp

; Berechnet die Gewichte einer Richtung.
; Eingabe: source, target = Pixel im Foto und im Ziel, head bis tail-1 = welche davon
; Ausgabe: rax = SCLSPAN je Pixel, dahinter die Gewichte, mem_Free gibt es frei; bei Fehler 0
; Zerstört: flüchtige Register
func scl_Axis uses rbx rsi rdi r12 r13 r14 r15, source:l, target:l, head:l, tail:l
  mov    esi,ecx                                 ; rsi = source, rdi = target
  mov    edi,edx
  mov    ebx,r8d                                 ; rbx = Pixel im Ziel
  mov    eax,r9d                                 ; Platz: jedes Pixel des Fotos einmal, dazu zwei je Spalte
  imul   rax,rsi
  xor    edx,edx
  div    rdi
  mov    r12,rax
  mov    eax,ebx
  imul   rax,rsi
  xor    edx,edx
  div    rdi
  sub    r12,rax
  mov    ecx,[tail]
  sub    ecx,ebx
  imul   rcx,rcx,sizeof.SCLSPAN+2*2
  lea    rcx,[rcx+r12*2+8]
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .failed
  mov    r12,rax                                 ; r12 = SCLSPAN, r13 = nächstes Gewicht
  mov    r13d,[tail]
  sub    r13d,ebx
  lea    r13,[rax+r13*sizeof.SCLSPAN]
  mov    qword [source],rax                      ; das Ergebnis
  cmp    rdi,rsi
  ja     .grow

  ; Ein Pixel des Ziels bedeckt source Einheiten, eines im Foto hat target davon. Gerundet wird die Summe der Gewichte,
  ; nicht jedes einzeln, dann bleibt am Ende nichts übrig
.area:
  mov    rax,rbx
  imul   rax,rsi
  xor    edx,edx
  div    rdi
  mov    [r12+SCLSPAN.first],eax
  mov    r8,rdi                                  ; r8 = Summe der Einheiten, r9d = der Gewichte, r10d = Pixel
  sub    r8,rdx
  xor    r9d,r9d
  xor    r10d,r10d
.part:
  cmp    r8,rsi
  cmova  r8,rsi
  mov    rax,r8
  shl    rax,14
  assert SCL_ONE = 1 shl 14
  xor    edx,edx
  div    rsi
  mov    ecx,eax
  sub    ecx,r9d
  mov    r9d,eax
  mov    [r13],cx
  add    r13,2
  inc    r10d
  cmp    r8,rsi
  je     .complete
  add    r8,rdi
  jmp    .part
.complete:
  mov    [r12+SCLSPAN.count],r10d
  add    r12,sizeof.SCLSPAN
  inc    ebx
  cmp    ebx,[tail]
  jb     .area
  mov    rax,qword [source]
.failed:
  ret

  ; Mitte des Pixels im Ziel -> Stelle zwischen zwei Mitten im Foto: ((2i+1)*source - target) / (2*target)
.grow:
  lea    r14,[rdi*2]
  lea    r15,[rsi-1]
.between:
  lea    rax,[rbx*2+1]
  imul   rax,rsi
  xor    r9d,r9d                                 ; r9d = Gewicht des zweiten
  sub    rax,rdi
  jns    .inside
  xor    eax,eax                                 ; vor der ersten Mitte und hinter der letzten gilt der Rand
  jmp    .edge
.inside:
  xor    edx,edx
  div    r14
  cmp    rax,r15
  jae    .edge
  mov    r8,rax
  mov    rax,rdx
  shl    rax,14
  xor    edx,edx
  div    r14
  mov    r9d,eax
  mov    rax,r8
.edge:
  mov    [r12+SCLSPAN.first],eax
  mov    ecx,SCL_ONE
  sub    ecx,r9d
  mov    [r13],cx
  add    r13,2
  mov    r10d,1
  test   r9d,r9d
  jz     .single
  mov    [r13],r9w
  add    r13,2
  mov    r10d,2
.single:
  mov    [r12+SCLSPAN.count],r10d
  add    r12,sizeof.SCLSPAN
  inc    ebx
  cmp    ebx,[tail]
  jb     .between
  mov    rax,qword [source]
  ret
endp

; Rechnet eine Zeile des Fotos auf die Breite des Ziels um: je Kanal rund(Summe(Pixel * Gewicht) / 128)
; Eingabe: target = vier WORD je Pixel, source = Pixel 0 der Zeile, spans = count SCLSPAN, count > 0
; Zerstört: rax, rcx, r8-r11, xmm0-xmm5
func scl_Columns, target:i, source:i, spans:i, count:l, weights:i
  mov    r10,[weights]
  pxor   xmm5,xmm5
.column:
  mov    eax,[r8+SCLSPAN.first]
  mov    r11d,[r8+SCLSPAN.count]
  lea    rax,[rdx+rax*4]
  movdqa xmm3,dqword [scl_half_row]
  sub    r11d,2
  jl     .odd
.pair:                                           ; Kanäle zweier Pixel nebeneinander, PMADDWD addiert sie gleich
  movq   xmm0,[rax]
  movdqa xmm1,xmm0
  psrlq  xmm1,32
  punpcklbw xmm0,xmm1
  punpcklbw xmm0,xmm5
  movd   xmm2,dword [r10]
  pshufd xmm2,xmm2,0
  pmaddwd xmm0,xmm2
  paddd  xmm3,xmm0
  add    rax,8
  add    r10,4
  sub    r11d,2
  jge    .pair
.odd:
  test   r11d,1
  jz     .store
  movd   xmm0,dword [rax]
  punpcklbw xmm0,xmm5
  punpcklwd xmm0,xmm5
  movzx  eax,word [r10]
  movd   xmm2,eax
  pshufd xmm2,xmm2,0
  pmaddwd xmm0,xmm2
  paddd  xmm3,xmm0
  add    r10,2
.store:
  psrld  xmm3,7
  packssdw xmm3,xmm3
  movq   [rcx],xmm3
  add    rcx,8
  add    r8,sizeof.SCLSPAN
  dec    r9d
  jnz    .column
  ret
endp

; Addiert eine Zeile aus scl_Columns mit ihrem Gewicht. Eingabe: sum = vier DWORD je Pixel, auf 16 Byte ausgerichtet wie
; row, count = gerade Zahl > 0. Zerstört: rcx, rdx, r9, xmm0-xmm4
func scl_Add, sum:i, row:i, weight:l, count:l
  movd   xmm4,r8d
  pshuflw xmm4,xmm4,0
  punpcklqdq xmm4,xmm4
.pair:
  movdqa xmm0,dqword [rdx]
  movdqa xmm1,xmm0
  pmullw xmm0,xmm4
  pmulhw xmm1,xmm4
  movdqa xmm2,xmm0
  punpcklwd xmm0,xmm1
  punpckhwd xmm2,xmm1
  paddd  xmm0,dqword [rcx]
  paddd  xmm2,dqword [rcx+16]
  movdqa dqword [rcx],xmm0
  movdqa dqword [rcx+16],xmm2
  add    rcx,32
  add    rdx,16
  sub    r9d,2
  jnz    .pair
  ret
endp

; Macht aus den Summen Pixel und setzt sie auf 0. Eingabe: count = Vielfaches von vier, > 0
; Zerstört: rcx, rdx, r8, xmm0-xmm5
func scl_Pack, target:i, sum:i, count:l
  pxor   xmm5,xmm5
  movdqa xmm4,dqword [scl_half]
.four:
  irp number,0,1,2,3
  { movdqa xmm#number,dqword [rdx+number*16]
     movdqa dqword [rdx+number*16],xmm5
     paddd  xmm#number,xmm4
     psrld  xmm#number,SCL_SHIFT }
  packssdw xmm0,xmm1
  packssdw xmm2,xmm3
  packuswb xmm0,xmm2
  movdqu [rcx],xmm0
  add    rcx,16
  add    rdx,64
  sub    r8d,4
  jnz    .four
  ret
endp

postpone
{
section '.data' data readable writeable align 16

scl_half_row dd 4 dup 64
scl_half     dd 4 dup 1 shl (SCL_SHIFT-1)
}
