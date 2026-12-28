; text/outline.inc - Umrisse von Text als Pfad aus Linien und Kurven
;
; Text in einem SVG-Bild ist eine Form wie jede andere: Er lässt sich drehen, mit einem Verlauf füllen und
; umranden. DirectWrite setzt die Zeile und liefert zu jeder Glyphe den Umriss, src\AsmUI_Svg.pbi macht
; daraus Formen für picture.inc. Alles zählt in Einheiten des Bildes, ab dem Anfang der Grundlinie, y
; wächst nach unten.
;
; Gezählt wird in einem ersten Durchgang, der zweite schreibt in einen Block passender Größe.

struct OUTLINE
  width    dd ?                                  ; FLOAT, auch die nächsten drei
  ascent   dd ?                                  ; Höhe der Schrift über der Grundlinie
  descent  dd ?                                  ; und darunter
  x_height dd ?                                  ; Höhe von x
  command_count dd ?
  point_count   dd ?
  commands dq ?                                  ; PTH_..., im ersten Durchgang 0
  points   dq ?                                  ; je zwei FLOAT
  x        dd ?                                  ; FLOAT: hier beginnt das Stück, das gerade entsteht
  failed   dd ?                                  ; 1 = Fehler in out_DrawGlyphRun
  under_top   dd ?                               ; FLOAT, auch die nächsten: Oberkante und Dicke eines Strichs unter
  under_size  dd ?                               ; dem Text, unterhalb der Grundlinie positiv
  strike_top  dd ?                               ; und durch den Text
  strike_size dd ?
ends

; Nimmt die Umrisse entgegen, für DirectWrite ein ID2D1SimplifiedGeometrySink
struct OUTSINK
  methods dq ?
  outline dq ?
ends

; Nur für das Modul AUISvg: Umrisse einer Zeile Text.
; Eingabe: family = Schrift, fehlt sie, nimmt DirectWrite eine andere, size > 0, weight = 1 bis 999,
;          spacing = zusätzlicher Abstand hinter jedem Zeichen
; Ausgabe: OUTLINE, bei Fehler 0
api OutlineCreate:i uses rbx rsi rdi, family:s, size:f, weight:l, italic:l, spacing:f, text:s
  xor    ebx,ebx                                 ; rbx = OUTLINE, rsi = TXTLAYOUT, rdi = TXTFONT
  xor    esi,esi
  xor    edi,edi
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall txt_FontCreate,[family],float dword [size],[weight],[italic],DWRITE_FONT_STRETCH_NORMAL
  mov    rdi,rax
  test   rax,rax
  jz     .failed
  fastcall txt_LayoutCreate,rdi,[text],1 shl 24,0,0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  fastcall txt_Space,rsi,float dword [spacing]
  test   eax,eax
  jz     .failed
  fastcall out_Trace,rsi
  mov    rbx,rax
.failed:
  fastcall txt_LayoutFree,rsi
  fastcall txt_FontFree,rdi
  mov    rax,rbx
  ret
endp

; Nur für das Modul AUISvg: gibt Umrisse frei
api OutlineFree:l, outline:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall mem_Free,[outline]
  mov    eax,1
.failed:
  ret
endp

; Nur für das Modul AUISvg: Gibt es diese Schrift auf dem System oder aus FontFromMemory? Ausgabe: 1 oder 0, bei Fehler auch 0
api OutlineFamily:l uses rbx, family:s
  locals
    .collection dq ?
    .loaded     dq ?
    .index      dd ?
    .exists     dd ?
  endl
  xor    ebx,ebx
  mov    [.collection],rbx
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall txt_Start
  test   eax,eax
  jz     .failed
  cmp    [family],0
  je     .failed
  fastcall txt_Loaded,[family],addr .loaded
  test   eax,eax
  jz     .failed
  inc    ebx
  cmp    [.loaded],0
  jne    .failed                                 ; gefunden
  dec    ebx
  comcall [txt_factory],IDWriteFactory2.GetSystemFontCollection,addr .collection,0
  fastcall com_Created,eax,addr .collection
  test   eax,eax
  jz     .failed
  comcall [.collection],IDWriteFontCollection.FindFamilyName,[family],addr .index,addr .exists
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  cmp    [.exists],0
  setne  bl
.failed:
  fastcall com_Release,addr .collection
  mov    eax,ebx
  ret
endp

; Holt die Umrisse eines Layouts.
; Ausgabe: rax = OUTLINE, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func out_Trace uses rbx rsi, layout:i
  locals
    .count   OUTLINE
    .metrics DWRITE_TEXT_METRICS
  endl
  xor    ebx,ebx
  mov    rax,[layout]
  mov    rsi,[rax+TXTLAYOUT.layout]
  pxor   xmm0,xmm0
  movups dqword [.count],xmm0
  movups dqword [.count+16],xmm0
  movups dqword [.count+32],xmm0
  movups dqword [.count+48],xmm0
  assert sizeof.OUTLINE = 64
  comcall rsi,IDWriteTextLayout.GetMetrics,addr .metrics
  fastcall com_Check,eax
  test   eax,eax
  jz     .done
  mov    eax,[.metrics.widthIncludingTrailingWhitespace]
  mov    [.count.width],eax
  fastcall out_Draw,rsi,addr .count
  test   eax,eax
  jz     .done
  mov    ecx,[.count.point_count]                ; hinter die Struktur kommen Punkte, dann Kommandos
  mov    eax,[.count.command_count]
  lea    rcx,[rax+rcx*8+sizeof.OUTLINE]
  fastcall mem_Alloc,rcx
  mov    rbx,rax
  test   rax,rax
  jz     .done
  mov    ecx,[.count.width]
  mov    [rbx+OUTLINE.width],ecx
  lea    rdx,[rbx+sizeof.OUTLINE]
  mov    [rbx+OUTLINE.points],rdx
  mov    ecx,[.count.point_count]
  lea    rdx,[rdx+rcx*8]
  mov    [rbx+OUTLINE.commands],rdx
  fastcall out_Draw,rsi,rbx
  test   eax,eax
  jnz    .done
  fastcall mem_Free,rbx
  xor    ebx,ebx
.done:
  mov    rax,rbx
  ret
endp

; Ein Durchgang. Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func out_Draw uses rbx, layout:i, outline:i
  mov    rbx,[outline]
  comcall [layout],IDWriteTextLayout.Draw,rbx,addr out_renderer,float 0.0,float 0.0
  cmp    [rbx+OUTLINE.failed],0
  jne    .failed                                 ; der Fehlercode steht schon, siehe txt_Render
  fastcall com_Check,eax
  ret
.failed:
  xor    eax,eax
  ret
endp

; --- IDWriteTextRenderer: der Rest steht in text.inc. context ist das OUTLINE ---

; 1 = Grundlinien und Anfänge bleiben, wo sie sind, auch zwischen zwei Pixeln
func out_IsPixelSnappingDisabled, this:i, context:i, disabled:i
  mov    rcx,[disabled]
  mov    dword [rcx],1
  xor    eax,eax
  ret
endp

; Alle Stücke liegen auf derselben Grundlinie, y zählt deshalb nicht
func out_DrawGlyphRun uses rbx rsi rdi, this:i, context:i, x:f, y:f, measuring:l, glyphs:i,\
                                       description:i, effect:i
  locals
    .sink    OUTSINK
    .metrics DWRITE_FONT_METRICS
  endl
  mov    rbx,[context]
  mov    rsi,[glyphs]
  mov    eax,[x]
  mov    [rbx+OUTLINE.x],eax
  lea    rax,[out_sink_methods]
  mov    [.sink.methods],rax
  mov    [.sink.outline],rbx
  cmp    [rbx+OUTLINE.ascent],0                  ; für die Lage zählt die Schrift am Anfang
  jne    .outline
  comcall [rsi+DWRITE_GLYPH_RUN.fontFace],IDWriteFontFace.GetMetrics,addr .metrics
  movzx  eax,[.metrics.designUnitsPerEm]
  test   eax,eax
  jz     .outline
  cvtsi2ss xmm1,eax
  movss  xmm0,[rsi+DWRITE_GLYPH_RUN.fontEmSize]
  divss  xmm0,xmm1                               ; xmm0 = Einheiten des Bildes je Einheit der Schrift
  movzx  eax,[.metrics.ascent]
  cvtsi2ss xmm1,eax
  mulss  xmm1,xmm0
  movss  [rbx+OUTLINE.ascent],xmm1
  movzx  eax,[.metrics.descent]
  cvtsi2ss xmm1,eax
  mulss  xmm1,xmm0
  movss  [rbx+OUTLINE.descent],xmm1
  movzx  eax,[.metrics.xHeight]
  cvtsi2ss xmm1,eax
  mulss  xmm1,xmm0
  movss  [rbx+OUTLINE.x_height],xmm1
  movsx  eax,[.metrics.underlinePosition]        ; die Schrift zählt nach oben
  neg    eax
  cvtsi2ss xmm1,eax
  mulss  xmm1,xmm0
  movss  [rbx+OUTLINE.under_top],xmm1
  movzx  eax,[.metrics.underlineThickness]
  cvtsi2ss xmm1,eax
  mulss  xmm1,xmm0
  movss  [rbx+OUTLINE.under_size],xmm1
  movsx  eax,[.metrics.strikethroughPosition]
  neg    eax
  cvtsi2ss xmm1,eax
  mulss  xmm1,xmm0
  movss  [rbx+OUTLINE.strike_top],xmm1
  movzx  eax,[.metrics.strikethroughThickness]
  cvtsi2ss xmm1,eax
  mulss  xmm1,xmm0
  movss  [rbx+OUTLINE.strike_size],xmm1
.outline:
  mov    edi,[rsi+DWRITE_GLYPH_RUN.bidiLevel]
  and    edi,1                                   ; 1 = von rechts nach links
  comcall [rsi+DWRITE_GLYPH_RUN.fontFace],IDWriteFontFace.GetGlyphRunOutline,\
          float [rsi+DWRITE_GLYPH_RUN.fontEmSize],[rsi+DWRITE_GLYPH_RUN.glyphIndices],\
          [rsi+DWRITE_GLYPH_RUN.glyphAdvances],[rsi+DWRITE_GLYPH_RUN.glyphOffsets],\
          [rsi+DWRITE_GLYPH_RUN.glyphCount],[rsi+DWRITE_GLYPH_RUN.isSideways],edi,addr .sink
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  xor    eax,eax
  ret
.failed:
  mov    [rbx+OUTLINE.failed],1
  mov    eax,E_FAIL
  ret
endp

; --- ID2D1SimplifiedGeometrySink, this ist ein OUTSINK ---

; Füllregel und Art der Strecken: Schriften füllen immer nach PTH_NONZERO
func out_Ignore
  ret
endp

; point ist ein D2D1_POINT_2F als Wert
func out_BeginFigure, this:i, point:i, begin:l
  mov    rcx,[rcx+OUTSINK.outline]
  fastcall out_Emit,rcx,PTH_MOVE,addr point,1
  ret
endp

func out_AddLines uses rbx rsi rdi, this:i, points:i, count:l
  mov    rbx,[rcx+OUTSINK.outline]
  mov    rsi,rdx
  mov    edi,r8d
.next:
  dec    edi
  js     .done
  fastcall out_Emit,rbx,PTH_LINE,rsi,1
  add    rsi,8
  jmp    .next
.done:
  ret
endp

func out_AddBeziers uses rbx rsi rdi, this:i, segments:i, count:l
  mov    rbx,[rcx+OUTSINK.outline]
  mov    rsi,rdx
  mov    edi,r8d
.next:
  dec    edi
  js     .done
  fastcall out_Emit,rbx,PTH_CUBIC,rsi,3
  add    rsi,3*8
  jmp    .next
.done:
  ret
endp

func out_EndFigure, this:i, mode:l
  mov    rcx,[rcx+OUTSINK.outline]
  fastcall out_Emit,rcx,PTH_CLOSE,0,0
  ret
endp

func out_Close
  xor    eax,eax
  ret
endp

; Hängt ein Kommando mit seinen Punkten an, im ersten Durchgang zählt es nur.
; Zerstört: rax, rcx, rdx, r8 bis r11, xmm0, xmm1
func out_Emit, outline:i, command:l, points:i, count:l
  mov    r10,[rcx+OUTLINE.commands]
  test   r10,r10
  jz     .count
  mov    eax,[rcx+OUTLINE.command_count]
  mov    [r10+rax],dl
  mov    r11,[rcx+OUTLINE.points]
  mov    eax,[rcx+OUTLINE.point_count]
  lea    r11,[r11+rax*8]
  movss  xmm1,[rcx+OUTLINE.x]
  mov    r10d,r9d
.point:
  dec    r10d
  js     .count
  movss  xmm0,dword [r8]
  addss  xmm0,xmm1
  movss  dword [r11],xmm0
  mov    eax,[r8+4]
  mov    [r11+4],eax
  add    r8,8
  add    r11,8
  jmp    .point
.count:
  inc    [rcx+OUTLINE.command_count]
  add    [rcx+OUTLINE.point_count],r9d
  ret
endp

postpone
{
section '.data' data readable writeable align 16

out_renderer         dq out_renderer_methods
out_renderer_methods dq txt_QueryInterface,txt_AddRef,txt_AddRef
                     dq out_IsPixelSnappingDisabled,txt_GetCurrentTransform,txt_GetPixelsPerDip
                     dq out_DrawGlyphRun,txt_DrawLine,txt_DrawLine,txt_DrawInlineObject
assert $-out_renderer_methods = IDWriteTextRenderer.DrawInlineObject+8
out_sink_methods     dq txt_QueryInterface,txt_AddRef,txt_AddRef
                     dq out_Ignore,out_Ignore,out_BeginFigure,out_AddLines,out_AddBeziers,out_EndFigure,out_Close
assert $-out_sink_methods = ID2D1SimplifiedGeometrySink.Close+8
}
