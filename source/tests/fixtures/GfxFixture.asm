; Prüfkörper für src\gfx: macht die internen Funktionen für tests\GfxTests.pb aufrufbar.
; Mit ABI-Wächter für die Tests, ohne ihn für Messung und Schaubild.

format MS64 COFF

include '../../src/abi/proc.inc'
include '../../src/abi/api.inc'

section '.text' code readable executable align 16

include '../../src/gfx/gfx.inc'

api CanvasInit:i, canvas:i, bits:i, stride:l, width:l, height:l
  fastcall gfx_CanvasInit,[canvas],[bits],[stride],[width],[height]
  ret
endp

api ClipIntersect:i, canvas:i, x:l, y:l, width:l, height:l
  fastcall gfx_ClipIntersect,[canvas],[x],[y],[width],[height]
  ret
endp

api Shape:i, canvas:i, x:l, y:l, width:l, height:l, radius:l, thickness:l, paint:i
  fastcall gfx_Shape,[canvas],[x],[y],[width],[height],[radius],[thickness],[paint]
  ret
endp

api EdgeRow:i, edge:i, row:l, radius:l
  fastcall gfx_EdgeRow,[edge],[row],[radius]
  ret
endp

api SpanSolid:i, target:i, count:l, color:l
  fastcall gfx_SpanSolid,[target],[count],[color]
  ret
endp

api SpanMask:i, target:i, mask:i, count:l, color:l
  fastcall gfx_SpanMask,[target],[mask],[count],[color]
  ret
endp

api SpanPixels:i, target:i, source:i, count:l
  fastcall gfx_SpanPixels,[target],[source],[count]
  ret
endp

; Farben first bis first+count-1 eines Verlaufs über length Pixel
api Gradient:i, target:i, color1:l, color2:l, length:l, first:l, count:l
  locals
    .gradient GFXGRADIENT
  endl
  fastcall gfx_GradientInit,addr .gradient,[color1],[color2],[length]
  fastcall gfx_GradientRow,[target],addr .gradient,[first],[count]
  ret
endp

api SpanLayer:i, target:i, source:i, count:l, alpha:l
  fastcall gfx_SpanLayer,[target],[source],[count],[alpha]
  ret
endp

api Image:i, canvas:i, pixels:i, x:l, y:l, width:l, height:l, alpha:l
  fastcall gfx_Image,[canvas],[pixels],[x],[y],[width],[height],[alpha]
  ret
endp
