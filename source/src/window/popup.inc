; window/popup.inc - Aufklappfenster für ComboBox, Menü und Tooltip
;
; Ein Aufklappfenster ist eine View in einem eigenen Fenster ohne Rahmen. Den Tastaturfokus bekommt es
; nie, das Fenster darunter bleibt aktiv. Es gehört einer normalen View und verschwindet mit ihr. Beim
; Schließen wird es nur versteckt: So gibt keine Funktion das Fenster frei, in dem sie gerade läuft.
;
; Offen ist höchstens eines, Tooltips zählen nicht mit. Nur Untermenüs kommen darüber: pop_view ist das
; oberste, VIEW.below führt zum nächsten darunter. Solange holt ein Hook die Tasten ab, bevor sie das
; Control mit dem Fokus erreichen, und schließt alles bei einem Klick daneben. Wechselt der Benutzer das
; Programm, meldet das Windows. Scheitert der Hook, reagiert es nur auf die Maus.

extrn '__imp_ClientToScreen' as ClientToScreen:qword
extrn '__imp_ShowWindow' as ShowWindow:qword
extrn '__imp_GetCursorPos' as GetCursorPos:qword
extrn '__imp_MonitorFromRect' as MonitorFromRect:qword
extrn '__imp_GetMonitorInfoW' as GetMonitorInfoW:qword
extrn '__imp_TranslateMessage' as TranslateMessage:qword
extrn '__imp_WindowFromPoint' as WindowFromPoint:qword
extrn '__imp_SetWinEventHook' as SetWinEventHook:qword
extrn '__imp_UnhookWinEvent' as UnhookWinEvent:qword

; VIEW.popup
POP_LIST  = 1                                    ; Einträge einer ComboBox
POP_MENU  = 2                                    ; Menü des Programms
POP_FIELD = 3                                    ; Kontextmenü eines Textfelds
POP_TIP   = 4                                    ; Tooltip

; Legt ein verstecktes Aufklappfenster an.
; Eingabe: owner = VIEW, kind = POP_...
; Ausgabe: rax = VIEW, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func pop_Create uses rbx rsi, owner:i, kind:l
  mov    rsi,[owner]
  cmp    [rsi+VIEW.window],0
  je     .no_owner
  fastcall obj_Create,addr win_class,sizeof.VIEW
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    rax,[rsi+VIEW.parent]                   ; so meldet EventWindow() das richtige Fenster
  mov    [rbx+VIEW.parent],rax
  mov    eax,[rsi+VIEW.dpi]
  mov    [rbx+VIEW.dpi],eax
  mov    eax,[rsi+VIEW.screen]
  mov    [rbx+VIEW.screen],eax
  mov    eax,[rsi+VIEW.zoom]
  mov    [rbx+VIEW.zoom],eax
  mov    eax,[kind]
  mov    [rbx+VIEW.popup],eax
  mov    [rbx+VIEW.owner],rsi
  mov    rax,[rsi+VIEW.popups]
  mov    [rbx+VIEW.sibling],rax
  mov    [rsi+VIEW.popups],rbx
  inc    [core_busy]
  mov    rax,[rsi+VIEW.owner]                    ; der Tooltip eines Menüs gehört wie dieses dem Fenster des Programms,
  test   rax,rax                                 ; sonst zählte UIA ihn zu den Einträgen
  cmovz  rax,rsi
  invoke GetAncestor,[rax+VIEW.window],GA_ROOT
  mov    r10,rax
  invoke CreateWindowExW,WS_EX_NOACTIVATE+WS_EX_TOOLWINDOW,addr pop_class_name,0,WS_POPUP,\
         0,0,0,0,r10,0,[win_instance],0
  mov    [rbx+VIEW.window],rax
  fastcall obj_Leave
  mov    rax,[rbx+VIEW.window]
  test   rax,rax
  jz     .no_window
  invoke SetWindowLongPtrW,rax,GWLP_USERDATA,[rbx+OBJECT.handle]
  mov    rax,rbx
  ret
.no_window:
  fastcall obj_Free,[rbx+OBJECT.handle]
.no_owner:
  fastcall core_Fail,AUI_ERROR_SYSTEM
.failed:
  ret
endp

; Von win_Destroy aufgerufen: hängt ein Aufklappfenster aus und gibt die einer View frei.
; Zerstört: flüchtige Register
func pop_Leave uses rbx, view:i
  mov    rbx,[view]
  fastcall pop_CloseFrom,rbx
  mov    rax,[rbx+VIEW.entry]                    ; ein Untermenü meldet sich bei seinem Eintrag ab
  test   rax,rax
  jz     .no_entry
  mov    [rax+MNUITEM.sub],0
  mov    [rbx+VIEW.entry],0
.no_entry:
  mov    rcx,[rbx+VIEW.owner]
  test   rcx,rcx
  jz     .free
  add    rcx,VIEW.popups                         ; rcx = Adresse des Zeigers auf den nächsten
.search:
  mov    rax,[rcx]
  test   rax,rax
  jz     .free
  cmp    rax,rbx
  je     .found
  lea    rcx,[rax+VIEW.sibling]
  jmp    .search
.found:
  mov    rax,[rbx+VIEW.sibling]
  mov    [rcx],rax
  mov    [rbx+VIEW.owner],0
.free:
  mov    rax,[rbx+VIEW.popups]
  test   rax,rax
  jz     .done
  fastcall obj_Free,[rax+OBJECT.handle]          ; hängt sich dabei hier aus
  jmp    .free
.done:
  ret
endp

; Sucht den Platz für ein Untermenü: rechts neben dem Rechteck, sonst links, immer ganz auf dessen
; Bildschirm. Eingabe und Ausgabe wie pop_Place, zerstört: flüchtige Register
func pop_PlaceBeside uses rbx, anchor:i, width:l, height:l
  locals
    .info MONITORINFO
  endl
  mov    rbx,[anchor]
  invoke MonitorFromRect,rbx,MONITOR_DEFAULTTONEAREST
  mov    [.info.cbSize],sizeof.MONITORINFO
  invoke GetMonitorInfoW,rax,addr .info
  test   eax,eax
  jnz    .area
  mov    eax,[rbx+RECT.right]
  mov    edx,[rbx+RECT.top]
  ret
.area:
  mov    eax,[rbx+RECT.right]
  mov    ecx,[.info.rcWork.right]
  sub    ecx,[width]                             ; ecx = am weitesten rechts
  cmp    eax,ecx
  jle    .horizontal
  mov    eax,[rbx+RECT.left]
  sub    eax,[width]
  cmp    eax,[.info.rcWork.left]
  cmovl  eax,ecx                                 ; weder noch
  cmp    eax,[.info.rcWork.left]
  cmovl  eax,[.info.rcWork.left]
.horizontal:
  mov    edx,[.info.rcWork.bottom]
  sub    edx,[height]
  cmp    edx,[rbx+RECT.top]
  cmovg  edx,[rbx+RECT.top]
  cmp    edx,[.info.rcWork.top]
  cmovl  edx,[.info.rcWork.top]
  ret
endp

; Sucht ein Aufklappfenster einer View.
; Ausgabe: rax = VIEW oder 0, zerstört: nichts weiter
func pop_Find, view:i, kind:l
  mov    rax,[rcx+VIEW.popups]
.next:
  test   rax,rax
  jz     .done
  cmp    [rax+VIEW.popup],edx
  je     .done
  mov    rax,[rax+VIEW.sibling]
  jmp    .next
.done:
  ret
endp

; Rechteck eines Controls auf dem Bildschirm.
; Eingabe: rect = RECT für das Ergebnis, zerstört: flüchtige Register
func pop_Anchor uses rbx, widget:i, rect:i
  mov    rbx,[widget]
  mov    rdx,[rect]
  movups xmm0,dqword [rbx+WIDGET.rect]
  movups dqword [rdx],xmm0
  mov    rax,[rbx+WIDGET.view]
  mov    rbx,[rax+VIEW.window]
  invoke ClientToScreen,rbx,rdx
  mov    rdx,[rect]
  add    rdx,RECT.right
  invoke ClientToScreen,rbx,rdx
  ret
endp

; Sucht den Platz: unter dem Rechteck, sonst darüber, immer ganz auf dessen Bildschirm.
; Eingabe: anchor = RECT, alles in Pixeln des Bildschirms
; Ausgabe: eax = x, edx = y, zerstört: flüchtige Register
func pop_Place uses rbx, anchor:i, width:l, height:l
  locals
    .info MONITORINFO
  endl
  mov    rbx,[anchor]
  invoke MonitorFromRect,rbx,MONITOR_DEFAULTTONEAREST
  mov    [.info.cbSize],sizeof.MONITORINFO
  invoke GetMonitorInfoW,rax,addr .info
  test   eax,eax
  jnz    .area
  mov    eax,[rbx+RECT.left]                     ; dann bleibt es ungeprüft darunter
  mov    edx,[rbx+RECT.bottom]
  ret
.area:
  mov    edx,[rbx+RECT.bottom]
  mov    ecx,[.info.rcWork.bottom]
  sub    ecx,[height]                            ; ecx = tiefste mögliche Oberkante
  cmp    edx,ecx
  jle    .vertical
  mov    eax,[rbx+RECT.top]
  sub    eax,[height]
  cmp    eax,[.info.rcWork.top]
  cmovge edx,eax
  jge    .vertical
  mov    edx,ecx                                 ; weder noch
.vertical:
  cmp    edx,[.info.rcWork.top]
  cmovl  edx,[.info.rcWork.top]
  mov    eax,[.info.rcWork.right]
  sub    eax,[width]
  cmp    eax,[rbx+RECT.left]
  cmovg  eax,[rbx+RECT.left]
  cmp    eax,[.info.rcWork.left]
  cmovl  eax,[.info.rcWork.left]
  ret
endp

; Zeigt ein Aufklappfenster an seinem Platz, ohne es zu aktivieren. Zerstört: flüchtige Register
func pop_Show, view:i, anchor:i, width:l, height:l
  fastcall pop_Place,[anchor],[width],[height]
  mov    r8d,edx
  fastcall pop_ShowAt,[view],eax,r8d,[width],[height]
  ret
endp

; Wie pop_Show mit festem Platz, zerstört: flüchtige Register
func pop_ShowAt uses rbx, view:i, x:l, y:l, width:l, height:l
  mov    rbx,[view]
  mov    [rbx+VIEW.tracking],0
  fastcall win_SetHover,rbx,0
  invoke SetWindowPos,[rbx+VIEW.window],0,[x],[y],[width],[height],\
         SWP_NOACTIVATE+SWP_NOOWNERZORDER+SWP_SHOWWINDOW
  invoke InvalidateRect,[rbx+VIEW.window],0,0
  ret
endp

; Öffnet ein Aufklappfenster und schließt alle vorigen.
; Eingabe: owner = Control, zu dem es gehört, oder 0; anchor = RECT, neben dem es erscheint; width und
; height in Pixeln. Zerstört: flüchtige Register
func pop_Open uses rbx, view:i, owner:i, anchor:i, width:l, height:l
  fastcall pop_Close
  mov    rbx,[view]
  mov    rcx,[rbx+VIEW.owner]
  fastcall tip_Hide,rcx
  mov    [rbx+VIEW.below],0
  mov    [pop_view],rbx
  mov    [pop_apps],0
  mov    [pop_moved],0
  mov    rax,[owner]
  mov    [pop_owner],rax
  invoke GetCursorPos,addr pop_mouse             ; erst wenn sich die Maus bewegt, zählt sie. Bei einem
                                                 ; Fehler zählt schon die erste Meldung
  fastcall pop_Show,rbx,[anchor],[width],[height]
  invoke SetWindowsHookExW,WH_GETMESSAGE,addr pop_HookProc,0,[core_thread]
  mov    [pop_hook],rax
  test   rax,rax
  jz     .no_hook
  inc    [mem_count]
.no_hook:
  fastcall pop_Watch
  fastcall acc_NotePopup,rbx,[pop_owner],1
  ret
endp

; Öffnet ein Untermenü über dem obersten Fenster. Eingabe wie pop_Open, zerstört: flüchtige Register
func pop_Push uses rbx, view:i, anchor:i, width:l, height:l
  mov    rbx,[view]
  fastcall tip_Hide,[pop_view]
  mov    rax,[pop_view]
  mov    [rbx+VIEW.below],rax
  mov    [pop_view],rbx
  invoke GetCursorPos,addr pop_mouse
  fastcall pop_PlaceBeside,[anchor],[width],[height]
  mov    r8d,edx
  fastcall pop_ShowAt,rbx,eax,r8d,[width],[height]
  fastcall acc_NotePopup,rbx,0,1
  ret
endp

; Lässt sich melden, wenn ein anderes Fenster in den Vordergrund kommt. Zerstört: flüchtige Register
func pop_Watch
  cmp    [pop_watch],0
  jne    .done
  invoke SetWinEventHook,EVENT_SYSTEM_FOREGROUND,EVENT_SYSTEM_FOREGROUND,0,addr pop_OnForeground,0,0,\
         WINEVENT_OUTOFCONTEXT
  mov    [pop_watch],rax
  test   rax,rax
  jz     .done
  inc    [mem_count]
.done:
  ret
endp

; Bestellt das ab, wenn es niemand mehr braucht. Zerstört: flüchtige Register
func pop_Unwatch
  mov    rax,[pop_view]
  or     rax,[mbr_mark]
  jnz    .done
  cmp    [mbr_armed],0
  jne    .done
  cmp    [pop_watch],0
  je     .done
  invoke UnhookWinEvent,[pop_watch]
  mov    [pop_watch],0
  test   eax,eax
  jz     .done                                   ; bleibt gezählt, Shutdown meldet es
  dec    [mem_count]
.done:
  ret
endp

; Ist ein Aufklappfenster offen, auch unter einem anderen? Eingabe: view = VIEW oder 0
; Ausgabe: eax = 1 oder 0, zerstört: rdx
func pop_IsOpen, view:i
  xor    eax,eax
  mov    rdx,[pop_view]
.next:
  test   rdx,rdx
  jz     .done
  cmp    rdx,rcx
  je     .yes
  mov    rdx,[rdx+VIEW.below]
  jmp    .next
.yes:
  mov    eax,1
.done:
  ret
endp

; Schließt das oberste Aufklappfenster. Zerstört: flüchtige Register
func pop_Pop uses rbx rsi
  mov    rbx,[pop_view]
  xor    esi,esi
  mov    rax,[rbx+VIEW.below]
  mov    [rbx+VIEW.below],0
  mov    [pop_view],rax
  test   rax,rax
  jnz    .hide
  mov    rsi,[pop_owner]
  mov    [pop_owner],0
  cmp    [pop_hook],0
  je     .no_hook
  invoke UnhookWindowsHookEx,[pop_hook]
  mov    [pop_hook],0
  test   eax,eax
  jz     .no_hook                                ; bleibt gezählt, Shutdown meldet es
  dec    [mem_count]
.no_hook:
  fastcall pop_Unwatch
.hide:
  fastcall tip_Hide,rbx
  fastcall mnu_StopWaiting,rbx
  fastcall mnu_StopRolling,rbx
  cmp    [rbx+VIEW.capture],0
  je     .released
  fastcall win_CancelCapture,rbx
  invoke ReleaseCapture
.released:
  invoke ShowWindow,[rbx+VIEW.window],SW_HIDE
  fastcall acc_NotePopup,rbx,rsi,0
  ret
endp

; Eine Taste oder ein Klick: In keinem offenen Menü ist mehr ein Tooltip zu sehen. Zerstört: flüchtige Register
func pop_Quiet uses rbx
  mov    rbx,[pop_view]
.next:
  test   rbx,rbx
  jz     .done
  fastcall tip_Dismiss,rbx
  mov    rbx,[rbx+VIEW.below]
  jmp    .next
.done:
  ret
endp

; Schließt alles, was aufgeklappt ist, und verlässt die Menüleiste. Zerstört: flüchtige Register
func pop_Close
.next:
  cmp    [pop_view],0
  je     .closed
  fastcall pop_Pop
  jmp    .next
.closed:
  fastcall mbr_End
  ret
endp

; Schließt ein Aufklappfenster und alle darüber, wenn es offen ist. Zerstört: flüchtige Register
func pop_CloseFrom uses rbx, view:i
  mov    rbx,[view]
  fastcall pop_IsOpen,rbx
  test   eax,eax
  jz     .done
  cmp    [rbx+VIEW.below],0
  je     .all
.next:
  fastcall pop_IsOpen,rbx
  test   eax,eax
  jz     .done
  fastcall pop_Pop
  jmp    .next
.all:
  fastcall pop_Close
.done:
  ret
endp

; Schließt alle Untermenüs eines offenen Menüs. Zerstört: flüchtige Register
func pop_CloseAbove uses rbx, view:i
  mov    rbx,[view]
.next:
  mov    rax,[pop_view]
  test   rax,rax
  jz     .done
  cmp    rax,rbx
  je     .done
  fastcall pop_Pop
  jmp    .next
.done:
  ret
endp

; Schließt es, wenn es zu dieser View gehört. Zerstört: flüchtige Register
func pop_CloseOf, view:i
  mov    rax,[pop_view]
  test   rax,rax
  jz     .done
  cmp    [rax+VIEW.owner],rcx
  jne    .done
  fastcall pop_Close
.done:
  ret
endp

; Ein Fenster ist in den Vordergrund gekommen. Windows ruft dies beim Abholen einer Nachricht auf. Ist es die View,
; zu der das Aufgeklappte gehört, war es ein Hilfsmittel: UIA aktiviert sie, bevor es dort den Fokus setzt.
func pop_OnForeground, hook:i, event:l, window:i, object:l, child:l, thread:l, time:l
  mov    rax,[pop_view]
  test   rax,rax
  jz     .bar
  mov    rax,[rax+VIEW.owner]
  jmp    .compare
.bar:
  mov    rax,[mbr_mark]
  test   rax,rax
  jz     .close
  mov    rax,[rax+WIDGET.view]
.compare:
  mov    rcx,[window]
  cmp    [rax+VIEW.window],rcx
  je     .done
.close:
  mov    [mbr_armed],0
  fastcall pop_Close
.done:
  ret
endp

func pop_HookProc uses rbx, code:l, removed:i, message:i
  cmp    [code],HC_ACTION
  jne    .next
  test   [removed],PM_REMOVE
  jz     .next
  cmp    [pop_view],0
  je     .next
  mov    ebx,[core_error_ui]                     ; siehe win_Proc
  fastcall pop_Filter,[message]
  mov    [core_error_ui],ebx
.next:
  invoke CallNextHookEx,0,[code],[removed],[message]
  ret
endp

; Eine Nachricht für irgendein Fenster des Programms, während etwas aufgeklappt ist. Was hier verbraucht
; wird, kommt als WM_NULL weiter. Zerstört: flüchtige Register
func pop_Filter uses rbx rsi, message:i
  mov    rbx,[message]
  mov    rsi,[pop_view]
  mov    eax,[rbx+MSG.message]
  cmp    eax,WM_KEYDOWN
  je     .key
  cmp    eax,WM_CONTEXTMENU
  je     .context
  cmp    eax,WM_CHAR
  je     .char
  cmp    eax,WM_SYSKEYDOWN
  je     .system
  cmp    eax,WM_SYSKEYUP
  je     .released
  cmp    eax,WM_SYSCHAR
  je     .system_char
  cmp    eax,WM_MOUSEWHEEL
  je     .wheel
  cmp    eax,WM_MOUSEHWHEEL                      ; was darunter liegt, soll sich nicht bewegen
  je     .swallow
  lea    rdx,[pop_buttons]
.button:
  movzx  ecx,word [rdx]
  test   ecx,ecx
  jz     .done
  add    rdx,2
  cmp    ecx,eax
  jne    .button

  mov    rcx,[rbx+MSG.hwnd]                      ; Maustaste: daneben schließt es
  mov    rdx,rsi
.inside:
  cmp    rcx,[rdx+VIEW.window]
  je     .quiet
  mov    rdx,[rdx+VIEW.below]
  test   rdx,rdx
  jnz    .inside
  cmp    eax,WM_LBUTTONDOWN
  jne    .close
  cmp    [rsi+VIEW.popup],POP_FIELD
  je     .close
  mov    rdx,[pop_owner]
  test   rdx,rdx
  jz     .close
  mov    r8,[rdx+WIDGET.view]
  cmp    rcx,[r8+VIEW.window]
  jne    .close
  mov    r8,[rdx+OBJECT.class]                   ; in einer Liste mit Kontextmenü wählt der Klick gleich
  test   [r8+CTLCLASS.caps],CTL_LIST
  jz     .own
  cmp    [rdx+LIST.menu],0
  jne    .close
.own:
  movsx  eax,word [rbx+MSG.lParam]               ; auf seinem Control nur schließen, sonst ginge es dort
  cmp    eax,[rdx+WIDGET.rect.left]              ; gleich wieder auf
  jl     .close
  cmp    eax,[rdx+WIDGET.rect.right]
  jge    .close
  movsx  eax,word [rbx+MSG.lParam+2]
  cmp    eax,[rdx+WIDGET.rect.top]
  jl     .close
  cmp    eax,[rdx+WIDGET.rect.bottom]
  jge    .close
.close_only:
  fastcall pop_Close
  jmp    .swallow

.quiet:
  fastcall pop_Quiet
  ret

.context:                                        ; schickt Windows nach dem Loslassen der Menütaste
  cmp    [pop_apps],0
  jne    .close_only
  jmp    .swallow

.released:                                       ; Umschalt+F10 hat das Menü geöffnet: Beim Loslassen ginge Windows
  cmp    [rbx+MSG.wParam],VK_F10                 ; in sein Systemmenü und nähme dort alle Tasten an
  je     .swallow
  ret

.system:                                         ; Alt+Pfeil bekommt die ComboBox, siehe win_OnSysKey
  fastcall pop_Quiet
  mov    rax,[rbx+MSG.wParam]
  cmp    rax,VK_F10                              ; mit Umschalt öffnete es gleich wieder eins
  jne    .no_f10
  bt     dword [rbx+MSG.lParam],30               ; gehalten
  jc     .swallow
  jmp    .close_only
.no_f10:
  cmp    [rsi+VIEW.popup],POP_LIST
  je     .list_system
  bt     dword [rbx+MSG.lParam],30               ; Alt+D hat es geöffnet und wird noch gehalten
  jc     .swallow
  cmp    rax,VK_MENU
  je     .close_only
  cmp    rax,'0'                                 ; Alt+D, dann mit Alt der nächste Buchstabe
  jb     .close
  cmp    rax,VK_F1
  jb     .translate
  cmp    rax,VK_F24
  jbe    .close
.translate:
  invoke TranslateMessage,rbx
  jmp    .swallow
.list_system:
  cmp    rax,VK_MENU                             ; Alt allein ginge sonst an die Menüleiste
  je     .swallow
  cmp    rax,VK_DOWN
  je     .done
  cmp    rax,VK_UP
  je     .done
.close:
  fastcall pop_Close
.done:
  ret

.key:
  cmp    [rsi+VIEW.popup],POP_LIST
  jne    .menu_key
  fastcall cmb_PopupKey,[pop_owner],[rbx+MSG.wParam]
  jmp    .sent
.menu_key:
  fastcall pop_Quiet
  fastcall mnu_SetCues,1
  fastcall mnu_Key,rsi,[rbx+MSG.wParam]
.sent:
  test   eax,eax
  jz     .done
  cmp    [pop_view],0
  je     .swallow
  invoke TranslateMessage,rbx                    ; schickt WM_CHAR, das kommt auch hier vorbei
  jmp    .swallow
.system_char:
  cmp    [rsi+VIEW.popup],POP_LIST
  je     .done
  jmp    .menu_char
.char:
  cmp    [rsi+VIEW.popup],POP_LIST
  jne    .menu_char
  mov    rax,[pop_owner]
  fastcall lst_Type,[rax+LIST.inner],dword [rbx+MSG.wParam]
  jmp    .swallow
.menu_char:
  fastcall mnu_Char,rsi,[rbx+MSG.wParam]
.swallow:
  mov    [rbx+MSG.message],WM_NULL
  ret

.wheel:                                          ; je nach Einstellung kommt es beim Fenster mit dem Fokus an
  movsx  ecx,word [rbx+MSG.lParam]
  movsx  eax,word [rbx+MSG.lParam+2]
  shl    rax,32
  or     rcx,rax
  invoke WindowFromPoint,rcx
.under:                                          ; Liste oder Menü, auch eines unter einem Untermenü
  cmp    rax,[rsi+VIEW.window]
  je     .to_popup
  mov    rsi,[rsi+VIEW.below]
  test   rsi,rsi
  jnz    .under
  jmp    .swallow
.to_popup:
  mov    [rbx+MSG.hwnd],rax
  ret
endp

; Rechnet Pixel in logische Einheiten um, aufgerundet: So viel Platz reicht dann sicher.
; Ausgabe: eax, zerstört: rcx, rdx
func pop_Unscale, value:l, dpi:l
  movsxd rax,ecx
  mov    ecx,edx
  imul   rax,rax,WIN_DPI
  lea    rax,[rax+rcx-1]
  cqo
  idiv   rcx
  sar    rdx,63                                  ; Rest negativ: abrunden statt zur Null hin
  add    rax,rdx
  ret
endp

postpone
{
section '.data' data readable writeable align 16

pop_view  dq 0                                   ; VIEW, die gerade offen ist, bei Untermenüs die oberste
pop_owner dq 0                                   ; Control, zu dem die unterste gehört, oder 0
pop_hook  dq 0
pop_watch dq 0
pop_mouse POINT                                  ; Bildschirm, letzte Stelle der Maus
pop_atom  dd 0
pop_apps  dd 0                                   ; 1 = Menütaste wurde im offenen Menü gedrückt
pop_moved dd 0                                   ; 1 = die Maus hat sich seit dem Öffnen darin bewegt
pop_class_name du 'AsmUI_Popup',0
pop_buttons dw WM_LBUTTONDOWN,WM_RBUTTONDOWN,WM_MBUTTONDOWN,WM_XBUTTONDOWN
            dw WM_LBUTTONDBLCLK,WM_RBUTTONDBLCLK,WM_MBUTTONDBLCLK,WM_XBUTTONDBLCLK
            dw WM_NCLBUTTONDOWN,WM_NCRBUTTONDOWN,WM_NCMBUTTONDOWN,WM_NCXBUTTONDOWN
            dw WM_NCLBUTTONDBLCLK,WM_NCRBUTTONDBLCLK,WM_NCMBUTTONDBLCLK,0
}
