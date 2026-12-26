; widget/scroll.inc - Scrollbereich: ein Ausschnitt, dessen Inhalt höher und auf Wunsch breiter sein kann
;
; Ein Control entsteht im Scrollbereich, wenn es statt der View dessen Handle bekommt. WIDGET.area zeigt
; dann auf ihn, und x und y zählen ab der linken oberen Ecke des Inhalts. Der Bereich steht in der Liste
; der View immer vor seinem Inhalt.
;
; Wie hoch der Inhalt ist, ergibt sich aus den Controls. Gerechnet wird erst, wenn es jemand wissen
; muss: scr_Touch merkt die Änderung nur vor, scr_Settle holt alles nach, vor jedem Zeichnen und jeder
; Eingabe. So kostet das Anlegen vieler Controls nur eine einzige Rechnung.
;
; Waagerecht scrollt nur, wer dafür eine zweite Leiste hat, siehe ScrollAreaSetHorizontal. Funktionen für
; beide Richtungen bekommen axis: 0 = waagerecht, 1 = senkrecht.
;
; Auch Gruppenrahmen (group.inc), Reiter und ihre Seiten (tabs.inc) sind ein SCROLL. Woran man sie alle
; erkennt, ist CTL_AREA. Wer keine Leiste hat, scrollt nie.

SCR_LINE  = 16                                   ; eine Zeile des Mausrads, Windows dreht 3 je Raste
SCR_STEP  = 48                                   ; Pfeiltasten
SCR_DEPTH = 32                                   ; Bereiche ineinander, begrenzt die Rekursion
SCR_MAX   = 1 shl 27                             ; größte Höhe des Inhalts, logisch

struct SCROLL
  control CONTROL                                ; value = Stelle, maximum = größte, logisch
  bar     dq ?                                   ; BAR oder 0
  content dd ?                                   ; Höhe des Inhalts
  dirty   dd ?                                   ; 1 = scr_Settle muss neu rechnen
  dpi     dd ?                                   ; der Inhalt ist dafür gesetzt
  wheel   dd ?                                   ; Rest des Mausrads, siehe win_WheelStep
  across  dq ?                                   ; waagerechte BAR, 0 = scrollt nur senkrecht
  left    dd ?                                   ; Stelle dazu und die größte, logisch. Ohne across immer 0
  most    dd ?
  wide    dd ?                                   ; Breite des Inhalts, nur mit across
  side    dd ?                                   ; Rest des Mausrads waagerecht
ends

; --- Öffentlich ---

; Ausschnitt mit Bildlaufleiste. Controls, Zeilen, Spalten und weitere Scrollbereiche kommen hinein,
; indem sie beim Anlegen statt der View diesen Bereich bekommen. Ihre Lage zählt ab seiner linken oberen
; Ecke. Er scrollt senkrecht, sobald ein Control tiefer liegt. Was zu breit ist, wird abgeschnitten, bis
; ScrollAreaSetHorizontal() auch waagerechtes Scrollen erlaubt.
; ControlSetValue und ControlGetValue sind die Stelle, 0 = ganz oben. Scrollt der Benutzer, kommt
; AUI::#Event_Change. ObjectFree gibt den Inhalt mit frei.
; Ausgabe: Handle, bei Fehler 0. AUI::#ErrorCode_LayoutConflict heißt: mehr als 32 Bereiche ineinander.
api ScrollAreaCreate:i uses rbx rsi, view:i, x:l, y:l, width:l, height:l
  fastcall scr_Create,addr scr_class,[view],[x],[y],[width],[height],0,0
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    rsi,[rbx+OBJECT.handle]
  fastcall scr_Prepare,rbx
  test   eax,eax
  jz     .no_bar
  mov    rax,rsi
  ret
.no_bar:
  fastcall obj_Free,rsi
  xor    eax,eax
.failed:
  ret
endp

; Lässt einen Scrollbereich oder die Seite eines Reiters auch waagerecht scrollen, sobald ein Control weiter
; rechts endet. Die Leiste dafür erscheint unten. Layouts mit LayoutFill() werden dann nie schmaler als ihre
; Einträge. Der Benutzer scrollt mit der Leiste, mit Umschalt und Mausrad, mit einem waagerechten Mausrad oder
; Touchpad und mit den Pfeiltasten, wenn sie das Control mit dem Fokus nicht selbst braucht.
; Eingabe: on = 1 oder 0, nach dem Anlegen ist es 0
; Ausgabe: 1, bei Fehler 0
api ScrollAreaSetHorizontal:l uses rbx, area:i, on:l
  fastcall ctl_Get,[area],CTL_SCROLL
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  cmp    [on],0
  je     .off
  cmp    [rbx+SCROLL.across],0
  jne    .done
  fastcall bar_Create,rbx,1
  mov    [rbx+SCROLL.across],rax
  test   rax,rax
  jz     .failed
  fastcall wgt_MoveBehind,rax,rbx                ; sonst stünde sie zwischen einem Label und seinem Control
  fastcall bar_Follow,[rbx+SCROLL.across],WGT_VISIBLE ; der Bereich kann gerade versteckt sein
  fastcall scr_PlaceBars,rbx
  jmp    .changed
.off:
  mov    rcx,[rbx+SCROLL.across]
  test   rcx,rcx
  jz     .done
  mov    [rbx+SCROLL.across],0
  mov    [rbx+SCROLL.most],0
  mov    [rbx+SCROLL.wide],0
  fastcall bar_Free,rcx
  fastcall scr_MoveTo,rbx,0,0
  fastcall scr_PlaceBars,rbx
.changed:
  fastcall scr_Touch,rbx
.done:
  mov    eax,1
.failed:
  ret
endp

; Scrollt eine Tabelle oder einen Scrollbereich waagerecht an eine Stelle, begrenzt auf den Inhalt. Ein
; Ereignis gibt es dafür nicht. Senkrecht geht es beim Scrollbereich mit ControlSetValue().
; Eingabe: value = so viel ist links nicht mehr zu sehen, 0 = ganz links
; Ausgabe: 1, bei Fehler 0
api ControlSetScrollX:l uses rbx, control:i, value:l
  fastcall scr_GetWide,[control]
  test   rax,rax
  jz     .failed
  movsxd rbx,[value]
  test   edx,edx
  jnz    .table
  fastcall scr_ScrollTo,rax,rbx,0
  jmp    .done
.table:
  fastcall tbl_ScrollTo,rax,rbx
.done:
  mov    eax,1
.failed:
  ret
endp

; Ausgabe: Stelle, an die eine Tabelle oder ein Scrollbereich waagerecht gescrollt ist, 0 = ganz links, auch
; bei Fehler
api ControlGetScrollX:l uses rbx, control:i
  fastcall scr_GetWide,[control]
  test   rax,rax
  jz     .failed
  mov    rbx,rax
  test   edx,edx
  jnz    .table
  fastcall scr_Settle,[rbx+WIDGET.view]
  mov    eax,[rbx+SCROLL.left]
  ret
.table:
  mov    eax,[rbx+TABLE.left]
.failed:
  ret
endp

; Wie ctl_Get, aber nur für Tabellen und Scrollbereiche.
; Ausgabe: rax = SCROLL oder TABLE, bei Fehler 0 mit Fehlercode, edx = 0 oder bei einer Tabelle nicht 0
; Zerstört: flüchtige Register
func scr_GetWide, control:i
  fastcall ctl_Get,[control],0
  test   rax,rax
  jz     .failed
  mov    rcx,[rax+OBJECT.class]
  mov    edx,[rcx+CTLCLASS.caps]
  test   edx,CTL_TABLE+CTL_SCROLL
  jz     .wrong_type
  and    edx,CTL_TABLE
  ret
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; Scrollt so weit, dass ein Control zu sehen ist, auch durch mehrere Bereiche. Ein Ereignis gibt es dafür
; nicht. Mit Tab und ControlFocus geschieht das von selbst. Die Seite eines Reiters wechselt es nicht, das macht
; ControlSetValue.
; Ausgabe: 1, auch wenn nichts zu tun war, bei Fehler 0
api ControlReveal:l, control:i
  fastcall ctl_Get,[control],0
  test   rax,rax
  jz     .failed
  fastcall scr_Reveal,rax
  mov    eax,1
.failed:
  ret
endp

; --- Anlegen ---

; Legt einen Bereich ohne Leiste an, Werte wie bei ctl_Create.
; Ausgabe: rax = SCROLL, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func scr_Create, class:i, view:i, x:l, y:l, width:l, height:l, text:s, style:l
  fastcall wgt_Host,[view]
  test   rax,rax
  jz     .failed
  fastcall scr_IsDeep,rdx
  test   eax,eax
  jnz    .conflict
  fastcall ctl_Create,[class],[view],[x],[y],[width],[height],[text],[style]
  test   rax,rax
  jz     .failed
  fastcall wgt_Get,rax
  mov    [rax+CONTROL.maximum],0
  ret
.conflict:
  fastcall core_Fail,AUI_ERROR_LAYOUT_CONFLICT
.failed:
  ret
endp

; Gibt einem Bereich seine Leiste.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func scr_Prepare uses rbx, area:i
  mov    rbx,[area]
  mov    [rbx+CONTROL.maximum],0
  fastcall bar_Create,rbx,0
  mov    [rbx+SCROLL.bar],rax
  test   rax,rax
  jz     .failed
  fastcall scr_PlaceBars,rbx
  mov    eax,1
.failed:
  ret
endp

; Ausgabe: eax = 1, wenn in diesem Bereich keiner mehr liegen darf, area = SCROLL oder 0, zerstört: rcx
func scr_IsDeep, area:i
  xor    eax,eax
.up:
  test   rcx,rcx
  jz     .counted
  inc    eax
  mov    rcx,[rcx+WIDGET.area]
  jmp    .up
.counted:
  cmp    eax,SCR_DEPTH
  setae  al
  movzx  eax,al
  ret
endp

; --- Inhalt ---

; Ausgabe: eax = 1, wenn in dem Control andere liegen können, sonst 0, zerstört: rcx
func scr_Is, widget:i
  mov    rcx,[rcx+OBJECT.class]
  lea    rax,[ctl_Free]
  cmp    [rcx+WGTCLASS.free],rax                 ; nur dann ist es eine CTLCLASS
  mov    eax,0
  jne    .done
  test   [rcx+CTLCLASS.caps],CTL_AREA
  setnz  al
.done:
  ret
endp

; Liegt ein Control in einem Bereich, auch tiefer? Eingabe: widget = Control oder 0
; Ausgabe: eax = 1 oder 0, zerstört: rdx
func scr_Contains, area:i, widget:i
  xor    eax,eax
.up:
  test   rdx,rdx
  jz     .done
  mov    rdx,[rdx+WIDGET.area]
  cmp    rdx,rcx
  jne    .up
  mov    eax,1
.done:
  ret
endp

; Merkt vor, dass sich der Inhalt eines Bereichs geändert hat.
; Eingabe: area = SCROLL oder 0, zerstört: flüchtige Register
func scr_Touch, area:i
  test   rcx,rcx
  jz     .done
  mov    rax,[rcx+WIDGET.view]
  cmp    [rax+VIEW.settling],0
  jne    .done                                   ; scr_Settle verschiebt gerade selbst
  mov    [rax+VIEW.stale],1
  cmp    [rcx+SCROLL.dirty],0
  jne    .done
  mov    [rcx+SCROLL.dirty],1
  fastcall wgt_Invalidate,rcx                    ; vor dem Zeichnen wird gerechnet
.done:
  ret
endp

; Rechnet alle vorgemerkten Bereiche einer View durch, äußere zuerst: Sie können die Größe der inneren
; ändern. Reicht dabei der Speicher nicht, ist das kein Fehler der Funktion, die gerade läuft: Der Fehlercode bleibt.
; Zerstört: flüchtige Register
func scr_Settle uses rbx rsi rdi, view:i
  mov    rbx,[view]
  cmp    [rbx+VIEW.stale],0
  je     .done
  cmp    [rbx+VIEW.settling],0
  jne    .done
  cmp    [rbx+VIEW.closing],0
  jne    .done
  mov    edi,[core_error_ui]
  mov    [rbx+VIEW.settling],1
  mov    [rbx+VIEW.stale],0
  mov    rsi,[rbx+VIEW.first]
.next:
  test   rsi,rsi
  jz     .settled
  fastcall scr_Is,rsi
  test   eax,eax
  jz     .step
  cmp    [rsi+SCROLL.dirty],0
  je     .step
  mov    rax,[rsi+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_TABS
  jnz    .tabs
  test   [rax+CTLCLASS.caps],CTL_BAR
  jnz    .bar
  fastcall scr_Measure,rsi
  jmp    .clean
.tabs:
  fastcall tab_Arrange,rsi
  jmp    .clean
.bar:
  fastcall mbr_Arrange,rsi
.clean:
  mov    [rsi+SCROLL.dirty],0
.step:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .next
.settled:
  mov    [rbx+VIEW.settling],0
  fastcall win_Rehover,rbx
  mov    [core_error_ui],edi
.done:
  ret
endp

; Sichtbare Breite oder Höhe neben den Leisten, logisch. Eingabe: axis = 0 oder 1
; Ausgabe: eax, mindestens 0, zerstört: rdx, r8
func scr_Room, area:i, axis:l
  mov    edx,edx
  mov    eax,[rcx+rdx*4+WIDGET.width]
  mov    r8,[rcx+SCROLL.bar]
  test   edx,edx
  cmovnz r8,[rcx+SCROLL.across]
  test   r8,r8
  jz     .done
  test   [r8+WIDGET.flags],WGT_VISIBLE
  jz     .done
  xor    edx,edx
  sub    eax,BAR_WIDTH
  cmovs  eax,edx
.done:
  ret
endp
assert WIDGET.height = WIDGET.width+4

; Legt beide Leisten an den Rand, die eine endet vor der anderen. Zerstört: flüchtige Register
func scr_PlaceBars uses rbx, area:i
  mov    rbx,[area]
  fastcall bar_Shown,[rbx+SCROLL.across]
  imul   r8d,eax,BAR_WIDTH
  fastcall bar_Place,[rbx+SCROLL.bar],0,r8d
  fastcall bar_Shown,[rbx+SCROLL.bar]
  imul   r8d,eax,BAR_WIDTH
  fastcall bar_Place,[rbx+SCROLL.across],0,r8d
  ret
endp

; Ordnet die Layouts an, die den Bereich ausfüllen, bestimmt die Größe des Inhalts und stellt die Leisten
; ein. Erscheint oder verschwindet eine dabei, ändert sich der Platz und alles beginnt noch einmal. Nur
; senkrecht gibt es nie ein drittes Mal, denn die Höhen hängen nicht von der Breite ab. Mit beiden Richtungen
; beginnt es ohne Leisten, und in jedem Durchgang kommt höchstens eine dazu: Auch das endet.
; Zerstört: flüchtige Register
func scr_Measure uses rbx rsi rdi r12 r13 r14 r15, area:i
  locals
    .title  dd ?
    .bottom dd ?                                 ; Rand, der unten und rechts dazukommt
    .height dd ?                                 ; Platz neben den Leisten
    .width  dd ?
  endl
  mov    rbx,[area]
  xor    r13d,r13d                               ; r12d, r13d = 1 mit senkrechter und waagerechter Leiste
  xor    r14d,r14d                               ; r14d = Durchgang
  xor    eax,eax
  cmp    [rbx+SCROLL.across],0
  jne    .start
  fastcall bar_Shown,[rbx+SCROLL.bar]
.start:
  mov    r12d,eax
.again:
  xor    ecx,ecx
  imul   eax,r13d,-BAR_WIDTH
  add    eax,[rbx+WIDGET.height]
  cmp    [rbx+SCROLL.across],0
  je     .room                                   ; sonst dürfte es auch negativ sein
  test   eax,eax
  cmovs  eax,ecx
.room:
  mov    [.height],eax
  imul   eax,r12d,-BAR_WIDTH
  add    eax,[rbx+WIDGET.width]
  mov    [.width],eax
  mov    rax,[rbx+WIDGET.view]
  mov    rsi,[rax+VIEW.first]
.fill:
  test   rsi,rsi
  jz     .extent
  cmp    [rsi+WIDGET.area],rbx
  jne    .fill_next
  fastcall lay_Is,rsi
  test   eax,eax
  jz     .fill_next
  cmp    [rsi+LAYOUT.fills],0
  je     .fill_next
  mov    [.title],0                              ; Platz für den Titel eines Rahmens. Eine Oberfläche aus einem
  fastcall brd_Is,rsi                            ; SVG hat ihn schon eingeplant
  test   eax,eax
  jnz    .need
  fastcall grp_Room,rbx
  mov    [.title],eax
.need:
  mov    r15d,[rsi+LAYOUT.margin]
  add    r15d,r15d
  fastcall lay_Need,rsi,1
  mov    edi,[.height]                           ; edi = Höhe
  sub    edi,r15d
  sub    edi,[.title]
  cmp    edi,eax
  cmovl  edi,eax
  neg    r15d
  add    r15d,[.width]                           ; r15d = Breite
  cmp    [rbx+SCROLL.across],0
  je     .size
  fastcall lay_Need,rsi,0
  cmp    r15d,eax
  cmovl  r15d,eax
.size:
  mov    r8d,[rsi+LAYOUT.margin]
  add    r8d,[.title]
  fastcall wgt_Resize,rsi,[rsi+LAYOUT.margin],r8d,r15d,edi
  fastcall lay_Arrange,rsi
.fill_next:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .fill

.extent:
  xor    edi,edi                                 ; rdi, r15 = Höhe und Breite des Inhalts
  xor    r15d,r15d
  mov    rax,[rbx+WIDGET.view]
  mov    rsi,[rax+VIEW.first]
.widget:
  test   rsi,rsi
  jz     .extended
  cmp    [rsi+WIDGET.area],rbx
  jne    .widget_next
  test   [rsi+WIDGET.flags],WGT_VISIBLE
  jz     .widget_next
  lea    rax,[bar_class]                         ; sie gehört zu einem Bereich, der vielleicht versteckt ist
  cmp    [rsi+OBJECT.class],rax
  je     .widget_next
  mov    [.bottom],0
  fastcall lay_Is,rsi
  test   eax,eax
  jz     .no_margin
  cmp    [rsi+LAYOUT.fills],0
  je     .no_margin
  mov    eax,[rsi+LAYOUT.margin]                 ; der Rand gilt auch unten und rechts
  mov    [.bottom],eax
.no_margin:
  mov    edx,[.bottom]
  movsxd rax,[rsi+WIDGET.y]
  movsxd rcx,[rsi+WIDGET.height]
  add    rax,rcx
  add    rax,rdx
  cmp    rdi,rax
  cmovl  rdi,rax
  movsxd rax,[rsi+WIDGET.x]
  movsxd rcx,[rsi+WIDGET.width]
  add    rax,rcx
  add    rax,rdx
  cmp    r15,rax
  cmovl  r15,rax
.widget_next:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .widget
.extended:
  mov    eax,SCR_MAX
  cmp    rdi,rax
  cmovg  rdi,rax
  cmp    r15,rax
  cmovg  r15,rax
  xor    eax,eax
  cmp    edi,[.height]
  setg   al
  cmp    [rbx+SCROLL.bar],0
  jne    .has_bar
  xor    eax,eax
.has_bar:
  cmp    [rbx+SCROLL.across],0
  je     .one
  or     eax,r12d
  xor    ecx,ecx
  cmp    r15d,[.width]
  setg   cl
  or     ecx,r13d
  cmp    ecx,r13d
  mov    r13d,ecx
  jne    .added
  cmp    eax,r12d
  je     .measured
.added:
  mov    r12d,eax
  jmp    .again
.one:
  cmp    eax,r12d
  je     .measured
  mov    r12d,eax
  inc    r14d
  cmp    r14d,2
  jb     .again
.measured:
  xor    ecx,ecx
  mov    [rbx+SCROLL.content],edi
  mov    eax,edi
  sub    eax,[.height]
  cmovs  eax,ecx
  cmp    [rbx+SCROLL.bar],0
  cmove  eax,ecx
  mov    [rbx+CONTROL.maximum],eax
  cmp    [rbx+SCROLL.across],0
  je     .move
  mov    [rbx+SCROLL.wide],r15d
  mov    eax,r15d
  sub    eax,[.width]
  cmovs  eax,ecx
  mov    [rbx+SCROLL.most],eax
  fastcall scr_MoveTo,rbx,[rbx+SCROLL.left],0
  fastcall bar_Set,[rbx+SCROLL.across],r15d,[.width],[rbx+SCROLL.left]
.move:
  fastcall scr_MoveTo,rbx,[rbx+CONTROL.value],1
  fastcall bar_Set,[rbx+SCROLL.bar],edi,[.height],[rbx+CONTROL.value]
  cmp    [rbx+SCROLL.across],0
  je     .placed
  fastcall scr_PlaceBars,rbx                     ; die eine kann der anderen Platz gemacht haben
.placed:
  fastcall wgt_Invalidate,rbx
  ret
endp

; Ausgabe: rax, rdx = Adressen der Stelle und der größten Stelle, zerstört: r8
func scr_Spot, area:i, axis:l
  lea    rax,[rcx+CONTROL.value]
  test   edx,edx
  lea    rdx,[rcx+CONTROL.maximum]
  jnz    .done
  lea    rax,[rcx+SCROLL.left]
  lea    rdx,[rcx+SCROLL.most]
.done:
  ret
endp

; Setzt die Stelle, begrenzt auf den Inhalt, und verschiebt ihn. Eingabe: value ab 0
; Ausgabe: eax = 1, wenn er sich bewegt hat, zerstört: flüchtige Register
func scr_MoveTo, area:i, value:l, axis:l
  fastcall scr_Spot,[area],[axis]
  mov    ecx,[value]
  cmp    ecx,[rdx]
  cmovg  ecx,[rdx]
  cmp    ecx,[rax]
  je     .same
  mov    [rax],ecx
  fastcall scr_PlaceAll,[area],0
  fastcall wgt_Invalidate,[area]
  mov    eax,1
  ret
.same:
  xor    eax,eax
  ret
endp

; Scrollt an eine Stelle und stellt Leiste und Control unter der Maus nach.
; Eingabe: value mit 64 Bit, damit beim Rechnen nichts überläuft
; Ausgabe: eax = 1, wenn sich etwas bewegt hat, zerstört: flüchtige Register
func scr_ScrollTo uses rbx rsi, area:i, value:i, axis:l
  mov    rbx,[area]
  fastcall scr_Settle,[rbx+WIDGET.view]
  fastcall scr_Spot,rbx,[axis]
  mov    rax,[value]
  movsxd rdx,dword [rdx]
  cmp    rax,rdx
  cmovg  rax,rdx
  xor    edx,edx
  test   rax,rax
  cmovs  rax,rdx
  mov    r8d,[axis]
  fastcall scr_MoveTo,rbx,eax,r8d
  mov    esi,eax
  test   eax,eax
  jz     .done
  fastcall scr_Room,rbx,[axis]
  cmp    [axis],0
  jne    .down
  mov    r8d,eax
  fastcall bar_Set,[rbx+SCROLL.across],[rbx+SCROLL.wide],r8d,[rbx+SCROLL.left]
  jmp    .set
.down:
  mov    r8d,eax
  fastcall bar_Set,[rbx+SCROLL.bar],[rbx+SCROLL.content],r8d,[rbx+CONTROL.value]
.set:
  fastcall win_Rehover,[rbx+WIDGET.view]
.done:
  mov    eax,esi
  ret
endp

; Der Benutzer scrollt um eine Strecke, das meldet AUI_EVENT_CHANGE.
; Ausgabe: eax = 1, wenn sich etwas bewegt hat, zerstört: flüchtige Register
func scr_ScrollBy, area:i, distance:i, axis:l
  mov    rcx,[area]
  fastcall scr_Settle,[rcx+WIDGET.view]
  fastcall scr_Spot,[area],[axis]
  movsxd rdx,dword [rax]
  add    rdx,[distance]
  fastcall scr_ScrollTo,[area],rdx,[axis]
  test   eax,eax
  jz     .done
  fastcall wgt_Post,[area],AUI_EVENT_CHANGE
  mov    eax,1
.done:
  ret
endp

; Legt den Inhalt neu, weil sich Stelle, Lage oder DPI des Bereichs geändert haben.
; Eingabe: full = 1, wenn auch Texte neu zu setzen sind, zerstört: flüchtige Register
func scr_PlaceAll uses rbx rsi, area:i, full:l
  mov    rbx,[area]
  mov    rsi,[rbx+WIDGET.next]
.next:
  test   rsi,rsi
  jz     .done
  cmp    [rsi+WIDGET.area],rbx
  jne    .step
  cmp    [full],0
  je     .move
  fastcall wgt_Layout,rsi
  jmp    .step
.move:
  fastcall wgt_Move,rsi
.step:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .next
.done:
  ret
endp

; Holt ein Control in den sichtbaren Teil aller Bereiche, in denen es liegt.
; Zerstört: flüchtige Register
func scr_Reveal, widget:i
  fastcall scr_RevealAxis,[widget],1
  fastcall scr_RevealAxis,[widget],0
  ret
endp

; Dasselbe nur in einer Richtung
func scr_RevealAxis uses rbx rsi rdi r12, widget:i, axis:l
  mov    rbx,[widget]
  cmp    [rbx+WIDGET.area],0
  je     .done
  fastcall scr_Settle,[rbx+WIDGET.view]
  mov    r12d,[axis]
  movsxd rsi,dword [rbx+r12*4+WIDGET.x]          ; rsi, rdi = obere und untere oder linke und rechte Kante im
  movsxd rdi,dword [rbx+r12*4+WIDGET.width]      ; Bereich
  add    rdi,rsi
  test   r12d,r12d
  jz     .outward
  fastcall edt_CaretRow,rbx                      ; bei einem hohen Editor zählt nur sie
  test   edx,edx
  jz     .outward
  lea    rdi,[rsi+rdx]
  add    rsi,rax
.outward:
  mov    rbx,[rbx+WIDGET.area]
.area:
  fastcall scr_Spot,rbx,r12d
  movsxd rax,dword [rax]
  mov    [widget],rax
  fastcall scr_Room,rbx,r12d
  mov    rdx,rdi
  sub    rdx,rax
  mov    rax,[widget]
  cmp    rax,rdx                                 ; unten zu wenig
  cmovl  rax,rdx
  cmp    rax,rsi                                 ; oben geht vor
  cmovg  rax,rsi
  fastcall scr_ScrollTo,rbx,rax,r12d
  fastcall scr_Spot,rbx,r12d
  movsxd rcx,dword [rax]
  movsxd rax,dword [rbx+r12*4+WIDGET.x]
  sub    rax,rcx
  add    rsi,rax
  add    rdi,rax
  mov    rbx,[rbx+WIDGET.area]
  test   rbx,rbx
  jnz    .area
.done:
  ret
endp

; Der Bereich ist versteckt oder wieder zu sehen: sein Inhalt mit ihm, auch in inneren Bereichen.
; Zerstört: flüchtige Register
func scr_Cover, area:i
  fastcall scr_CoverAll,[area]
  mov    rax,[area]
  fastcall win_ForgetCovered,[rax+WIDGET.view]
  ret
endp

func scr_CoverAll uses rbx rsi, area:i
  mov    rbx,[area]
  cmp    [rbx+SCROLL.bar],0
  je     .no_bar
  fastcall wgt_CoveredBy,rbx
  fastcall wgt_SetState,[rbx+SCROLL.bar],WGT_COVERED,eax
.no_bar:
  cmp    [rbx+SCROLL.across],0
  je     .no_across
  fastcall wgt_CoveredBy,rbx
  fastcall wgt_SetState,[rbx+SCROLL.across],WGT_COVERED,eax
.no_across:
  mov    rsi,[rbx+WIDGET.next]
.next:
  test   rsi,rsi
  jz     .done
  cmp    [rsi+WIDGET.area],rbx
  jne    .step
  lea    rax,[bar_class]                         ; eine Leiste folgt ihrem Besitzer
  cmp    [rsi+OBJECT.class],rax
  je     .step
  fastcall wgt_CoveredBy,rbx
  fastcall wgt_SetState,rsi,WGT_COVERED,eax
  fastcall scr_Is,rsi
  test   eax,eax
  jz     .step
  fastcall scr_CoverAll,rsi
.step:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .next
.done:
  ret
endp

; Gibt Leisten und Inhalt frei. Dabei kann fremder Code laufen und weitere freigeben, deshalb beginnt die
; Suche jedes Mal von vorn. Zerstört: flüchtige Register
func scr_Free uses rbx, area:i
  mov    rbx,[area]
  mov    rcx,[rbx+SCROLL.bar]
  mov    [rbx+SCROLL.bar],0
  fastcall bar_Free,rcx
  mov    rcx,[rbx+SCROLL.across]
  mov    [rbx+SCROLL.across],0
  fastcall bar_Free,rcx
.again:
  mov    rax,[rbx+WIDGET.view]
  mov    rax,[rax+VIEW.first]
.search:
  test   rax,rax
  jz     .done
  cmp    [rax+WIDGET.area],rbx
  je     .found
  mov    rax,[rax+WIDGET.next]
  jmp    .search
.found:
  mov    rcx,[rax+OBJECT.handle]
  test   rcx,rcx
  jz     .leaving
  fastcall obj_Free,rcx
  jmp    .again
.leaving:                                        ; verschwindet gerade selbst, weiter außen
  mov    [rax+WIDGET.area],0
  jmp    .again
.done:
  ret
endp

; --- Eingaben ---

; Hält Tab bei diesem Control? Ein Scrollbereich nimmt den Fokus nur an, wenn er scrollt und nichts
; darin bedienbar ist: Sonst käme man ohne Maus nicht an seinen Inhalt.
; Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func scr_IsStop uses rbx, widget:i
  mov    rbx,[widget]
  fastcall scr_Is,rbx
  test   eax,eax
  jz     .yes
  fastcall bar_Shown,[rbx+SCROLL.bar]
  test   eax,eax
  jnz    .scrolls
  fastcall bar_Shown,[rbx+SCROLL.across]
  test   eax,eax
  jz     .no
.scrolls:
  mov    rdx,[rbx+WIDGET.next]
.next:
  test   rdx,rdx
  jz     .yes
  mov    eax,[rdx+WIDGET.flags]
  and    eax,WGT_TABMASK
  cmp    eax,WGT_TABSTOP
  jne    .step
  test   [rdx+WIDGET.flags],WGT_PASSIVE          ; ein anderer Bereich
  jnz    .step
  mov    rcx,[rdx+WIDGET.area]
.up:
  test   rcx,rcx
  jz     .step
  cmp    rcx,rbx
  je     .no
  mov    rcx,[rcx+WIDGET.area]
  jmp    .up
.step:
  mov    rdx,[rdx+WIDGET.next]
  jmp    .next
.yes:
  mov    eax,1
  ret
.no:
  xor    eax,eax
  ret
endp

; Gibt eine Eingabe, die ein Control nicht benutzt, an die Bereiche weiter, in denen es liegt. Ist der
; innere schon am Ende, kommt der nächste an die Reihe.
; Eingabe: event = WGT_ON_WHEEL, WGT_ON_SIDEWHEEL oder WGT_ON_KEYDOWN, a = Drehung oder Taste
; Ausgabe: eax = 1, wenn einer gescrollt hat, zerstört: flüchtige Register
func scr_Bubble uses rbx, widget:i, event:l, a:i
  mov    rbx,[widget]
.next:
  test   rbx,rbx
  jz     .unused
  fastcall scr_Is,rbx
  test   eax,eax
  jz     .up
  fastcall wgt_Send,rbx,[event],[a],0
  test   eax,eax
  jnz    .done
.up:
  mov    rbx,[rbx+WIDGET.area]
  jmp    .next
.unused:
  xor    eax,eax
.done:
  ret
endp

; WGTCLASS.event
func scr_Event uses rbx rsi, area:i, event:l, a:i, b:i
  mov    rbx,[area]
  mov    eax,[event]
  cmp    eax,WGT_ON_LAYOUT
  je     .layout
  cmp    eax,WGT_ON_MOVED
  je     .layout
  cmp    eax,WGT_ON_WHEEL
  je     .wheel
  cmp    eax,WGT_ON_SIDEWHEEL
  je     .side
  cmp    eax,WGT_ON_KEYDOWN
  je     .key
  cmp    eax,WGT_ON_SCROLL
  je     .scroll
  cmp    eax,WGT_ON_BARLESS
  jne    .unused
  cmp    dword [a],0
  jne    .no_across
  mov    [rbx+SCROLL.bar],0
  jmp    .unused
.no_across:
  mov    [rbx+SCROLL.across],0
.unused:
  xor    eax,eax
  ret

.layout:
  mov    rax,[rbx+WIDGET.view]
  mov    ecx,[rax+VIEW.dpi]
  xor    esi,esi
  cmp    ecx,[rbx+SCROLL.dpi]
  setne  sil
  mov    [rbx+SCROLL.dpi],ecx
  fastcall scr_PlaceAll,rbx,esi
  cmp    [event],WGT_ON_MOVED                    ; die Leisten liegen im selben Bereich und rücken mit
  je     .unused
  fastcall scr_PlaceBars,rbx
  mov    [rbx+SCROLL.dirty],1                    ; auch wenn gerade der äußere rechnet
  mov    rax,[rbx+WIDGET.view]
  mov    [rax+VIEW.stale],1
  jmp    .unused

.scroll:
  xor    esi,esi                                 ; esi = Richtung
  cmp    dword [b],0
  sete   sil
  fastcall scr_Spot,rbx,esi
  movsxd rdx,dword [rax]
  neg    rdx
  add    rdx,[a]
  fastcall scr_ScrollBy,rbx,rdx,esi
  ret

.wheel:
  lea    rax,[rbx+SCROLL.wheel]
  mov    esi,1
  jmp    .turn
.side:
  cmp    [rbx+SCROLL.across],0
  je     .unused
  lea    rax,[rbx+SCROLL.side]
  xor    esi,esi
.turn:
  mov    [event],esi
  mov    [b],rax
  fastcall win_WheelLines                        ; Zeilen je Raste, negativ = eine Seite
  imul   esi,eax,SCR_LINE
  test   eax,eax
  jns    .lines
  fastcall scr_Room,rbx,[event]
  lea    esi,[rax-SCR_LINE]
  mov    eax,1
  cmp    esi,eax
  cmovl  esi,eax                                 ; eine Seite, auch in einem winzigen Bereich
.lines:
  fastcall win_WheelStep,[b],dword [a],esi
  mov    esi,[event]
  movsxd rdx,eax
  test   eax,eax                                 ; nur ein Bruchteil, zählt trotzdem als benutzt
  jnz    .scroll_by
  fastcall scr_Spot,rbx,esi
  xor    eax,eax
  cmp    dword [rdx],0
  setne  al
  ret

.key:
  xor    esi,esi
  mov    rcx,[a]
  cmp    [rbx+SCROLL.across],0
  je     .down_keys
  mov    edx,SCR_STEP
  cmp    rcx,VK_RIGHT
  je     .scroll_key
  neg    edx
  cmp    rcx,VK_LEFT
  je     .scroll_key
.down_keys:
  mov    esi,1
  fastcall scr_Room,rbx,1
  mov    rcx,[a]
  lea    edx,[rax-SCR_LINE]
  mov    eax,1
  cmp    edx,eax
  cmovl  edx,eax                                 ; edx = eine Seite
  cmp    rcx,VK_NEXT
  je     .scroll_key
  neg    edx
  cmp    rcx,VK_PRIOR
  je     .scroll_key
  mov    edx,SCR_STEP
  cmp    rcx,VK_DOWN
  je     .scroll_key
  neg    edx
  cmp    rcx,VK_UP
  je     .scroll_key
  mov    edx,SCR_MAX
  cmp    rcx,VK_END
  je     .scroll_key
  neg    edx
  cmp    rcx,VK_HOME
  jne    .unused
.scroll_key:
  movsxd rdx,edx
.scroll_by:
  fastcall scr_ScrollBy,rbx,rdx,esi
  ret
endp

; WGTCLASS.draw: der Bereich selbst ist unsichtbar bis auf den Fokusrahmen
func scr_Draw, area:i, canvas:i
  fastcall ctl_DrawFocus,[area],[canvas]
  ret
endp

postpone
{
section '.data' data readable writeable align 16

scr_class CTLCLASS <<wgt_Destroy>,scr_Draw,scr_Event,ctl_Free,0>,CTL_SHOW+CTL_VALUE+CTL_SCROLL+CTL_AREA,\
          WGT_PASSIVE+WGT_FOCUSABLE,0,0,sizeof.SCROLL,UIA_PaneControlTypeId,ACC_SCROLL
}
