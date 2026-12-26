; gfx/span.inc - die inneren Schleifen des Rasterizers in SSE2
;
; Überblendet wird je Kanal mit exakter Rundung: ziel = rund((farbe*a + ziel*(255-a)) / 255). Der
; Alphakanal der Farbe zählt dabei als 255, das Ziel bleibt so richtig vormultipliziert.
; Die einfachen Referenzversionen stehen in tests\GfxTests.pb.

; Mischt acht Worte: d = rund((s*a + d*(255-a)) / 255). Zerstört s und a
macro gfx_mix d,s,a
{ pmullw s,a
  pxor   a,dqword [gfx_255]
  pmullw d,a
  paddw  d,s
  gfx_div255 d,a }

; Teilt acht Worte bis 65025 gerundet durch 255
macro gfx_div255 value,temp
{ paddw  value,dqword [gfx_128]
  movdqa temp,value
  psrlw  temp,8
  paddw  value,temp
  psrlw  value,8 }

; Legt zwei vormultiplizierte Pixel s über d, Deckkraft in xmm7. Zerstört s, xmm4, xmm6
macro gfx_layer d,s
{ pmullw s,xmm7
  gfx_div255 s,xmm4
  pshuflw xmm6,s,0FFh
  pshufhw xmm6,xmm6,0FFh
  pxor   xmm6,dqword [gfx_255]
  pmullw d,xmm6
  gfx_div255 d,xmm4
  paddw  d,s }

; Füllt count Pixel mit einer Farbe.
; Zerstört: rax, rcx, rdx, xmm0-xmm5
func gfx_SpanSolid, target:i, count:l, color:l
  mov    eax,r8d
  shr    eax,24
  jz     .done
  or     r8d,0FF000000h
  movd   xmm3,r8d
  cmp    eax,255
  je     .opaque
  pxor   xmm5,xmm5
  punpcklbw xmm3,xmm5
  punpcklqdq xmm3,xmm3
  movd   xmm2,eax
  pshuflw xmm2,xmm2,0
  punpcklqdq xmm2,xmm2
  pmullw xmm3,xmm2                               ; xmm3 = farbe*a + 128
  paddw  xmm3,dqword [gfx_128]
  pxor   xmm2,dqword [gfx_255]                   ; xmm2 = 255 - a
  sub    edx,4
  jl     .blend_tail
.blend:
  movdqu xmm0,[rcx]
  movdqa xmm1,xmm0
  punpcklbw xmm0,xmm5
  punpckhbw xmm1,xmm5
  pmullw xmm0,xmm2
  pmullw xmm1,xmm2
  paddw  xmm0,xmm3
  paddw  xmm1,xmm3
  movdqa xmm4,xmm0
  psrlw  xmm4,8
  paddw  xmm0,xmm4
  psrlw  xmm0,8
  movdqa xmm4,xmm1
  psrlw  xmm4,8
  paddw  xmm1,xmm4
  psrlw  xmm1,8
  packuswb xmm0,xmm1
  movdqu [rcx],xmm0
  add    rcx,16
  sub    edx,4
  jge    .blend
.blend_tail:
  add    edx,4
  jle    .done
.blend_one:
  movd   xmm0,dword [rcx]
  punpcklbw xmm0,xmm5
  pmullw xmm0,xmm2
  paddw  xmm0,xmm3
  movdqa xmm4,xmm0
  psrlw  xmm4,8
  paddw  xmm0,xmm4
  psrlw  xmm0,8
  packuswb xmm0,xmm0
  movd   dword [rcx],xmm0
  add    rcx,4
  dec    edx
  jnz    .blend_one
  ret

.opaque:
  pshufd xmm3,xmm3,0
  sub    edx,4
  jl     .fill_tail
.fill:
  movdqu [rcx],xmm3
  add    rcx,16
  sub    edx,4
  jge    .fill
.fill_tail:
  add    edx,4
  jle    .done
.fill_one:
  mov    [rcx],r8d
  add    rcx,4
  dec    edx
  jnz    .fill_one
.done:
  ret
endp

; Füllt count Pixel mit einer Farbe, mask enthält je Pixel die Deckung (0-255).
; Zerstört: rax, rcx, rdx, r8, xmm0-xmm5
func gfx_SpanMask uses xmm6 xmm7, target:i, mask:i, count:l, color:l
  mov    eax,r9d
  shr    eax,24
  pxor   xmm5,xmm5
  movd   xmm7,eax
  pshuflw xmm7,xmm7,0                            ; xmm7 = Alpha der Farbe, vier Worte
  or     r9d,0FF000000h
  movd   xmm6,r9d
  punpcklbw xmm6,xmm5
  punpcklqdq xmm6,xmm6                           ; xmm6 = Farbe, zwei Pixel
  sub    r8d,4
  jl     .tail
.four:
  mov    eax,[rdx]
  test   eax,eax
  jz     .skip
  movd   xmm3,eax
  punpcklbw xmm3,xmm5
  pmullw xmm3,xmm7
  gfx_div255 xmm3,xmm4                           ; Alpha je Pixel
  punpcklwd xmm3,xmm3
  pshufd xmm4,xmm3,0FAh                          ; Pixel 2 und 3
  pshufd xmm3,xmm3,050h                          ; Pixel 0 und 1
  movdqu xmm0,[rcx]
  movdqa xmm1,xmm0
  punpcklbw xmm0,xmm5
  punpckhbw xmm1,xmm5
  movdqa xmm2,xmm6
  gfx_mix xmm0,xmm2,xmm3
  movdqa xmm2,xmm6
  gfx_mix xmm1,xmm2,xmm4
  packuswb xmm0,xmm1
  movdqu [rcx],xmm0
.skip:
  add    rcx,16
  add    rdx,4
  sub    r8d,4
  jge    .four
.tail:
  add    r8d,4
  jle    .done
.one:
  movzx  eax,byte [rdx]
  movd   xmm3,eax
  pmullw xmm3,xmm7
  gfx_div255 xmm3,xmm4
  pshuflw xmm3,xmm3,0
  movd   xmm0,dword [rcx]
  punpcklbw xmm0,xmm5
  movdqa xmm2,xmm6
  gfx_mix xmm0,xmm2,xmm3
  packuswb xmm0,xmm0
  movd   dword [rcx],xmm0
  add    rcx,4
  inc    rdx
  dec    r8d
  jnz    .one
.done:
  ret
endp

; Blendet count Farben (nicht vormultipliziert) über das Ziel.
; Zerstört: rcx, rdx, r8, xmm0-xmm5
func gfx_SpanPixels uses xmm6, target:i, source:i, count:l
  pxor   xmm5,xmm5
  sub    r8d,4
  jl     .tail
.four:
  movdqu xmm2,[rdx]
  movdqa xmm3,xmm2
  punpcklbw xmm2,xmm5
  punpckhbw xmm3,xmm5
  pshuflw xmm4,xmm2,0FFh
  pshufhw xmm4,xmm4,0FFh                         ; Alpha der Pixel 0 und 1
  por    xmm2,dqword [gfx_alpha]
  movdqu xmm0,[rcx]
  movdqa xmm1,xmm0
  punpcklbw xmm0,xmm5
  punpckhbw xmm1,xmm5
  gfx_mix xmm0,xmm2,xmm4
  pshuflw xmm6,xmm3,0FFh
  pshufhw xmm6,xmm6,0FFh                         ; Alpha der Pixel 2 und 3
  por    xmm3,dqword [gfx_alpha]
  gfx_mix xmm1,xmm3,xmm6
  packuswb xmm0,xmm1
  movdqu [rcx],xmm0
  add    rcx,16
  add    rdx,16
  sub    r8d,4
  jge    .four
.tail:
  add    r8d,4
  jle    .done
.one:
  movd   xmm2,dword [rdx]
  punpcklbw xmm2,xmm5
  pshuflw xmm4,xmm2,0FFh
  por    xmm2,dqword [gfx_alpha]
  movd   xmm0,dword [rcx]
  punpcklbw xmm0,xmm5
  gfx_mix xmm0,xmm2,xmm4
  packuswb xmm0,xmm0
  movd   dword [rcx],xmm0
  add    rcx,4
  add    rdx,4
  dec    r8d
  jnz    .one
.done:
  ret
endp

; Legt count vormultiplizierte Pixel über das Ziel: s = rund(quelle*alpha / 255),
; ziel = s + rund(ziel*(255 - Alpha von s) / 255). Kein Kanal der Quelle ist größer als ihr Alpha.
; Eingabe: alpha = 0 bis 255
; Zerstört: rcx, rdx, r8, xmm0-xmm5
func gfx_SpanLayer uses xmm6 xmm7, target:i, source:i, count:l, alpha:l
  pxor   xmm5,xmm5
  movd   xmm7,r9d
  pshuflw xmm7,xmm7,0
  punpcklqdq xmm7,xmm7
  sub    r8d,4
  jl     .tail
.four:
  movdqu xmm2,[rdx]
  movdqa xmm3,xmm2
  punpcklbw xmm2,xmm5
  punpckhbw xmm3,xmm5
  movdqu xmm0,[rcx]
  movdqa xmm1,xmm0
  punpcklbw xmm0,xmm5
  punpckhbw xmm1,xmm5
  gfx_layer xmm0,xmm2
  gfx_layer xmm1,xmm3
  packuswb xmm0,xmm1
  movdqu [rcx],xmm0
  add    rcx,16
  add    rdx,16
  sub    r8d,4
  jge    .four
.tail:
  add    r8d,4
  jle    .done
.one:
  movd   xmm2,dword [rdx]
  punpcklbw xmm2,xmm5
  movd   xmm0,dword [rcx]
  punpcklbw xmm0,xmm5
  gfx_layer xmm0,xmm2
  packuswb xmm0,xmm0
  movd   dword [rcx],xmm0
  add    rcx,4
  add    rdx,4
  dec    r8d
  jnz    .one
.done:
  ret
endp

; Schreibt count Farben eines Verlaufs ab Stelle first.
; Eingabe: gradient = GFXGRADIENT, auf 16 Byte ausgerichtet; count > 0
; Zerstört: rcx, r9, xmm0-xmm3
func gfx_GradientRow, target:i, gradient:i, first:l, count:l
  movd   xmm1,r8d
  pshufd xmm1,xmm1,0
  movdqa xmm2,dqword [rdx+GFXGRADIENT.step]
  movdqa xmm0,xmm2                               ; step*first, SSE2 kann nur zwei Produkte zugleich
  pmuludq xmm0,xmm1
  movdqa xmm3,xmm2
  psrlq  xmm3,32
  pmuludq xmm3,xmm1
  pshufd xmm0,xmm0,08h
  pshufd xmm3,xmm3,08h
  punpckldq xmm0,xmm3
  paddd  xmm0,dqword [rdx+GFXGRADIENT.base]
.pixel:
  movdqa xmm1,xmm0
  psrld  xmm1,16
  packssdw xmm1,xmm1
  packuswb xmm1,xmm1
  movd   dword [rcx],xmm1
  paddd  xmm0,xmm2
  add    rcx,4
  dec    r9d
  jnz    .pixel
  ret
endp

postpone
{
section '.data' data readable writeable align 16

gfx_128   dw 8 dup 128
gfx_255   dw 8 dup 255
gfx_alpha dw 0,0,0,255,0,0,0,255
}
