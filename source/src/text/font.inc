; text/font.inc - Schriften, die das Programm anlegt, und ihre Größen
;
; Eine Schrift des Programms hat keine Größe. Das Handle ist nur der Weg nach außen: Die Daten (FNTDATA) zählen ihre
; Benutzer und bleiben, solange ein Control oder eine Aufzeichnung sie braucht. Je Größe und Skalierung entsteht daraus
; eine TXTFONT für DirectWrite. Die letzten FNT_SLOTS davon bleiben liegen, denn eigene Controls wechseln ständig zwischen
; denselben wenigen.

; Öffentliche Flags für FontCreate
AUI_FONT_ITALIC  = 1                             ; kursiv
AUI_FONT_TABULAR = 2                             ; alle Ziffern gleich breit, für Zahlen untereinander und laufende Uhren

FNT_SLOTS = 16

struct FNTSLOT
  font dq ?                                      ; TXTFONT oder 0
  size dd ?                                      ; logische Größe als FLOAT
  dpi  dd ?                                      ; wie VIEW.dpi
  bold dd ?
       dd ?
ends

struct FNTDATA
  users   dd ?
  weight  dd ?                                   ; 1 bis 999
  spacing dd ?                                   ; FLOAT: logischer Abstand hinter jedem Zeichen
  flags   dd ?                                   ; AUI_FONT_...
  family  dq ?                                   ; steht direkt hinter dieser Struktur, oder ctl_font_name
  turn    dd ?                                   ; Platz, den die nächste TXTFONT bekommt
  epoch   dd ?                                   ; txt_epoch, mit dem slots entstand
  stretch dd ?                                   ; DWRITE_FONT_STRETCH_...
          dd ?
  slots   rb FNT_SLOTS*sizeof.FNTSLOT
ends

struct FNTOBJECT
  base OBJECT
  data dq ?
ends

; --- Öffentlich ---

; Legt eine Schrift an, für PaintSetFont und ControlSetFont. Ihre Größe steht erst dort, so genügt eine für alle Größen. Sie
; darf mit ObjectFree() freigegeben werden, sobald sie gesetzt ist: Was sie benutzt, behält sie.
; Eingabe: family = Name wie "Consolas", leer = Schrift der Controls; gesucht wird erst unter den Schriften aus
; FontFromMemory(), dann unter den installierten. Fehlt sie überall, nimmt Windows eine andere. weight = Stärke von 1 bis 999, 400 = normal, 700 = fett, 0 = 400; spacing = zusätzlicher Abstand hinter jedem
; Zeichen, auch negativ, 0 = keiner; flags = AUI::#Font_... oder 0
; Ausgabe: Handle, bei Fehler 0
api FontCreate:i, family:s, weight:l, spacing:f, flags:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall fnt_New,[family],[weight],float dword [spacing],[flags],DWRITE_FONT_STRETCH_NORMAL
.failed:
  ret
endp

; Breite eines einzeiligen Texts, auch außerhalb von #Custom_Paint. Bei mehreren Zeilen zählt die breiteste. Das Ergebnis ist
; genau und nicht gerundet. Für den Kasten eines PaintText nimmt man PaintTextWidth, das auf ganze Pixel aufrundet.
; Eingabe: font = Handle von FontCreate, 0 = Schrift der Controls; size = Schriftgröße in denselben Einheiten wie die Maße,
; 0 = wie bei den Controls (12)
; Ausgabe: Breite, bei Fehler 0
api FontTextWidth:f, font:i, size:f, text:s
  locals
    .metrics DWRITE_TEXT_METRICS
  endl
  fastcall fnt_Measure,[font],dword [size],[text],0,addr .metrics
  xorps  xmm0,xmm0
  test   eax,eax
  jz     .failed
  movss  xmm0,[.metrics.widthIncludingTrailingWhitespace]
  maxss  xmm0,[.metrics.width]
.failed:
  ret
endp

; Höhe eines Texts, der bei dieser Breite umbricht, so wie ihn PaintText mit #Text_Wrap zeichnet. Ein leerer Text ist eine
; Zeile hoch. Das Ergebnis ist genau und nicht gerundet.
; Eingabe: font und size wie bei FontTextWidth, width = Breite des Kastens, 0 = nur an Zeilenumbrüchen im Text umbrechen
; Ausgabe: Höhe, bei Fehler 0
api FontTextHeight:f, font:i, size:f, text:s, width:f
  locals
    .metrics DWRITE_TEXT_METRICS
  endl
  fastcall fnt_Measure,[font],dword [size],[text],dword [width],addr .metrics
  xorps  xmm0,xmm0
  test   eax,eax
  jz     .failed
  movss  xmm0,[.metrics.height]
.failed:
  ret
endp

; --- Daten ---

; Legt die Daten und das Handle einer Schrift an, Parameter wie bei FontCreate, dazu stretch = DWRITE_FONT_STRETCH_...
; Ausgabe: rax = Handle, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func fnt_New uses rbx rsi rdi, family:s, weight:l, spacing:f, flags:l, stretch:l
  xor    edi,edi                                 ; edi = Zeichen im Namen
  cmp    [family],0                              ; so übergibt PureBasic oft einen leeren Text
  je     .measured
  invoke lstrlenW,[family]
  mov    edi,eax
.measured:
  fastcall obj_Create,addr fnt_class,sizeof.FNTOBJECT
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall mem_Alloc,addr rdi*2+sizeof.FNTDATA+2
  mov    [rbx+FNTOBJECT.data],rax
  test   rax,rax
  jz     .no_data
  mov    [rax+FNTDATA.users],1
  mov    ecx,[weight]
  mov    edx,400
  test   ecx,ecx
  cmovle ecx,edx
  mov    edx,999
  cmp    ecx,edx
  cmovg  ecx,edx
  mov    [rax+FNTDATA.weight],ecx
  movss  xmm0,[spacing]
  xorps  xmm1,xmm1
  ucomiss xmm0,xmm0
  jnp    .number
  movaps xmm0,xmm1                               ; keine Zahl
.number:
  minss  xmm0,[fnt_most]
  maxss  xmm0,[fnt_least]
  movss  [rax+FNTDATA.spacing],xmm0
  mov    ecx,[flags]
  and    ecx,AUI_FONT_ITALIC+AUI_FONT_TABULAR
  mov    [rax+FNTDATA.flags],ecx
  mov    ecx,[stretch]
  mov    [rax+FNTDATA.stretch],ecx
  lea    rcx,[ctl_font_name]
  mov    [rax+FNTDATA.family],rcx
  test   edi,edi
  jz     .named
  lea    rcx,[rax+sizeof.FNTDATA]
  mov    [rax+FNTDATA.family],rcx
  mov    rsi,[family]
  xchg   rdi,rcx                                 ; die Null dahinter steht schon da
  rep    movsw
.named:
  mov    rax,[rbx+OBJECT.handle]
  ret
.no_data:
  fastcall obj_Free,[rbx+OBJECT.handle]
  xor    eax,eax
.failed:
  ret
endp

; core_Enter und Handle prüfen, 0 ist die Schrift der Controls.
; Ausgabe: rax = FNTDATA, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func fnt_Get, font:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  lea    rax,[fnt_usual]
  cmp    [font],0
  je     .failed
  fastcall obj_Get,[font],addr fnt_class
  test   rax,rax
  jz     .failed
  mov    rax,[rax+FNTOBJECT.data]
.failed:
  ret
endp

; Begrenzt eine logische Schriftgröße, 0, negativ und keine Zahl ist die übliche.
; Eingabe: size = FLOAT, Ausgabe: eax und xmm0 = FLOAT, zerstört: xmm1
func fnt_Size, size:l
  movd   xmm0,ecx
  xorps  xmm1,xmm1
  comiss xmm0,xmm1
  ja     .sized
  movss  xmm0,[fnt_twelve]
.sized:
  maxss  xmm0,[fnt_smallest]
  minss  xmm0,[fnt_biggest]
  movd   eax,xmm0
  ret
endp

; Eine Schrift in einer bestimmten Größe, aus dem Vorrat oder neu.
; Eingabe: size = FLOAT von fnt_Size, bold = 0 oder 1, dpi wie VIEW.dpi
; Ausgabe: rax = TXTFONT, gehört dem Vorrat und gilt bis zum nächsten Aufruf, bei Fehler 0 mit Fehlercode
; Zerstört: flüchtige Register
func fnt_Sized uses rbx rsi rdi, data:i, size:l, bold:l, dpi:l
  locals
    .scale dd ?
  endl
  mov    rbx,[data]
  mov    eax,[txt_epoch]
  cmp    [rbx+FNTDATA.epoch],eax
  je     .fresh
  mov    [rbx+FNTDATA.epoch],eax                 ; seitdem kam eine Schrift dazu, vielleicht die richtige
  fastcall fnt_Clear,rbx
.fresh:
  mov    edx,[size]
  mov    r8d,[bold]
  mov    r9d,[dpi]
  lea    rsi,[rbx+FNTDATA.slots]
  mov    eax,FNT_SLOTS
.next:
  cmp    [rsi+FNTSLOT.font],0
  je     .step
  cmp    edx,[rsi+FNTSLOT.size]
  jne    .step
  cmp    r8d,[rsi+FNTSLOT.bold]
  jne    .step
  cmp    r9d,[rsi+FNTSLOT.dpi]
  je     .found
.step:
  add    rsi,sizeof.FNTSLOT
  dec    eax
  jnz    .next

  cvtsi2sd xmm0,[dpi]
  divsd  xmm0,[drw_unit]
  cvtsd2ss xmm0,xmm0
  movss  [.scale],xmm0
  movss  xmm1,[size]
  mulss  xmm1,xmm0
  mov    r8d,[rbx+FNTDATA.weight]
  mov    eax,700
  cmp    [bold],0
  cmovne r8d,eax
  mov    r9d,[rbx+FNTDATA.flags]
  and    r9d,AUI_FONT_ITALIC
  fastcall txt_FontCreate,[rbx+FNTDATA.family],float xmm1,r8d,r9d,[rbx+FNTDATA.stretch]
  mov    rdi,rax
  test   rax,rax
  jz     .failed
  movss  xmm0,[rbx+FNTDATA.spacing]
  mulss  xmm0,[.scale]
  movss  [rdi+TXTFONT.spacing],xmm0
  test   [rbx+FNTDATA.flags],AUI_FONT_TABULAR
  jz     .ready
  fastcall txt_FontFigures,rdi
  test   eax,eax
  jz     .no_figures
.ready:
  mov    eax,[rbx+FNTDATA.turn]
  lea    ecx,[rax+1]
  and    ecx,FNT_SLOTS-1
  assert FNT_SLOTS and (FNT_SLOTS-1) = 0
  mov    [rbx+FNTDATA.turn],ecx
  imul   eax,sizeof.FNTSLOT
  lea    rsi,[rbx+rax+FNTDATA.slots]
  fastcall txt_FontFree,[rsi+FNTSLOT.font]
  mov    [rsi+FNTSLOT.font],rdi
  mov    eax,[size]
  mov    [rsi+FNTSLOT.size],eax
  mov    eax,[bold]
  mov    [rsi+FNTSLOT.bold],eax
  mov    eax,[dpi]
  mov    [rsi+FNTSLOT.dpi],eax
.found:
  mov    rax,[rsi+FNTSLOT.font]
.failed:
  ret
.no_figures:
  fastcall txt_FontFree,rdi
  xor    eax,eax
  ret
endp

; Misst einen Text in logischen Einheiten.
; Eingabe: size und width = FLOAT, width = 0 ohne Umbruch, metrics = DWRITE_TEXT_METRICS
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func fnt_Measure uses rbx rsi, font:i, size:l, text:s, width:l, metrics:i
  xor    esi,esi                                 ; rsi = TXTLAYOUT, ebx = Ergebnis
  xor    ebx,ebx
  fastcall fnt_Get,[font]
  test   rax,rax
  jz     .failed
  mov    [font],rax
  fastcall fnt_Size,[size]
  fastcall fnt_Sized,[font],eax,0,WIN_DPI
  test   rax,rax
  jz     .failed
  xor    edx,edx                                 ; edx = TXT_...
  xorps  xmm0,xmm0
  comiss xmm0,[width]
  jae    .single
  mov    edx,TXT_WRAP
.single:
  mov    [size],edx
  mov    r10d,edx
  fastcall txt_LayoutCreate,rax,[text],1 shl 24,0,r10d
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  cmp    [size],0
  je     .measure
  movss  xmm0,[width]                            ; genauer, als es txt_LayoutCreate mit ganzen Pixeln kann
  minss  xmm0,[fnt_widest]
  movss  [width],xmm0
  comcall [rsi+TXTLAYOUT.layout],IDWriteTextLayout.SetMaxWidth,float dword [width]
  fastcall com_Check,eax
  test   eax,eax
  jz     .failed
.measure:
  comcall [rsi+TXTLAYOUT.layout],IDWriteTextLayout.GetMetrics,[metrics]
  fastcall com_Check,eax
  mov    ebx,eax
.failed:
  fastcall txt_LayoutFree,rsi
  mov    eax,ebx
  ret
endp

; Leert den Vorrat an Größen. Zerstört: flüchtige Register
func fnt_Clear uses rbx rsi, data:i
  lea    rbx,[rcx+FNTDATA.slots]
  mov    esi,FNT_SLOTS
.next:
  fastcall txt_FontFree,[rbx+FNTSLOT.font]
  mov    [rbx+FNTSLOT.font],0
  add    rbx,sizeof.FNTSLOT
  dec    esi
  jnz    .next
  ret
endp

; Ein Benutzer weniger, der letzte gibt die Daten frei. 0 ist erlaubt.
; Zerstört: flüchtige Register
func fnt_Release uses rbx, data:i
  mov    rbx,rcx
  test   rcx,rcx
  jz     .done
  dec    [rbx+FNTDATA.users]
  jnz    .done
  fastcall fnt_Clear,rbx
  fastcall mem_Free,rbx
.done:
  ret
endp

; OBJCLASS.destroy. Zerstört: flüchtige Register
func fnt_Destroy, font:i
  fastcall fnt_Release,[rcx+FNTOBJECT.data]
  ret
endp

; Gibt die Größen der üblichen Schrift und alles aus embed.inc frei (Shutdown). Zerstört: flüchtige Register
func fnt_Stop
  fastcall fnt_Clear,addr fnt_usual
  fastcall emb_Stop
  ret
endp

postpone
{
section '.data' data readable writeable align 16

fnt_usual dd 1,400,0,0                           ; FNTDATA der Schrift der Controls, wird nie freigegeben
          dq ctl_font_name
          dd 0,0,DWRITE_FONT_STRETCH_NORMAL,0
          rb FNT_SLOTS*sizeof.FNTSLOT
assert $-fnt_usual = sizeof.FNTDATA & FNTDATA.family = 16
fnt_class    OBJCLASS fnt_Destroy
fnt_twelve   dd 12.0                             ; CTL_FONT_SIZE
fnt_smallest dd 1.0
fnt_biggest  dd 1000.0
fnt_most     dd 1000.0
fnt_least    dd -1000.0
fnt_widest   dd 16777216.0
assert CTL_FONT_SIZE = 12
}
