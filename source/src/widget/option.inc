; widget/option.inc - das Optionsfeld: aus einer Gruppe ist höchstens eines gewählt
;
; Ein Optionsfeld ist ein CONTROL. Die Gruppe steht in WIDGET.group, ihre Nummer ist das Handle des
; ersten Mitglieds. Handles werden nie neu vergeben, die Nummer bleibt also auch dann eindeutig, wenn es
; dieses Mitglied nicht mehr gibt. Die Mitglieder findet man in der Liste der View.

OPT_DOT = 5                                      ; Abstand des Punkts zum Rand des Kreises

; Optionsfeld, Wert 0 oder 1. Wählt der Benutzer eines, gehen die anderen seiner Gruppe aus; nur das
; gewählte meldet AUI::#Event_Change. Am Anfang ist keines gewählt, das macht ControlSetValue.
; Eingabe: group = 0 beginnt eine neue Gruppe, sonst Handle eines Optionsfelds, zu dem es gehört
; Ausgabe: Handle, bei Fehler 0. AUI::#ErrorCode_WrongView heißt: Die Gruppe liegt in einer anderen View.
api OptionCreate:i uses rbx rsi, view:i, x:l, y:l, width:l, height:l, text:s, group:i
  xor    esi,esi
  cmp    [group],0
  je     .create
  fastcall wgt_Host,[view]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall ctl_Get,[group],0
  test   rax,rax
  jz     .failed
  mov    rsi,[rax+WIDGET.group]
  test   rsi,rsi
  jz     .wrong_type
  cmp    [rax+WIDGET.view],rbx
  jne    .wrong_view
.create:
  fastcall ctl_Create,addr opt_class,[view],[x],[y],[width],[height],[text],\
           TXT_LEFT+TXT_MIDDLE+TXT_ELLIPSIS
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall wgt_Get,rbx
  test   rsi,rsi
  cmovz  rsi,rbx
  mov    [rax+WIDGET.group],rsi
  mov    rax,rbx
  ret
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
  ret
.wrong_view:
  fastcall core_Fail,AUI_ERROR_WRONG_VIEW
.failed:
  ret
endp

; --- Gruppe ---

; Hält Tab bei diesem Control? In einer Gruppe nur beim gewählten Optionsfeld. Ist keines gewählt oder
; das gewählte nicht bedienbar, kommt jedes in Frage. Von einem Mitglied aus geht es immer aus der
; Gruppe hinaus, außer es ist selbst gerade verschwunden: Dann soll ein anderes den Fokus bekommen.
; Eingabe: widget = beliebiges bedienbares Control, from = Ausgangspunkt der Suche oder 0
; Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func opt_IsStop, widget:i, from:i
  mov    r8,[rcx+WIDGET.group]
  test   r8,r8
  jz     .yes
  test   rdx,rdx
  jz     .search
  cmp    [rdx+WIDGET.group],r8
  jne    .search
  mov    eax,[rdx+WIDGET.flags]
  and    eax,WGT_TABMASK
  cmp    eax,WGT_TABSTOP
  je     .no
.search:
  cmp    [rcx+CONTROL.value],0
  jne    .yes
  mov    rax,[rcx+WIDGET.view]
  mov    rax,[rax+VIEW.first]
.next:                                           ; ist ein anderes gewählt?
  test   rax,rax
  jz     .yes
  cmp    [rax+WIDGET.group],r8
  jne    .step
  cmp    [rax+CONTROL.value],0
  je     .step
  mov    edx,[rax+WIDGET.flags]
  and    edx,WGT_TABMASK
  cmp    edx,WGT_TABSTOP
  je     .no
.step:
  mov    rax,[rax+WIDGET.next]
  jmp    .next
.yes:
  mov    eax,1
  ret
.no:
  xor    eax,eax
  ret
endp

; Schaltet die übrigen Mitglieder der Gruppe aus, wenn dieses Control ein gewähltes Optionsfeld ist.
; Zerstört: flüchtige Register
func opt_ClearOthers uses rbx rsi, control:i
  mov    rsi,[control]
  cmp    [rsi+WIDGET.group],0
  je     .done
  cmp    [rsi+CONTROL.value],0
  je     .done
  mov    rax,[rsi+WIDGET.view]
  mov    rbx,[rax+VIEW.first]
.next:
  test   rbx,rbx
  jz     .done
  mov    rax,[rbx+WIDGET.group]
  cmp    rax,[rsi+WIDGET.group]
  jne    .step
  cmp    rbx,rsi
  je     .step
  cmp    [rbx+CONTROL.value],0
  je     .step
  mov    [rbx+CONTROL.value],0
  fastcall wgt_Invalidate,rbx
.step:
  mov    rbx,[rbx+WIDGET.next]
  jmp    .next
.done:
  ret
endp

; Sucht das nächste bedienbare Mitglied der Gruppe, hinter dem letzten geht es vorn weiter.
; Ausgabe: rax = Control, das eigene, wenn es kein anderes gibt, zerstört: flüchtige Register
func opt_Neighbour, control:i, backwards:l
  mov    r9,[rcx+WIDGET.view]
  mov    rax,rcx
.next:
  mov    r8,[rax+WIDGET.next]
  test   edx,edx
  cmovnz r8,[rax+WIDGET.prev]
  test   r8,r8
  jnz    .check
  mov    r8,[r9+VIEW.first]
  test   edx,edx
  cmovnz r8,[r9+VIEW.last]
.check:
  mov    rax,r8
  cmp    rax,rcx
  je     .done
  mov    r8,[rax+WIDGET.group]
  cmp    r8,[rcx+WIDGET.group]
  jne    .next
  mov    r8d,[rax+WIDGET.flags]
  and    r8d,WGT_TABMASK
  cmp    r8d,WGT_TABSTOP
  jne    .next
.done:
  ret
endp

; --- Eingaben und Zeichnen ---

; Die Pfeiltasten wählen das nächste oder vorige, alles andere ist wie bei der Checkbox.
func opt_Event uses rbx rsi, control:i, event:l, a:i, b:i
  mov    rbx,[control]
  cmp    [event],WGT_ON_KEYDOWN
  jne    .press
  mov    rax,[a]
  xor    edx,edx
  cmp    rax,VK_RIGHT
  je     .move
  cmp    rax,VK_DOWN
  je     .move
  inc    edx
  cmp    rax,VK_LEFT
  je     .move
  cmp    rax,VK_UP
  je     .move
.press:
  fastcall ctl_PressEvent,rbx,[event],[a],[b]
  ret
.move:
  fastcall opt_Neighbour,rbx,edx
  mov    rsi,rax
  cmp    rax,rbx
  je     .used
  fastcall win_SetFocus,[rbx+WIDGET.view],rsi
  fastcall win_NoteFocus,[rbx+WIDGET.view],1
  fastcall scr_Reveal,rsi
  fastcall ctl_Change,rsi,1
.used:
  mov    eax,1
  ret
endp

func opt_Draw uses rbx rsi rdi r12 r13, control:i, canvas:i
  mov    rbx,[control]
  fastcall ctl_Px,rbx,CTL_BOX
  mov    r12d,eax
  fastcall ctl_Px,rbx,OPT_DOT
  mov    r13d,eax
  fastcall ctl_Px,rbx,CTL_INSET
  mov    esi,eax
  add    esi,[rbx+WIDGET.rect.left]              ; esi, edi = linke obere Ecke des Kreises
  fastcall ctl_Middle,rbx,r12d
  mov    edi,eax
  cmp    [rbx+CONTROL.fade],0
  jne    .fading
  cmp    [rbx+CONTROL.value],0
  je     .empty
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r12d,CTL_BOX,0,addr ctl_colors_accent
  add    esi,r13d                                ; vom Rand aus gerechnet liegt der Punkt immer mittig
  add    edi,r13d
  sub    r12d,r13d
  sub    r12d,r13d
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r12d,CTL_BOX,0,addr ctl_colors_knob
  jmp    .text
.fading:                                         ; der Punkt wächst aus der Mitte
  fastcall ctl_ShapeFade,rbx,[canvas],esi,edi,r12d,r12d,CTL_BOX
  fastcall fad_Level,rbx
  mov    ecx,FAD_FULL
  sub    ecx,eax
  mov    edx,r12d
  shr    edx,1
  sub    edx,r13d
  imul   edx,ecx
  shr    edx,FAD_BITS
  add    r13d,edx
  mov    edx,r13d
  add    edx,r13d
  sub    r12d,edx
  jle    .text
  add    esi,r13d
  add    edi,r13d
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r12d,CTL_BOX,0,addr ctl_colors_knob
  jmp    .text
.empty:
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r12d,CTL_BOX,0,addr ctl_colors_fill
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r12d,CTL_BOX,1,addr ctl_colors_mark
.text:
  fastcall ctl_DrawText,rbx,[canvas]
  fastcall ctl_DrawFocus,rbx,[canvas]
  ret
endp

postpone
{
section '.data' data readable writeable align 16

opt_class CTLCLASS <<wgt_Destroy>,opt_Draw,opt_Event,ctl_Free,0>,CTL_FONT+CTL_STATE+CTL_TEXT+CTL_VALUE+CTL_LETTER+\
                   CTL_FADE+CTL_GLIDE,WGT_FOCUSABLE,CTL_INSET+CTL_BOX+8,CTL_INSET,sizeof.CONTROL,UIA_RadioButtonControlTypeId,ACC_SELECTITEM
}
