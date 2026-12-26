; widget/knob.inc - Drehregler
;
; Die Skala ist ein Bogen von 270 Grad, unten bleibt eine Lücke. Winkel zählen in Grad ab oben, im
; Uhrzeigersinn positiv: links unten -135, rechts unten 135. Beim Ziehen zählt nur, wie weit sich die
; Maus um die Mitte bewegt hat. So springt der Wert nicht vom größten auf den kleinsten, wenn sie durch
; die Lücke wandert.

KNB_LINE  = 4                                    ; Dicke des Bogens
KNB_GAP   = 5                                    ; Abstand zwischen Bogen und Knopf
KNB_DEAD  = 4                                    ; so nah an der Mitte hat die Maus keine Richtung
KNB_PARTS = 60                                   ; Strecken, aus denen ein ganzer Bogen besteht

struct KNOB
  control CONTROL
  turn    dd ?                                   ; FLOAT: Winkel beim Ziehen, auch jenseits der Skala
  angle   dd ?                                   ; FLOAT: letzter Winkel der Maus
ends

; Drehregler, meldet AUI::#Event_Change. Der Wert beginnt bei minimum. Er ist so groß, wie er rund in die
; Fläche passt. Bedient wird er mit der Maus im Kreis, mit dem Mausrad und mit denselben Tasten wie der Slider.
; Ausgabe: Handle, bei Fehler 0
api KnobCreate:i, view:i, x:l, y:l, width:l, height:l, minimum:l, maximum:l
  fastcall ctl_CreateRange,addr knb_class,[view],[x],[y],[width],[height],[minimum],[maximum]
  ret
endp

; --- Eingaben ---

; Winkel der Maus um die Mitte.
; Eingabe: x, y in Pixeln der View, Ausgabe: eax = 1, xmm0 = Winkel von -180 bis 180, eax = 0 zu nah an der
; Mitte, zerstört: flüchtige Register
func knb_Angle uses rbx rsi rdi, knob:i, x:l, y:l
  locals
    .dx    dd ?
    .dy    dd ?
    .angle dd ?
  endl
  mov    rbx,[knob]
  fastcall ctl_Px,rbx,2*KNB_DEAD
  mov    esi,[x]                                 ; alles doppelt, die Mitte kann zwischen zwei Pixeln liegen
  add    esi,esi
  sub    esi,[rbx+WIDGET.rect.left]
  sub    esi,[rbx+WIDGET.rect.right]
  inc    esi
  mov    edi,[y]
  add    edi,edi
  sub    edi,[rbx+WIDGET.rect.top]
  sub    edi,[rbx+WIDGET.rect.bottom]
  inc    edi
  neg    edi
  mov    [.dx],esi
  mov    [.dy],edi
  movsxd rcx,esi
  imul   rcx,rcx
  movsxd rdx,edi
  imul   rdx,rdx
  add    rcx,rdx
  mul    rax
  cmp    rcx,rax
  jb     .none
  fild   [.dx]
  fild   [.dy]
  fpatan                                         ; Arkustangens von dx/dy im richtigen Viertel
  fmul   [knb_degrees]
  fstp   [.angle]
  movss  xmm0,[.angle]
  mov    eax,1
  ret
.none:
  xor    eax,eax
  ret
endp

; Setzt den Wert, der zu einem Winkel gehört. Eingabe: turn = FLOAT, zerstört: flüchtige Register
func knb_Turn, knob:i, turn:l
  mov    rcx,[knob]
  movss  xmm0,[turn]
  minss  xmm0,[knb_end]
  maxss  xmm0,[knb_start]
  subss  xmm0,[knb_start]
  cvtss2sd xmm0,xmm0
  divsd  xmm0,[knb_range]                        ; 0 bis 1
  movsxd rax,[rcx+CONTROL.maximum]
  movsxd rdx,[rcx+CONTROL.minimum]
  sub    rax,rdx
  cvtsi2sd xmm1,rax
  mulsd  xmm0,xmm1
  cvtsd2si rax,xmm0
  add    rdx,rax
  fastcall ctl_Change,rcx,rdx
  ret
endp

; WGTCLASS.event. Tasten, Mausrad und alles Übrige sind wie beim Slider
func knb_Event uses rbx rsi, knob:i, event:l, a:i, b:i
  mov    rbx,[knob]
  mov    eax,[event]
  cmp    eax,WGT_ON_DOWN
  je     .down
  cmp    eax,WGT_ON_MOVE
  je     .move
  fastcall ctl_SliderEvent,rbx,eax,[a],[b]
  ret

.down:                                           ; der Zeiger springt zur Maus
  mov    [rbx+CONTROL.grab],0                    ; 1, sobald die Maus eine Richtung hat
  jmp    .drag
.move:
  mov    eax,dword [a]
  mov    ecx,dword [b]
  cmp    eax,[rbx+CONTROL.mouse]                 ; Windows meldet Bewegungen auch ohne Bewegung
  jne    .drag
  cmp    ecx,[rbx+CONTROL.key+4]
  je     .used
.drag:
  mov    eax,dword [a]
  mov    [rbx+CONTROL.mouse],eax
  mov    eax,dword [b]
  mov    [rbx+CONTROL.key+4],eax                 ; der freie Platz dahinter
  fastcall knb_Angle,rbx,dword [a],dword [b]
  test   eax,eax
  jz     .used
  movss  xmm1,xmm0
  subss  xmm1,[rbx+KNOB.angle]
  movss  [rbx+KNOB.angle],xmm0
  cmp    [rbx+CONTROL.grab],0
  mov    [rbx+CONTROL.grab],1
  je     .turned                                 ; zum ersten Mal: der Winkel selbst gilt
  comiss xmm1,[knb_half]                         ; auf dem kürzeren Weg
  jbe    .no_less
  subss  xmm1,[knb_whole]
.no_less:
  comiss xmm1,[knb_minus_half]
  jae    .no_more
  addss  xmm1,[knb_whole]
.no_more:
  movss  xmm0,[rbx+KNOB.turn]
  addss  xmm0,xmm1
  minss  xmm0,[knb_most]                         ; wer zu weit dreht, soll nicht ebenso weit zurückmüssen
  maxss  xmm0,[knb_least]
.turned:
  movss  [rbx+KNOB.turn],xmm0
  movd   edx,xmm0
  fastcall knb_Turn,rbx,edx
.used:
  mov    eax,1
  ret
endp

; --- Zeichnen ---

func knb_Draw uses rbx rsi rdi r12 r13, knob:i, canvas:i
  locals
    .angle dd ?
    .line  dd ?
  endl
  mov    rbx,[knob]
  mov    esi,[rbx+WIDGET.rect.right]             ; esi = Durchmesser
  sub    esi,[rbx+WIDGET.rect.left]
  mov    eax,[rbx+WIDGET.rect.bottom]
  sub    eax,[rbx+WIDGET.rect.top]
  cmp    esi,eax
  cmovg  esi,eax
  fastcall ctl_Px,rbx,KNB_LINE
  mov    [.line],eax
  mov    edi,eax                                 ; edi = Rand bis zum Knopf
  fastcall ctl_Px,rbx,KNB_GAP
  add    edi,eax

  movsxd rax,[rbx+CONTROL.value]                 ; Winkel des Zeigers
  movsxd rcx,[rbx+CONTROL.minimum]
  movsxd rdx,[rbx+CONTROL.maximum]
  sub    rax,rcx
  sub    rdx,rcx
  xorps  xmm0,xmm0
  jz     .empty                                  ; leerer Bereich
  cvtsi2sd xmm0,rax
  cvtsi2sd xmm1,rdx
  divsd  xmm0,xmm1
  mulsd  xmm0,[knb_range]
  cvtsd2ss xmm0,xmm0
.empty:
  addss  xmm0,[knb_start]
  movss  [.angle],xmm0

  mov    r12d,esi                                ; r12d = Durchmesser in der Mitte des Bogens
  sub    r12d,[.line]
  jle    .done
  fastcall ctl_Color,rbx,addr ctl_colors_rail
  cmp    [thm_contrast],0
  je     .rail
  fastcall ctl_TextColor,rbx
.rail:
  mov    r10d,eax
  fastcall knb_Arc,rbx,[canvas],r12d,dword [knb_start],dword [knb_end],[.line],r10d
  mov    eax,[.angle]
  cmp    eax,dword [knb_start]
  je     .cap
  fastcall ctl_Color,rbx,addr ctl_colors_accent
  mov    r10d,eax
  fastcall knb_Arc,rbx,[canvas],r12d,dword [knb_start],[.angle],[.line],r10d
.cap:
  mov    r13d,esi                                ; r13d = Durchmesser des Knopfs
  sub    r13d,edi
  sub    r13d,edi
  jle    .done
  fastcall ctl_Middle,rbx,r13d
  mov    edi,eax
  mov    esi,[rbx+WIDGET.rect.right]
  sub    esi,[rbx+WIDGET.rect.left]
  sub    esi,r13d
  sar    esi,1
  add    esi,[rbx+WIDGET.rect.left]
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r13d,r13d,CTL_ROUND,0,addr ctl_colors_fill
  fastcall ctl_ShowFocus,rbx
  lea    r10,[ctl_colors_line]
  lea    r11,[ctl_colors_text]
  mov    ecx,1
  test   eax,eax
  mov    eax,2
  cmovz  eax,ecx
  cmovz  r11,r10
  mov    [.line],eax
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r13d,r13d,CTL_ROUND,[.line],r11
  fastcall ctl_Color,rbx,addr ctl_colors_text
  fastcall knb_Pointer,rbx,[canvas],r13d,[.angle],eax
.done:
  ret
endp

; Zeichnet einen Teil des Bogens.
; Eingabe: diameter und line in Pixeln, start und stop = FLOAT in Grad, zerstört: flüchtige Register
func knb_Arc uses rbx rsi, knob:i, canvas:i, diameter:l, start:l, stop:l, line:l, color:l
  locals
    .points   rq KNB_PARTS+1
    .commands rb KNB_PARTS+1
    .radius   dd ?
  endl
  mov    eax,[diameter]
  cvtsi2ss xmm0,eax
  mulss  xmm0,[knb_point_five]
  movss  [.radius],xmm0
  xor    ebx,ebx
.point:
  cvtsi2ss xmm0,ebx
  divss  xmm0,[knb_parts]
  movss  xmm1,[stop]
  subss  xmm1,[start]
  mulss  xmm0,xmm1
  addss  xmm0,[start]
  movd   ecx,xmm0
  lea    r8,[.points]
  lea    r8,[r8+rbx*8]
  fastcall knb_Place,ecx,[.radius],r8
  mov    [.commands+rbx],PTH_LINE
  inc    ebx
  cmp    ebx,KNB_PARTS
  jbe    .point
  mov    [.commands],PTH_MOVE
  fastcall knb_Stroke,[knob],[canvas],addr .commands,addr .points,KNB_PARTS+1,[line],[color]
  ret
endp

; Zeichnet den Zeiger auf dem Knopf. Eingabe: diameter = Knopf in Pixeln, angle = FLOAT, sonst wie knb_Arc
func knb_Pointer uses rbx, knob:i, canvas:i, diameter:l, angle:l, color:l
  locals
    .points   rq 2
    .commands db ?,?
    .radius   dd ?
  endl
  cvtsi2ss xmm0,[diameter]
  mulss  xmm0,[knb_outer]
  movss  [.radius],xmm0
  fastcall knb_Place,qword [angle],[.radius],addr .points
  movss  xmm0,[.radius]
  mulss  xmm0,[knb_point_five]
  movss  [.radius],xmm0
  fastcall knb_Place,qword [angle],[.radius],addr .points+8
  mov    [.commands],PTH_MOVE
  mov    [.commands+1],PTH_LINE
  fastcall ctl_Px,[knob],KNB_LINE-1
  mov    r10d,eax
  fastcall knb_Stroke,[knob],[canvas],addr .commands,addr .points,2,r10d,[color]
  ret
endp

; Punkt auf einem Kreis um den Nullpunkt.
; Eingabe: angle und radius = FLOAT, point = zwei FLOAT, zerstört: flüchtige Register
func knb_Place, angle:l, radius:l, point:i
  mov    rax,[point]
  fld    [angle]
  fdiv   [knb_degrees]
  fsincos                                        ; erst der Kosinus oben, dann der Sinus
  fmul   [radius]
  fchs
  fstp   dword [rax+4]
  fmul   [radius]
  fstp   dword [rax]
  ret
endp

; Zieht eine Linie mit runden Enden. Die Punkte zählen in Pixeln ab der Mitte des Controls.
; Zerstört: flüchtige Register
func knb_Stroke uses rbx, knob:i, canvas:i, commands:i, points:i, count:l, line:l, color:l
  locals
    .pth    PTH
    .stroke PTHSTROKE
    .paint  PTHPAINT
  endl
  mov    rbx,[knob]
  fastcall pth_Begin,addr .pth,[canvas]
  mov    eax,256.0
  mov    [.pth.matrix],eax
  mov    [.pth.matrix+12],eax
  mov    eax,[rbx+WIDGET.rect.left]
  add    eax,[rbx+WIDGET.rect.right]
  shl    eax,7                                   ; die Hälfte in 1/256 Pixel
  cvtsi2ss xmm0,eax
  movss  [.pth.matrix+16],xmm0
  mov    eax,[rbx+WIDGET.rect.top]
  add    eax,[rbx+WIDGET.rect.bottom]
  shl    eax,7
  cvtsi2ss xmm0,eax
  movss  [.pth.matrix+20],xmm0
  fastcall pth_Flatten,addr .pth,[commands],[count],[points]
  cvtsi2ss xmm0,[line]
  mulss  xmm0,[knb_point_five]
  movss  [.stroke.half],xmm0
  mov    [.stroke.miter],1.0
  mov    [.stroke.cap],PTH_ROUND
  mov    [.stroke.join],PTH_ROUND
  fastcall pth_StrokeEdges,addr .pth,addr .stroke
  mov    [.paint.type],PTH_SOLID
  mov    eax,[color]
  mov    [.paint.color],eax
  fastcall pth_Render,addr .pth,PTH_NONZERO,addr .paint
  fastcall pth_End,addr .pth
  ret
endp

postpone
{
section '.data' data readable writeable align 16

knb_class CTLCLASS <<wgt_Destroy>,knb_Draw,knb_Event,ctl_Free,0>,CTL_STATE+CTL_VALUE+CTL_RANGE+CTL_FADE,\
                   WGT_FOCUSABLE,0,0,sizeof.KNOB,UIA_SliderControlTypeId,ACC_RANGE
knb_range      dq 270.0
knb_start      dd -135.0
knb_end        dd 135.0
knb_half       dd 180.0
knb_minus_half dd -180.0
knb_whole      dd 360.0
knb_most       dd 315.0
knb_least      dd -315.0
knb_degrees    dd 57.29577951
knb_point_five dd 0.5
knb_outer      dd 0.38                           ; Zeiger bis hier, im Verhältnis zum Durchmesser
knb_parts      dd 60.0
}
