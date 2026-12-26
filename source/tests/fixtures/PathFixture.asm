; Prüfkörper für src\gfx\path.inc und picture.inc: macht den Zeichner für tests\PathTests.pb aufrufbar.
; Mit ABI-Wächter für die Tests, ohne ihn für Messungen.

format MS64 COFF

include '../../src/abi/proc.inc'
include '../../src/abi/api.inc'
include '../../src/abi/sdk.inc'

section '.text' code readable executable align 16

include '../../src/core/core.inc'
include '../../src/gfx/gfx.inc'
include '../../src/gfx/path.inc'
include '../../src/gfx/scale.inc'
include '../../src/gfx/picture.inc'

func win_Stop                                    ; Shutdown ruft alle auf, die Module fehlen hier
  ret
endp

func txt_Stop
  ret
endp

func fnt_Stop
  ret
endp

func pho_Stop
  ret
endp

api CanvasInit:i, canvas:i, bits:i, stride:l, width:l, height:l
  fastcall gfx_CanvasInit,[canvas],[bits],[stride],[width],[height]
  ret
endp

; Zeichnet einen Pfad ohne den Umweg über ein Bild. matrix = 6 FLOAT, Pfad -> Pixel
; stroke = PTHSTROKE oder 0 für die Fläche, dash = PTHDASH oder 0. Ausgabe: 1 oder 0, wenn der Speicher nicht reicht
api PathDraw:l uses rbx, canvas:i, commands:i, count:l, points:i, matrix:i, stroke:i, rule:l, paint:i, dash:i
  locals
    .pth PTH
  endl
  fastcall pth_Begin,addr .pth,[canvas]
  mov    rdx,[matrix]
  lea    rcx,[.pth.matrix]
  xor    ebx,ebx
.scale:
  movss  xmm0,[rdx+rbx*4]
  mulss  xmm0,[pth_subpixels]
  movss  [rcx+rbx*4],xmm0
  inc    ebx
  cmp    ebx,6
  jb     .scale
  cmp    [dash],0
  setne  byte [.pth.fine]
  fastcall pth_Flatten,addr .pth,[commands],[count],[points]
  cmp    [stroke],0
  jne    .stroke
  fastcall pth_FillEdges,addr .pth
  jmp    .render
.stroke:
  cmp    [dash],0
  je     .solid
  fastcall pth_Dash,addr .pth,[dash]
  mov    ebx,eax
  fastcall pth_StrokeEdges,addr .pth,[stroke]
  test   ebx,ebx
  jz     .render
  fastcall pth_Undash,addr .pth
  jmp    .render
.solid:
  fastcall pth_StrokeEdges,addr .pth,[stroke]
.render:
  fastcall pth_Render,addr .pth,[rule],[paint]
  xor    ebx,ebx
  cmp    [.pth.failed],0
  sete   bl
  fastcall pth_End,addr .pth
  mov    eax,ebx
  ret
endp

api GradientRow:i, target:i, paint:i, x:l, y:l, count:l
  fastcall pth_GradientRow,[target],[paint],[x],[y],[count]
  ret
endp

; Zeichnet ein Bild wie ein Control, slot wie bei pic_Draw
api PictureDraw:l, slot:i, picture:i, canvas:i, x:l, y:l, width:l, height:l, color:l, alpha:l
  fastcall pic_Get,[picture]
  test   rax,rax
  jz     .failed
  fastcall pic_Draw,[slot],rax,[canvas],[x],[y],[width],[height],[color],[alpha]
  mov    eax,1
.failed:
  ret
endp

; Setzt die Farben des Designs, wie es thm_Apply tut
api SetColors:l uses rsi rdi, colors:i
  mov    rsi,[colors]
  lea    rdi,[pic_colors]
  mov    ecx,PIC_ROLES
  rep    movsd
  inc    [pic_epoch]
  mov    eax,1
  ret
endp

api SlotFree:i, slot:i
  mov    rax,[slot]
  fastcall mem_Free,qword [rax]
  mov    rax,[slot]
  mov    qword [rax],0
  ret
endp

; Der wievielte mem_Alloc scheitert, 0 = keiner. Nur im Testbuild
api FailAt:l, number:l
  mov    eax,[number]
  mov    [mem_fail],eax
  ret
endp

api Count:l
  mov    eax,[mem_count]
  ret
endp

api ObjectFree:l, handle:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall obj_Free,[handle]
.failed:
  ret
endp
