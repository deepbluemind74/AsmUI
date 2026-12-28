; window/tip.inc - Tooltip: ein Hinweis, wenn die Maus auf einem Control ruht
;
; Jede View merkt sich das Control mit Tooltip unter der Maus. Ein Timer läuft nur, solange es wartet.
; Gezeigt wird der Text in einem Aufklappfenster der View. Es nimmt weder Maus noch Tasten an.
; Ein offenes Menü ist auch eine View: Für seine Einträge gilt dasselbe, nur nicht für den, dessen Untermenü offen ist.

extrn '__imp_SetTimer' as SetTimer:qword
extrn '__imp_KillTimer' as KillTimer:qword

TIP_TIMER = 1                                    ; Nummer des Timers im Fenster der View
TIP_WIDTH = 320                                  ; breiter wird der Text nicht
TIP_SIDE  = 8                                    ; Abstand des Texts zum Rand
TIP_EDGE  = 5
TIP_BELOW = 20                                   ; Abstand unter und über der Maus
TIP_ABOVE = 4

; VIEW.tip_state
TIP_WAITS = 0                                    ; die Maus muss noch ruhen
TIP_SHOWN = 1
TIP_DONE  = 2                                    ; weg, bis die Maus das Control verlässt

; Gibt einem Control einen Tooltip. Er erscheint, wenn die Maus darauf ruht, auch wenn es gesperrt ist,
; und verschwindet bei jedem Klick und Tastendruck. Lange Texte brechen um, Chr(10) beginnt eine Zeile.
; Keinen gibt es bei Zeilen, Spalten, Scrollbereichen, Gruppenrahmen, Menüleisten, Trennlinien und bei
; dem, was TabsCreate liefert; die Seite eines Reiters nimmt ihn für diesen an. Einträge von Menüs und Menüleisten
; können einen haben; geht das Untermenü eines Eintrags auf, verschwindet der Tooltip. In #Custom_MouseMove aufgerufen,
; kann jede Stelle eines eigenen Controls ihren eigenen haben.
; Eingabe: text = Hinweis, leer = keiner
; Ausgabe: 1, bei Fehler 0
api ControlSetTooltip:l uses rbx rsi, control:i, text:s
  fastcall ctl_Get,[control],CTL_STATE
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  xor    esi,esi
  mov    rax,[text]
  test   rax,rax
  jz     .set
  cmp    word [rax],0
  je     .set
  fastcall lst_Copy,rax
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  inc    [tip_count]
.set:
  mov    rcx,[rbx+WIDGET.view]
  cmp    [rcx+VIEW.tip],rbx                      ; der alte Text ist gerade zu sehen
  jne    .no_view
  fastcall tip_Hide,rcx
.no_view:
  fastcall tip_Free,rbx
  mov    [rbx+CONTROL.tooltip],rsi
  fastcall acc_Note,rbx,ACC_NEW_NAME             ; vielleicht heißt das Control danach
  mov    rcx,[rbx+WIDGET.view]
  cmp    [tip_glide],rcx                         ; aus #Custom_MouseMove: tip_Update lief schon vorher, mit dem alten
  jne    .set_done                               ; Text. Ohne das käme der neue erst nach der nächsten Bewegung
  cmp    [rcx+VIEW.tip],0                        ; ein anderer wartet schon, er beginnt nicht von vorn
  jne    .set_done
  fastcall tip_Update,rcx
.set_done:
  mov    eax,1
.failed:
  ret
endp

; Gibt den Text frei, wenn es einen gibt. Zerstört: flüchtige Register
func tip_Free, control:i
  mov    rdx,[rcx+CONTROL.tooltip]
  test   rdx,rdx
  jz     .done
  mov    [rcx+CONTROL.tooltip],0
  dec    [tip_count]
  fastcall mem_Free,rdx
.done:
  ret
endp

; Die Maus hat sich bewegt oder der Inhalt darunter. Zerstört: flüchtige Register
func tip_Update uses rbx rsi, view:i
  locals
    .part RECT
  endl
  mov    rbx,[view]
  cmp    [tip_count],0                           ; meistens gibt es keine
  je     .none
  cmp    [rbx+VIEW.popup],0
  jne    .menu
  cmp    [pop_view],0                            ; was darunter liegt, bekommt keinen
  jne    .none
.search:
  mov    rsi,[rbx+VIEW.last]
.next:                                           ; das oberste Control, auch ein gesperrtes; ein Label nur mit
  test   rsi,rsi                                 ; eigenem Tooltip, ein Scrollbereich nie
  jz     .none
  mov    eax,[rsi+WIDGET.flags]
  and    eax,WGT_VISIBLE+WGT_COVERED
  cmp    eax,WGT_VISIBLE
  jne    .step
  test   [rsi+WIDGET.flags],WGT_PASSIVE
  jz     .inside
  fastcall tip_Text,rsi
  test   rax,rax
  jz     .step
.inside:
  fastcall wgt_Clip,rsi,addr .part
  test   eax,eax
  jz     .step
  mov    eax,[rbx+VIEW.mouse_x]
  cmp    eax,[.part.left]
  jl     .step
  cmp    eax,[.part.right]
  jge    .step
  mov    eax,[rbx+VIEW.mouse_y]
  cmp    eax,[.part.top]
  jl     .step
  cmp    eax,[.part.bottom]
  jl     .found
.step:
  mov    rsi,[rsi+WIDGET.prev]
  jmp    .next
.found:
  fastcall tip_Text,rsi
  test   rax,rax
  jz     .none
  fastcall mnu_OpenEntry,rbx                     ; er läge über dem offenen Untermenü
  cmp    rax,rsi
  je     .none
  cmp    rsi,[rbx+VIEW.tip]
  je     .same
  fastcall tip_Hide,rbx
  mov    [rbx+VIEW.tip],rsi
.same:
  cmp    [rbx+VIEW.tip_state],TIP_WAITS
  jne    .done
  invoke GetDoubleClickTime                      ; so lange wartet auch Windows, jede Bewegung beginnt von vorn
  invoke SetTimer,[rbx+VIEW.window],TIP_TIMER,eax,0
.done:
  ret
.none:
  fastcall tip_Hide,rbx
  ret
.menu:
  cmp    [rbx+VIEW.popup],POP_MENU
  jne    .none
  fastcall pop_IsOpen,rbx
  test   eax,eax
  jnz    .search
  jmp    .none
endp

; Ausgabe: rax = Tooltip eines Controls oder 0, zerstört: rcx, rdx
func tip_Text, widget:i
  mov    rdx,[rcx+OBJECT.class]
  xor    eax,eax
  lea    r8,[ctl_Free]
  cmp    [rdx+WGTCLASS.free],r8                  ; nur dann ist es ein CONTROL, die Leiste nicht
  jne    .done
  mov    rax,[rcx+CONTROL.tooltip]
.done:
  ret
endp

; Versteckt den Tooltip einer View und vergisst sein Control. Eingabe: view = VIEW oder 0
; Zerstört: flüchtige Register
func tip_Hide uses rbx, view:i
  mov    rbx,[view]
  test   rbx,rbx
  jz     .done
  cmp    [rbx+VIEW.tip],0
  je     .done
  fastcall tip_Dismiss,rbx
  mov    [rbx+VIEW.tip],0
  mov    [rbx+VIEW.tip_state],TIP_WAITS
.done:
  ret
endp

; Der Benutzer tut etwas anderes: Der Tooltip bleibt weg, bis die Maus das Control verlässt.
; Zerstört: flüchtige Register
func tip_Dismiss uses rbx, view:i
  mov    rbx,[view]
  cmp    [rbx+VIEW.tip],0
  je     .done
  mov    eax,[rbx+VIEW.tip_state]
  mov    [rbx+VIEW.tip_state],TIP_DONE
  cmp    eax,TIP_SHOWN
  je     .hide
  cmp    eax,TIP_DONE
  je     .done
  invoke KillTimer,[rbx+VIEW.window],TIP_TIMER
  jmp    .done
.hide:
  fastcall pop_Find,rbx,POP_TIP
  mov    rbx,rax
  test   rax,rax
  jz     .done
  invoke ShowWindow,[rbx+VIEW.window],SW_HIDE
  fastcall acc_NoteView,rbx,ACC_NEW_CLOSED
.done:
  ret
endp

; Die Maus hat lange genug geruht: zeigt den Tooltip unter ihr. Fehlt der Speicher dafür, bleibt er weg.
; Ausgabe: rax = Ergebnis der Nachricht WM_TIMER, zerstört: flüchtige Register
func tip_OnTimer uses rbx rsi rdi r12, view:i, message:l, wparam:i, lparam:i
  locals
    .size   TXTSIZE
    .anchor RECT
  endl
  mov    rbx,[view]
  cmp    [wparam],TIP_TIMER
  jne    .default
  invoke KillTimer,[rbx+VIEW.window],TIP_TIMER
  mov    rax,[rbx+VIEW.tip]
  test   rax,rax
  jz     .done
  cmp    [rbx+VIEW.tip_state],TIP_WAITS
  jne    .done
  mov    [rbx+VIEW.tip_state],TIP_DONE
  mov    rdi,[rax+CONTROL.tooltip]
  fastcall pop_Find,rbx,POP_TIP
  mov    rsi,rax
  test   rax,rax
  jnz    .ready
  fastcall pop_Create,rbx,POP_TIP
  mov    rsi,rax
  test   rax,rax
  jz     .done
  fastcall ctl_CreateIn,addr tip_class,rsi,0,0,0,0,0,0,TXT_LEFT+TXT_WRAP
  test   rax,rax
  jnz    .ready
  fastcall obj_Free,[rsi+OBJECT.handle]
  jmp    .done
.ready:
  fastcall win_SyncDpi,rsi,rbx
  mov    rcx,[rsi+VIEW.first]
  fastcall ctl_SetText,rcx,rdi
  test   eax,eax
  jz     .done
  fastcall win_Scale,TIP_WIDTH,[rbx+VIEW.dpi]
  mov    r12d,eax
  fastcall ctl_Font,rsi
  test   rax,rax
  jz     .done
  fastcall txt_LayoutCreate,rax,rdi,r12d,0,TXT_LEFT+TXT_WRAP
  mov    r12,rax
  test   rax,rax
  jz     .done
  fastcall txt_Measure,r12,addr .size
  mov    edi,eax
  fastcall txt_LayoutFree,r12
  test   edi,edi
  jz     .done
  fastcall pop_Unscale,[.size.width],[rbx+VIEW.dpi]
  lea    edi,[rax+2*TIP_SIDE+1]                  ; 1, weil auch die Ränder gerundet werden
  fastcall pop_Unscale,[.size.height],[rbx+VIEW.dpi]
  lea    r12d,[rax+2*TIP_EDGE]
  fastcall wgt_Resize,[rsi+VIEW.first],0,0,edi,r12d

  mov    eax,[rbx+VIEW.mouse_x]
  mov    [.anchor.left],eax
  mov    eax,[rbx+VIEW.mouse_y]
  mov    [.anchor.top],eax
  invoke ClientToScreen,[rbx+VIEW.window],addr .anchor
  fastcall win_Scale,TIP_BELOW,[rbx+VIEW.dpi]
  add    eax,[.anchor.top]
  mov    [.anchor.bottom],eax
  fastcall win_Scale,TIP_ABOVE,[rbx+VIEW.dpi]
  sub    [.anchor.top],eax
  mov    eax,[.anchor.left]
  mov    [.anchor.right],eax
  mov    rcx,[rsi+VIEW.first]
  mov    r8d,[rcx+WIDGET.rect.right]
  mov    r9d,[rcx+WIDGET.rect.bottom]
  fastcall pop_Show,rsi,addr .anchor,r8d,r9d
  mov    [rbx+VIEW.tip_state],TIP_SHOWN
.done:
  xor    eax,eax
  ret
.default:
  invoke DefWindowProcW,[rbx+VIEW.window],[message],[wparam],[lparam]
  ret
endp

; WGTCLASS.draw
func tip_Draw uses rbx rsi rdi, control:i, canvas:i
  mov    rbx,[control]
  fastcall mnu_FrameDraw,rbx,[canvas]
  fastcall ctl_Layout,rbx
  mov    rsi,rax
  test   rax,rax
  jz     .done
  fastcall ctl_Px,rbx,TIP_SIDE
  mov    edi,eax
  fastcall ctl_Px,rbx,TIP_EDGE
  mov    r9d,eax
  fastcall txt_Draw,[canvas],rsi,edi,r9d,[ctl_colors_text]
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

tip_class CTLCLASS <<wgt_Destroy>,tip_Draw,ctl_PassiveEvent,ctl_Free,0>,CTL_TEXT,WGT_PASSIVE,TIP_SIDE,TIP_SIDE,\
          sizeof.CONTROL,0,0
tip_glide dq 0                                   ; VIEW, deren Control gerade #Custom_MouseMove bekommt, sonst 0
tip_count dd 0                                   ; Controls mit Tooltip in allen Views
}
