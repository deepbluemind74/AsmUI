; widget/bar.inc - Bildlaufleiste, ein internes Control
;
; Sie gehört einem anderen Control, dem Besitzer, und liegt an dessen rechtem oder unterem Rand. Ihr Handle
; verlässt das Framework nicht. Bewegt der Benutzer sie, bekommt der Besitzer WGT_ON_SCROLL mit der
; gewünschten Stelle und stellt danach selbst mit bar_Set alles neu ein. Alle Mengen haben dieselbe Einheit,
; welche, ist der Leiste gleich.
;
; BAR.across = 1 heißt waagerecht. Kanten entlang der Leiste stehen dann in RECT.left und RECT.right statt in
; RECT.top und RECT.bottom, also 4 Byte davor: Darauf zeigt bar_Along.

BAR_WIDTH = 14                                   ; Breite, waagerecht Höhe, davon in der Mitte BAR_THUMB sichtbar
BAR_THUMB = 6
BAR_SHORT = 24                                   ; kürzester Schieber
BAR_INSET = 2                                    ; Abstand des Schiebers zu den Enden

struct BAR
  control CONTROL                                ; value = Stelle, maximum = größte Stelle
  owner   dq ?                                   ; WIDGET, 0 = verschwindet gerade
  page    dd ?                                   ; so viel ist auf einmal zu sehen
  held    dd ?                                   ; 1 = der Schieber hängt an der Maus
  across  dd ?                                   ; 1 = waagerecht
          dd ?
ends
assert RECT.top = RECT.left+4 & RECT.bottom = RECT.right+4 & RECT.right = RECT.left+8

; Legt eine versteckte Leiste an. Eingabe: across = 1 waagerecht, sonst 0
; Ausgabe: rax = BAR, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func bar_Create, owner:i, across:l
  mov    r10,[owner]
  fastcall wgt_Create,addr bar_class,sizeof.BAR,[r10+WIDGET.view],0,0,0,0,0,[r10+WIDGET.area]
  test   rax,rax
  jz     .failed
  and    [rax+WIDGET.flags],not WGT_VISIBLE
  mov    rcx,[owner]
  mov    [rax+BAR.owner],rcx
  mov    ecx,[across]
  mov    [rax+BAR.across],ecx
.failed:
  ret
endp

; Gibt die Leiste mit ihrem Besitzer frei, 0 ist erlaubt. Zerstört: flüchtige Register
func bar_Free, bar:i
  test   rcx,rcx
  jz     .done
  mov    [rcx+BAR.owner],0
  fastcall obj_Free,[rcx+OBJECT.handle]
.done:
  ret
endp

; Legt die Leiste an den rechten oder unteren Rand des Besitzers.
; Eingabe: bar = BAR oder 0, before, after = davor und dahinter bleibt so viel frei, logisch
; Zerstört: flüchtige Register
func bar_Place, bar:i, before:l, after:l
  mov    rcx,[bar]
  test   rcx,rcx
  jz     .done
  mov    r10,[rcx+BAR.owner]
  test   r10,r10
  jz     .done
  mov    edx,[r10+WIDGET.x]
  mov    r8d,[r10+WIDGET.y]
  mov    r9d,[r10+WIDGET.width]
  mov    eax,[r10+WIDGET.height]
  mov    r11d,BAR_WIDTH                          ; sehr schmale Besitzer füllt sie ganz aus
  cmp    [rcx+BAR.across],0
  jne    .across
  cmp    r11d,r9d
  cmovg  r11d,r9d
  add    edx,r9d
  sub    edx,r11d
  mov    r9d,r11d
  add    r8d,[before]
  sub    eax,[before]
  sub    eax,[after]
  jmp    .place
.across:
  cmp    r11d,eax
  cmovg  r11d,eax
  add    r8d,eax
  sub    r8d,r11d
  mov    eax,r11d
  add    edx,[before]
  sub    r9d,[before]
  sub    r9d,[after]
.place:
  xor    r10d,r10d
  test   r9d,r9d
  cmovs  r9d,r10d
  test   eax,eax
  cmovs  eax,r10d
  cmp    edx,[rcx+WIDGET.x]                      ; sie wird oft gelegt und bewegt sich fast nie
  jne    .resize
  cmp    r8d,[rcx+WIDGET.y]
  jne    .resize
  cmp    r9d,[rcx+WIDGET.width]
  jne    .resize
  cmp    eax,[rcx+WIDGET.height]
  je     .done
.resize:
  fastcall wgt_Resize,rcx,edx,r8d,r9d,eax
.done:
  ret
endp

; Der Besitzer ist anders: Die Leiste ist nur mit ihm zu sehen und zu bedienen.
; Eingabe: bar = BAR oder 0, changed = geänderte WGT_-Flags des Besitzers, zerstört: flüchtige Register
func bar_Follow uses rbx, bar:i, changed:l
  mov    rbx,[bar]
  test   rbx,rbx
  jz     .done
  test   [changed],WGT_VISIBLE+WGT_COVERED
  jz     .no_cover
  fastcall wgt_CoveredBy,[rbx+BAR.owner]
  fastcall wgt_SetState,rbx,WGT_COVERED,eax
.no_cover:
  test   [changed],WGT_ENABLED
  jz     .done
  mov    rcx,[rbx+BAR.owner]
  mov    r8d,[rcx+WIDGET.flags]
  and    r8d,WGT_ENABLED
  fastcall wgt_Allow,rbx,WGT_ENABLED,r8d
.done:
  ret
endp

; Adresse von WIDGET.rect.top, bei einer waagerechten Leiste von WIDGET.rect.left. Die Kante gegenüber liegt
; jeweils 8 Byte dahinter. Ausgabe: rax, zerstört: rdx
func bar_Along, bar:i
  lea    rax,[rcx+WIDGET.rect.top]
  lea    rdx,[rcx+WIDGET.rect.left]
  cmp    [rcx+BAR.across],0
  cmovne rax,rdx
  ret
endp

; Stellt die Leiste ein. Zu sehen ist sie nur, wenn es mehr gibt, als auf einmal hineinpasst.
; Eingabe: bar = BAR oder 0, total = ganze Menge, page = sichtbare Menge, zerstört: flüchtige Register
func bar_Set uses rbx rsi rdi, bar:i, total:l, page:l, value:l
  mov    rbx,[bar]
  test   rbx,rbx
  jz     .done
  mov    eax,[total]
  sub    eax,[page]
  mov    ecx,0
  cmovs  eax,ecx
  mov    ecx,[page]
  mov    edx,[value]
  mov    r8d,eax
  xor    r8d,[rbx+CONTROL.maximum]
  mov    r9d,ecx
  xor    r9d,[rbx+BAR.page]
  or     r8d,r9d
  mov    r9d,edx
  xor    r9d,[rbx+CONTROL.value]
  or     r8d,r9d
  jz     .show
  mov    [total],eax
  fastcall bar_Thumb,rbx
  mov    esi,eax
  mov    edi,edx
  mov    eax,[total]
  mov    [rbx+CONTROL.maximum],eax
  mov    eax,[page]
  mov    [rbx+BAR.page],eax
  mov    eax,[value]
  mov    [rbx+CONTROL.value],eax
  fastcall bar_Thumb,rbx                         ; neu zu zeichnen nur, wenn man es sieht: Beim Füllen einer
  xor    esi,eax                                 ; großen Liste ändert sich fast nie ein Pixel
  xor    edi,edx
  or     esi,edi
  jz     .show
  fastcall wgt_Invalidate,rbx
.show:
  xor    r8d,r8d
  cmp    [rbx+CONTROL.maximum],0
  setne  r8b
  mov    eax,[rbx+WIDGET.flags]
  and    eax,WGT_VISIBLE
  cmp    eax,r8d
  je     .done
  fastcall wgt_Allow,rbx,WGT_VISIBLE,r8d
.done:
  ret
endp
assert WGT_VISIBLE = 1

; Ausgabe: eax = 1, wenn sie zu sehen ist, sonst 0, auch für 0; zerstört: nichts weiter
func bar_Shown, bar:i
  xor    eax,eax
  test   rcx,rcx
  jz     .done
  mov    eax,[rcx+WIDGET.flags]
  and    eax,WGT_VISIBLE
.done:
  ret
endp

; Lage des Schiebers.
; Ausgabe: eax = obere oder linke Kante in Pixeln der View, edx = Länge, ecx = Platz, um den er sich bewegen
; kann
; Zerstört: flüchtige Register
func bar_Thumb uses rbx rsi rdi, bar:i
  mov    rbx,[bar]
  fastcall ctl_Px,rbx,BAR_INSET
  mov    r8d,eax
  fastcall bar_Along,rbx
  mov    esi,[rax+8]
  sub    esi,[rax]
  mov    eax,r8d
  sub    esi,eax
  sub    esi,eax                                 ; esi = Länge der Bahn
  mov    eax,0
  cmovs  esi,eax
  fastcall ctl_Px,rbx,BAR_SHORT
  mov    edi,eax
  mov    ecx,[rbx+BAR.page]
  mov    eax,[rbx+CONTROL.maximum]
  add    rax,rcx                                 ; alles
  jz     .full
  mov    r8,rax
  mov    eax,esi
  mul    rcx
  div    r8
  cmp    edi,eax
  cmovl  edi,eax
.full:
  cmp    edi,esi
  cmovg  edi,esi                                 ; edi = Länge des Schiebers
  sub    esi,edi
  fastcall ctl_Part,rbx,esi
  mov    [bar],rax
  fastcall ctl_Px,rbx,BAR_INSET
  mov    r8d,eax
  fastcall bar_Along,rbx
  mov    eax,[rax]
  add    eax,dword [bar]
  add    eax,r8d
  mov    edx,edi
  mov    ecx,esi
  ret
endp

; WGTCLASS.event: den Schieber zieht die Maus, ein Klick daneben blättert um eine Seite.
func bar_Event uses rbx rsi, bar:i, event:l, a:i, b:i
  mov    rbx,[bar]
  cmp    [rbx+BAR.across],0
  je     .along
  mov    rax,[a]                                 ; ab hier ist b die Stelle entlang der Leiste
  cmp    [event],WGT_ON_DOWN
  je     .turn
  cmp    [event],WGT_ON_MOVE
  jne    .along
.turn:
  mov    [b],rax
.along:
  mov    eax,[event]
  cmp    eax,WGT_ON_DOWN
  je     .down
  cmp    eax,WGT_ON_MOVE
  je     .move
  cmp    eax,WGT_ON_WHEEL
  je     .wheel
  cmp    eax,WGT_ON_SIDEWHEEL
  je     .wheel
  fastcall ctl_Common,rbx,eax,[a]
  xor    eax,eax
  ret
.wheel:                                          ; gilt dem Besitzer
  mov    rcx,[rbx+BAR.owner]
  xor    eax,eax
  test   rcx,rcx
  jz     .done
  fastcall wgt_Send,rcx,[event],[a],0
.done:
  ret
.down:
  mov    [rbx+BAR.held],0
  mov    esi,[rbx+CONTROL.value]
  fastcall bar_Thumb,rbx
  mov    ecx,dword [b]
  sub    ecx,eax
  js     .page_up
  cmp    ecx,edx
  jae    .page_down
  mov    [rbx+BAR.held],1
  mov    [rbx+CONTROL.grab],ecx
  mov    ecx,dword [b]
  mov    [rbx+CONTROL.mouse],ecx
  jmp    .used
.page_up:
  sub    esi,[rbx+BAR.page]
  jmp    .scroll
.page_down:
  add    esi,[rbx+BAR.page]
  jmp    .scroll
.move:
  cmp    [rbx+BAR.held],0
  je     .used
  mov    eax,dword [b]
  cmp    eax,[rbx+CONTROL.mouse]                 ; Windows meldet Bewegungen auch ohne Bewegung
  je     .used
  mov    [rbx+CONTROL.mouse],eax
  fastcall bar_Thumb,rbx
  test   ecx,ecx
  jle    .used
  mov    esi,ecx
  fastcall ctl_Px,rbx,BAR_INSET
  mov    r8d,eax
  fastcall bar_Along,rbx
  mov    edx,dword [b]
  sub    edx,r8d
  sub    edx,[rbx+CONTROL.grab]
  sub    edx,[rax]
  mov    eax,0
  cmovs  edx,eax
  movsxd rax,edx                                 ; Stelle = Pixel * größte Stelle / Platz, gerundet
  mov    ecx,[rbx+CONTROL.maximum]
  mul    rcx
  mov    ecx,esi
  shr    ecx,1
  add    rax,rcx
  xor    edx,edx
  mov    ecx,esi
  div    rcx
  mov    ecx,[rbx+CONTROL.maximum]
  cmp    rax,rcx
  cmova  rax,rcx
  mov    esi,eax
.scroll:
  mov    rcx,[rbx+BAR.owner]
  test   rcx,rcx
  jz     .used
  movsxd r8,esi
  mov    r9d,[rbx+BAR.across]
  fastcall wgt_Send,rcx,WGT_ON_SCROLL,r8,r9
.used:
  mov    eax,1
  ret
endp

; WGTCLASS.draw
func bar_Draw uses rbx rsi rdi r12, bar:i, canvas:i
  mov    rbx,[bar]
  fastcall bar_Thumb,rbx
  mov    esi,eax
  mov    edi,edx
  fastcall ctl_Px,rbx,BAR_THUMB
  mov    r12d,eax
  cmp    [rbx+BAR.across],0
  jne    .across
  mov    r8d,[rbx+WIDGET.rect.right]
  sub    r8d,[rbx+WIDGET.rect.left]
  sub    r8d,eax
  sar    r8d,1
  add    r8d,[rbx+WIDGET.rect.left]
  fastcall ctl_Shape,rbx,[canvas],r8d,esi,r12d,edi,BAR_THUMB,0,addr ctl_colors_mark
  ret
.across:
  fastcall ctl_Middle,rbx,r12d
  mov    r9d,eax
  fastcall ctl_Shape,rbx,[canvas],esi,r9d,edi,r12d,BAR_THUMB,0,addr ctl_colors_mark
  ret
endp

; WGTCLASS.free: Shutdown gibt die Leiste manchmal vor ihrem Besitzer frei. Zerstört: flüchtige Register
func bar_Leave, bar:i
  mov    rcx,[bar]
  mov    rdx,[rcx+BAR.owner]
  test   rdx,rdx
  jz     .done
  mov    r8d,[rcx+BAR.across]
  fastcall wgt_Send,rdx,WGT_ON_BARLESS,r8,0
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

bar_class WGTCLASS <wgt_Destroy>,bar_Draw,bar_Event,bar_Leave,0
}
