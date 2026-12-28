; text/text.inc - Text mit DirectWrite: Schriften, Layouts, Glyphen
;
; DirectWrite bricht um, richtet aus, kürzt und liefert die Glyphen als Graustufen-Deckung. Ein
; TXTLAYOUT behält die Deckung nach dem ersten Zeichnen; danach blendet txt_Draw sie nur noch ein.
; Alle Maße sind Pixel, die Schriftgröße rechnet der Aufrufer auf die DPI um.

include 'encoding/utf8.inc'

extrn '__imp_LoadLibraryExW' as LoadLibraryExW:qword
extrn '__imp_GetProcAddress' as GetProcAddress:qword
extrn '__imp_GetUserDefaultLocaleName' as GetUserDefaultLocaleName:qword
extrn '__imp_lstrlenW' as lstrlenW:qword

; Flags für txt_LayoutCreate. Bit 0-1 und 2-3 sind die Werte von DirectWrite
TXT_LEFT     = DWRITE_TEXT_ALIGNMENT_LEADING
TXT_RIGHT    = DWRITE_TEXT_ALIGNMENT_TRAILING
TXT_CENTER   = DWRITE_TEXT_ALIGNMENT_CENTER
TXT_TOP      = DWRITE_PARAGRAPH_ALIGNMENT_NEAR shl 2
TXT_BOTTOM   = DWRITE_PARAGRAPH_ALIGNMENT_FAR shl 2
TXT_MIDDLE   = DWRITE_PARAGRAPH_ALIGNMENT_CENTER shl 2
TXT_WRAP     = 16                                ; an Wortgrenzen umbrechen
TXT_ELLIPSIS = 32                                ; zu lange Zeilen mit "…" kürzen

TXT_CHUNK    = 256                               ; Pixel je Schritt beim Einblenden
TXT_DOT      = 25CFh                             ; steht im Passwortfeld für ein Zeichen
TXT_JOINER   = 200Dh                             ; unsichtbar, gehört zum Zeichen davor

struct TXTFONT
  format   dq ?                                  ; IDWriteTextFormat
  ellipsis dq ?                                  ; IDWriteInlineObject
  figures  dq ?                                  ; IDWriteTypography für gleich breite Ziffern oder 0
  spacing  dd ?                                  ; FLOAT: zusätzlicher Abstand hinter jedem Zeichen in Pixeln
           dd ?
ends

struct TXTLAYOUT
  layout   dq ?                                  ; IDWriteTextLayout
  runs     dq ?                                  ; erster TXTRUN
  rendered dd ?                                  ; 1 = runs ist vollständig
  failed   dd ?                                  ; 1 = Fehler während txt_Render
  row      dd ?                                  ; Höhe jeder Zeile in Pixeln aus txt_SetRows, 0 = wie es kommt
           dd ?
ends

; Ein Stück Text mit einheitlicher Schrift, die Deckung folgt direkt dahinter
struct TXTRUN
  next   dq ?
  left   dd ?                                    ; relativ zur linken oberen Ecke des Layouts
  top    dd ?
  width  dd ?
  height dd ?
ends

struct TXTSIZE
  width  dd ?                                    ; aufgerundet
  height dd ?
  lines  dd ?
ends

; Ein Zeichen im Layout. Es kann aus mehreren UTF-16-Einheiten bestehen, zum Beispiel ein Emoji oder
; ein Buchstabe mit kombinierendem Akzent. Pixel sind relativ zur linken oberen Ecke des Layouts.
struct TXTHIT
  start  dd ?                                    ; Stelle des Zeichens
  stop   dd ?                                    ; Stelle dahinter, am Textende gleich start
  edge   dd ?                                    ; nur txt_HitPoint: welche von beiden näher liegt
  x      dd ?                                    ; Cursor vor dem Zeichen, mit after = 1 dahinter
  top    dd ?                                    ; Zeile
  bottom dd ?
  right  dd ?                                    ; rechte Kante des Zeichens, wie x, wenn dort "…" steht
ends

; Lädt DirectWrite beim ersten Gebrauch. Die DLL bleibt danach geladen, auch nach Shutdown:
; Andere Teile des Programms können sie ebenfalls benutzen.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_Start
  cmp    [txt_factory],0
  jne    .ready
  cmp    [txt_create_factory],0
  jne    .loaded
  invoke LoadLibraryExW,addr txt_dll,0,LOAD_LIBRARY_SEARCH_SYSTEM32
  test   rax,rax
  jz     .failed
  invoke GetProcAddress,rax,addr txt_dll_function
  test   rax,rax
  jz     .failed
  mov    [txt_create_factory],rax
.loaded:
  fastcall [txt_create_factory],DWRITE_FACTORY_TYPE_SHARED,addr IID_IDWriteFactory2,addr txt_factory
  fastcall com_Created,eax,addr txt_factory
  ret
.ready:
  mov    eax,1
  ret
.failed:
  fastcall core_Fail,AUI_ERROR_SYSTEM
  ret
endp

; Gibt DirectWrite frei (Shutdown). Zerstört: flüchtige Register
func txt_Stop
  fastcall com_Release,addr txt_factory
  ret
endp

; Hat das Programm diese Familie aus dem Speicher geladen (embed.inc)?
; Eingabe: family = Name oder 0, slot = hierhin kommt die IDWriteFontCollection mit ihr oder 0, ohne eigene Referenz
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_Loaded, family:s, slot:i
  locals
    .index  dd ?
    .exists dd ?
  endl
  mov    qword [rdx],0
  test   rcx,rcx
  jz     .done
  cmp    [txt_collection],0
  je     .done
  mov    [.exists],0
  comcall [txt_collection],IDWriteFontCollection.FindFamilyName,[family],addr .index,addr .exists
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  cmp    [.exists],0
  je     .done
  mov    rdx,[slot]
  mov    rax,[txt_collection]
  mov    [rdx],rax
.done:
  mov    eax,1
.failed:
  ret
endp

; Legt eine Schrift an. Was das Programm selbst geladen hat, geht vor. Fehlt die Familie auch auf dem System, nimmt
; DirectWrite eine Ersatzschrift.
; Eingabe: size = Schriftgröße in Pixeln, weight = 1 bis 999 (400 = normal, 700 = fett), stretch = DWRITE_FONT_STRETCH_...
; Ausgabe: rax = TXTFONT, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_FontCreate uses rbx, family:s, size:f, weight:l, italic:l, stretch:l
  locals
    .locale rw LOCALE_NAME_MAX_LENGTH
    .style  dd ?
    .collection dq ?
  endl
  xor    ebx,ebx
  fastcall txt_Start
  test   eax,eax
  jz     .failed
  fastcall mem_Alloc,sizeof.TXTFONT
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall txt_Loaded,[family],addr .collection
  test   eax,eax
  jz     .failed
  mov    [.locale],0                             ; bestimmt zum Beispiel die Form von Han-Zeichen
  invoke GetUserDefaultLocaleName,addr .locale,LOCALE_NAME_MAX_LENGTH
  mov    ecx,DWRITE_FONT_STYLE_NORMAL
  mov    eax,DWRITE_FONT_STYLE_ITALIC
  cmp    [italic],0
  cmovne ecx,eax
  mov    [.style],ecx
  comcall [txt_factory],IDWriteFactory2.CreateTextFormat,[family],[.collection],[weight],[.style],\
          [stretch],[size],addr .locale,addr rbx+TXTFONT.format
  fastcall com_Created,eax,addr rbx+TXTFONT.format
  test   eax,eax
  jz     .failed
  comcall [txt_factory],IDWriteFactory2.CreateEllipsisTrimmingSign,[rbx+TXTFONT.format],\
          addr rbx+TXTFONT.ellipsis
  fastcall com_Created,eax,addr rbx+TXTFONT.ellipsis
  test   eax,eax
  jz     .failed
  mov    rax,rbx
  ret
.failed:
  fastcall txt_FontFree,rbx
  xor    eax,eax
  ret
endp

; Gibt eine Schrift frei, 0 ist erlaubt. Layouts, die sie benutzen, bleiben gültig.
; Zerstört: flüchtige Register
func txt_FontFree uses rbx, font:i
  mov    rbx,[font]
  test   rbx,rbx
  jz     .done
  fastcall com_Release,addr rbx+TXTFONT.figures
  fastcall com_Release,addr rbx+TXTFONT.ellipsis
  fastcall com_Release,addr rbx+TXTFONT.format
  fastcall mem_Free,rbx
.done:
  ret
endp

; Gibt der Schrift gleich breite Ziffern. Hat sie keine, bleibt alles, wie es ist.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_FontFigures uses rbx, font:i
  mov    rbx,[font]
  comcall [txt_factory],IDWriteFactory2.CreateTypography,addr rbx+TXTFONT.figures
  fastcall com_Created,eax,addr rbx+TXTFONT.figures
  test   eax,eax
  jz     .failed
  mov    r11,1 shl 32+DWRITE_FONT_FEATURE_TAG_TABULAR_FIGURES ; DWRITE_FONT_FEATURE als Wert: einschalten
  comcall [rbx+TXTFONT.figures],IDWriteTypography.AddFontFeature,r11
  fastcall com_Check,eax
.failed:
  ret
endp

; Setzt einen Text in einen Kasten. Zeilen, die nicht hineinpassen, ragen ohne TXT_WRAP und
; TXT_ELLIPSIS heraus; beschnitten wird nur durch den Clip.
; Eingabe: text darf 0 sein, width und height in Pixeln (negativ zählt als 0), flags = TXT_...
; Ausgabe: rax = TXTLAYOUT, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_LayoutCreate, font:i, text:s, width:l, height:l, flags:l
  cmp    [text],0                                ; so übergibt PureBasic oft einen leeren Text
  jne    .has_text
  lea    rax,[txt_empty]
  mov    [text],rax
.has_text:
  invoke lstrlenW,[text]
  mov    r10d,eax
  fastcall txt_LayoutPart,[font],[text],[width],[height],[flags],r10d
  ret
endp

; Wie txt_LayoutCreate, aber nur für die ersten length Zeichen, danach muss keine Null stehen.
func txt_LayoutPart uses rbx rsi, font:i, text:i, width:l, height:l, flags:l, length:l
  locals
    .box      rd 2
    .trimming DWRITE_TRIMMING
  endl
  mov    rsi,[font]
  fastcall mem_Alloc,sizeof.TXTLAYOUT
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall txt_Box,addr .box,[width],[height]
  comcall [txt_factory],IDWriteFactory2.CreateTextLayout,[text],[length],[rsi+TXTFONT.format],\
          [.box],[.box+4],addr rbx+TXTLAYOUT.layout
  fastcall com_Created,eax,addr rbx+TXTLAYOUT.layout
  test   eax,eax
  jz     .failed

  mov    eax,[flags]
  and    eax,3
  xor    edx,edx
  cmp    eax,TXT_RIGHT+TXT_CENTER                ; beides zugleich gibt es nicht, für DirectWrite wäre es Blocksatz
  cmove  eax,edx
  comcall [rbx+TXTLAYOUT.layout],IDWriteTextLayout.SetTextAlignment,eax
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  mov    eax,[flags]
  shr    eax,2
  and    eax,3
  comcall [rbx+TXTLAYOUT.layout],IDWriteTextLayout.SetParagraphAlignment,eax
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  mov    edx,DWRITE_WORD_WRAPPING_NO_WRAP
  mov    eax,DWRITE_WORD_WRAPPING_WRAP
  test   [flags],TXT_WRAP
  cmovz  eax,edx
  comcall [rbx+TXTLAYOUT.layout],IDWriteTextLayout.SetWordWrapping,eax
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  test   [flags],TXT_ELLIPSIS
  jz     .trimmed
  mov    [.trimming.granularity],DWRITE_TRIMMING_GRANULARITY_CHARACTER
  mov    [.trimming.delimiter],0
  mov    [.trimming.delimiterCount],0
  comcall [rbx+TXTLAYOUT.layout],IDWriteTextLayout.SetTrimming,addr .trimming,[rsi+TXTFONT.ellipsis]
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
.trimmed:
  fastcall txt_Space,rbx,float dword [rsi+TXTFONT.spacing]
  test   eax,eax
  jz     .failed
  cmp    [rsi+TXTFONT.figures],0
  je     .done
  mov    r11,0FFFFFFFF00000000h                  ; DWRITE_TEXT_RANGE als Wert: alles
  comcall [rbx+TXTLAYOUT.layout],IDWriteTextLayout.SetTypography,[rsi+TXTFONT.figures],r11
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
.done:
  mov    rax,rbx
  ret
.failed:
  fastcall txt_LayoutFree,rbx
  xor    eax,eax
  ret
endp

; Setzt den zusätzlichen Abstand hinter jedem Zeichen, 0 lässt alles, wie es ist.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_Space uses rbx, layout:i, spacing:f
  locals
    .extended dq ?
  endl
  mov    [.extended],0
  mov    eax,1
  xorps  xmm0,xmm0
  ucomiss xmm0,[spacing]
  jne    .set
  jnp    .done
.set:
  mov    rax,[layout]
  comcall [rax+TXTLAYOUT.layout],IDWriteTextLayout.QueryInterface,addr IID_IDWriteTextLayout1,addr .extended
  fastcall com_Created,eax,addr .extended
  test   eax,eax
  jz     .release
  mov    r11,0FFFFFFFF00000000h                  ; DWRITE_TEXT_RANGE als Wert: alles
  comcall [.extended],IDWriteTextLayout1.SetCharacterSpacing,float 0.0,float dword [spacing],float 0.0,r11
  fastcall com_Check,eax
.release:
  mov    ebx,eax
  fastcall com_Release,addr .extended
  mov    eax,ebx
.done:
  ret
endp

; Gibt ein Layout frei, 0 ist erlaubt. Zerstört: flüchtige Register
func txt_LayoutFree uses rbx, layout:i
  mov    rbx,[layout]
  test   rbx,rbx
  jz     .done
  fastcall txt_RunsFree,rbx
  fastcall com_Release,addr rbx+TXTLAYOUT.layout
  fastcall mem_Free,rbx
.done:
  ret
endp

; Ändert den Kasten, der Text wird beim nächsten Zeichnen neu gesetzt.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_LayoutResize uses rbx, layout:i, width:l, height:l
  locals
    .box rd 2
  endl
  mov    rbx,[layout]
  fastcall txt_RunsFree,rbx
  fastcall txt_Box,addr .box,[width],[height]
  comcall [rbx+TXTLAYOUT.layout],IDWriteTextLayout.SetMaxWidth,float dword [.box]
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  comcall [rbx+TXTLAYOUT.layout],IDWriteTextLayout.SetMaxHeight,float dword [.box+4]
  fastcall com_Check,eax
.failed:
  ret
endp

; Misst den Text. Ein Kasten dieser Größe fasst ihn, ohne dass sich der Umbruch ändert. Leerzeichen
; am Zeilenende zählen mit, soweit sie in den Kasten passen.
; Eingabe: size = TXTSIZE
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_Measure, layout:i, size:i
  locals
    .metrics DWRITE_TEXT_METRICS
  endl
  mov    rax,[layout]
  comcall [rax+TXTLAYOUT.layout],IDWriteTextLayout.GetMetrics,addr .metrics
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  mov    rdx,[size]
  movss  xmm0,[.metrics.widthIncludingTrailingWhitespace]
  minss  xmm0,[.metrics.layoutWidth]
  maxss  xmm0,[.metrics.width]
  cvttss2si eax,xmm0
  cvtsi2ss xmm1,eax
  comiss xmm0,xmm1
  jbe    .width_ok
  inc    eax
.width_ok:
  mov    [rdx+TXTSIZE.width],eax
  movss  xmm0,[.metrics.height]
  cvttss2si eax,xmm0
  cvtsi2ss xmm1,eax
  comiss xmm0,xmm1
  jbe    .height_ok
  inc    eax
.height_ok:
  mov    [rdx+TXTSIZE.height],eax
  mov    eax,[.metrics.lineCount]
  mov    [rdx+TXTSIZE.lines],eax
  mov    eax,1
.failed:
  ret
endp

; Legt fest, dass jede Zeile gleich hoch ist, auch wenn eine Ersatzschrift höher wäre.
; Eingabe: height, baseline = Höhe und Abstand der Grundlinie von oben in Pixeln
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_SetRows, layout:i, height:l, baseline:l
  mov    [rcx+TXTLAYOUT.row],edx
  cvtsi2ss xmm0,[height]
  movss  [height],xmm0
  cvtsi2ss xmm0,[baseline]
  movss  [baseline],xmm0
  mov    rax,[layout]
  comcall [rax+TXTLAYOUT.layout],IDWriteTextLayout.SetLineSpacing,DWRITE_LINE_SPACING_METHOD_UNIFORM,\
          float [height],float [baseline]
  fastcall com_Check,eax
  ret
endp

; Ganze Pixel für eine Zeile dieser Schrift.
; Eingabe: baseline = DWORD für den Abstand der Grundlinie von oben
; Ausgabe: eax = Höhe, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_RowHeight uses rbx rsi, font:i, baseline:i
  locals
    .line  DWRITE_LINE_METRICS
    .count dd ?
  endl
  xor    esi,esi
  fastcall txt_LayoutPart,[font],addr txt_empty,0,0,0,0
  mov    rbx,rax
  test   rax,rax
  jz     .done
  comcall [rbx+TXTLAYOUT.layout],IDWriteTextLayout.GetLineMetrics,addr .line,1,addr .count
  fastcall com_Check,eax
  test   eax,eax
  jz     .done
  cvtss2si eax,[.line.baseline]
  mov    rdx,[baseline]
  mov    [rdx],eax
  movss  xmm0,[.line.height]
  cvttss2si esi,xmm0
  cvtsi2ss xmm1,esi
  comiss xmm0,xmm1
  jbe    .done
  inc    esi
.done:
  fastcall txt_LayoutFree,rbx
  mov    eax,esi
  ret
endp

; Anfang und Ende einer Zeile, so wie sie umbrochen ist. Das Ende ist der Anfang der nächsten.
; Eingabe: row = Nummer ab 0, start, stop = DWORDs für die Stellen
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_Row uses rbx rsi, layout:i, row:l, start:i, stop:i
  locals
    .count dd ?
  endl
  xor    esi,esi
  mov    [.count],0
  mov    rax,[layout]                            ; Ist zu wenig Platz, füllt es gar nichts, deshalb erst nur
  comcall [rax+TXTLAYOUT.layout],IDWriteTextLayout.GetLineMetrics,0,0,addr .count ; zählen, das "scheitert"
  mov    ecx,[.count]
  imul   rcx,sizeof.DWRITE_LINE_METRICS
  fastcall mem_Alloc,rcx
  mov    rbx,rax
  test   rax,rax
  jz     .done
  mov    rax,[layout]
  comcall [rax+TXTLAYOUT.layout],IDWriteTextLayout.GetLineMetrics,rbx,[.count],addr .count
  fastcall com_Check,eax
  test   eax,eax
  jz     .free
  mov    eax,[row]
  cmp    eax,[.count]
  jae    .free
  xor    eax,eax                                 ; eax, edx = Anfang und Ende
  xor    edx,edx
  mov    rcx,rbx
  mov    r8d,[row]
.next:
  mov    eax,edx
  add    edx,[rcx+DWRITE_LINE_METRICS.length]
  add    rcx,sizeof.DWRITE_LINE_METRICS
  dec    r8d
  jns    .next
  mov    rcx,[start]
  mov    [rcx],eax
  mov    rcx,[stop]
  mov    [rcx],edx
  mov    esi,1
.free:
  fastcall mem_Free,rbx
.done:
  mov    eax,esi
  ret
endp

; Sucht das Zeichen, zu dem eine Stelle im Text gehört. Hinter dem Text ist es leer.
; Eingabe: hit = TXTHIT, after = 1: x ist der Cursor hinter dem Zeichen statt davor
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_HitPosition, layout:i, position:l, hit:i, after:l
  locals
    .metrics DWRITE_HIT_TEST_METRICS
    .x       dd ?
    .y       dd ?
  endl
  mov    rax,[layout]
  comcall [rax+TXTLAYOUT.layout],IDWriteTextLayout.HitTestTextPosition,[position],[after],addr .x,addr .y,\
          addr .metrics
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  fastcall txt_HitSet,[hit],addr .metrics,[.x],[layout]
  mov    eax,1
.failed:
  ret
endp

; Sucht das Zeichen an einer Stelle, links und rechts vom Text das äußerste der Zeile.
; Eingabe: x, y in Pixeln, hit = TXTHIT
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_HitPoint, layout:i, x:l, y:l, hit:i
  locals
    .metrics  DWRITE_HIT_TEST_METRICS
    .trailing dd ?
    .inside   dd ?
  endl
  cvtsi2ss xmm0,[x]
  movss  [x],xmm0
  cvtsi2ss xmm0,[y]
  movss  [y],xmm0
  mov    rax,[layout]
  comcall [rax+TXTLAYOUT.layout],IDWriteTextLayout.HitTestPoint,float [x],float [y],addr .trailing,\
          addr .inside,addr .metrics
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  fastcall txt_HitSet,[hit],addr .metrics,[.metrics.left],[layout]
  mov    rcx,[hit]
  mov    eax,[rcx+TXTHIT.start]
  cmp    [.trailing],0
  cmovne eax,[rcx+TXTHIT.stop]
  mov    [rcx+TXTHIT.edge],eax
  mov    eax,1
.failed:
  ret
endp

; Füllt TXTHIT aus DWRITE_HIT_TEST_METRICS und x (FLOAT). Zerstört: rax, rcx, rdx, r8 bis r10, xmm0 bis xmm3
func txt_HitSet, hit:i, metrics:i, x:l, layout:i
  mov    eax,[rdx+DWRITE_HIT_TEST_METRICS.textPosition]
  mov    [rcx+TXTHIT.start],eax
  add    eax,[rdx+DWRITE_HIT_TEST_METRICS.length]
  mov    [rcx+TXTHIT.stop],eax
  cvtss2si eax,[x]
  mov    [rcx+TXTHIT.x],eax
  mov    r10,rdx
  xchg   rcx,r9
  fastcall txt_RowOf,rcx,rdx
  mov    rcx,r9
  mov    [rcx+TXTHIT.top],eax
  mov    [rcx+TXTHIT.bottom],edx
  mov    rdx,r10
  movss  xmm0,[rdx+DWRITE_HIT_TEST_METRICS.left]
  addss  xmm0,[rdx+DWRITE_HIT_TEST_METRICS.width]
  cvtss2si eax,xmm0
  cmp    [rdx+DWRITE_HIT_TEST_METRICS.isTrimmed],0
  cmovne eax,[rcx+TXTHIT.x]
  mov    [rcx+TXTHIT.right],eax
  ret
endp

; Ober- und Unterkante eines Treffers. Sind alle Zeilen gleich hoch, sind es die der Zeile: Ein Zeichen aus einer
; Ersatzschrift ragt oft darüber hinaus, in der ersten Zeile wäre die Oberkante dann negativ.
; Eingabe: metrics = DWRITE_HIT_TEST_METRICS, Ausgabe: eax, edx, zerstört: r8, xmm2, xmm3
func txt_RowOf, layout:i, metrics:i
  movss  xmm2,[rdx+DWRITE_HIT_TEST_METRICS.top]
  movss  xmm3,[rdx+DWRITE_HIT_TEST_METRICS.height]
  addss  xmm3,xmm2
  mov    r8d,[rcx+TXTLAYOUT.row]
  test   r8d,r8d
  jnz    .rows
  cvtss2si eax,xmm2
  cvtss2si edx,xmm3
  ret
.rows:
  addss  xmm2,xmm3                               ; in welcher liegt seine Mitte?
  cvttss2si eax,xmm2
  xor    edx,edx
  test   eax,eax
  cmovs  eax,edx
  shr    eax,1
  div    r8d
  imul   eax,r8d
  lea    edx,[rax+r8]
  ret
endp

; Macht aus einem Text gleich langen, der nur aus Punkten besteht. Ein Zeichen aus mehreren Einheiten
; wird ein Punkt mit unsichtbaren Anhängseln: So liegen die Grenzen der Zeichen an denselben Stellen.
; Eingabe: layout = TXTLAYOUT dieses Texts
; Ausgabe: rax = Block, den der Aufrufer mit mem_Free freigibt, bei Fehler 0 mit Fehlercode
; Zerstört: flüchtige Register
func txt_Mask uses rbx rsi rdi, layout:i, text:s
  locals
    .count dd ?
  endl
  xor    edi,edi
  invoke lstrlenW,[text]
  mov    esi,eax                                 ; esi = Länge, mehr Zeichen können es nicht sein
  lea    rcx,[rsi*8+8]
  assert sizeof.DWRITE_CLUSTER_METRICS = 8
  fastcall mem_Alloc,rcx
  mov    rbx,rax
  test   rax,rax
  jz     .done
  mov    rax,[layout]
  comcall [rax+TXTLAYOUT.layout],IDWriteTextLayout.GetClusterMetrics,rbx,esi,addr .count
  fastcall com_Check,eax
  test   eax,eax
  jz     .done
  lea    rcx,[rsi*2+2]
  fastcall mem_Alloc,rcx
  mov    rdi,rax
  test   rax,rax
  jz     .done
  xor    ecx,ecx                                 ; ecx = Stelle, edx = Zeichen, r8d = Rest davon
  xor    edx,edx
.next:
  cmp    ecx,esi
  jae    .done
  mov    r8d,1
  cmp    edx,[.count]
  jae    .dot
  movzx  r8d,[rbx+rdx*8+DWRITE_CLUSTER_METRICS.length]
.dot:
  inc    edx
  mov    eax,TXT_DOT
.unit:
  dec    r8d
  js     .next
  cmp    ecx,esi
  jae    .done
  mov    [rdi+rcx*2],ax
  inc    ecx
  mov    eax,TXT_JOINER
  jmp    .unit
.done:
  fastcall mem_Free,rbx
  mov    rax,rdi
  ret
endp

; Liefert die Flächen, die ein Stück Text bedeckt; bei gemischter Leserichtung sind es mehrere.
; Eingabe: count = DWORD für die Anzahl
; Ausgabe: rax = Block mit RECT in Pixeln, den der Aufrufer mit mem_Free freigibt, bei Fehler 0 mit
; Fehlercode, zerstört: flüchtige Register
func txt_RangeRects uses rbx rsi rdi r12, layout:i, start:l, length:l, count:i
  mov    rsi,[count]
  mov    dword [rsi],0                           ; erst die Anzahl holen, das "scheitert" immer
  mov    rax,[layout]
  comcall [rax+TXTLAYOUT.layout],IDWriteTextLayout.HitTestTextRange,[start],[length],float 0.0,float 0.0,\
          0,0,rsi
  mov    ecx,[rsi]
  imul   rcx,sizeof.DWRITE_HIT_TEST_METRICS
  fastcall mem_Alloc,rcx
  mov    rbx,rax
  test   rax,rax
  jz     .done
  mov    rax,[layout]
  mov    edi,[rsi]
  comcall [rax+TXTLAYOUT.layout],IDWriteTextLayout.HitTestTextRange,[start],[length],float 0.0,float 0.0,\
          rbx,edi,rsi
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  mov    esi,[rsi]                               ; esi = noch so viele, rdi, r12 = Quelle und Ziel
  mov    rdi,rbx
  mov    r12,rbx                                 ; ein RECT ist kleiner und passt an dieselbe Stelle
.rect:
  dec    esi
  js     .done
  fastcall txt_RowOf,[layout],rdi
  movss  xmm0,[rdi+DWRITE_HIT_TEST_METRICS.left]
  movss  xmm1,[rdi+DWRITE_HIT_TEST_METRICS.width]
  addss  xmm1,xmm0
  mov    [r12+RECT.top],eax
  mov    [r12+RECT.bottom],edx
  cvtss2si eax,xmm0
  mov    [r12+RECT.left],eax
  cvtss2si eax,xmm1
  mov    [r12+RECT.right],eax
  add    rdi,sizeof.DWRITE_HIT_TEST_METRICS
  add    r12,sizeof.RECT
  jmp    .rect
.failed:
  fastcall mem_Free,rbx
  xor    ebx,ebx
.done:
  mov    rax,rbx
  ret
endp

; Zeichnet ein Layout, beschnitten auf den Clip.
; Eingabe: x, y = linke obere Ecke des Kastens, color = 0xAARRGGBB
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_Draw uses rbx rsi rdi r12 r13 r14 r15, canvas:i, layout:i, x:l, y:l, color:l
  locals
    .mask   rb TXT_CHUNK
    .stride dq ?
    .rows   dq ?
    .skip   dq ?
  endl
  mov    rbx,[layout]
  cmp    [rbx+TXTLAYOUT.rendered],0
  jne    .rendered
  fastcall txt_Render,rbx
  test   eax,eax
  jz     .failed
.rendered:
  fastcall txt_SelectColor,[color]
  mov    rbx,[rbx+TXTLAYOUT.runs]
  mov    r12,[canvas]

.run:
  test   rbx,rbx
  jz     .done
  movsxd rsi,[y]                                 ; rsi = erste, rax = letzte sichtbare Zeile + 1
  movsxd rax,[rbx+TXTRUN.top]
  add    rsi,rax
  mov    rcx,rsi                                 ; rcx = Lage des Stücks im Bild
  mov    eax,[rbx+TXTRUN.height]
  add    rax,rsi
  movsxd rdx,[r12+GFXCANVAS.clip_top]
  cmp    rsi,rdx
  cmovl  rsi,rdx
  movsxd rdx,[r12+GFXCANVAS.clip_bottom]
  cmp    rax,rdx
  cmovg  rax,rdx
  sub    rax,rsi
  jle    .next
  mov    [.rows],rax
  mov    rdi,rsi
  sub    rdi,rcx                                 ; rdi = übersprungene Zeilen

  movsxd r13,[x]                                 ; r13 = erster, rax = letzter sichtbarer Pixel + 1
  movsxd rax,[rbx+TXTRUN.left]
  add    r13,rax
  mov    rcx,r13
  mov    eax,[rbx+TXTRUN.width]
  add    rax,r13
  movsxd rdx,[r12+GFXCANVAS.clip_left]
  cmp    r13,rdx
  cmovl  r13,rdx
  movsxd rdx,[r12+GFXCANVAS.clip_right]
  cmp    rax,rdx
  cmovg  rax,rdx
  mov    r14,rax
  sub    r14,r13                                 ; r14 = sichtbare Breite
  jle    .next
  mov    [.skip],r13
  sub    [.skip],rcx

  movsxd rax,[r12+GFXCANVAS.stride]
  mov    [.stride],rax
  imul   rsi,rax
  add    rsi,[r12+GFXCANVAS.bits]
  lea    rsi,[rsi+r13*4]                         ; rsi = Ziel
  mov    eax,[rbx+TXTRUN.width]
  imul   rdi,rax
  add    rdi,[.skip]
  lea    rdi,[rbx+rdi+sizeof.TXTRUN]             ; rdi = Deckung

.row:
  xor    r13d,r13d                               ; r13 = Stelle in der Zeile
.chunk:
  mov    r15,r14
  sub    r15,r13
  mov    eax,TXT_CHUNK
  cmp    r15,rax
  cmovg  r15,rax
  lea    r8,[txt_contrast]
  lea    r9,[rdi+r13]
  xor    ecx,ecx
.map:
  movzx  eax,byte [r9+rcx]
  mov    al,[r8+rax]
  mov    [.mask+rcx],al
  inc    ecx
  cmp    ecx,r15d
  jb     .map
  lea    rax,[rsi+r13*4]
  fastcall gfx_SpanMask,rax,addr .mask,r15d,[color]
  add    r13,r15
  cmp    r13,r14
  jl     .chunk
  add    rsi,[.stride]
  mov    eax,[rbx+TXTRUN.width]
  add    rdi,rax
  dec    [.rows]
  jnz    .row
.next:
  mov    rbx,[rbx+TXTRUN.next]
  jmp    .run
.done:
  mov    eax,1
.failed:
  ret
endp

; --- Intern ---

; Rechnet Breite und Höhe in Gleitkommazahlen um, negative Werte werden 0.
; Zerstört: flüchtige Register
func txt_Box, box:i, width:l, height:l
  xor    eax,eax
  test   edx,edx
  cmovs  edx,eax
  test   r8d,r8d
  cmovs  r8d,eax
  cvtsi2ss xmm0,edx
  movss  dword [rcx],xmm0
  cvtsi2ss xmm0,r8d
  movss  dword [rcx+4],xmm0
  ret
endp

; Verwirft die Deckung eines Layouts. Zerstört: flüchtige Register
func txt_RunsFree uses rbx rsi, layout:i
  mov    rbx,[layout]
  mov    [rbx+TXTLAYOUT.rendered],0
.next:
  mov    rsi,[rbx+TXTLAYOUT.runs]
  test   rsi,rsi
  jz     .done
  mov    rax,[rsi+TXTRUN.next]
  mov    [rbx+TXTLAYOUT.runs],rax
  fastcall mem_Free,rsi
  jmp    .next
.done:
  ret
endp

; Erzeugt die Deckung eines Layouts über txt_renderer. IDWriteTextLayout.Draw meldet auch dann
; Erfolg, wenn der Renderer scheitert; deshalb merkt sich txt_DrawGlyphRun das im Layout.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func txt_Render uses rbx, layout:i
  mov    rbx,[layout]
  mov    [rbx+TXTLAYOUT.failed],0
  comcall [rbx+TXTLAYOUT.layout],IDWriteTextLayout.Draw,rbx,addr txt_renderer,float 0.0,float 0.0
  cmp    [rbx+TXTLAYOUT.failed],0
  jne    .failed                                 ; der Fehlercode steht schon
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  mov    [rbx+TXTLAYOUT.rendered],1
  ret
.failed:
  fastcall txt_RunsFree,rbx
  xor    eax,eax
  ret
endp

; Berechnet, wie die Deckung für eine Textfarbe angepasst wird: Dunkler Text auf hellem Grund
; wirkt sonst zu dünn oder zu dick. Die Formel entspricht der Ausgabe von DirectWrite mit den
; Vorgaben von Windows (Gamma 1,8, Kontrast 1,0); tests\TextTests.pb vergleicht beide.
;   k = min(1, max(0, 3 - 4*(0,30*r + 0,59*g + 0,11*b)))       i = (r + 2*g + b) / 4
;   e = a*(k + 1) / (a*k + 1)
;   ergebnis = e + e*(1-e) * ((g0*i + g1)*e + g2*i + g3)
; Zerstört: flüchtige Register
func txt_SelectColor, color:l
  mov    eax,ecx
  and    eax,0FFFFFFh
  cmp    eax,[txt_contrast_color]
  je     .done
  mov    [txt_contrast_color],eax
  movzx  edx,al                                  ; b
  mov    r8d,eax
  shr    r8d,8
  movzx  r8d,r8b                                 ; g
  shr    eax,16                                  ; r
  lea    ecx,[rax+r8*2]
  add    ecx,edx
  cvtsi2ss xmm0,ecx
  divss  xmm0,[txt_1020]                         ; xmm0 = i
  imul   eax,30
  imul   r8d,59
  imul   edx,11
  add    eax,r8d
  add    eax,edx
  neg    eax
  add    eax,(3*25500)/4                         ; k = (3/4 - helligkeit)*4
  cvtsi2ss xmm1,eax
  divss  xmm1,[txt_6375]
  xorps  xmm2,xmm2
  maxss  xmm1,xmm2
  minss  xmm1,[txt_1]                            ; xmm1 = k
  movss  xmm2,[txt_gamma]
  mulss  xmm2,xmm0
  addss  xmm2,[txt_gamma+4]                      ; xmm2 = g0*i + g1
  mulss  xmm0,[txt_gamma+8]
  addss  xmm0,[txt_gamma+12]                     ; xmm0 = g2*i + g3
  lea    rdx,[txt_contrast]
  xor    ecx,ecx
.level:
  cvtsi2ss xmm3,ecx
  divss  xmm3,[txt_255]                          ; a
  movss  xmm4,xmm3
  mulss  xmm4,xmm1
  addss  xmm4,[txt_1]                            ; a*k + 1
  movss  xmm5,xmm1
  addss  xmm5,[txt_1]
  mulss  xmm3,xmm5
  divss  xmm3,xmm4                               ; e
  movss  xmm4,xmm3
  mulss  xmm4,xmm2
  addss  xmm4,xmm0
  mulss  xmm4,xmm3
  movss  xmm5,[txt_1]
  subss  xmm5,xmm3
  mulss  xmm4,xmm5
  addss  xmm3,xmm4
  mulss  xmm3,[txt_255]
  addss  xmm3,[txt_half]
  cvttss2si eax,xmm3
  mov    [rdx+rcx],al
  inc    ecx
  cmp    ecx,256
  jb     .level
.done:
  ret
endp

; --- IDWriteTextRenderer: DirectWrite ruft diese Funktionen während txt_Render auf ---
; context ist das TXTLAYOUT. Das Objekt ist statisch, AddRef und Release zählen deshalb nicht.

func txt_QueryInterface, this:i, iid:i, object:i
  mov    rcx,[object]
  mov    qword [rcx],0
  mov    eax,E_NOINTERFACE
  ret
endp

func txt_AddRef
  mov    eax,1
  ret
endp

; 0 = Grundlinien liegen auf ganzen Pixeln
func txt_IsPixelSnappingDisabled, this:i, context:i, disabled:i
  mov    rcx,[disabled]
  mov    dword [rcx],0
  xor    eax,eax
  ret
endp

func txt_GetCurrentTransform, this:i, context:i, matrix:i
  mov    rcx,[matrix]
  movups xmm0,dqword [txt_identity]
  movups dqword [rcx],xmm0
  mov    qword [rcx+16],0
  xor    eax,eax
  ret
endp

func txt_GetPixelsPerDip, this:i, context:i, pixels:i
  mov    rcx,[pixels]
  mov    dword [rcx],1.0
  xor    eax,eax
  ret
endp

; Erzeugt aus einem DWRITE_GLYPH_RUN einen TXTRUN
func txt_DrawGlyphRun uses rbx rsi rdi, this:i, context:i, x:f, y:f, measuring:l, glyphs:i,\
                                       description:i, effect:i
  locals
    .analysis dq ?
    .bounds   rd 4                               ; RECT
  endl
  mov    [.analysis],0
  comcall [txt_factory],IDWriteFactory2.CreateGlyphRunAnalysis,[glyphs],0,\
          DWRITE_RENDERING_MODE_NATURAL_SYMMETRIC,[measuring],DWRITE_GRID_FIT_MODE_DEFAULT,\
          DWRITE_TEXT_ANTIALIAS_MODE_GRAYSCALE,[x],[y],addr .analysis
  fastcall com_Created,eax,addr .analysis
  test   eax,eax
  jz     .failed
  comcall [.analysis],IDWriteGlyphRunAnalysis.GetAlphaTextureBounds,DWRITE_TEXTURE_ALIASED_1x1,addr .bounds
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
  movsxd rsi,[.bounds+8]
  movsxd rax,[.bounds]
  sub    rsi,rax                                 ; rsi = Breite
  jle    .done                                   ; nur Leerzeichen
  movsxd rdi,[.bounds+12]
  movsxd rax,[.bounds+4]
  sub    rdi,rax                                 ; rdi = Höhe
  jle    .done
  mov    rcx,rsi
  imul   rcx,rdi
  mov    [description],rcx                       ; Größe, der Parameter wird nicht gebraucht
  mov    eax,7FFFFFFFh
  cmp    rcx,rax
  ja     .too_big
  add    rcx,sizeof.TXTRUN
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .failed
  mov    rcx,[context]                           ; gleich einhängen, dann räumt txt_RunsFree auf
  mov    rdx,[rcx+TXTLAYOUT.runs]
  mov    [rax+TXTRUN.next],rdx
  mov    [rcx+TXTLAYOUT.runs],rax
  mov    ecx,[.bounds]
  mov    [rax+TXTRUN.left],ecx
  mov    ecx,[.bounds+4]
  mov    [rax+TXTRUN.top],ecx
  mov    [rax+TXTRUN.width],esi
  mov    [rax+TXTRUN.height],edi
  lea    r9,[rax+sizeof.TXTRUN]
  comcall [.analysis],IDWriteGlyphRunAnalysis.CreateAlphaTexture,DWRITE_TEXTURE_ALIASED_1x1,addr .bounds,\
          r9,dword [description]
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
.done:
  fastcall com_Release,addr .analysis
  xor    eax,eax
  ret
.too_big:
  fastcall core_Fail,AUI_ERROR_OUT_OF_MEMORY
.failed:
  fastcall com_Release,addr .analysis
  mov    rax,[context]
  mov    [rax+TXTLAYOUT.failed],1
  mov    eax,E_FAIL
  ret
endp

; Unter- und Durchstreichung setzt AsmUI nicht, DirectWrite ruft dies deshalb nicht auf
func txt_DrawLine
  xor    eax,eax
  ret
endp

; Das Kürzungszeichen "…": Es zeichnet sich selbst über txt_DrawGlyphRun
func txt_DrawInlineObject, this:i, context:i, x:f, y:f, object:i, sideways:l, right_to_left:l, effect:i
  comcall [object],IDWriteInlineObject.Draw,[context],[this],float dword [x],[y],[sideways],\
          [right_to_left],[effect]
  ret
endp

postpone
{
section '.data' data readable writeable align 16

txt_factory          dq 0                        ; IDWriteFactory2
txt_create_factory   dq 0                        ; DWriteCreateFactory
txt_collection       dq 0                        ; IDWriteFontCollection mit allem aus embed.inc oder 0
txt_epoch            dd 0                        ; zählt mit jeder geladenen Schrift
                     dd 0
txt_renderer         dq txt_renderer_methods
txt_renderer_methods dq txt_QueryInterface,txt_AddRef,txt_AddRef
                     dq txt_IsPixelSnappingDisabled,txt_GetCurrentTransform,txt_GetPixelsPerDip
                     dq txt_DrawGlyphRun,txt_DrawLine,txt_DrawLine,txt_DrawInlineObject
assert $-txt_renderer_methods = IDWriteTextRenderer.DrawInlineObject+8
txt_identity         dd 1.0,0,0,1.0
txt_1                dd 1.0
txt_half             dd 0.5
txt_255              dd 255.0
txt_1020             dd 1020.0
txt_6375             dd 6375.0
txt_gamma            dd 0.148054,-0.894595,1.475908,-0.324668
txt_contrast_color   dd -1                       ; Farbe, für die txt_contrast gilt
txt_contrast         rb 256
txt_dll              du 'dwrite.dll',0
txt_dll_function     db 'DWriteCreateFactory',0
align 2
txt_empty            du 0
sdk_guids
}
