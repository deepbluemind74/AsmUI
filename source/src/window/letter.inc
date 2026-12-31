; window/letter.inc - Alt+Buchstabe für Controls
;
; Schaltet das Programm es für eine View ein, unterstreicht ein & in der Beschriftung von Button, Checkbox,
; Optionsfeld, Schalter und Label das Zeichen dahinter, wie in Menüs. Die Klassen dafür haben CTL_LETTER; ihre
; Texte stehen immer mit und ohne & da, siehe ctl_SetText und ctl_Shown.
;
; Alt drückt der Benutzer, während irgendein Control oder Gadget im selben Fenster den Fokus hat. Deshalb kommen
; die Tasten von demselben Hook wie bei der Menüleiste, sie hat Vorrang. Die Arbeit macht erst eine Nachricht an die
; View: Im Hook soll kein fremder Code laufen.

; Schaltet Alt+Buchstabe für eine View ein (on <> 0) oder aus. Danach unterstreicht ein & in der Beschriftung von
; Buttons, Checkboxen, Optionsfeldern, Schaltern und Labels den Buchstaben oder die Ziffer dahinter, "&Speichern"
; reagiert zum Beispiel auf Alt+S. Bei einem Label bekommt das Control danach den Fokus. && steht für ein &. Haben
; mehrere denselben Buchstaben, geht der Fokus reihum und nichts wird ausgelöst. Eine Menüleiste hat Vorrang. Am
; Anfang ist es aus, dann ist & ein gewöhnliches Zeichen.
; Ausgabe: 1, bei Fehler 0
api ViewSetAccessKeys:l uses rbx rsi, view:i, on:l
  fastcall win_Get,[view]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  xor    eax,eax
  cmp    [on],eax
  setne  al
  cmp    [rbx+VIEW.letters],eax
  je     .done
  test   eax,eax
  jz     .off
  fastcall mbr_Hook
  test   rax,rax
  jz     .no_hook
  lea    rdx,[ltr_first]                         ; hinten anhängen: Bei Gleichstand gilt die älteste zuerst
.last:
  mov    rax,[rdx]
  test   rax,rax
  jz     .link
  lea    rdx,[rax+VIEW.letter_next]
  jmp    .last
.link:
  mov    [rdx],rbx
  mov    [rbx+VIEW.letters],1
  jmp    .update
.off:
  fastcall ltr_Leave,rbx
.update:
  mov    rsi,[rbx+VIEW.first]
.next:
  test   rsi,rsi
  jz     .done
  fastcall ltr_HasMark,rsi
  test   eax,eax
  jz     .step
  fastcall txt_LayoutFree,[rsi+CONTROL.layout]   ; ctl_Layout setzt den Text beim Zeichnen neu
  mov    [rsi+CONTROL.layout],0
  fastcall wgt_Invalidate,rsi
  fastcall acc_Note,rsi,ACC_NEW_NAME
.step:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .next
.done:
  mov    eax,1
  ret
.no_hook:
  fastcall core_Fail,AUI_ERROR_SYSTEM
.failed:
  ret
endp

; Die View hat kein Alt+Buchstabe mehr. Zerstört: flüchtige Register
func ltr_Leave, view:i
  cmp    [rcx+VIEW.letters],0
  je     .done
  mov    [rcx+VIEW.letters],0
  lea    rdx,[ltr_first]                         ; rdx = Adresse des Zeigers auf die nächste
.search:
  mov    rax,[rdx]
  test   rax,rax
  jz     .unlinked
  cmp    rax,rcx
  je     .found
  lea    rdx,[rax+VIEW.letter_next]
  jmp    .search
.found:
  mov    rax,[rcx+VIEW.letter_next]
  mov    [rdx],rax
  mov    [rcx+VIEW.letter_next],0
.unlinked:
  fastcall mbr_Unhook
.done:
  ret
endp

; Enthält die Beschriftung ein &, das bei eingeschaltetem Alt+Buchstabe nicht zu sehen ist?
; Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func ltr_HasMark uses rbx rsi, control:i
  mov    rbx,[control]
  mov    rax,[rbx+OBJECT.class]
  lea    rcx,[ctl_Free]
  cmp    [rax+WGTCLASS.free],rcx                 ; nur dann ist es eine CTLCLASS
  jne    .no
  test   [rax+CTLCLASS.caps],CTL_LETTER
  jz     .no
  invoke lstrlenW,[rbx+CONTROL.text]
  mov    esi,eax
  fastcall mnu_Label,rbx
  invoke lstrlenW,rax
  cmp    eax,esi
  setne  al
  movzx  eax,al
  ret
.no:
  xor    eax,eax
  ret
endp

; Der unterstrichene Buchstabe eines Controls, wenn er etwas bewirkt.
; Ausgabe: eax = Stelle in der Beschriftung oder -1, edx = das Zeichen, zerstört: flüchtige Register
func ltr_Of, control:i
  mov    rax,[rcx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LETTER
  jz     .none
  mov    rax,[rcx+WIDGET.view]
  cmp    [rax+VIEW.letters],0
  je     .none
  fastcall mnu_Parse,[rcx+CONTROL.text],0,0
  ret
.none:
  mov    eax,-1
  ret
endp

; Was ein Buchstabe an diesem Control bedient: es selbst, bei einem Label das Control danach. Ist dieses versteckt
; oder gesperrt, gibt es nichts, der Fokus soll nicht irgendwohin springen.
; Ausgabe: rax = CONTROL oder 0, zerstört: flüchtige Register
func ltr_Target, control:i
  mov    eax,[rcx+WIDGET.flags]
  and    eax,WGT_VISIBLE+WGT_ENABLED+WGT_COVERED
  cmp    eax,WGT_VISIBLE+WGT_ENABLED
  jne    .none
  mov    rax,rcx
  lea    rdx,[ctl_label]
  cmp    [rcx+OBJECT.class],rdx
  jne    .done
  fastcall brd_SkipText,[rcx+WIDGET.next],WIDGET.next
  mov    rcx,[control]
  test   rax,rax
  jz     .done
  mov    eax,[rax+WIDGET.flags]
  and    eax,WGT_VISIBLE+WGT_ENABLED+WGT_COVERED
  cmp    eax,WGT_VISIBLE+WGT_ENABLED
  jne    .none
  mov    r10,rcx
  fastcall win_NextFocus,[rcx+WIDGET.view],r10,0 ; in einer Gruppe das gewählte Optionsfeld
.done:
  ret
.none:
  xor    eax,eax
  ret
endp

; Gehört eine View zu einem Fenster, und ist sie zu sehen?
; Eingabe: root = HWND aus GetAncestor, Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func ltr_IsIn, view:i, root:i
  cmp    [rcx+VIEW.window],0
  je     .no
  invoke GetAncestor,[rcx+VIEW.window],GA_ROOT
  cmp    rax,[root]
  jne    .no
  mov    rcx,[view]
  invoke IsWindowVisible,[rcx+VIEW.window]
  test   eax,eax
  jz     .no
  mov    eax,1
  ret
.no:
  xor    eax,eax
  ret
endp

; Sucht, was ein Buchstabe in einem Fenster bedient. Passen mehrere, ist es das nächste hinter dem Fokus.
; Eingabe: window = HWND irgendwo im selben Fenster
; Ausgabe: rax = CONTROL oder 0, edx = 1, wenn es auch auszulösen ist, zerstört: flüchtige Register
func ltr_Find uses rbx rsi rdi r12 r13 r14 r15, window:i, char:i
  locals
    .press dd ?                                  ; der erste Treffer ist nicht nur ein Label davor
  endl
  invoke GetAncestor,[window],GA_ROOT
  mov    r12,rax
  xor    edi,edi                                 ; rdi = erster Treffer, r13 = erster hinter dem Fokus
  xor    r13d,r13d
  xor    r14d,r14d                               ; r14d = Treffer, r15d = 1: am Fokus vorbei
  xor    r15d,r15d
  mov    rbx,[ltr_first]
.view:
  test   rbx,rbx
  jz     .end
  fastcall ltr_IsIn,rbx,r12
  test   eax,eax
  jz     .next_view
  fastcall scr_Settle,rbx
  mov    rsi,[rbx+VIEW.first]
.control:
  test   rsi,rsi
  jz     .next_view
  fastcall ltr_HasMark,rsi
  test   eax,eax
  jz     .next
  fastcall ltr_Of,rsi
  test   eax,eax
  js     .next
  fastcall mnu_Same,rdx,[char]
  test   eax,eax
  jz     .next
  fastcall ltr_Target,rsi
  test   rax,rax
  jz     .next
  inc    r14d
  test   rdi,rdi
  jnz    .not_first
  mov    rdi,rax
  xor    ecx,ecx
  cmp    rax,rsi
  sete   cl
  mov    [.press],ecx
.not_first:
  test   r15d,r15d
  jz     .before
  test   r13,r13
  cmovz  r13,rax
.before:
  cmp    [rbx+VIEW.active],0
  je     .next
  cmp    rax,[rbx+VIEW.focus]
  jne    .next
  mov    r15d,1
.next:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .control
.next_view:
  mov    rbx,[rbx+VIEW.letter_next]
  jmp    .view
.end:
  mov    rax,rdi
  mov    edx,[.press]
  cmp    r14d,1
  jbe    .done
  xor    edx,edx
  test   r13,r13
  cmovnz rax,r13
.done:
  ret
endp

; Alt+Buchstabe, vom Hook aufgerufen.
; Ausgabe: eax = 1, wenn ihn ein Control bekommt, zerstört: flüchtige Register
func ltr_Take, window:i, char:i, flags:l
  fastcall ltr_Find,[window],[char]
  test   rax,rax
  jz     .done
  bt     [flags],30                              ; Wiederholung einer gehaltenen Taste: löst nicht noch einmal aus
  jc     .taken
  mov    r10,[rax+WIDGET.view]
  mov    r11d,edx
  invoke PostMessageW,[r10+VIEW.window],WIN_MSG_LETTER,[rax+OBJECT.handle],r11
.taken:
  mov    eax,1
.done:
  ret
endp

; Die Nachricht dazu: wparam = Handle, lparam = 1, wenn das Control auch auszulösen ist
func win_OnLetter uses rbx, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  fastcall wgt_Get,[wparam]
  test   rax,rax
  jz     .done
  fastcall tip_Dismiss,rbx
  fastcall win_ShowCues,rbx,1
  fastcall ltr_Usable,[wparam]
  test   rax,rax
  jz     .done
  fastcall win_FocusWidget,rax                   ; dabei kann fremder Code laufen
  fastcall ltr_Usable,[wparam]
  test   rax,rax
  jz     .done
  mov    rcx,[rax+WIDGET.view]
  cmp    [rcx+VIEW.active],0                     ; das Fenster nimmt den Fokus gerade nicht an
  je     .done
  fastcall win_NoteFocus,rcx,1
  fastcall wgt_Get,[wparam]
  fastcall scr_Reveal,rax
  cmp    [lparam],0
  je     .done
  fastcall ltr_Usable,[wparam]
  test   rax,rax
  jz     .done
  fastcall ctl_Press,rax
.done:
  xor    eax,eax
  ret
endp

; Ausgabe: rax = CONTROL, 0 = freigegeben oder gerade nicht zu bedienen, zerstört: flüchtige Register
func ltr_Usable, control:i
  fastcall wgt_Get,[control]
  test   rax,rax
  jz     .done
  mov    ecx,[rax+WIDGET.flags]
  and    ecx,WGT_TABMASK
  cmp    ecx,WGT_TABSTOP
  je     .done
  xor    eax,eax
.done:
  ret
endp

; --- Unterstriche ---

; Zeigt oder versteckt die Unterstriche einer View. Wie in Windows sind sie erst zu sehen, wenn der Benutzer Alt
; drückt; hier nach dem nächsten Mausklick wieder nicht mehr. Zerstört: flüchtige Register
func ltr_Show uses rbx, view:i, on:l
  cmp    [rcx+VIEW.letters],0
  je     .done
  cmp    [rcx+VIEW.underline],edx
  je     .done
  mov    [rcx+VIEW.underline],edx
  mov    rbx,[rcx+VIEW.first]
.next:
  test   rbx,rbx
  jz     .done
  fastcall ltr_HasMark,rbx
  test   eax,eax
  jz     .step
  fastcall wgt_Invalidate,rbx
.step:
  mov    rbx,[rbx+WIDGET.next]
  jmp    .next
.done:
  ret
endp

; Der Benutzer hat Alt gedrückt: zeigt sie in allen Views des Fensters.
; Eingabe: window = HWND irgendwo darin, zerstört: flüchtige Register
func ltr_Reveal uses rbx rsi, window:i
  mov    rbx,[ltr_first]
  test   rbx,rbx
  jz     .done
  invoke GetAncestor,[window],GA_ROOT
  mov    rsi,rax
.next:
  fastcall ltr_IsIn,rbx,rsi
  test   eax,eax
  jz     .step
  fastcall ltr_Show,rbx,1
.step:
  mov    rbx,[rbx+VIEW.letter_next]
  test   rbx,rbx
  jnz    .next
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

ltr_first dq 0                                   ; VIEW, die Alt+Buchstabe als erste eingeschaltet hat
}
