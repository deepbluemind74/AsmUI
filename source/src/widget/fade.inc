; widget/fade.inc - weiche Übergänge zwischen zwei Zuständen oder Werten eines Controls
;
; Ein Übergang beginnt in wgt_Invalidate, denn dort kommt jede Änderung vorbei. Verglichen wird mit dem, was
; zuletzt gezeichnet wurde: win_Paint merkt es sich in CONTROL.seen. Was noch nie oder zuletzt nicht zu sehen
; war, ändert sich deshalb sofort.
;
; Der FADE eines Controls lebt nur, solange es sich ändert. Er hält das Gewicht jedes der vier Zustände, daraus
; mischt ctl_Color die Farbe, und den Wert dazwischen. Alle einer View stehen in einer Liste und teilen sich
; einen Timer. Mit dem letzten endet auch er, gezeichnet wird dann wieder wie ohne Übergänge.

FAD_TIMER = 6
FAD_SPEED = 10                                   ; Millisekunden zwischen zwei Schritten
FAD_TIME  = 150                                  ; und so lange dauert ein Übergang
FAD_BITS  = 10
FAD_FULL  = 1 shl FAD_BITS                       ; Summe der Gewichte, zugleich ein Schritt des Werts

extrn '__imp_GetTickCount64' as GetTickCount64:qword

struct FADE
  next    dq ?                                   ; muss vorn stehen, siehe fad_Drop
  control dq ?
  begin   dq ?                                   ; Zeit, zu der er anfing
  first   dq ?                                   ; Wert am Anfang, mal FAD_FULL
  last    dq ?                                   ; am Ende
  level   dq ?                                   ; und jetzt
  from    rd 4                                   ; Gewichte der Zustände am Anfang
  now     rd 4                                   ; und jetzt
  state   dd ?                                   ; Zustand am Ende
          dd ?
ends
assert FADE.next = 0

; --- Öffentlich ---

; Schaltet weiche Übergänge ein (on <> 0) oder aus, für alle Views. Nach Init sind sie aus. Dann blenden Buttons,
; Kästchen, Schalter, Optionsfelder, Regler, ComboBoxen und Reiter ihre Farben über, Schalter und
; Fortschrittsbalken gleiten zum neuen Wert. Was die Funktionen liefern, ändert sich nicht: ControlGetValue()
; kennt den neuen Wert sofort. Hat der Benutzer Animationen in Windows abgeschaltet oder hohen Kontrast
; eingeschaltet, gibt es keine.
; Ausgabe: 1, bei Fehler 0
api AnimationEnable:l, on:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  xor    eax,eax
  cmp    [on],0
  setne  al
  cmp    eax,[fad_on]
  je     .done
  mov    [fad_on],eax
  test   eax,eax
  jnz    .done
  fastcall fad_DropAll
.done:
  mov    eax,1
.failed:
  ret
endp

; Gibt es gerade weiche Übergänge? Dafür müssen sie mit AnimationEnable eingeschaltet und in Windows erlaubt sein.
; Damit richten sich eigene Animationen des Programms danach.
; Ausgabe: 1 oder 0, bei Fehler 0
api AnimationIsActive:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  mov    eax,[fad_on]
  test   eax,eax
  jz     .failed
  fastcall fad_Allowed
.failed:
  ret
endp

; --- Beginn und Ende ---

; Erlaubt Windows Animationen? Hoher Kontrast zählt wie nein: Lesbar sind dort nur die Farben von Windows selbst,
; nichts dazwischen.
; Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func fad_Allowed
  locals
    .on dd ?
  endl
  mov    [.on],1
  invoke SystemParametersInfoW,SPI_GETCLIENTAREAANIMATION,0,addr .on,0
  mov    edx,[.on]
  match =1, GUARD
  { cmp    [fad_test],0                          ; der Test ersetzt nur die Antwort von Windows
     cmovne edx,[fad_test_on] }
  xor    eax,eax
  cmp    [thm_contrast],0
  jne    .done
  test   edx,edx
  setne  al
.done:
  ret
endp

; Ausgabe: rax = Zeit in Millisekunden, zerstört: flüchtige Register
func fad_Clock
  invoke GetTickCount64
  match =1, GUARD
  { cmp    [fad_test_clock],0
     cmovne rax,[fad_test_clock] }
  ret
endp

; Kann dieses Control Übergänge? Ausgabe: eax = CTLCLASS.caps oder 0, zerstört: rcx
func fad_Caps, control:i
  mov    rcx,[rcx+OBJECT.class]
  lea    rax,[ctl_Free]
  cmp    [rcx+WGTCLASS.free],rax                 ; nur dann ist es eine CTLCLASS
  jne    .none
  mov    eax,[rcx+CTLCLASS.caps]
  test   eax,CTL_FADE
  jnz    .done
.none:
  xor    eax,eax
.done:
  ret
endp

; win_Paint zeichnet das Control gleich: merkt sich, was zu sehen sein wird. Zerstört: flüchtige Register
func fad_Seen, control:i
  fastcall fad_Caps,rcx
  test   eax,eax
  jz     .done
  mov    rcx,[control]
  fastcall ctl_State,rcx
  mov    [rcx+CONTROL.seen_state],eax
  mov    eax,[rcx+CONTROL.value]
  mov    [rcx+CONTROL.seen_value],eax
  mov    [rcx+CONTROL.seen],1
.done:
  ret
endp

; Das Control hat sich vielleicht geändert: beginnt dann einen Übergang vom Gezeichneten zum neuen Zustand. Läuft
; schon einer, geht es von dort weiter, wo er gerade ist. Fehlt Speicher oder Timer, gibt es keinen, und der
; Fehlercode bleibt. Aufgerufen nur, wenn Übergänge eingeschaltet sind. Zerstört: flüchtige Register
func fad_Note uses rbx rsi rdi r12 r13, control:i
  locals
    .part RECT
  endl
  mov    rbx,[control]
  fastcall fad_Caps,rbx
  test   eax,eax
  jz     .done
  cmp    [rbx+CONTROL.seen],0
  je     .done
  fastcall ctl_State,rbx
  mov    esi,eax                                 ; esi = Zustand, edi = Wert
  mov    edi,[rbx+CONTROL.value]
  mov    rcx,[rbx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_GLIDE
  jnz    .compare
  mov    edi,[rbx+CONTROL.seen_value]            ; er springt
.compare:
  mov    r13,[rbx+WIDGET.view]
  cmp    [rbx+OBJECT.handle],0                   ; wird gerade freigegeben
  je     .hidden
  cmp    [r13+VIEW.window],0
  je     .hidden
  mov    eax,[rbx+WIDGET.flags]
  and    eax,WGT_VISIBLE+WGT_COVERED
  cmp    eax,WGT_VISIBLE
  jne    .hidden
  cmp    esi,[rbx+CONTROL.seen_state]
  jne    .changed
  cmp    edi,[rbx+CONTROL.seen_value]
  je     .done
.changed:
  fastcall wgt_Clip,rbx,addr .part
  test   eax,eax
  jz     .hidden
  mov    r12d,[core_error_ui]
  cmp    [rbx+CONTROL.fade],0
  jne    .begin
  fastcall fad_Allowed
  test   eax,eax
  jz     .done
  fastcall mem_Alloc,sizeof.FADE
  test   rax,rax
  jz     .failed
  mov    [rax+FADE.control],rbx
  mov    ecx,[rbx+CONTROL.seen_state]
  mov    [rax+rcx*4+FADE.now],FAD_FULL
  movsxd rcx,[rbx+CONTROL.seen_value]
  shl    rcx,FAD_BITS
  mov    [rax+FADE.level],rcx
  mov    [rbx+CONTROL.fade],rax
  mov    rcx,[r13+VIEW.fades]
  mov    [rax+FADE.next],rcx
  mov    [r13+VIEW.fades],rax
  test   rcx,rcx
  jnz    .begin
  invoke SetTimer,[r13+VIEW.window],FAD_TIMER,FAD_SPEED,0
  test   rax,rax
  jz     .drop                                   ; ohne ihn bliebe es beim alten Bild
.begin:
  fastcall fad_Clock
  mov    rcx,[rbx+CONTROL.fade]
  mov    [rcx+FADE.begin],rax
  mov    [rcx+FADE.state],esi
  mov    rax,[rcx+FADE.level]
  mov    [rcx+FADE.first],rax
  movsxd rax,edi
  shl    rax,FAD_BITS
  mov    [rcx+FADE.last],rax
  movups xmm0,dqword [rcx+FADE.now]
  movups dqword [rcx+FADE.from],xmm0
  mov    [rbx+CONTROL.seen_state],esi            ; gezeichnet wird ab jetzt der Weg dorthin
  mov    [rbx+CONTROL.seen_value],edi
  jmp    .restore
.hidden:
  mov    [rbx+CONTROL.seen],0                    ; wenn es wieder zu sehen ist, dann gleich richtig
  fastcall fad_Drop,rbx
  ret
.drop:
  fastcall fad_Drop,rbx
.failed:
.restore:
  mov    [core_error_ui],r12d
.done:
  ret
endp

; Beendet den Übergang eines Controls, falls es einen gibt. Mit dem letzten der View endet der Timer.
; Zerstört: flüchtige Register
func fad_Drop uses rbx, control:i
  mov    rdx,[rcx+CONTROL.fade]
  test   rdx,rdx
  jz     .done
  mov    [rcx+CONTROL.fade],0
  mov    rbx,[rcx+WIDGET.view]
  lea    rax,[rbx+VIEW.fades]
.search:                                         ; rax = Stelle, an der der Zeiger auf den nächsten steht
  cmp    [rax],rdx
  je     .found
  mov    rax,[rax]
  jmp    .search
.found:
  mov    rcx,[rdx+FADE.next]
  mov    [rax],rcx
  fastcall mem_Free,rdx
  cmp    [rbx+VIEW.fades],0
  jne    .done
  cmp    [rbx+VIEW.window],0
  je     .done
  invoke KillTimer,[rbx+VIEW.window],FAD_TIMER
.done:
  ret
endp

; Beendet alle Übergänge, zu sehen ist sofort ihr Ende. Zerstört: flüchtige Register
func fad_DropAll uses rbx rsi rdi
  xor    ebx,ebx
.next:
  cmp    ebx,[obj_used]
  jae    .done
  mov    eax,ebx
  shl    rax,4
  add    rax,[obj_table]
  mov    rsi,[rax+OBJSLOT.object]
  inc    ebx
  test   rsi,rsi
  jz     .next
  lea    rcx,[win_class]
  cmp    [rsi+OBJECT.class],rcx
  jne    .next
.fade:
  mov    rax,[rsi+VIEW.fades]
  test   rax,rax
  jz     .next
  mov    rdi,[rax+FADE.control]
  fastcall fad_Drop,rdi
  fastcall wgt_Invalidate,rdi
  jmp    .fade
.done:
  ret
endp

; --- Schritte ---

; Der Timer der View ist abgelaufen. Zerstört: flüchtige Register
func fad_OnTimer uses rbx rsi rdi r12, view:i
  mov    rbx,[view]
  mov    rsi,[rbx+VIEW.fades]
  test   rsi,rsi
  jnz    .clock
  invoke KillTimer,[rbx+VIEW.window],FAD_TIMER   ; diese Nachricht war schon unterwegs
  jmp    .done
.clock:
  fastcall fad_Clock
  mov    r12,rax
.next:
  mov    rdi,[rsi+FADE.next]
  mov    rbx,[rsi+FADE.control]
  fastcall fad_Step,rsi,r12
  test   eax,eax
  jnz    .draw
  fastcall fad_Drop,rbx
.draw:
  fastcall wgt_Invalidate,rbx
  mov    rsi,rdi
  test   rsi,rsi
  jnz    .next
.done:
  xor    eax,eax
  ret
endp

; Rechnet aus, wie weit ein Übergang ist: am Anfang schnell, am Ende langsam.
; Ausgabe: eax = 0, wenn er zu Ende ist, sonst 1, zerstört: flüchtige Register
func fad_Step, fade:i, clock:i
  mov    rax,rdx
  sub    rax,[rcx+FADE.begin]
  mov    edx,0
  cmovs  rax,rdx
  cmp    rax,FAD_TIME
  jae    .ended
  shl    eax,FAD_BITS
  mov    r8d,FAD_TIME
  xor    edx,edx
  div    r8d
  mov    r8d,FAD_FULL
  sub    r8d,eax
  imul   r8d,r8d
  shr    r8d,FAD_BITS                            ; r8 = was noch fehlt
  mov    r9d,[rcx+FADE.state]
  mov    r10d,FAD_FULL                           ; r10 = Gewicht des neuen Zustands: alles, was übrig bleibt
  xor    edx,edx
.weight:
  mov    eax,[rcx+rdx*4+FADE.from]
  imul   eax,r8d
  shr    eax,FAD_BITS
  cmp    edx,r9d
  je     .step
  mov    [rcx+rdx*4+FADE.now],eax
  sub    r10d,eax
.step:
  inc    edx
  cmp    edx,4
  jb     .weight
  mov    [rcx+r9*4+FADE.now],r10d
  mov    rax,[rcx+FADE.first]
  sub    rax,[rcx+FADE.last]
  imul   rax,r8
  sar    rax,FAD_BITS
  add    rax,[rcx+FADE.last]
  mov    [rcx+FADE.level],rax
  mov    eax,1
  ret
.ended:
  xor    eax,eax
  ret
endp

; --- Zeichnen ---

; Wie ctl_Color, mitten in einem Übergang: jede Farbe zählt nach dem Gewicht ihres Zustands.
; Ausgabe: eax, zerstört: rcx, rdx, r8
func fad_Color uses rbx rsi rdi r12 r13 r14, control:i, colors:i
  mov    rbx,[rcx+CONTROL.fade]
  mov    rsi,rdx
  xor    edi,edi
  mov    r12d,24
.channel:
  mov    r13d,FAD_FULL/2
  xor    r14d,r14d
.state:
  mov    ecx,r12d
  mov    eax,[rsi+r14*4]
  shr    eax,cl
  movzx  eax,al
  imul   eax,[rbx+r14*4+FADE.now]
  add    r13d,eax
  inc    r14d
  cmp    r14d,4
  jb     .state
  shr    r13d,FAD_BITS
  shl    edi,8
  or     edi,r13d
  sub    r12d,8
  jns    .channel
  mov    eax,edi
  ret
endp

; Mischt zwei Farben. Eingabe: part = Anteil der zweiten, 0 bis FAD_FULL
; Ausgabe: eax, zerstört: rcx, rdx, r8
func fad_Mix uses rbx rsi rdi r12, first:l, second:l, part:l
  mov    ebx,ecx
  mov    esi,edx
  mov    ecx,24
  xor    edi,edi
.channel:
  mov    eax,ebx
  shr    eax,cl
  movzx  eax,al
  mov    edx,FAD_FULL
  sub    edx,r8d
  imul   eax,edx
  mov    edx,esi
  shr    edx,cl
  movzx  edx,dl
  imul   edx,r8d
  lea    eax,[rax+rdx+FAD_FULL/2]
  shr    eax,FAD_BITS
  shl    edi,8
  or     edi,eax
  sub    ecx,8
  jns    .channel
  mov    eax,edi
  ret
endp

; Mischt die Farben zweier Tabellen, jede für den Zustand des Controls. Sonst wie fad_Mix
func fad_Blend uses rbx rsi, control:i, first:i, second:i, part:l
  mov    rbx,[control]
  fastcall ctl_Color,rbx,rdx
  mov    esi,eax
  fastcall ctl_Color,rbx,[second]
  mov    r9d,eax
  fastcall fad_Mix,esi,r9d,[part]
  ret
endp

; Dieselbe Farbe, aber nur zum Teil deckend. Eingabe: part = 0 bis FAD_FULL, Ausgabe: eax, zerstört: rcx, rdx
func fad_Alpha, color:l, part:l
  mov    eax,ecx
  shr    eax,24
  imul   eax,edx
  shr    eax,FAD_BITS
  shl    eax,24
  and    ecx,0FFFFFFh
  or     eax,ecx
  ret
endp

; Wie weit ist ein Control an, das nur 0 und 1 kennt? Ausgabe: eax = 0 bis FAD_FULL, zerstört: rcx
func fad_Level, control:i
  mov    eax,[rcx+CONTROL.value]
  shl    eax,FAD_BITS
  mov    rcx,[rcx+CONTROL.fade]
  test   rcx,rcx
  jz     .done
  mov    eax,dword [rcx+FADE.level]
.done:
  ret
endp

; Wie stark ist zu sehen, dass die Maus über dem Control steht? Ausgabe: eax = 0 bis FAD_FULL, zerstört: rcx
func fad_Over, control:i
  xor    eax,eax
  cmp    [rcx+CONTROL.fade],0
  je     .plain
  mov    rcx,[rcx+CONTROL.fade]
  mov    eax,[rcx+CTL_HOVER*4+FADE.now]
  add    eax,[rcx+CTL_PRESSED*4+FADE.now]
  ret
.plain:
  mov    ecx,[rcx+WIDGET.flags]
  and    ecx,WGT_HOVER+WGT_ENABLED
  cmp    ecx,WGT_HOVER+WGT_ENABLED
  jne    .done
  mov    eax,FAD_FULL
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

fad_on dd 0                                      ; 1 = mit AnimationEnable eingeschaltet
match =1, GUARD
\{ fad_test_clock dq 0
fad_test    dd 0
fad_test_on dd 0 \}
}
