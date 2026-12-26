; widget/layout.inc - Zeilen und Spalten: ordnen Controls an, statt feste Positionen zu verlangen
;
; Ein Layout ist ein Control ohne Bild und Bedienung und lässt sich deshalb schachteln, verschieben und
; freigeben wie jedes andere. Gerechnet wird in logischen Einheiten, wgt_Resize macht daraus Pixel.
; Neu angeordnet wird sofort bei jeder Änderung, immer vom äußersten Layout aus. Solange dieses noch
; keine Größe hat, geschieht nichts: Wer erst alles einträgt und das Layout danach platziert, ordnet
; nur ein einziges Mal an.

LAY_DEPTH = 32                                   ; Ebenen, begrenzt die Rekursion
LAY_MAX   = 65535                                ; größter Wert für Größe, Anteil und Abstand

struct LAYOUT
  control CONTROL
  first   dq ?                                   ; LAYITEM
  last    dq ?
  gap     dd ?                                   ; zwischen zwei Einträgen, logisch
  column  dd ?                                   ; 0 = nebeneinander, 1 = untereinander
  fills   dd ?                                   ; 1 = folgt der Größe der View
  margin  dd ?                                   ; Rand dabei
ends

struct LAYITEM
  next   dq ?
  widget dq ?                                    ; 0 = Zwischenraum
  size   dd ?                                    ; Mindestgröße in Richtung des Layouts, logisch
  grow   dd ?                                    ; Anteil am übrigen Platz
ends

; --- Öffentlich ---

; Legt eine Zeile an: Ihre Einträge stehen nebeneinander und sind so hoch wie die Zeile. Sie braucht
; danach LayoutFill, LayoutAdd oder ControlResize, um einen Platz zu bekommen.
; Eingabe: gap = Abstand zwischen zwei Einträgen
; Ausgabe: Handle, bei Fehler 0
api RowCreate:i, view:i, gap:l
  fastcall lay_Create,[view],[gap],0
  ret
endp

; Legt eine Spalte an: Ihre Einträge stehen untereinander und sind so breit wie die Spalte. Sonst wie
; RowCreate.
; Ausgabe: Handle, bei Fehler 0
api ColumnCreate:i, view:i, gap:l
  fastcall lay_Create,[view],[gap],1
  ret
endp

; Hängt ein Control oder ein weiteres Layout derselben View hinten an. Ab jetzt bestimmt das Layout
; dessen Lage und Größe. Versteckte Controls belegen keinen Platz.
; Eingabe: size = Mindestbreite in einer Zeile, Mindesthöhe in einer Spalte; grow = Anteil am Platz,
; der übrig bleibt, 0 = feste Größe. Beide werden auf 0 bis 65535 begrenzt.
; Ausgabe: 1, bei Fehler 0. AUI::#ErrorCode_LayoutConflict heißt: Das Control ist schon in einem
; Layout, gehört zu einer anderen View oder einem anderen Scrollbereich, das Layout enthielte sich selbst oder mehr als 32 Ebenen.
api LayoutAdd:l uses rbx rsi, layout:i, control:i, size:l, grow:l
  fastcall lay_Get,[layout]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall ctl_Get,[control],0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  cmp    [rsi+WIDGET.holder],0
  jne    .conflict
  mov    rax,[rsi+WIDGET.view]
  cmp    rax,[rbx+WIDGET.view]
  jne    .conflict
  mov    rax,[rsi+WIDGET.area]                   ; ihre Lage zählt sonst ab verschiedenen Punkten
  cmp    rax,[rbx+WIDGET.area]
  jne    .conflict
  fastcall lay_Is,rsi
  test   eax,eax
  jz     .add
  fastcall lay_Depth,rsi
  mov    rcx,rbx
.up:                                             ; eax = Ebenen, die dabei entstehen
  cmp    rcx,rsi
  je     .conflict
  inc    eax
  mov    rcx,[rcx+WIDGET.holder]
  test   rcx,rcx
  jnz    .up
  cmp    eax,LAY_DEPTH
  ja     .conflict
.add:
  fastcall lay_Append,rbx,rsi,[size],[grow]
  ret
.conflict:
  fastcall core_Fail,AUI_ERROR_LAYOUT_CONFLICT
.failed:
  ret
endp

; Hängt einen leeren Zwischenraum an, Werte wie bei LayoutAdd. LayoutSpace(Zeile, 0, 1) schiebt alles
; Folgende an den rechten Rand.
; Ausgabe: 1, bei Fehler 0
api LayoutSpace:l, layout:i, size:l, grow:l
  fastcall lay_Get,[layout]
  test   rax,rax
  jz     .failed
  fastcall lay_Append,rax,0,[size],[grow]
.failed:
  ret
endp

; Lässt ein Layout die ganze View ausfüllen, auch nach jedem ViewResize. ControlResize beendet das. Liegt
; es in einem Scrollbereich, füllt es diesen und wird höher, wenn seine Einträge mehr Platz brauchen:
; Dann erscheint die Bildlaufleiste.
; Eingabe: margin = Rand auf allen vier Seiten
; Ausgabe: 1, bei Fehler 0. AUI::#ErrorCode_LayoutConflict heißt: Es liegt selbst in einem Layout.
api LayoutFill:l, layout:i, margin:l
  fastcall ctl_Get,[layout],CTL_LAYOUT
  test   rax,rax
  jz     .failed
  cmp    [rax+WIDGET.holder],0
  jne    .conflict
  mov    [rax+LAYOUT.fills],1
  mov    [layout],rax
  fastcall lay_Limit,[margin]
  mov    rcx,[layout]
  mov    [rcx+LAYOUT.margin],eax
  fastcall lay_Fill,rcx
  mov    eax,1
  ret
.conflict:
  fastcall core_Fail,AUI_ERROR_LAYOUT_CONFLICT
.failed:
  ret
endp

; --- Aufbau ---

; Übersetzt das Handle einer Zeile oder Spalte, ein Brett nimmt keine Einträge an.
; Ausgabe: rax = LAYOUT, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func lay_Get uses rbx, layout:i
  fastcall ctl_Get,[layout],CTL_LAYOUT
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall brd_Is,rbx
  test   eax,eax
  mov    rax,rbx
  jz     .failed
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; Ausgabe: rax = Handle, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func lay_Create uses rbx, view:i, gap:l, column:l
  fastcall ctl_Create,addr lay_class,[view],0,0,0,0,0,0
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall lay_Limit,[gap]
  mov    [gap],eax
  fastcall obj_Get,rbx,0
  mov    ecx,[gap]
  mov    [rax+LAYOUT.gap],ecx
  mov    ecx,[column]
  mov    [rax+LAYOUT.column],ecx
  mov    rax,rbx
.failed:
  ret
endp

; Begrenzt einen Wert auf 0 bis LAY_MAX. Ausgabe: eax, zerstört: rcx, rdx
func lay_Limit, value:l
  xor    edx,edx
  mov    eax,ecx
  test   eax,eax
  cmovs  eax,edx
  mov    edx,LAY_MAX
  cmp    eax,edx
  cmovg  eax,edx
  ret
endp

; Ausgabe: eax = 1, wenn das Control ein Layout ist, sonst 0, zerstört: rcx
func lay_Is, widget:i
  mov    rcx,[rcx+OBJECT.class]
  lea    rax,[lay_class]
  cmp    rcx,rax
  je     .yes
  lea    rax,[brd_class]
  cmp    rcx,rax
.yes:
  sete   al
  movzx  eax,al
  ret
endp

; Ausgabe: eax = Ebenen eines Layouts, 1 = keine geschachtelten, zerstört: flüchtige Register
func lay_Depth uses rbx rsi rdi, layout:i
  mov    rcx,[layout]
  mov    rbx,[rcx+LAYOUT.first]
  xor    esi,esi
.next:
  test   rbx,rbx
  jz     .done
  mov    rdi,[rbx+LAYITEM.widget]
  mov    rbx,[rbx+LAYITEM.next]
  test   rdi,rdi
  jz     .next
  fastcall lay_Is,rdi
  test   eax,eax
  jz     .next
  fastcall lay_Depth,rdi
  cmp    esi,eax
  cmovb  esi,eax
  jmp    .next
.done:
  lea    eax,[rsi+1]
  ret
endp

; Hängt einen Eintrag an und ordnet neu an.
; Eingabe: widget = 0 für einen Zwischenraum
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func lay_Append uses rbx rsi rdi, layout:i, widget:i, size:l, grow:l
  mov    rbx,[layout]
  mov    rsi,[widget]
  fastcall mem_Alloc,sizeof.LAYITEM
  mov    rdi,rax
  test   rax,rax
  jz     .failed
  mov    [rdi+LAYITEM.widget],rsi
  fastcall lay_Limit,[size]
  mov    [rdi+LAYITEM.size],eax
  fastcall lay_Limit,[grow]
  mov    [rdi+LAYITEM.grow],eax
  fastcall lay_Link,rbx,rdi
  test   rsi,rsi
  jz     .arrange
  fastcall lay_Is,rsi
  test   eax,eax
  jz     .arrange
  mov    [rsi+LAYOUT.fills],0
.arrange:
  fastcall lay_Update,rbx
  mov    eax,1
.failed:
  ret
endp

; Hängt einen fertigen Eintrag ans Ende. Zerstört: rax
func lay_Link, layout:i, item:i
  mov    rax,[rcx+LAYOUT.last]
  mov    [rcx+LAYOUT.last],rdx
  test   rax,rax
  jz     .first
  mov    [rax+LAYITEM.next],rdx
  jmp    .linked
.first:
  mov    [rcx+LAYOUT.first],rdx
.linked:
  mov    rax,[rdx+LAYITEM.widget]
  test   rax,rax
  jz     .done
  mov    [rax+WIDGET.holder],rcx
.done:
  ret
endp

; Ein Control wird freigegeben: nimmt es aus seinem Layout, die übrigen rücken nach.
; Zerstört: flüchtige Register
func lay_Remove uses rbx, widget:i
  mov    rdx,[widget]
  mov    rbx,[rdx+WIDGET.holder]
  test   rbx,rbx
  jz     .done
  mov    [rdx+WIDGET.holder],0
  xor    r8d,r8d                                 ; r8 = Eintrag davor
  mov    rcx,[rbx+LAYOUT.first]
.search:
  cmp    [rcx+LAYITEM.widget],rdx
  je     .found
  mov    r8,rcx
  mov    rcx,[rcx+LAYITEM.next]
  jmp    .search
.found:
  mov    rax,[rcx+LAYITEM.next]
  test   r8,r8
  jz     .first
  mov    [r8+LAYITEM.next],rax
  jmp    .unlinked
.first:
  mov    [rbx+LAYOUT.first],rax
.unlinked:
  test   rax,rax
  jnz    .free
  mov    [rbx+LAYOUT.last],r8
.free:
  fastcall mem_Free,rcx
  mov    rax,[rbx+WIDGET.view]
  cmp    [rax+VIEW.closing],0                    ; dann verschwinden gleich alle
  jne    .done
  fastcall lay_Update,rbx
.done:
  ret
endp

; Gibt die Einträge eines Layouts frei. Die Controls bleiben, wo sie sind, nur die eines Bretts
; verschwinden mit ihm. Dabei kann fremder Code laufen und weitere freigeben, deshalb ist die Liste
; nach jedem Schritt vollständig.
; Zerstört: flüchtige Register
func lay_Free uses rbx rsi, layout:i
  mov    rbx,[layout]
.next:
  mov    rcx,[rbx+LAYOUT.first]
  test   rcx,rcx
  jz     .done
  mov    rsi,[rcx+LAYITEM.widget]
  mov    rax,[rcx+LAYITEM.next]
  mov    [rbx+LAYOUT.first],rax
  fastcall mem_Free,rcx
  test   rsi,rsi
  jz     .next
  mov    [rsi+WIDGET.holder],0
  fastcall brd_Is,rbx
  test   eax,eax
  jz     .next
  fastcall obj_Free,[rsi+OBJECT.handle]
  jmp    .next
.done:
  ret
endp

; --- Anordnen ---

; Die View hat eine neue Größe: passt alle Layouts an, die sie ausfüllen.
; Zerstört: flüchtige Register
func lay_FillAll uses rbx, view:i
  mov    rax,[view]
  mov    rbx,[rax+VIEW.first]
.next:
  test   rbx,rbx
  jz     .done
  fastcall lay_Is,rbx
  test   eax,eax
  jz     .skip
  cmp    [rbx+LAYOUT.fills],0
  je     .skip
  fastcall lay_Fill,rbx
.skip:
  mov    rbx,[rbx+WIDGET.next]
  jmp    .next
.done:
  ret
endp

; Legt ein Layout über die ganze View. Zerstört: flüchtige Register
func lay_Fill uses rbx, layout:i
  mov    rbx,[layout]
  cmp    [rbx+WIDGET.area],0
  jne    .area
  fastcall win_Room,[rbx+WIDGET.view],0
  mov    r9d,eax
  fastcall win_Room,[rbx+WIDGET.view],1
  mov    ecx,[rbx+LAYOUT.margin]
  add    ecx,ecx
  sub    r9d,ecx
  sub    eax,ecx
  fastcall wgt_Resize,rbx,[rbx+LAYOUT.margin],[rbx+LAYOUT.margin],r9d,eax
  fastcall lay_Arrange,rbx
  ret
.area:                                           ; scr_Measure ordnet es an
  fastcall scr_Touch,[rbx+WIDGET.area]
  ret
endp

; Mindestgröße eines Layouts, wenn jeder Eintrag seine bekommt.
; Eingabe: axis = 0 Breite, 1 Höhe
; Ausgabe: eax, begrenzt auf SCR_MAX, zerstört: flüchtige Register
func lay_Need uses rbx rsi rdi r12, layout:i, axis:l
  mov    rbx,[layout]
  fastcall brd_Is,rbx
  test   eax,eax
  jz     .lines
  mov    ecx,[axis]
  mov    eax,[rbx+rcx*4+BOARD.design]
  jmp    .limit
.lines:
  xor    edi,edi                                 ; rdi = Größe, r12d = 1 nach dem ersten Eintrag
  xor    r12d,r12d
  mov    rsi,[rbx+LAYOUT.first]
.next:
  test   rsi,rsi
  jz     .summed
  fastcall lay_Shown,rsi
  test   eax,eax
  jz     .step
  mov    ecx,[axis]
  cmp    [rbx+LAYOUT.column],ecx
  jne    .cross
  mov    eax,[rsi+LAYITEM.size]
  add    rdi,rax
  mov    eax,[rbx+LAYOUT.gap]
  imul   eax,r12d
  add    rdi,rax
  mov    r12d,1
  jmp    .step
.cross:                                          ; quer dazu kennt nur ein Layout darin seine Größe
  mov    rcx,[rsi+LAYITEM.widget]
  test   rcx,rcx
  jz     .step
  fastcall lay_Is,rcx
  test   eax,eax
  jz     .step
  fastcall lay_Need,[rsi+LAYITEM.widget],[axis]
  cmp    rdi,rax
  cmovl  rdi,rax
.step:
  mov    rsi,[rsi+LAYITEM.next]
  jmp    .next
.summed:
  mov    rax,rdi
.limit:
  mov    ecx,SCR_MAX
  cmp    rax,rcx
  cmovg  rax,rcx
  ret
endp

; Etwas in einem Layout hat sich geändert. Ob es dadurch Platz braucht oder nicht, kann auch die
; Layouts darüber betreffen, deshalb beginnt die Anordnung ganz außen.
; Eingabe: layout oder 0, zerstört: flüchtige Register
func lay_Update, layout:i
  mov    rax,[layout]
  test   rax,rax
  jz     .done
.up:
  mov    rcx,rax
  mov    rax,[rcx+WIDGET.holder]
  test   rax,rax
  jnz    .up
  cmp    [rcx+LAYOUT.fills],0
  je     .own
  cmp    [rcx+WIDGET.area],0
  je     .own
  fastcall scr_Touch,[rcx+WIDGET.area]           ; seine Höhe kann sich mit ändern
  ret
.own:
  mov    eax,[rcx+WIDGET.width]
  or     eax,[rcx+WIDGET.height]
  jz     .done                                   ; hat noch keinen Platz
  fastcall lay_Arrange,rcx
.done:
  ret
endp

; Belegt der Eintrag Platz? Ein Layout tut das, wenn darin mindestens ein Control zu sehen ist.
; Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func lay_Shown uses rbx, item:i
  mov    rcx,[item]
  mov    rbx,[rcx+LAYITEM.widget]
  mov    eax,1
  test   rbx,rbx
  jz     .done
  fastcall lay_Is,rbx
  test   eax,eax
  jnz    .layout
  mov    eax,[rbx+WIDGET.flags]
  and    eax,WGT_VISIBLE
  ret
.layout:
  fastcall brd_Is,rbx                            ; ein Brett zeigt immer seinen Hintergrund
  test   eax,eax
  jnz    .done
  mov    rbx,[rbx+LAYOUT.first]
.next:
  xor    eax,eax
  test   rbx,rbx
  jz     .done
  cmp    [rbx+LAYITEM.widget],0
  je     .skip
  fastcall lay_Shown,rbx
  test   eax,eax
  jnz    .done
.skip:
  mov    rbx,[rbx+LAYITEM.next]
  jmp    .next
.done:
  ret
endp

; Verteilt den Platz eines Layouts auf seine Einträge, auch in den Layouts darin. Reicht er nicht,
; behält jeder seine Mindestgröße und die letzten ragen hinaus.
; Zerstört: flüchtige Register
func lay_Arrange uses rbx rsi rdi r12 r13 r14 r15, layout:i
  locals
    .room   dq ?                                 ; übriger Platz
    .total  dq ?                                 ; Summe aller Anteile
    .passed dq ?                                 ; Summe der Anteile bis hier
    .given  dq ?                                 ; davon schon vergebener Platz
    .box    rd 4                                 ; x, y, Breite, Höhe des Eintrags
  endl
  mov    rbx,[layout]
  fastcall brd_Is,rbx
  test   eax,eax
  jz     .lines
  fastcall brd_Arrange,rbx
  ret
.lines:
  mov    r12d,[rbx+LAYOUT.column]                ; r12 = Richtung, Index in x, y und Breite, Höhe
  mov    r13d,[rbx+LAYOUT.gap]
  movsxd rdi,dword [rbx+r12*4+WIDGET.width]
  add    rdi,r13                                 ; vor dem ersten Eintrag steht kein Abstand
  mov    [.total],0
  mov    rsi,[rbx+LAYOUT.first]
.measure:
  test   rsi,rsi
  jz     .measured
  fastcall lay_Shown,rsi
  test   eax,eax
  jz     .measure_next
  mov    eax,[rsi+LAYITEM.size]
  sub    rdi,rax
  sub    rdi,r13
  mov    eax,[rsi+LAYITEM.grow]
  add    [.total],rax
.measure_next:
  mov    rsi,[rsi+LAYITEM.next]
  jmp    .measure
.measured:
  xor    eax,eax
  test   rdi,rdi
  cmovs  rdi,rax
  mov    [.room],rdi
  mov    [.passed],rax
  mov    [.given],rax
  movsxd r14,dword [rbx+r12*4+WIDGET.x]          ; r14 = Stelle des nächsten Eintrags
  mov    rsi,[rbx+LAYOUT.first]
.place:
  test   rsi,rsi
  jz     .done
  fastcall lay_Shown,rsi
  test   eax,eax
  jz     .place_next
  mov    r15d,[rsi+LAYITEM.size]                 ; r15 = Größe
  mov    eax,[rsi+LAYITEM.grow]
  test   eax,eax
  jz     .sized
  add    rax,[.passed]                           ; Anteil bis hier minus das schon Vergebene: So geht
  mov    [.passed],rax                           ; beim Runden nichts verloren
  mul    [.room]
  div    [.total]
  add    r15,rax
  sub    r15,[.given]
  mov    [.given],rax
.sized:
  mov    rdi,[rsi+LAYITEM.widget]
  test   rdi,rdi
  jz     .placed
  movups xmm0,dqword [rbx+WIDGET.x]              ; quer zur Richtung so groß wie das Layout
  movups dqword [.box],xmm0
  mov    eax,7FFFFFFFh
  cmp    r14,rax
  cmovl  rax,r14
  lea    rdx,[.box]
  mov    [rdx+r12*4],eax
  mov    [rdx+r12*4+8],r15d
  movups xmm0,dqword [.box]
  movups xmm1,dqword [rdi+WIDGET.x]
  pcmpeqd xmm0,xmm1
  pmovmskb eax,xmm0
  cmp    eax,0FFFFh
  je     .unchanged
  fastcall wgt_Resize,rdi,[.box],[.box+4],[.box+8],[.box+12]
.unchanged:
  fastcall lay_Is,rdi
  test   eax,eax
  jz     .placed
  fastcall lay_Arrange,rdi
.placed:
  add    r14,r15
  add    r14,r13
.place_next:
  mov    rsi,[rsi+LAYITEM.next]
  jmp    .place
.done:
  ret
endp

assert WIDGET.y = WIDGET.x+4 & WIDGET.width = WIDGET.x+8 & WIDGET.height = WIDGET.x+12

; WGTCLASS.draw: ein Layout selbst ist unsichtbar
func lay_Draw, layout:i, canvas:i
  ret
endp

postpone
{
section '.data' data readable writeable align 16

lay_class CTLCLASS <<wgt_Destroy>,lay_Draw,ctl_PassiveEvent,ctl_Free,0>,CTL_LAYOUT,WGT_PASSIVE,0,0,sizeof.LAYOUT,0,0
}
