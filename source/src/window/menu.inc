; window/menu.inc - Menü des Programms und Kontextmenü des Textfelds
;
; Ein Menü ist ein Aufklappfenster, siehe popup.inc, seine Einträge sind Controls darin. Beschriften,
; Sperren, Verstecken, Bild und Häkchen gehen deshalb mit denselben Funktionen wie sonst. Wo sie liegen,
; rechnet mnu_Arrange bei jedem Öffnen neu. Den Eintrag unter Maus oder Tastatur merkt sich VIEW.hover.
;
; Ein Untermenü ist ein eigenes Aufklappfenster und gehört fest zu einem Eintrag: MNUITEM.sub und VIEW.entry
; zeigen aufeinander. Nach außen geht nur das Handle des Eintrags. Die Menüleiste steht in menubar.inc.
;
; Ist ein Menü höher als der Bildschirm, scrollt es. Dann ist VIEW.band die Höhe der Pfeile oben und unten,
; dazwischen schneidet wgt_Clip die Einträge ab. Beim Scrollen verschiebt mnu_Scroll nur ihre WIDGET.rect.
;
; Die gedrückte Maus bindet kein Menü an sich: Man darf in der Leiste drücken, zum Eintrag ziehen und dort
; loslassen.

extrn '__imp_PostMessageW' as PostMessageW:qword
extrn '__imp_IsCharAlphaNumericW' as IsCharAlphaNumericW:qword

MNU_FRAME  = 4                                   ; Rand um alle Einträge
MNU_LINE   = 9                                   ; Höhe einer Trennlinie
MNU_LEFT   = 36                                  ; Platz links für Häkchen oder Bild
MNU_RIGHT  = 14
MNU_GAP    = 28                                  ; mindestens zwischen Text und Tastenkürzel
MNU_NARROW = 120                                 ; schmalstes und breitestes Menü
MNU_WIDE   = 600
MNU_ARROW  = 10                                  ; Pfeil eines Untermenüs
MNU_DEPTH  = 32                                  ; so viele Menüs dürfen ineinander liegen
MNU_TIMER  = 3                                   ; Nummer des Timers im Fenster des Menüs
MNU_ROLL   = 4                                   ; und die des zweiten: Die Maus steht auf einem Pfeil
MNU_SPEED  = 50                                  ; ms je Zeile, die er scrollt
MNU_BAND   = 20                                  ; Höhe der Pfeile oben und unten in einem zu hohen Menü
MNU_DELAY  = 400                                 ; ms, falls Windows den eingestellten Wert nicht verrät

struct MNUITEM
  control CONTROL                                ; value = 1: Häkchen
  keys    dq ?                                   ; TXTLAYOUT des Tastenkürzels oder 0
  target  dq ?                                   ; Handle des Textfelds, das den Befehl bekommt, oder 0
  command dq ?
  sub     dq ?                                   ; VIEW des Untermenüs oder 0
ends

; --- Öffentlich ---

; Legt ein leeres Menü an, zu sehen ist es erst mit MenuShow(). ObjectFree gibt es samt Einträgen frei,
; das geschieht auch mit der View.
; Ausgabe: Handle, bei Fehler 0
api MenuCreate:i, view:i
  fastcall win_Get,[view]
  test   rax,rax
  jz     .failed
  fastcall mnu_Make,rax,POP_MENU
  test   rax,rax
  jz     .failed
  mov    rax,[rax+OBJECT.handle]
.failed:
  ret
endp

; Hängt einen Eintrag an, an ein Menü oder ein Untermenü. Wählt ihn der Benutzer, meldet er
; AUI::#Event_Click. Ein & vor einem Buchstaben oder einer Ziffer unterstreicht das Zeichen: Mit ihm wählt
; der Benutzer den Eintrag im offenen Menü, && ergibt ein &. Was hinter Chr(9) steht, erscheint rechts, zum
; Beispiel ein Tastenkürzel; auslösen muss es das Programm. Ein leerer Text ergibt eine Trennlinie.
; ControlEnable, ControlShow, ControlSetText und ControlSetPicture gehen wie bei anderen Controls,
; ControlSetValue mit 1 setzt ein Häkchen.
; Eingabe: menu = Handle von MenuCreate() oder MenuAddSub()
; Ausgabe: Handle des Eintrags, bei Fehler 0
api MenuAdd:i, menu:i, text:s
  fastcall mnu_Get,[menu]
  test   rax,rax
  jz     .failed
  fastcall mnu_Append,rax,[text]
  test   rax,rax
  jz     .failed
  mov    rax,[rax+OBJECT.handle]
.failed:
  ret
endp

; Hängt ein Untermenü an, bei einer Menüleiste ein Menü. Seine Einträge bekommt es mit MenuAdd() und
; MenuAddSub(). Das Handle steht auch für den Eintrag, der es öffnet: ControlSetText, ControlEnable und
; ControlShow ändern ihn, ObjectFree entfernt ihn mit allem darin.
; Eingabe: menu = Handle von MenuBarCreate(), MenuCreate() oder MenuAddSub(); text wie bei MenuAdd
; Ausgabe: Handle, bei Fehler 0. AUI::#ErrorCode_LayoutConflict heißt: mehr als 32 Menüs ineinander.
api MenuAddSub:i uses rbx rsi rdi, menu:i, text:s
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall obj_Get,[menu],0
  test   rax,rax
  jz     .failed
  mov    rsi,rax
  lea    rcx,[mbr_class]
  cmp    [rsi+OBJECT.class],rcx
  je     .bar
  fastcall mnu_Get,[menu]
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  mov    ecx,MNU_DEPTH-1
.depth:
  mov    rax,[rax+VIEW.entry]
  test   rax,rax
  jz     .shallow
  mov    rax,[rax+WIDGET.view]
  dec    ecx
  jnz    .depth
  fastcall core_Fail,AUI_ERROR_LAYOUT_CONFLICT
  ret
.shallow:
  mov    rdi,[rsi+VIEW.owner]                    ; rdi = View, der das neue Menü gehört
  fastcall ctl_CreateIn,addr mnu_item,rsi,0,0,0,0,0,[text],TXT_LEFT+TXT_MIDDLE+TXT_ELLIPSIS
  jmp    .created
.bar:
  mov    rdi,[rsi+WIDGET.view]
  fastcall ctl_CreateIn,addr mbr_head,rdi,rsi,0,0,0,[rsi+WIDGET.height],[text],TXT_CENTER+TXT_MIDDLE+TXT_ELLIPSIS
.created:
  test   rax,rax
  jz     .failed
  fastcall wgt_Get,rax
  mov    rbx,rax
  fastcall mnu_Make,rdi,POP_MENU
  test   rax,rax
  jz     .no_menu
  mov    [rbx+MNUITEM.sub],rax
  mov    [rax+VIEW.entry],rbx
  mov    rax,[rbx+OBJECT.handle]
  ret
.no_menu:
  fastcall obj_Free,[rbx+OBJECT.handle]
  xor    eax,eax
.failed:
  ret
endp

; Öffnet ein Menü und kehrt sofort zurück. Es schließt sich, wenn der Benutzer etwas wählt, Escape drückt
; oder daneben klickt. Ohne sichtbare Einträge erscheint es nicht.
; Eingabe: control = Control, unter dem es aufklappt, bei der Seite eines Reiters unter dem Reiter, bei einer Liste nach
; #Event_Menu an der Maus oder unter der Zeile, 0 = an der Maus
; Ausgabe: 1, bei Fehler 0
api MenuShow:l uses rbx rsi, menu:i, control:i
  locals
    .anchor RECT
  endl
  fastcall mnu_Get,[menu]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  cmp    [rbx+VIEW.entry],0                      ; ein Untermenü öffnet nur sein Eintrag
  jne    .wrong_type
  xor    esi,esi
  cmp    [control],0
  je     .at_mouse
  fastcall ctl_Get,[control],0
  test   rax,rax
  jz     .failed
  fastcall ctl_HeadOf,rax
  mov    rsi,rax
  mov    rcx,[rsi+WIDGET.view]
  cmp    [rcx+VIEW.popup],0
  jne    .wrong_type
  fastcall scr_Settle,rcx
  fastcall lst_MenuAnchor,rsi,addr .anchor
  test   eax,eax
  jnz    .open
  fastcall pop_Anchor,rsi,addr .anchor
  jmp    .open
.at_mouse:
  invoke GetCursorPos,addr .anchor               ; scheitert zum Beispiel, solange der Bildschirm gesperrt ist
  test   eax,eax
  jz     .no_mouse
  mov    rax,qword [.anchor]
  mov    qword [.anchor.right],rax
.open:
  fastcall mnu_Open,rbx,rsi,addr .anchor
  mov    eax,1
  ret
.no_mouse:
  fastcall core_Fail,AUI_ERROR_SYSTEM
  ret
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; --- Aufbau ---

; core_Enter und Handle prüfen.
; Ausgabe: rax = VIEW des Menüs, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func mnu_Get, menu:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall obj_Get,[menu],0
  test   rax,rax
  jz     .failed
  mov    rcx,[rax+OBJECT.class]
  lea    rdx,[win_class]
  cmp    rcx,rdx
  je     .view
  lea    rdx,[ctl_Free]                          ; nur dann ist es eine CTLCLASS
  cmp    [rcx+WGTCLASS.free],rdx
  jne    .wrong_type
  test   [rcx+CTLCLASS.caps],CTL_ITEM
  jz     .wrong_type
  mov    rax,[rax+MNUITEM.sub]                   ; ein Untermenü geht unter dem Handle seines Eintrags nach
  test   rax,rax                                 ; außen
  jnz    .failed
  jmp    .wrong_type
.view:
  cmp    [rax+VIEW.popup],POP_MENU
  je     .failed
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; Legt ein leeres Menü an. Eingabe: view = VIEW, kind = POP_MENU oder POP_FIELD
; Ausgabe: rax = VIEW, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func mnu_Make uses rbx, view:i, kind:l
  fastcall pop_Create,[view],[kind]
  mov    rbx,rax
  test   rax,rax
  jz     .done
  fastcall ctl_CreateIn,addr mnu_frame,rbx,0,0,0,0,0,0,0
  test   rax,rax
  jz     .failed
  mov    rax,rbx
.done:
  ret
.failed:
  fastcall obj_Free,[rbx+OBJECT.handle]
  xor    eax,eax
  ret
endp

; Hängt Eintrag oder Trennlinie an. Eingabe: menu = VIEW
; Ausgabe: rax = CONTROL, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func mnu_Append, menu:i, text:s
  lea    rcx,[mnu_item]
  lea    rax,[mnu_line]
  mov    rdx,[text]
  test   rdx,rdx
  cmovz  rcx,rax
  jz     .create
  cmp    word [rdx],0
  cmove  rcx,rax
.create:
  fastcall ctl_CreateIn,rcx,[menu],0,0,0,0,0,[text],TXT_LEFT+TXT_MIDDLE+TXT_ELLIPSIS
  test   rax,rax
  jz     .failed
  fastcall wgt_Get,rax
.failed:
  ret
endp

; Öffnet ein Menü. Eingabe: menu = VIEW, owner = Control oder 0, anchor = RECT auf dem Bildschirm
; Zerstört: flüchtige Register
func mnu_Open uses rbx rsi, menu:i, owner:i, anchor:i
  mov    rbx,[menu]
  mov    rsi,[rbx+VIEW.owner]
  mov    rcx,[owner]
  test   rcx,rcx
  jz     .dpi
  mov    rsi,[rcx+WIDGET.view]
.dpi:
  fastcall win_SyncDpi,rbx,rsi
  fastcall pop_Close                             ; vor dem Rechnen, falls es dieses ist
  fastcall mnu_Arrange,rbx
  test   eax,eax
  jz     .done
  fastcall mnu_Fit,rbx,[anchor]
  mov    rcx,[rbx+VIEW.first]                    ; der Rahmen ist so groß wie das Fenster
  mov    r10d,[rcx+WIDGET.rect.right]
  mov    r11d,[rcx+WIDGET.rect.bottom]
  fastcall pop_Open,rbx,[owner],[anchor],r10d,r11d
  fastcall mnu_SetCues,[rsi+VIEW.cues]
.done:
  ret
endp

; Öffnet das Untermenü eines Eintrags und schließt, was sonst über seinem Menü offen ist. Ohne sichtbare
; Einträge erscheint nichts.
; Eingabe: item = MNUITEM in einem offenen Menü; mark = 1: der erste Eintrag ist gleich markiert
; Zerstört: flüchtige Register
func mnu_OpenSub uses rbx rsi rdi, item:i, mark:l
  locals
    .anchor RECT
  endl
  mov    rbx,[item]
  mov    rsi,[rbx+MNUITEM.sub]
  mov    rdi,[rbx+WIDGET.view]
  fastcall mnu_StopWaiting,rdi
  fastcall pop_IsOpen,rsi
  test   eax,eax
  jnz    .opened
  fastcall pop_CloseAbove,rdi
  fastcall win_SetHover,rdi,rbx
  fastcall win_SyncDpi,rsi,rdi
  fastcall mnu_Arrange,rsi
  test   eax,eax
  jz     .done
  fastcall pop_Anchor,rbx,addr .anchor
  fastcall ctl_Px,rbx,MNU_FRAME                  ; sein erster Eintrag steht neben diesem
  sub    [.anchor.top],eax
  fastcall mnu_Fit,rsi,addr .anchor
  mov    rcx,[rsi+VIEW.first]
  mov    r8d,[rcx+WIDGET.rect.right]
  mov    r9d,[rcx+WIDGET.rect.bottom]
  fastcall pop_Push,rsi,addr .anchor,r8d,r9d
.opened:
  cmp    [mark],0
  je     .done
  fastcall mnu_MarkFirst,rsi
.done:
  ret
endp

; Markiert den ersten Eintrag, der zu wählen ist. Zerstört: flüchtige Register
func mnu_MarkFirst, menu:i
  fastcall mnu_Next,rcx,0,0
  fastcall mnu_Mark,[menu],rax
  ret
endp

; Markiert einen Eintrag eines offenen Menüs und holt ihn ins Bild. Eingabe: item = MNUITEM oder 0
; Zerstört: flüchtige Register
func mnu_Mark, menu:i, item:i
  fastcall win_SetHover,rcx,rdx
  cmp    [item],0
  je     .done
  fastcall mnu_Reveal,[item]
.done:
  ret
endp

; Legt alle Einträge an ihren Platz, das Menü wird so breit wie der längste.
; Ausgabe: eax = 0, wenn keiner zu sehen ist, sonst 1, zerstört: flüchtige Register
func mnu_Arrange uses rbx rsi rdi r12 r13, menu:i
  mov    rax,[menu]
  mov    rbx,[rax+VIEW.first]
  xor    esi,esi                                 ; esi, edi = breitester Text und breitestes Kürzel, Pixel
  xor    edi,edi
  xor    r13d,r13d                               ; Zahl der Einträge
.measure:
  mov    rbx,[rbx+WIDGET.next]
  test   rbx,rbx
  jz     .measured
  test   [rbx+WIDGET.flags],WGT_VISIBLE
  jz     .measure
  fastcall mnu_IsItem,rbx
  test   eax,eax
  jz     .measure
  inc    r13d
  cmp    [rbx+MNUITEM.sub],0
  je     .no_sub
  fastcall ctl_Px,rbx,MNU_ARROW
  jmp    .right
.no_sub:
  fastcall mnu_Keys,rbx
  test   rax,rax
  jz     .label
  fastcall mnu_Width,rbx,rax
.right:
  cmp    edi,eax
  cmovl  edi,eax
.label:
  fastcall mnu_Label,rbx
  fastcall mnu_Width,rbx,rax
  cmp    esi,eax
  cmovl  esi,eax
  jmp    .measure
.measured:
  test   r13d,r13d
  jz     .empty
  mov    rax,[menu]
  mov    ebx,[rax+VIEW.dpi]
  fastcall pop_Unscale,esi,ebx
  lea    esi,[rax+MNU_LEFT+MNU_RIGHT+1]          ; 1, weil auch die Ränder gerundet werden
  test   edi,edi
  jz     .limit
  fastcall pop_Unscale,edi,ebx
  lea    esi,[rsi+rax+MNU_GAP]
.limit:
  mov    eax,MNU_NARROW
  cmp    esi,eax
  cmovl  esi,eax
  mov    eax,MNU_WIDE
  cmp    esi,eax
  cmovg  esi,eax                                 ; esi = Breite der Einträge, edi = obere Kante
  mov    edi,MNU_FRAME
  mov    rax,[menu]
  mov    rbx,[rax+VIEW.first]
.place:
  mov    rbx,[rbx+WIDGET.next]
  test   rbx,rbx
  jz     .placed
  test   [rbx+WIDGET.flags],WGT_VISIBLE
  jz     .place
  fastcall mnu_IsItem,rbx
  mov    r12d,LST_ROW
  mov    ecx,MNU_LINE
  test   eax,eax
  cmovz  r12d,ecx
  fastcall wgt_Resize,rbx,MNU_FRAME,edi,esi,r12d
  add    edi,r12d
  jmp    .place
.placed:
  add    esi,2*MNU_FRAME
  add    edi,MNU_FRAME
  mov    rax,[menu]
  fastcall wgt_Resize,[rax+VIEW.first],0,0,esi,edi
  mov    eax,1
  ret
.empty:
  xor    eax,eax
  ret
endp

; Kürzt ein Menü, das höher ist als der Bildschirm, und legt den ersten Eintrag unter den oberen Pfeil.
; Eingabe: menu = VIEW nach mnu_Arrange, anchor = RECT auf dem Bildschirm, zerstört: flüchtige Register
func mnu_Fit uses rbx rsi rdi, menu:i, anchor:i
  locals
    .info MONITORINFO
  endl
  mov    rbx,[menu]
  mov    rsi,[rbx+VIEW.first]
  xor    eax,eax
  mov    [rbx+VIEW.band],eax
  mov    [rbx+VIEW.roll],eax
  mov    [rbx+VIEW.roll_end],eax
  mov    [rbx+VIEW.wheel],eax
  invoke MonitorFromRect,[anchor],MONITOR_DEFAULTTONEAREST
  mov    [.info.cbSize],sizeof.MONITORINFO
  invoke GetMonitorInfoW,rax,addr .info
  test   eax,eax
  jz     .done
  mov    edi,[.info.rcWork.bottom]
  sub    edi,[.info.rcWork.top]                  ; edi = so hoch darf es werden
  cmp    [rsi+WIDGET.rect.bottom],edi
  jle    .done
  mov    [rsi+WIDGET.rect.bottom],edi
  fastcall ctl_Px,rsi,MNU_BAND
  mov    [rbx+VIEW.band],eax
  lea    eax,[rax*2]
  sub    edi,eax                                 ; edi = Platz zwischen den Pfeilen
  mov    rax,[rbx+VIEW.last]
.last:
  test   [rax+WIDGET.flags],WGT_VISIBLE
  jnz    .found
  mov    rax,[rax+WIDGET.prev]
  jmp    .last
.found:
  mov    eax,[rax+WIDGET.rect.bottom]
  mov    dword [anchor],eax
  fastcall ctl_Px,rsi,MNU_FRAME
  mov    edx,[rbx+VIEW.band]
  sub    edx,eax
  neg    eax
  add    eax,dword [anchor]
  sub    eax,edi
  mov    [rbx+VIEW.roll_end],eax
  fastcall mnu_Shift,rbx,edx
.done:
  ret
endp

; Verschiebt alle Einträge um so viele Pixel. Zerstört: rax
func mnu_Shift, menu:i, delta:l
  mov    rax,[rcx+VIEW.first]                    ; der Rahmen bleibt
.next:
  mov    rax,[rax+WIDGET.next]
  test   rax,rax
  jz     .done
  add    [rax+WIDGET.rect.top],edx
  add    [rax+WIDGET.rect.bottom],edx
  jmp    .next
.done:
  ret
endp

; Scrollt ein offenes Menü. Untermenüs, die darüber offen sind, schließen sich dabei.
; Eingabe: roll = gewünschte Stelle in Pixeln, wird begrenzt
; Ausgabe: eax = 1, wenn sich etwas bewegt hat, sonst 0, zerstört: flüchtige Register
func mnu_Scroll uses rbx, menu:i, roll:l
  mov    rbx,[menu]
  mov    eax,[rbx+VIEW.roll_end]
  cmp    [roll],eax
  cmovl  eax,[roll]
  xor    ecx,ecx
  test   eax,eax
  cmovs  eax,ecx
  mov    [roll],eax
  cmp    eax,[rbx+VIEW.roll]
  je     .still
  fastcall pop_IsOpen,rbx
  test   eax,eax
  jz     .still
  fastcall pop_CloseAbove,rbx
  fastcall tip_Hide,rbx                          ; unter der Maus liegt gleich ein anderer Eintrag
  mov    edx,[rbx+VIEW.roll]
  mov    eax,[roll]
  mov    [rbx+VIEW.roll],eax
  sub    edx,eax
  fastcall mnu_Shift,rbx,edx
  invoke InvalidateRect,[rbx+VIEW.window],0,0
  mov    eax,1
  ret
.still:
  xor    eax,eax
  ret
endp

; Scrollt, bis ein Eintrag ganz zu sehen ist. Zerstört: flüchtige Register
func mnu_Reveal, item:i
  mov    r10,[rcx+WIDGET.view]
  mov    r8d,[r10+VIEW.band]
  test   r8d,r8d                                 ; auch bei allem, was in keinem Menü liegt
  jz     .done
  mov    edx,[rcx+WIDGET.rect.top]
  sub    edx,r8d
  js     .scroll
  mov    rax,[r10+VIEW.first]
  mov    edx,[rcx+WIDGET.rect.bottom]
  add    edx,r8d
  sub    edx,[rax+WIDGET.rect.bottom]
  jle    .done
.scroll:
  add    edx,[r10+VIEW.roll]
  fastcall mnu_Scroll,r10,edx
.done:
  ret
endp

; Breite eines Texts in der Schrift des Menüs. Ausgabe: eax = Pixel, bei Fehler 0
; Zerstört: flüchtige Register
func mnu_Width uses rbx, item:i, text:s
  locals
    .size TXTSIZE
  endl
  mov    rax,[item]
  fastcall ctl_Font,[rax+WIDGET.view]
  test   rax,rax
  jz     .failed
  fastcall txt_LayoutCreate,rax,[text],WIN_MAX,0,TXT_LEFT
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    [.size.width],0
  fastcall txt_Measure,rbx,addr .size
  fastcall txt_LayoutFree,rbx
  mov    eax,[.size.width]
.failed:
  ret
endp

; Ausgabe: eax = 1 bei einem Eintrag, 0 bei Trennlinie und Rahmen, zerstört: rcx
func mnu_IsItem, widget:i
  mov    rcx,[rcx+OBJECT.class]
  lea    rax,[mnu_item]
  cmp    rcx,rax
  sete   al
  movzx  eax,al
  ret
endp

; Wie mnu_IsItem, auch 1 bei einem Eintrag der Menüleiste
func mnu_IsEntry, widget:i
  mov    rcx,[rcx+OBJECT.class]
  lea    rax,[mbr_head]
  cmp    rcx,rax
  je     .yes
  lea    rax,[mnu_item]
  cmp    rcx,rax
.yes:
  sete   al
  movzx  eax,al
  ret
endp

; Die sichtbare Beschriftung ohne & und Tastenkürzel. ctl_SetText legt sie hinter den Text.
; Ausgabe: rax = Text, zerstört: nichts weiter
func mnu_Label, item:i
  mov    rax,[rcx+CONTROL.text]
.next:
  add    rax,2
  cmp    word [rax-2],0
  jne    .next
  ret
endp

; Liest einen Text mit & und Tastenkürzel: Ein & vor einem Buchstaben oder einer Ziffer unterstreicht das
; Zeichen, && steht für eines, jedes andere bleibt.
; Eingabe: plain = Platz für die Beschriftung, so groß wie der Text, oder 0; ending = Zeichen, das ihn beendet:
; 9 bei einem Eintrag, 0 bei einem Control
; Ausgabe: eax = Stelle des unterstrichenen Zeichens in der Beschriftung oder -1, edx = das Zeichen
; Zerstört: flüchtige Register
func mnu_Parse uses rbx rsi rdi r12, text:s, plain:i, ending:l
  locals
    .mark dd ?
    .char dd ?
  endl
  mov    rsi,[text]
  mov    rdi,[plain]
  xor    r12d,r12d                               ; r12d = Stelle in der Beschriftung
  mov    [.mark],-1
  mov    [.char],0
.next:
  movzx  ebx,word [rsi]
  add    rsi,2
  test   ebx,ebx
  jz     .end
  cmp    ebx,[ending]
  je     .end
  cmp    ebx,'&'
  jne    .put
  movzx  ecx,word [rsi]
  cmp    ecx,'&'
  je     .double
  invoke IsCharAlphaNumericW,ecx
  test   eax,eax
  jz     .put
  cmp    [.mark],-1                              ; der erste gilt
  jne    .next
  mov    [.mark],r12d
  movzx  eax,word [rsi]
  mov    [.char],eax
  jmp    .next
.double:
  add    rsi,2
.put:
  test   rdi,rdi
  jz     .stored
  mov    [rdi+r12*2],bx
.stored:
  inc    r12d
  jmp    .next
.end:
  test   rdi,rdi
  jz     .done
  mov    word [rdi+r12*2],0
.done:
  mov    eax,[.mark]
  mov    edx,[.char]
  ret
endp

; Gehört ein Buchstabe zu einem Eintrag?
; Eingabe: marked = 1: unterstrichenes Zeichen, 0: Anfang eines Eintrags ohne eines
; Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func mnu_Matches uses rbx, item:i, char:i, marked:l
  locals
    .first dq ?
  endl
  mov    rbx,[item]
  fastcall mnu_Parse,[rbx+CONTROL.text],0,9
  mov    [.first],rdx
  cmp    [marked],0
  je     .unmarked
  test   eax,eax
  js     .no
  jmp    .compare
.unmarked:
  test   eax,eax
  jns    .no
  fastcall mnu_Label,rbx
  movzx  eax,word [rax]
  mov    [.first],rax
.compare:
  fastcall mnu_Same,[.first],[char]
  ret
.no:
  xor    eax,eax
  ret
endp

; Vergleicht zwei Zeichen, ohne auf Groß- und Kleinschreibung zu achten.
; Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func mnu_Same, first:i, second:i
  invoke CompareStringOrdinal,addr first,1,addr second,1,1
  cmp    eax,CSTR_EQUAL
  sete   al
  movzx  eax,al
  ret
endp

; Ein Eintrag wird freigegeben, sein Untermenü mit ihm. Zerstört: flüchtige Register
func mnu_Free uses rbx, item:i
  mov    rbx,[item]
  fastcall mnu_DropKeys,rbx
  mov    rax,[rbx+MNUITEM.sub]
  test   rax,rax
  jz     .done
  mov    [rbx+MNUITEM.sub],0
  mov    [rax+VIEW.entry],0
  fastcall obj_Free,[rax+OBJECT.handle]
.done:
  ret
endp

; Sucht das Tastenkürzel im Text. Ausgabe: rax = Stelle hinter Chr(9) oder 0, zerstört: nichts weiter
func mnu_Keys, item:i
  mov    rax,[rcx+CONTROL.text]
  test   rax,rax
  jz     .done
.next:
  cmp    word [rax],0
  je     .none
  add    rax,2
  cmp    word [rax-2],9
  jne    .next
.done:
  ret
.none:
  xor    eax,eax
  ret
endp

; Vergisst das gesetzte Tastenkürzel. Zerstört: flüchtige Register
func mnu_DropKeys, item:i
  mov    rcx,[item]
  mov    rdx,[rcx+MNUITEM.keys]
  mov    [rcx+MNUITEM.keys],0
  fastcall txt_LayoutFree,rdx
  ret
endp

; --- Bedienung ---

; Der Benutzer hat gewählt: Ein Untermenü geht auf, sonst schließt sich alles.
; Zerstört: flüchtige Register
func mnu_Choose uses rbx, item:i
  mov    rbx,[item]
  cmp    [rbx+MNUITEM.sub],0
  je     .chosen
  fastcall mnu_OpenSub,rbx,1
  ret
.chosen:
  fastcall pop_Close
  fastcall acc_Note,rbx,ACC_NEW_INVOKED
  cmp    [rbx+MNUITEM.target],0
  jne    .command
  fastcall wgt_Post,rbx,AUI_EVENT_CLICK
  ret
.command:                                        ; erst wenn hier alles fertig ist: Beim Einfügen kann fremder
  mov    rax,[rbx+WIDGET.view]                   ; Code laufen und das Menü freigeben
  mov    rax,[rax+VIEW.owner]
  invoke PostMessageW,[rax+VIEW.window],WIN_MSG_COMMAND,[rbx+MNUITEM.command],[rbx+MNUITEM.target]
  ret
endp

; Sucht den nächsten Eintrag, der zu wählen ist, am Ende geht es von vorn los.
; Eingabe: item = Ausgangspunkt oder 0
; Ausgabe: rax = MNUITEM oder 0, wenn es keinen gibt, zerstört: flüchtige Register
func mnu_Next uses rbx rsi, menu:i, item:i, backwards:l
  mov    rbx,[item]
  mov    esi,2                                   ; so oft darf es am Ende ankommen
.step:
  mov    rax,[menu]
  test   rbx,rbx
  jz     .restart
  mov    rdx,[rbx+WIDGET.next]
  cmp    [backwards],0
  cmovne rdx,[rbx+WIDGET.prev]
  mov    rbx,rdx
  test   rbx,rbx
  jnz    .check
  dec    esi
  jz     .done
.restart:
  mov    rbx,[rax+VIEW.first]
  cmp    [backwards],0
  cmovne rbx,[rax+VIEW.last]
  test   rbx,rbx
  jz     .done
.check:
  mov    eax,[rbx+WIDGET.flags]
  and    eax,WGT_VISIBLE+WGT_ENABLED
  cmp    eax,WGT_VISIBLE+WGT_ENABLED
  jne    .step
  fastcall mnu_IsItem,rbx
  test   eax,eax
  jz     .step
.done:
  mov    rax,rbx
  ret
endp

; Eine Taste, während das Menü offen ist. Ausgabe: eax = 1, alle Tasten gehören ihm
; Eingabe: menu = das oberste, zerstört: flüchtige Register
func mnu_Key uses rbx rsi, menu:i, key:i
  mov    rbx,[menu]
  mov    rsi,rbx
.waiting:                                        ; die Maus wartet nicht länger
  fastcall mnu_StopWaiting,rsi
  fastcall mnu_StopRolling,rsi
  mov    rsi,[rsi+VIEW.below]
  test   rsi,rsi
  jnz    .waiting
  mov    rax,[key]
  mov    rdx,[rbx+VIEW.hover]
  cmp    rax,VK_ESCAPE
  je     .close
  cmp    rax,VK_APPS
  je     .apps
  cmp    rax,VK_RIGHT
  je     .right
  cmp    rax,VK_LEFT
  je     .left
  xor    r8d,r8d
  cmp    rax,VK_DOWN
  je     .move
  cmp    rax,VK_HOME
  je     .edge
  mov    r8d,1
  cmp    rax,VK_UP
  je     .move
  cmp    rax,VK_END
  je     .edge
  test   rdx,rdx
  jz     .done
  cmp    rax,VK_RETURN
  je     .choose
  cmp    rax,VK_SPACE
  jne    .done
.choose:
  fastcall mnu_Choose,rdx
  jmp    .done
.close:                                          ; Escape geht eine Ebene zurück
  cmp    [rbx+VIEW.below],0
  jne    .back
  fastcall mbr_Back
  jmp    .done
.apps:                                           ; schließt erst mit WM_CONTEXTMENU, siehe pop_Filter
  mov    [pop_apps],1
  jmp    .done
.edge:
  xor    edx,edx
.move:
  fastcall mnu_Next,rbx,rdx,r8d
  fastcall mnu_Mark,rbx,rax
  jmp    .done
.right:
  test   rdx,rdx
  jz     .next_menu
  cmp    [rdx+MNUITEM.sub],0
  jne    .choose
.next_menu:
  fastcall mbr_Step,0
  jmp    .done
.left:
  cmp    [rbx+VIEW.below],0
  je     .previous_menu
.back:
  fastcall pop_Pop
  jmp    .done
.previous_menu:
  fastcall mbr_Step,1
.done:
  mov    eax,1
  ret
endp

; Ein Buchstabe wählt den Eintrag, in dem er unterstrichen ist. Gibt es keinen, zählt der Anfangsbuchstabe
; der Einträge ohne &. Passen mehrere, markiert er nur den nächsten.
; Zerstört: flüchtige Register
func mnu_Char uses rbx rsi rdi r12 r13, menu:i, char:i
  mov    rsi,[menu]
  cmp    [char],' '
  jbe    .done
  mov    r13d,1
.pass:
  mov    rbx,[rsi+VIEW.hover]
  xor    edi,edi                                 ; rdi = der erste geprüfte, dort ist Schluss
  xor    r12d,r12d                               ; r12 = der erste, der passt
.next:
  fastcall mnu_Next,rsi,rbx,0
  mov    rbx,rax
  test   rax,rax
  jz     .done
  cmp    rbx,rdi
  je     .end
  test   rdi,rdi
  cmovz  rdi,rbx
  fastcall mnu_Matches,rbx,[char],r13d
  test   eax,eax
  jz     .next
  test   r12,r12
  jnz    .several
  mov    r12,rbx
  jmp    .next
.several:
  fastcall mnu_Mark,rsi,r12
  ret
.end:
  test   r12,r12
  jnz    .choose
  dec    r13d
  jz     .pass
.done:
  ret
.choose:
  fastcall mnu_Choose,r12
  ret
endp

; WGTCLASS.event der Einträge. Ein Untermenü geht schon beim Drücken auf
func mnu_ItemEvent uses rbx, item:i, event:l, a:i, b:i
  mov    rbx,[item]
  cmp    [event],WGT_ON_DOWN
  je     .down
  cmp    [event],WGT_ON_UP
  je     .up
  cmp    [event],WGT_ON_LAYOUT
  jne    .unused
  fastcall ctl_Common,rbx,WGT_ON_LAYOUT,0        ; ctl_Layout setzt auch das Kürzel neu
.unused:
  xor    eax,eax
  ret
.up:
  test   [rbx+WIDGET.flags],WGT_HOVER
  jz     .unused
  cmp    [rbx+MNUITEM.sub],0
  jne    .open
  fastcall mnu_Choose,rbx
.used:
  mov    eax,1
  ret
.down:
  cmp    [rbx+MNUITEM.sub],0
  je     .unused
.open:
  fastcall mnu_OpenSub,rbx,0
  jmp    .used
endp

; Sucht das Menü, das gerade über einem anderen offen ist.
; Ausgabe: rax = VIEW oder 0, zerstört: nichts weiter
func mnu_Above, menu:i
  mov    rax,[pop_view]
.next:
  test   rax,rax
  jz     .done
  cmp    [rax+VIEW.below],rcx
  je     .done
  mov    rax,[rax+VIEW.below]
  jmp    .next
.done:
  ret
endp

; Sucht den Eintrag, dessen Untermenü gerade offen ist. Eingabe: view = beliebige VIEW
; Ausgabe: rax = MNUITEM oder 0, zerstört: nichts weiter
func mnu_OpenEntry, view:i
  fastcall mnu_Above,rcx
  test   rax,rax
  jz     .done
  mov    rax,[rax+VIEW.entry]
.done:
  ret
endp

; Ausgabe: rax = Untermenü des Eintrags unter der Maus oder 0, zerstört: nichts weiter
func mnu_Wanted, menu:i
  mov    rax,[rcx+VIEW.hover]
  test   rax,rax
  jz     .done
  mov    rax,[rax+MNUITEM.sub]
.done:
  ret
endp

; Die Maus hat sich bewegt. Erst wenn sie kurz auf einem Eintrag bleibt, öffnet oder schließt sich ein
; Untermenü: So darf sie auf dem Weg dorthin schräg über andere fahren. Zerstört: flüchtige Register
func mnu_Moved uses rbx rsi, view:i
  mov    rbx,[view]
  cmp    [rbx+VIEW.popup],POP_MENU
  jne    .done
  fastcall mnu_Edge,rbx
  test   eax,eax
  jnz    .roll
  fastcall mnu_StopRolling,rbx
  jmp    .no_roll
.roll:
  cmp    [rbx+VIEW.rolling],0
  jne    .no_roll
  invoke SetTimer,[rbx+VIEW.window],MNU_ROLL,MNU_SPEED,0
  test   rax,rax
  setnz  al
  movzx  eax,al
  mov    [rbx+VIEW.rolling],eax
.no_roll:
  mov    rsi,rbx
.below:                                          ; darunter gilt wieder, was hierher geführt hat
  mov    rdx,[rsi+VIEW.entry]
  mov    rsi,[rsi+VIEW.below]
  test   rsi,rsi
  jz     .here
  fastcall win_SetHover,rsi,rdx
  fastcall mnu_StopWaiting,rsi
  jmp    .below
.here:
  fastcall mnu_Above,rbx
  mov    rsi,rax
  fastcall mnu_Wanted,rbx
  cmp    rax,rsi
  je     .stop
  mov    rsi,[rbx+VIEW.hover]
  test   rsi,rsi
  jnz    .item
  inc    esi
.item:
  cmp    [rbx+VIEW.waiting],rsi
  je     .done
  fastcall mnu_StopWaiting,rbx
  mov    dword [view],MNU_DELAY
  invoke SystemParametersInfoW,SPI_GETMENUSHOWDELAY,0,addr view,0
  invoke SetTimer,[rbx+VIEW.window],MNU_TIMER,dword [view],0
  test   rax,rax
  jz     .done
  mov    [rbx+VIEW.waiting],rsi
  ret
.stop:
  fastcall mnu_StopWaiting,rbx
.done:
  ret
endp

; Zerstört: flüchtige Register
func mnu_StopWaiting, view:i
  cmp    [rcx+VIEW.waiting],0
  je     .done
  mov    [rcx+VIEW.waiting],0
  invoke KillTimer,[rcx+VIEW.window],MNU_TIMER
.done:
  ret
endp

; Auf welchem Pfeil steht die Maus? Ausgabe: eax = -1 oben, 1 unten, sonst oder wenn es dort nicht weitergeht 0
; Zerstört: flüchtige Register
func mnu_Edge, menu:i
  xor    eax,eax
  mov    r8d,[rcx+VIEW.band]
  test   r8d,r8d
  jz     .done
  mov    edx,[rcx+VIEW.mouse_y]
  cmp    edx,r8d
  jge    .below
  cmp    [rcx+VIEW.roll],eax
  je     .done
  dec    eax
  ret
.below:
  mov    r9,[rcx+VIEW.first]
  add    edx,r8d
  cmp    edx,[r9+WIDGET.rect.bottom]
  jl     .done
  mov    edx,[rcx+VIEW.roll]
  cmp    edx,[rcx+VIEW.roll_end]
  setl   al
.done:
  ret
endp

; Zerstört: flüchtige Register
func mnu_StopRolling, view:i
  cmp    [rcx+VIEW.rolling],0
  je     .done
  mov    [rcx+VIEW.rolling],0
  invoke KillTimer,[rcx+VIEW.window],MNU_ROLL
.done:
  ret
endp

; Die Maus steht auf einem Pfeil: eine Zeile weiter. Ausgabe: rax = 0, zerstört: flüchtige Register
func mnu_OnRoll uses rbx, view:i
  mov    rbx,[view]
  cmp    [rbx+VIEW.rolling],0                    ; kam verspätet
  je     .done
  fastcall mnu_Edge,rbx
  mov    dword [view],eax
  test   eax,eax
  jz     .stop
  fastcall ctl_Px,[rbx+VIEW.first],LST_ROW
  imul   eax,dword [view]
  add    eax,[rbx+VIEW.roll]
  fastcall mnu_Scroll,rbx,eax
  test   eax,eax
  jnz    .done
.stop:
  fastcall mnu_StopRolling,rbx
.done:
  xor    eax,eax
  ret
endp

; Mausrad über einem Menü, das scrollt. Eingabe: x, y in Pixeln der View, zerstört: flüchtige Register
func mnu_OnWheel uses rbx, menu:i, delta:l, x:l, y:l
  mov    rbx,[menu]
  fastcall win_WheelLines                        ; Zeilen je Raste, negativ = eine Seite
  test   eax,eax
  js     .page
  imul   edx,eax,LST_ROW
  fastcall ctl_Px,[rbx+VIEW.first],edx
  jmp    .step
.page:
  mov    rax,[rbx+VIEW.first]
  mov    eax,[rax+WIDGET.rect.bottom]
  mov    ecx,[rbx+VIEW.band]
  add    ecx,ecx
  sub    eax,ecx
.step:
  fastcall win_WheelStep,addr rbx+VIEW.wheel,[delta],eax
  add    eax,[rbx+VIEW.roll]
  fastcall mnu_Scroll,rbx,eax
  test   eax,eax
  jz     .done
  mov    edx,[x]                                 ; unter der Maus liegt jetzt ein anderer Eintrag
  mov    r8d,[y]
  mov    [rbx+VIEW.mouse_x],edx
  mov    [rbx+VIEW.mouse_y],r8d
  fastcall win_UpdateHover,rbx,edx,r8d
  fastcall mnu_Moved,rbx
  cmp    [rbx+VIEW.tracking],0                   ; sonst erfährt niemand, wann die Maus das Menü verlässt
  je     .done
  fastcall tip_Update,rbx
.done:
  ret
endp

; Die Maus ist lange genug auf einem Eintrag. Ausgabe: rax = 0, zerstört: flüchtige Register
func mnu_OnTimer uses rbx rsi, view:i
  mov    rbx,[view]
  fastcall mnu_StopWaiting,rbx
  fastcall pop_IsOpen,rbx
  test   eax,eax
  jz     .done
  fastcall mnu_Above,rbx
  mov    rsi,rax
  fastcall mnu_Wanted,rbx
  cmp    rax,rsi
  je     .done
  fastcall pop_CloseAbove,rbx
  fastcall mnu_Wanted,rbx
  test   rax,rax
  jz     .done
  fastcall mnu_OpenSub,[rbx+VIEW.hover],0
.done:
  xor    eax,eax
  ret
endp

; Die Maustaste wurde über einem Fenster losgelassen, das sie nicht gebunden hat. Im Menü wählt das, egal
; wo sie gedrückt wurde, aber nicht, solange die Maus noch dort steht, wo es unter ihr aufging.
; Eingabe: x, y in Pixeln der View, zerstört: flüchtige Register
func mnu_Released uses rbx, view:i, x:l, y:l
  mov    rbx,[view]
  cmp    [rbx+VIEW.popup],POP_MENU
  je     .menu
  cmp    [rbx+VIEW.popup],POP_FIELD
  jne    .done
.menu:
  cmp    [pop_moved],0
  je     .done
  fastcall win_UpdateHover,rbx,[x],[y]
  mov    rcx,[rbx+VIEW.hover]
  test   rcx,rcx
  jz     .done
  movsxd r8,[x]
  movsxd r9,[y]
  fastcall wgt_Send,rcx,WGT_ON_UP,r8,r9
.done:
  ret
endp

; --- Zeichnen ---

; WGTCLASS.draw des Rahmens: Hintergrund des ganzen Menüs, auch des Tooltips
func mnu_FrameDraw uses rbx, control:i, canvas:i
  mov    rbx,[control]
  fastcall ctl_Frame,rbx,[canvas],0,GFX_FILL,[ctl_colors_field]
  fastcall ctl_Px,rbx,1
  fastcall ctl_Frame,rbx,[canvas],0,eax,[ctl_colors_line]
  mov    rax,[rbx+WIDGET.view]
  cmp    [rax+VIEW.band],0
  je     .done
  fastcall num_Glyph,rax,0
  mov    r10,[rbx+WIDGET.view]
  fastcall mnu_DrawArrow,rbx,[canvas],rax,0,[r10+VIEW.roll]
  fastcall num_Glyph,[rbx+WIDGET.view],1
  mov    rcx,[rbx+WIDGET.view]
  mov    r9d,[rbx+WIDGET.rect.bottom]
  sub    r9d,[rcx+VIEW.band]
  mov    r10d,[rcx+VIEW.roll_end]
  sub    r10d,[rcx+VIEW.roll]
  fastcall mnu_DrawArrow,rbx,[canvas],rax,r9d,r10d
.done:
  ret
endp

; Zeichnet einen Pfeil zum Scrollen, waagerecht mittig. Eingabe: glyph = TXTLAYOUT oder 0, y = obere Kante,
; rest = 0: dort geht es nicht weiter. Zerstört: flüchtige Register
func mnu_DrawArrow uses rbx, item:i, canvas:i, glyph:i, y:l, rest:l
  mov    rbx,[item]
  cmp    [glyph],0
  je     .done
  fastcall ctl_Px,rbx,CTL_BOX
  mov    r8d,[rbx+WIDGET.rect.right]
  sub    r8d,eax
  sar    r8d,1
  mov    eax,[ctl_colors_text]
  cmp    [rest],0
  cmove  eax,[ctl_colors_text+CTL_DISABLED*4]
  fastcall txt_Draw,[canvas],[glyph],r8d,[y],eax
.done:
  ret
endp

; WGTCLASS.draw der Trennlinie
func mnu_LineDraw uses rbx rsi rdi, control:i, canvas:i
  mov    rbx,[control]
  fastcall ctl_Px,rbx,1
  mov    esi,eax
  fastcall ctl_Middle,rbx,eax
  mov    edi,eax
  mov    r10d,[rbx+WIDGET.rect.right]
  sub    r10d,[rbx+WIDGET.rect.left]
  fastcall ctl_Fill,rbx,[canvas],[rbx+WIDGET.rect.left],edi,r10d,esi,0,[ctl_colors_line]
  ret
endp

; WGTCLASS.draw der Einträge
func mnu_ItemDraw uses rbx rsi rdi, item:i, canvas:i
  mov    rbx,[item]
  test   [rbx+WIDGET.flags],WGT_HOVER
  jz     .symbol
  fastcall ctl_Px,rbx,4
  mov    esi,eax
  fastcall ctl_Color,rbx,addr ctl_colors_item
  fastcall ctl_Frame,rbx,[canvas],esi,GFX_FILL,eax
.symbol:
  cmp    [rbx+CONTROL.value],0
  je     .picture
  fastcall ctl_Mark,[rbx+WIDGET.view]
  mov    rdi,rax
  test   rax,rax
  jz     .text
  fastcall ctl_Px,rbx,(MNU_LEFT-CTL_BOX)/2
  mov    esi,eax
  add    esi,[rbx+WIDGET.rect.left]
  fastcall mnu_DrawGlyph,rbx,[canvas],rdi,esi
  jmp    .text
.picture:
  cmp    [rbx+CONTROL.picture],0
  je     .text
  fastcall ctl_Px,rbx,(MNU_LEFT-CTL_ICON)/2
  mov    esi,eax
  add    esi,[rbx+WIDGET.rect.left]
  fastcall ctl_Px,rbx,CTL_ICON
  mov    edi,eax
  fastcall ctl_Middle,rbx,eax
  mov    r10d,eax
  fastcall ctl_DrawPicture,rbx,[canvas],esi,r10d,edi,edi
.text:
  fastcall ctl_DrawText,rbx,[canvas]
  fastcall ctl_Px,rbx,MNU_LEFT
  mov    esi,eax
  add    esi,[rbx+WIDGET.rect.left]
  fastcall ctl_TextColor,rbx
  fastcall mnu_DrawMark,rbx,[canvas],esi,eax
  cmp    [rbx+MNUITEM.sub],0                     ; rechts ein Pfeil oder das Kürzel
  jne    .arrow
  cmp    [rbx+MNUITEM.keys],0
  jne    .keys
  fastcall mnu_Keys,rbx
  mov    rdi,rax
  test   rax,rax
  jz     .done
  fastcall ctl_Px,rbx,MNU_LEFT+MNU_RIGHT
  neg    eax
  add    eax,[rbx+WIDGET.rect.right]
  sub    eax,[rbx+WIDGET.rect.left]
  mov    esi,eax
  fastcall ctl_Font,[rbx+WIDGET.view]
  test   rax,rax
  jz     .done
  mov    r9d,[rbx+WIDGET.rect.bottom]
  sub    r9d,[rbx+WIDGET.rect.top]
  fastcall txt_LayoutCreate,rax,rdi,esi,r9d,TXT_RIGHT+TXT_MIDDLE
  mov    [rbx+MNUITEM.keys],rax
  test   rax,rax
  jz     .done
.keys:
  fastcall ctl_Px,rbx,MNU_LEFT
  mov    esi,eax
  add    esi,[rbx+WIDGET.rect.left]
  fastcall ctl_TextColor,rbx
  fastcall txt_Draw,[canvas],[rbx+MNUITEM.keys],esi,[rbx+WIDGET.rect.top],eax
  jmp    .done
.arrow:
  fastcall ctl_Side,[rbx+WIDGET.view]
  mov    rdi,rax
  test   rax,rax
  jz     .done
  fastcall ctl_Px,rbx,CTL_BOX+MNU_RIGHT-MNU_ARROW
  neg    eax
  add    eax,[rbx+WIDGET.rect.right]
  fastcall mnu_DrawGlyph,rbx,[canvas],rdi,eax
.done:
  ret
endp

; Zeichnet Häkchen oder Pfeil, senkrecht mittig. Eingabe: glyph = TXTLAYOUT aus ctl_Glyph, x = linke Kante
; Zerstört: flüchtige Register
func mnu_DrawGlyph uses rbx, item:i, canvas:i, glyph:i, x:l
  mov    rbx,[item]
  fastcall ctl_Px,rbx,CTL_BOX
  fastcall ctl_Middle,rbx,eax
  mov    dword [item],eax
  fastcall ctl_TextColor,rbx
  fastcall txt_Draw,[canvas],[glyph],[x],dword [item],eax
  ret
endp

; Unterstreicht das Zeichen, vor dem im Text ein & steht. Wie in Windows ist das nur zu sehen, wenn der
; Benutzer die Tastatur benutzt oder es immer sehen will. Vorher muss ctl_Layout gelaufen sein.
; Eingabe: x = linke Kante des Texts, zerstört: flüchtige Register
func mnu_DrawMark uses rbx rsi rdi, item:i, canvas:i, x:l, color:l
  locals
    .hit TXTHIT
  endl
  mov    rbx,[item]
  cmp    [rbx+CONTROL.layout],0
  je     .done
  fastcall mnu_ShowsCues,rbx
  test   eax,eax
  jz     .done
  mov    rax,[rbx+OBJECT.class]
  xor    r8d,r8d
  mov    edx,9
  test   [rax+CTLCLASS.caps],CTL_ITEM
  cmovnz r8d,edx
  fastcall mnu_Parse,[rbx+CONTROL.text],0,r8d
  test   eax,eax
  js     .done
  fastcall txt_HitPosition,[rbx+CONTROL.layout],eax,addr .hit,0
  test   eax,eax
  jz     .done
  mov    esi,[.hit.x]                            ; esi, edi = linke und rechte Kante des Zeichens
  mov    edi,[.hit.right]
  cmp    edi,esi                                 ; dort steht "…"
  jle    .done
  add    esi,[x]
  add    edi,[x]
  cmp    edi,[rbx+WIDGET.rect.right]             ; abgeschnitten
  jg     .done
  sub    edi,esi
  fastcall ctl_Px,rbx,2
  neg    eax
  add    eax,[.hit.bottom]
  add    eax,[rbx+WIDGET.rect.top]
  mov    [x],eax
  fastcall ctl_Px,rbx,1
  mov    r10d,eax
  fastcall ctl_Fill,rbx,[canvas],esi,[x],edi,r10d,0,[color]
.done:
  ret
endp

; Ausgabe: eax = 0, wenn unterstrichene Zeichen dieses Eintrags nicht zu sehen sind, zerstört: flüchtige Register
func mnu_ShowsCues, item:i
  locals
    .always dd ?
  endl
  mov    [.always],0
  invoke SystemParametersInfoW,SPI_GETKEYBOARDCUES,0,addr .always,0
  mov    eax,[.always]
  test   eax,eax
  jnz    .done
  mov    rcx,[item]
  mov    rdx,[rcx+OBJECT.class]
  test   [rdx+CTLCLASS.caps],CTL_ITEM
  jz     .control
  mov    eax,[mnu_cues]
  test   eax,eax
  jz     .done
  mov    rcx,[rcx+WIDGET.area]                   ; in einer Leiste nur, solange der Benutzer in ihr ist
  test   rcx,rcx
  jz     .done
  mov    rdx,[mbr_mark]
  test   rdx,rdx
  jz     .no
  cmp    rcx,[rdx+WIDGET.area]
  je     .done
.no:
  xor    eax,eax
.done:
  ret
.control:
  mov    rcx,[rcx+WIDGET.view]
  mov    eax,[rcx+VIEW.underline]
  ret
endp

; Merkt sich, ob der Benutzer Menüs mit der Tastatur bedient. Zerstört: flüchtige Register
func mnu_SetCues uses rbx, on:l
  cmp    [mnu_cues],ecx
  je     .done
  mov    [mnu_cues],ecx
  mov    rcx,[mbr_mark]
  test   rcx,rcx
  jz     .no_bar
  fastcall wgt_Invalidate,[rcx+WIDGET.area]
.no_bar:
  mov    rbx,[pop_view]
.next:
  test   rbx,rbx
  jz     .done
  invoke InvalidateRect,[rbx+VIEW.window],0,0
  mov    rbx,[rbx+VIEW.below]
  jmp    .next
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

mnu_cues  dd 0                                   ; 1 = unterstrichene Zeichen zeigen, siehe mnu_SetCues

align 16
mnu_item  CTLCLASS <<wgt_Destroy>,mnu_ItemDraw,mnu_ItemEvent,ctl_Free,0>,\
          CTL_STATE+CTL_TEXT+CTL_VALUE+CTL_PICTURE+CTL_ITEM,0,MNU_LEFT,MNU_RIGHT,sizeof.MNUITEM,\
          UIA_MenuItemControlTypeId,ACC_INVOKE+ACC_TOGGLE
mnu_line  CTLCLASS <<wgt_Destroy>,mnu_LineDraw,ctl_PassiveEvent,ctl_Free,0>,CTL_SHOW,WGT_PASSIVE,0,0,sizeof.CONTROL,\
          UIA_SeparatorControlTypeId,0
mnu_frame CTLCLASS <<wgt_Destroy>,mnu_FrameDraw,ctl_PassiveEvent,ctl_Free,0>,0,WGT_PASSIVE,0,0,sizeof.CONTROL,0,0
}
