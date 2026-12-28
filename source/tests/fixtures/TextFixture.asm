; Prüfkörper für src\text: macht die internen Funktionen für tests\TextTests.pb aufrufbar.
; Mit ABI-Wächter für die Tests, ohne ihn für Messung und Schaubild.

format MS64 COFF

include '../../src/abi/proc.inc'
include '../../src/abi/api.inc'
include '../../src/abi/sdk.inc'

section '.text' code readable executable align 16

include '../../src/core/core.inc'
include '../../src/gfx/gfx.inc'
include '../../src/text/text.inc'

func win_Stop                                    ; Shutdown ruft beide auf, die Module fehlen hier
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

api ClipIntersect:i, canvas:i, x:l, y:l, width:l, height:l
  fastcall gfx_ClipIntersect,[canvas],[x],[y],[width],[height]
  ret
endp

api FontCreate:i, family:s, size:f, weight:l, italic:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall txt_FontCreate,[family],float dword [size],[weight],[italic],DWRITE_FONT_STRETCH_NORMAL
.failed:
  ret
endp

api FontFree:i, font:i
  fastcall txt_FontFree,[font]
  ret
endp

api LayoutCreate:i, font:i, text:s, width:l, height:l, flags:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall txt_LayoutCreate,[font],[text],[width],[height],[flags]
.failed:
  ret
endp

; Textzeiger 0, das lässt sich aus PureBasic nicht direkt übergeben
api LayoutCreateNull:i, font:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall txt_LayoutCreate,[font],0,100,20,0
.failed:
  ret
endp

api LayoutFree:i, layout:i
  fastcall txt_LayoutFree,[layout]
  ret
endp

api LayoutResize:l, layout:i, width:l, height:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall txt_LayoutResize,[layout],[width],[height]
.failed:
  ret
endp

api Measure:l, layout:i, size:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall txt_Measure,[layout],[size]
.failed:
  ret
endp

api Draw:l, canvas:i, layout:i, x:l, y:l, color:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall txt_Draw,[canvas],[layout],[x],[y],[color]
.failed:
  ret
endp

; Der wievielte Aufruf von mem_Alloc oder com_Check scheitern soll, 0 = keiner. Nur im Testbuild
api FailAt:l, memory:l, com:l
  mov    eax,[memory]
  mov    [mem_fail],eax
  mov    eax,[com]
  mov    [com_fail],eax
  ret
endp

; Auswertung eines HRESULT
api CheckResult:l, value:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall com_Check,[value]
.failed:
  ret
endp

; Belegte Blöcke und COM-Objekte
api Count:l
  mov    eax,[mem_count]
  ret
endp

; Adresse von txt_renderer, um die Rückrufe einzeln zu prüfen
api Renderer:i
  lea    rax,[txt_renderer]
  ret
endp
