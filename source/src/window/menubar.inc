; window/menubar.inc - Menüleiste
;
; MBAR ist ein SCROLL ohne Leiste wie bei den Reitern, darin liegt je Menü ein Eintrag: ein MNUITEM, dessen
; Untermenü darunter aufklappt. Den Tastaturfokus bekommt die Leiste nie.
;
; Bedient der Benutzer sie, ist mbr_mark der markierte Eintrag. Mit Alt oder F10 ist zuerst nur er zu sehen,
; ohne offenes Menü. Alt drückt der Benutzer, während irgendein Control oder Gadget im selben Fenster den
; Fokus hat. Deshalb liest ein Hook die Tasten mit, solange es eine Leiste oder Alt+Buchstabe gibt, siehe letter.inc. Ist ein Menü offen, ist
; pop_Filter zuständig.

extrn '__imp_IsWindowVisible' as IsWindowVisible:qword

MBR_SIDE = 10                                    ; Abstand des Texts zu den Seiten

struct MBAR
  area SCROLL                                    ; value und maximum bleiben 0
  next dq ?                                      ; die vorher angelegte oder 0
ends

; Menüleiste, zuerst leer. Menüs bekommt sie mit MenuAddSub(), zum Beispiel "&Datei": Alt+D öffnet es dann,
; Alt oder F10 allein geht in die Leiste. Reicht die Breite nicht, werden alle schmaler. ObjectFree gibt
; alle Menüs mit frei.
; Ausgabe: Handle, bei Fehler 0
api MenuBarCreate:i uses rbx, view:i, x:l, y:l, width:l, height:l
  fastcall scr_Create,addr mbr_class,[view],[x],[y],[width],[height],0,0
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    rax,[mbr_first]
  mov    [rbx+MBAR.next],rax
  mov    [mbr_first],rbx
  fastcall mbr_Hook                              ; ohne ihn geht nur die Maus
  mov    rax,[rbx+OBJECT.handle]
.failed:
  ret
endp

; Liest ab jetzt die Tasten mit, falls das nicht schon geschieht.
; Ausgabe: rax = 0, wenn es nicht geht, zerstört: flüchtige Register
func mbr_Hook
  mov    rax,[mbr_hook]
  test   rax,rax
  jnz    .done
  invoke SetWindowsHookExW,WH_GETMESSAGE,addr mbr_HookProc,0,[core_thread]
  mov    [mbr_hook],rax
  test   rax,rax
  jz     .done
  inc    [mem_count]
.done:
  ret
endp

; Hört damit auf, wenn es weder eine Leiste noch eine View mit Alt+Buchstabe gibt. Zerstört: flüchtige Register
func mbr_Unhook
  cmp    [mbr_first],0
  jne    .done
  cmp    [ltr_first],0
  jne    .done
  cmp    [mbr_hook],0
  je     .done
  invoke UnhookWindowsHookEx,[mbr_hook]
  mov    [mbr_hook],0
  test   eax,eax
  jz     .done                                   ; bleibt gezählt, Shutdown meldet es
  dec    [mem_count]
.done:
  ret
endp

; Von ctl_Free aufgerufen. Zerstört: flüchtige Register
func mbr_Free, bar:i
  lea    rdx,[mbr_first]                         ; rdx = Adresse des Zeigers auf die nächste
.search:
  mov    rax,[rdx]
  test   rax,rax
  jz     .unlinked
  cmp    rax,rcx
  je     .found
  lea    rdx,[rax+MBAR.next]
  jmp    .search
.found:
  mov    rax,[rcx+MBAR.next]
  mov    [rdx],rax
.unlinked:
  cmp    [mbr_first],0
  jne    .done
  mov    [mbr_armed],0
  fastcall pop_Unwatch
  fastcall mbr_Unhook
.done:
  ret
endp

; --- Einträge ---

; Sucht den nächsten Eintrag, der zu bedienen ist, am Ende geht es von vorn los.
; Eingabe: head = Ausgangspunkt oder 0
; Ausgabe: rax = MNUITEM oder 0, wenn es keinen gibt, zerstört: rcx, rdx, r8, r9, r10
func mbr_Next, bar:i, head:i, backwards:l
  mov    r9,[rcx+WIDGET.view]
  mov    rax,rdx
  mov    r10d,2                                  ; so oft darf es am Ende ankommen
.step:
  test   rax,rax
  jz     .restart
  mov    rdx,[rax+WIDGET.next]
  test   r8d,r8d
  cmovnz rdx,[rax+WIDGET.prev]
  mov    rax,rdx
  test   rax,rax
  jnz    .check
  dec    r10d
  jz     .done
.restart:
  mov    rax,[r9+VIEW.first]
  test   r8d,r8d
  cmovnz rax,[r9+VIEW.last]
  test   rax,rax
  jz     .done
.check:
  cmp    [rax+WIDGET.area],rcx
  jne    .step
  mov    edx,[rax+WIDGET.flags]
  and    edx,WGT_VISIBLE+WGT_ENABLED+WGT_COVERED
  cmp    edx,WGT_VISIBLE+WGT_ENABLED
  jne    .step
.done:
  ret
endp

; Sucht das Menü zu einem Buchstaben, erst nach unterstrichenen, dann nach dem Anfang der übrigen.
; Ausgabe: rax = MNUITEM oder 0, zerstört: flüchtige Register
func mbr_Match uses rbx rsi rdi r12, bar:i, char:i
  mov    rsi,[bar]
  mov    r12d,1
.pass:
  xor    ebx,ebx
  xor    edi,edi                                 ; rdi = der erste, dort ist Schluss
.next:
  fastcall mbr_Next,rsi,rbx,0
  mov    rbx,rax
  test   rax,rax
  jz     .done
  cmp    rbx,rdi
  je     .end
  test   rdi,rdi
  cmovz  rdi,rbx
  fastcall mnu_Matches,rbx,[char],r12d
  test   eax,eax
  jz     .next
  mov    rax,rbx
  ret
.end:
  dec    r12d
  jz     .pass
  xor    eax,eax
.done:
  ret
endp

; Sucht in den Leisten eines Fensters, die älteste gewinnt.
; Eingabe: window = HWND irgendwo im selben Fenster; char = Buchstabe, 0 = der erste Eintrag
; Ausgabe: rax = MNUITEM oder 0, zerstört: flüchtige Register
func mbr_Find uses rbx rsi rdi, window:i, char:i
  xor    esi,esi
  invoke GetAncestor,[window],GA_ROOT
  mov    rdi,rax
  mov    rbx,[mbr_first]
.next:
  test   rbx,rbx
  jz     .done
  mov    eax,[rbx+WIDGET.flags]
  and    eax,WGT_VISIBLE+WGT_COVERED
  cmp    eax,WGT_VISIBLE
  jne    .step
  mov    rax,[rbx+WIDGET.view]
  mov    [window],rax
  cmp    [rax+VIEW.window],0
  je     .step
  invoke GetAncestor,[rax+VIEW.window],GA_ROOT
  cmp    rax,rdi
  jne    .step
  mov    rax,[window]
  invoke IsWindowVisible,[rax+VIEW.window]
  test   eax,eax
  jz     .step
  cmp    [char],0
  je     .first
  fastcall mbr_Match,rbx,[char]
  jmp    .checked
.first:
  fastcall mbr_Next,rbx,0,0
.checked:
  test   rax,rax
  cmovnz rsi,rax
.step:
  mov    rbx,[rbx+MBAR.next]
  jmp    .next
.done:
  mov    rax,rsi
  ret
endp

; --- Bedienung ---

; Markiert einen Eintrag der Leiste, 0 = keinen. Zerstört: flüchtige Register
func mbr_SetMark uses rbx, head:i
  mov    rbx,[mbr_mark]
  cmp    rbx,rcx
  je     .done
  mov    [mbr_mark],rcx
  test   rbx,rbx
  cmovz  rbx,rcx
  fastcall wgt_Invalidate,[rbx+WIDGET.area]      ; die ganze Leiste: Unterstriche kommen und gehen
  fastcall acc_NoteView,[rbx+WIDGET.view],ACC_NEW_FOCUS
.done:
  ret
endp

; Die Bedienung der Leiste ist zu Ende. Zerstört: flüchtige Register
func mbr_End
  cmp    [mbr_keep],0
  jne    .done
  fastcall mnu_SetCues,0
  fastcall mbr_SetMark,0
  fastcall pop_Unwatch
.done:
  ret
endp

; Alt oder F10: geht in die Leiste. Eingabe: head = MNUITEM, zerstört: flüchtige Register
func mbr_Activate uses rbx, head:i
  mov    rbx,[head]
  mov    rax,[rbx+WIDGET.view]
  fastcall tip_Hide,rax
  invoke GetCursorPos,addr pop_mouse             ; erst wenn sie sich bewegt, zählt sie, siehe mbr_Hover
  fastcall mbr_SetMark,rbx
  fastcall mnu_SetCues,1
  fastcall pop_Watch
  ret
endp

; Öffnet das Menü eines Eintrags und schließt das vorige. Ist es leer, ist er nur markiert.
; Eingabe: keyboard = 1: auch der erste Eintrag darin ist markiert, zerstört: flüchtige Register
func mbr_Open uses rbx rsi, head:i, keyboard:l
  locals
    .anchor RECT
  endl
  mov    rbx,[head]
  mov    esi,[mnu_cues]
  or     esi,[keyboard]
  fastcall scr_Settle,[rbx+WIDGET.view]
  fastcall pop_Anchor,rbx,addr .anchor
  fastcall mnu_Open,[rbx+MNUITEM.sub],rbx,addr .anchor
  cmp    [pop_view],0
  jne    .opened
  cmp    [keyboard],0
  je     .done
  fastcall mbr_Activate,rbx
  ret
.opened:
  fastcall mbr_SetMark,rbx
  fastcall mnu_SetCues,esi
  cmp    [keyboard],0
  je     .done
  fastcall mnu_MarkFirst,[rbx+MNUITEM.sub]
.done:
  ret
endp

; Escape im Menü: schließt es, die Leiste bleibt markiert, wenn es dort hängt.
; Zerstört: flüchtige Register
func mbr_Back
  cmp    [mbr_mark],0
  setne  al
  movzx  eax,al
  mov    [mbr_keep],eax
  fastcall pop_Close
  mov    [mbr_keep],0
  ret
endp

; Links und rechts: geht zum Nachbarn, mit offenem Menü öffnet das seines.
; Zerstört: flüchtige Register
func mbr_Step uses rbx, backwards:l
  mov    rbx,[mbr_mark]
  test   rbx,rbx
  jz     .done
  fastcall mbr_Next,[rbx+WIDGET.area],rbx,[backwards]
  test   rax,rax
  jz     .done
  cmp    rax,rbx
  je     .done
  cmp    [pop_view],0
  je     .mark
  fastcall mbr_Open,rax,1
  ret
.mark:
  fastcall mbr_SetMark,rax
.done:
  ret
endp

; Die Maus fährt über einen anderen Eintrag: Ist schon ein Menü dieser Leiste offen, wechselt es.
; Eingabe: x, y in Pixeln der View, zerstört: flüchtige Register
func mbr_Hover uses rbx, head:i, x:i, y:i
  mov    rbx,[head]
  mov    rcx,[mbr_mark]
  test   rcx,rcx
  jz     .done
  mov    rax,[rbx+WIDGET.area]
  cmp    [rcx+WIDGET.area],rax
  jne    .done
  mov    edx,dword [y]
  shl    edx,16
  mov    dx,word [x]
  fastcall win_IsStill,[rbx+WIDGET.view],edx
  test   eax,eax
  jnz    .done
  cmp    [mbr_mark],rbx
  je     .done
  cmp    [pop_view],0
  je     .mark
  fastcall mbr_Open,rbx,0
  ret
.mark:
  fastcall mbr_SetMark,rbx
.done:
  ret
endp

; --- Tastatur ---

func mbr_HookProc uses rbx, code:l, removed:i, message:i
  cmp    [code],HC_ACTION
  jne    .next
  test   [removed],PM_REMOVE
  jz     .next
  cmp    [pop_view],0                            ; das übernimmt pop_HookProc
  jne    .next
  mov    ebx,[core_error_ui]                     ; siehe win_Proc
  fastcall mbr_Filter,[message]
  mov    [core_error_ui],ebx
.next:
  invoke CallNextHookEx,0,[code],[removed],[message]
  ret
endp

; Eine Nachricht für irgendein Fenster des Programms, solange kein Menü offen ist. Was hier verbraucht wird,
; kommt als WM_NULL weiter. Zerstört: flüchtige Register
func mbr_Filter uses rbx, message:i
  mov    rbx,[message]
  mov    eax,[rbx+MSG.message]
  cmp    eax,WM_SYSKEYDOWN
  je     .system
  cmp    eax,WM_KEYDOWN
  je     .key
  cmp    eax,WM_KEYUP
  je     .up
  cmp    eax,WM_SYSKEYUP
  je     .up
  cmp    eax,WM_CHAR
  je     .char
  cmp    eax,WM_SYSCHAR
  je     .system_char
  lea    rdx,[pop_buttons]
.button:
  movzx  ecx,word [rdx]
  test   ecx,ecx
  jz     .done
  add    rdx,2
  cmp    ecx,eax
  jne    .button
.leave:                                          ; eine Maustaste: Danach geht alles seinen normalen Gang
  mov    [mbr_armed],0
  fastcall mbr_End
.done:
  ret

  ; Alt oder F10 allein: Ob noch eine Taste folgt, zeigt erst das Loslassen. Windows bekommt beides nicht zu
  ; sehen, sonst ginge es selbst in sein Systemmenü.
.system:
  mov    rax,[rbx+MSG.wParam]
  cmp    rax,VK_MENU
  je     .alone
  cmp    rax,VK_F10
  jne    .leave
  invoke GetKeyState,VK_SHIFT                    ; Umschalt+F10 öffnet das Kontextmenü
  test   ax,ax
  js     .leave
  invoke GetKeyState,VK_CONTROL
  test   ax,ax
  js     .leave
  bt     dword [rbx+MSG.lParam],29               ; Alt+F10
  jc     .leave
.alone:
  bt     dword [rbx+MSG.lParam],30               ; gehalten
  jc     .repeated
  cmp    [mbr_mark],0
  je     .arm
  mov    [mbr_armed],0
  fastcall mbr_End
  jmp    .swallow
.arm:
  fastcall ltr_Reveal,[rbx+MSG.hwnd]
  fastcall mbr_Find,[rbx+MSG.hwnd],0
  test   rax,rax
  jz     .leave
  mov    eax,dword [rbx+MSG.wParam]
  mov    [mbr_armed],eax
  fastcall pop_Watch                             ; Alt+Tab: Das Loslassen gilt dann nicht mehr
  jmp    .swallow
.repeated:
  mov    rax,[rbx+MSG.wParam]
  cmp    eax,[mbr_armed]
  je     .swallow
  cmp    [mbr_mark],0
  jne    .swallow
  ret
.up:
  mov    eax,dword [rbx+MSG.wParam]
  cmp    eax,[mbr_armed]
  jne    .done
  mov    [mbr_armed],0
  fastcall mbr_Find,[rbx+MSG.hwnd],0
  test   rax,rax
  jz     .leave
  fastcall mbr_Activate,rax
  jmp    .swallow

.system_char:                                    ; Alt+Buchstabe. Passt keiner, bekommt ihn Windows
  mov    rax,[rbx+MSG.wParam]
  cmp    rax,' '
  jbe    .done
  fastcall mbr_Find,[rbx+MSG.hwnd],rax
  test   rax,rax
  jz     .letter
  fastcall mbr_Open,rax,1
  jmp    .swallow
.letter:
  fastcall ltr_Take,[rbx+MSG.hwnd],[rbx+MSG.wParam],dword [rbx+MSG.lParam]
  test   eax,eax
  jz     .done
  fastcall mbr_End
  jmp    .swallow

.key:
  mov    [mbr_armed],0
  cmp    [mbr_mark],0
  je     .leave
  fastcall mbr_Key,[rbx+MSG.wParam]
  cmp    [mbr_mark],0
  je     .swallow
  cmp    [pop_view],0
  jne    .swallow
  invoke TranslateMessage,rbx                    ; schickt WM_CHAR, das kommt auch hier vorbei
  jmp    .swallow
.char:
  mov    rcx,[mbr_mark]
  test   rcx,rcx
  jz     .done
  mov    rax,[rbx+MSG.wParam]
  cmp    rax,' '
  jbe    .swallow
  fastcall mbr_Match,[rcx+WIDGET.area],rax
  test   rax,rax
  jz     .swallow
  fastcall mbr_Open,rax,1
.swallow:
  mov    [rbx+MSG.message],WM_NULL
  ret
endp

; Eine Taste, während ein Eintrag der Leiste markiert, aber kein Menü offen ist.
; Zerstört: flüchtige Register
func mbr_Key, key:i
  xor    edx,edx
  cmp    rcx,VK_RIGHT
  je     .step
  inc    edx
  cmp    rcx,VK_LEFT
  je     .step
  cmp    rcx,VK_DOWN
  je     .open
  cmp    rcx,VK_UP
  je     .open
  cmp    rcx,VK_RETURN
  je     .open
  cmp    rcx,VK_SPACE
  je     .open
  cmp    rcx,VK_ESCAPE
  je     .leave
  cmp    rcx,VK_TAB
  je     .leave
  ret
.step:
  fastcall mbr_Step,edx
  ret
.open:
  fastcall mbr_Open,[mbr_mark],1
  ret
.leave:
  fastcall mbr_End
  ret
endp

; --- Anordnen, von scr_Settle aufgerufen ---

; Legt die Einträge nebeneinander, so breit wie ihr Text. Reicht der Platz nicht, werden alle im selben
; Verhältnis schmaler. Zerstört: flüchtige Register
func mbr_Arrange uses rbx rsi rdi r12 r13, bar:i
  mov    rbx,[bar]
  xor    r12d,r12d                               ; r12 = Breite aller Einträge
  mov    rsi,[rbx+WIDGET.next]
.measure:
  test   rsi,rsi
  jz     .measured
  cmp    [rsi+WIDGET.area],rbx
  jne    .measure_next
  xor    eax,eax
  test   [rsi+WIDGET.flags],WGT_VISIBLE
  jz     .width
  fastcall mnu_Label,rsi
  fastcall ctl_TextWidth,[rsi+WIDGET.view],rax
  add    eax,2*MBR_SIDE
.width:
  mov    [rsi+CONTROL.grab],eax                  ; dieses Feld braucht sonst nur der Slider
  add    r12,rax
.measure_next:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .measure

.measured:
  xor    r13d,r13d                               ; r13 = Breite bis hierher, edi = linke Kante
  xor    edi,edi
  mov    rsi,[rbx+WIDGET.next]
.place:
  test   rsi,rsi
  jz     .done
  cmp    [rsi+WIDGET.area],rbx
  jne    .place_next
  mov    eax,[rsi+CONTROL.grab]
  add    r13,rax
  mov    rax,r13
  mov    ecx,[rbx+WIDGET.width]
  cmp    r12,rcx
  jbe    .fits
  mul    rcx
  div    r12
.fits:
  mov    r9d,eax
  sub    r9d,edi
  mov    r10d,edi
  mov    edi,eax
  mov    r11d,[rbx+WIDGET.height]
  cmp    [rsi+WIDGET.x],r10d                     ; liegt schon richtig: Sonst schlösse sich sein Menü
  jne    .resize
  cmp    [rsi+WIDGET.width],r9d
  jne    .resize
  cmp    [rsi+WIDGET.height],r11d
  je     .place_next
.resize:
  fastcall wgt_Resize,rsi,r10d,0,r9d,r11d
.place_next:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .place
.done:
  fastcall wgt_Invalidate,rbx
  ret
endp

; --- Eingaben und Zeichnen ---

; Ein Eintrag öffnet sein Menü schon beim Drücken. Ist es offen, schließt es pop_Filter
func mbr_HeadEvent uses rbx, head:i, event:l, a:i, b:i
  mov    rbx,[head]
  mov    eax,[event]
  cmp    eax,WGT_ON_DOWN
  je     .down
  cmp    eax,WGT_ON_HOVER
  je     .hover
  cmp    eax,WGT_ON_MOVED
  je     .moved
  cmp    eax,WGT_ON_LAYOUT
  jne    .unused
  fastcall ctl_Common,rbx,WGT_ON_LAYOUT,0
.moved:
  cmp    [pop_owner],rbx                         ; das Menü säße sonst an der alten Stelle
  jne    .unused
  fastcall pop_Close
.unused:
  xor    eax,eax
  ret
.down:
  fastcall mbr_Open,rbx,0
  jmp    .used
.hover:
  fastcall mbr_Hover,rbx,[a],[b]
.used:
  mov    eax,1
  ret
endp

func mbr_HeadDraw uses rbx rsi rdi r12, head:i, canvas:i
  mov    rbx,[head]
  mov    r12d,[ctl_colors_text]                  ; r12d = Textfarbe
  test   [rbx+WIDGET.flags],WGT_ENABLED
  jnz    .enabled
  mov    r12d,[ctl_colors_text+CTL_DISABLED*4]
  jmp    .text
.enabled:
  cmp    [mbr_mark],rbx
  je     .marked
  test   [rbx+WIDGET.flags],WGT_HOVER
  jz     .text
  mov    esi,[ctl_colors_item+CTL_HOVER*4]
  mov    r12d,[ctl_colors_item_text+CTL_HOVER*4]
  jmp    .fill
.marked:
  mov    esi,[ctl_colors_item+CTL_PRESSED*4]
  mov    r12d,[ctl_colors_item_text+CTL_PRESSED*4]
.fill:
  fastcall ctl_Px,rbx,4
  fastcall ctl_Frame,rbx,[canvas],eax,GFX_FILL,esi
.text:
  fastcall ctl_Layout,rbx
  mov    rsi,rax
  test   rax,rax
  jz     .done
  mov    rax,[rbx+OBJECT.class]
  fastcall ctl_Px,rbx,[rax+CTLCLASS.left]
  mov    edi,eax
  add    edi,[rbx+WIDGET.rect.left]
  fastcall txt_Draw,[canvas],rsi,edi,[rbx+WIDGET.rect.top],r12d
  fastcall mnu_DrawMark,rbx,[canvas],edi,r12d
.done:
  ret
endp

func mbr_Draw, bar:i, canvas:i
  ret
endp

postpone
{
section '.data' data readable writeable align 16

mbr_first dq 0                                   ; MBAR, die zuletzt angelegte
mbr_mark  dq 0                                   ; der Eintrag, den der Benutzer gerade bedient, oder 0
mbr_hook  dq 0
mbr_armed dd 0                                   ; VK_MENU oder VK_F10, solange die Taste allein unten ist
mbr_keep  dd 0                                   ; 1 = pop_Close lässt die Leiste markiert, siehe mbr_Back

align 16
mbr_class CTLCLASS <<wgt_Destroy>,mbr_Draw,scr_Event,ctl_Free,0>,CTL_SHOW+CTL_AREA+CTL_BAR,\
          WGT_PASSIVE,0,0,sizeof.MBAR,UIA_MenuBarControlTypeId,0
mbr_head  CTLCLASS <<wgt_Destroy>,mbr_HeadDraw,mbr_HeadEvent,ctl_Free,0>,CTL_STATE+CTL_TEXT+CTL_ITEM,\
          0,MBR_SIDE/2,MBR_SIDE/2,sizeof.MNUITEM,UIA_MenuItemControlTypeId,ACC_EXPAND
}
