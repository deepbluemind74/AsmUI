; window/window.inc - die View: ein Kindfenster, das Controls zeichnet und bedient
;
; Eingaben kommen über die Fensterprozedur win_Proc, die Tabelle win_messages ordnet jeder Nachricht
; eine Funktion zu. Gezeichnet wird nur bei WM_PAINT und nur, was ungültig ist, in Streifen über
; einen Puffer fester Größe. Er gehört allen Views gemeinsam.

extrn '__imp_GetModuleHandleExW' as GetModuleHandleExW:qword
extrn '__imp_RegisterClassExW' as RegisterClassExW:qword
extrn '__imp_UnregisterClassW' as UnregisterClassW:qword
extrn '__imp_LoadCursorW' as LoadCursorW:qword
extrn '__imp_SetCursor' as SetCursor:qword
extrn '__imp_SetLastError' as SetLastError:qword
extrn '__imp_GetLastError' as GetLastError:qword
extrn '__imp_CreateWindowExW' as CreateWindowExW:qword
extrn '__imp_DestroyWindow' as DestroyWindow:qword
extrn '__imp_DefWindowProcW' as DefWindowProcW:qword
extrn '__imp_GetWindowLongPtrW' as GetWindowLongPtrW:qword
extrn '__imp_SetWindowLongPtrW' as SetWindowLongPtrW:qword
extrn '__imp_GetWindowThreadProcessId' as GetWindowThreadProcessId:qword
extrn '__imp_GetDpiForWindow' as GetDpiForWindow:qword
extrn '__imp_SetWindowPos' as SetWindowPos:qword
extrn '__imp_InvalidateRect' as InvalidateRect:qword
extrn '__imp_GetUpdateRgn' as GetUpdateRgn:qword
extrn '__imp_BeginPaint' as BeginPaint:qword
extrn '__imp_EndPaint' as EndPaint:qword
extrn '__imp_GetClientRect' as GetClientRect:qword
extrn '__imp_ScreenToClient' as ScreenToClient:qword
extrn '__imp_SetFocus' as SetFocus:qword
extrn '__imp_GetAncestor' as GetAncestor:qword
extrn '__imp_GetFocus' as GetFocus:qword
extrn '__imp_GetNextDlgTabItem' as GetNextDlgTabItem:qword
extrn '__imp_SetCapture' as SetCapture:qword
extrn '__imp_ReleaseCapture' as ReleaseCapture:qword
extrn '__imp_TrackMouseEvent' as TrackMouseEvent:qword
extrn '__imp_GetKeyState' as GetKeyState:qword
extrn '__imp_GetAsyncKeyState' as GetAsyncKeyState:qword
extrn '__imp_SetWindowsHookExW' as SetWindowsHookExW:qword
extrn '__imp_UnhookWindowsHookEx' as UnhookWindowsHookEx:qword
extrn '__imp_CallNextHookEx' as CallNextHookEx:qword
extrn '__imp_SystemParametersInfoW' as SystemParametersInfoW:qword
extrn '__imp_CreateRectRgn' as CreateRectRgn:qword
extrn '__imp_GetRegionData' as GetRegionData:qword
extrn '__imp_DeleteObject' as DeleteObject:qword
extrn '__imp_SetDIBitsToDevice' as SetDIBitsToDevice:qword

; Pixel im Puffer, 262144 sind 1 MB. Nur eine Messung setzt mit fasm -d WIN_STRIP=... einen
; anderen Wert
match =WIN_STRIP, WIN_STRIP { WIN_STRIP = 262144 }
WIN_RECTS   = 16                                 ; so viele Rechtecke werden einzeln gezeichnet
WIN_ZOOM    = 100                                ; VIEW.zoom ohne Vergrößerung
WIN_ZOOM_MIN = 25
WIN_ZOOM_MAX = 400
WIN_ZOOM_STEP = 10                               ; je Raste mit Strg+Mausrad
WIN_DPI     = 96*WIN_ZOOM                        ; VIEW.dpi, bei der eine logische Einheit ein Pixel ist
WIN_MAX     = 1 shl 26                           ; größte Koordinate in Pixeln, ab 2^27 zeichnet Windows nicht mehr
WIN_MSG_TAB = WM_USER+1                          ; Tab innerhalb der View, wParam = 1 rückwärts, dazu 2 mit Strg
WIN_TAB_TEXT = 4                                 ; oder das: Der Editor bekommt einen Tabulator
WIN_MSG_COMMAND = WM_USER+2                      ; Menü des Textfelds: wParam = Befehl, lParam = Handle
WIN_MSG_ACCESS  = WM_USER+3                      ; ein Screenreader ruft aus einem fremden Thread, siehe access.inc
WIN_MSG_NEWS    = WM_USER+4                      ; für Screenreader gibt es Neues, siehe news.inc
WIN_MSG_LETTER  = WM_USER+5                      ; Alt+Buchstabe, siehe letter.inc

struct VIEW
  base     OBJECT
  window   dq ?                                  ; 0, sobald das Fenster zerstört ist
  parent   dq ?
  first    dq ?                                  ; Controls, siehe widget.inc
  last     dq ?
  hover    dq ?                                  ; Control unter der Maus oder 0
  capture  dq ?                                  ; Control, das die Maus gebunden hat, oder 0
  focus    dq ?                                  ; Control, das den Fokus hat oder wieder bekommt
  x        dd ?                                  ; logisch, im übergeordneten Fenster
  y        dd ?
  width    dd ?
  height   dd ?
  dpi      dd ?                                  ; DPI des Bildschirms mal Prozent: So bleibt jeder Zoom genau
  active   dd ?                                  ; 1 = das Fenster hat den Tastaturfokus
  tracking dd ?                                  ; 1 = WM_MOUSELEAVE ist bestellt
  cues     dd ?                                  ; 1 = Fokus zeigen, zuletzt kam die Tastatur
  font     dq ?                                  ; von den Controls bei Bedarf angelegt, siehe
  mark     dq ?                                  ; control.inc
  closing  dd ?                                  ; 1 = die View wird gerade freigegeben
  stale    dd ?                                  ; 1 = scr_Settle hat zu tun
  settling dd ?                                  ; 1 = scr_Settle läuft
  mouse_x  dd ?                                  ; letzte Stelle der Maus, gilt bei tracking = 1
  mouse_y  dd ?
  popup    dd ?                                  ; POP_... bei einem Aufklappfenster, siehe popup.inc
  popups   dq ?                                  ; Aufklappfenster, die dieser View gehören
  sibling  dq ?                                  ; das nächste davon
  owner    dq ?                                  ; Aufklappfenster: VIEW, der es gehört
  below    dq ?                                  ; Untermenü: das Menü, über dem es gerade offen ist
  entry    dq ?                                  ; und der Eintrag, zu dem es immer gehört: MNUITEM
  waiting  dq ?                                  ; Menü: Eintrag, für den MNU_TIMER läuft, 1 = keiner, 0 = nichts
  chevron  dq ?                                  ; Pfeil der ComboBox, wie mark
  more     dq ?                                  ; und die beiden des Zahlenfelds
  less     dq ?
  side     dq ?                                  ; Pfeil für Untermenüs
  cross    dq ?                                  ; Zeichen zum Schließen eines Reiters
  band     dd ?                                  ; Menü, das scrollt: Höhe der Pfeile in Pixeln, sonst 0
  roll     dd ?                                  ; so weit ist es gescrollt, Pixel
  roll_end dd ?                                  ; und so weit geht es
  rolling  dd ?                                  ; 1 = MNU_ROLL läuft
  wheel    dd ?                                  ; Rest des Mausrads, siehe win_WheelStep
           dd ?
  tip      dq ?                                  ; Control mit Tooltip unter der Maus oder 0, siehe tip.inc
  tip_state dd ?
  news     dd ?                                  ; für Screenreader vorgemerkt, siehe news.inc
  provider dq ?                                  ; für Screenreader oder 0, siehe element.inc
  letters  dd ?                                  ; 1 = Alt+Buchstabe ist eingeschaltet, siehe letter.inc
  underline dd ?                                 ; 1 = und der Benutzer sieht die Unterstriche
  letter_next dq ?                               ; die nächste View damit
  right    dd ?                                  ; 1 = capture gilt der rechten Maustaste, siehe win_OnRightDown
  landmark dd ?                                  ; AUI_LANDMARK_...
  fades    dq ?                                  ; laufende Übergänge der Controls: FADE, siehe fade.inc
  middle   dq ?                                  ; Handle des Reiters, auf dem die mittlere Taste gedrückt wurde, oder 0
  drop     dq ?                                  ; IDropTarget des Fensters oder 0, siehe drag.inc
  drops    dd ?                                  ; AUI_DROP_...: nimmt sie selbst an
  screen   dd ?                                  ; DPI des Bildschirms, nach ihr richten sich Lage und Größe der View
  zoom     dd ?                                  ; Prozent, ein Aufklappfenster hat dieselben Werte
  zooming  dd ?                                  ; 1 = Strg+Mausrad ändert zoom, siehe ViewEnableZoom
  zoom_rest dd ?                                 ; Rest des Mausrads dabei, siehe win_WheelStep
  submits  dd ?                                  ; 1 = die Eingabetaste meldet sich, siehe ViewEnableSubmit
  known    dq ?                                  ; Handle des Controls, bei dem das Programm die Tastatur vermutet, siehe
                                                 ; win_NoteFocus
  tells    dd ?                                  ; 1 = ein Wechsel des Fokus meldet sich, siehe ViewEnableFocus
  lent     dd ?                                  ; 1 = das Fenster bekam den Fokus, ohne dass jemand ein Control nannte
  held     dq ?                                  ; Handle des Controls, das der Benutzer noch nicht verlassen hat, sonst 0
  leaves   dd ?                                  ; 1 = das Verlassen meldet sich, siehe ViewEnableLeave
           dd ?
ends

; --- Öffentlich ---

; Legt eine View in einem Fenster oder Container des Programms an.
; Eingabe: parent = WindowID() oder GadgetID(), x bis height wie bei einem Gadget
; Ausgabe: Handle, bei Fehler 0
api ViewCreate:i uses rbx rsi rdi, parent:i, x:l, y:l, width:l, height:l
  locals
    .box RECT
  endl
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  invoke GetWindowThreadProcessId,[parent],0
  test   eax,eax
  jz     .no_window
  cmp    eax,[core_thread]
  jne    .wrong_thread
  fastcall win_Start
  test   eax,eax
  jz     .failed
  fastcall obj_Create,addr win_class,sizeof.VIEW
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    rax,[parent]
  mov    [rbx+VIEW.parent],rax
  invoke GetDpiForWindow,[parent]
  mov    [rbx+VIEW.screen],eax
  mov    [rbx+VIEW.zoom],WIN_ZOOM
  imul   eax,eax,WIN_ZOOM
  mov    [rbx+VIEW.dpi],eax
  fastcall win_SetBox,rbx,[x],[y],[width],[height]
  fastcall win_GetBox,rbx,addr .box
  inc    [core_busy]                             ; das Elternfenster erfährt davon, siehe Shutdown
  invoke CreateWindowExW,0,addr win_class_name,0,WS_CHILD+WS_VISIBLE+WS_CLIPSIBLINGS,\
         [.box.left],[.box.top],[.box.right],[.box.bottom],[parent],0,[win_instance],0
  mov    [rbx+VIEW.window],rax
  fastcall obj_Leave
  mov    rax,[rbx+VIEW.window]
  test   rax,rax
  jz     .no_view
  invoke SetWindowLongPtrW,rax,GWLP_USERDATA,[rbx+OBJECT.handle]
  fastcall ime_Enable,rbx,0
  mov    rax,[rbx+OBJECT.handle]
  ret
.no_window:
  fastcall core_Fail,AUI_ERROR_INVALID_WINDOW
  ret
.wrong_thread:
  fastcall core_Fail,AUI_ERROR_WRONG_THREAD
  ret
.no_view:
  fastcall obj_Free,[rbx+OBJECT.handle]
  fastcall core_Fail,AUI_ERROR_SYSTEM
.failed:
  ret
endp

; Ändert Lage und Größe, Werte wie bei ViewCreate.
; Ausgabe: 1, bei Fehler 0
api ViewResize:l uses rbx, view:i, x:l, y:l, width:l, height:l
  fastcall win_Get,[view]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall pop_CloseOf,rbx                       ; es säße sonst an der alten Stelle
  fastcall win_SetBox,rbx,[x],[y],[width],[height]
  fastcall lay_FillAll,rbx
  fastcall win_Place,rbx
.failed:
  ret
endp

; Vergrößert oder verkleinert alles in einer View: Controls, Schrift, Bilder und Abstände. Menüs, Tooltips und
; Aufklappfenster der View gehen mit. Lage und Größe der View selbst ändern sich nicht, und alle anderen Maße im Programm
; bleiben, wie sie sind: Ein Button mit der Breite 120 ist bei 200 % doppelt so breit zu sehen, hat aber weiter die Breite
; 120. Eine View, die 800 breit ist, zeigt dann nur noch 400 Einheiten; LayoutFill ordnet ihren Inhalt darin neu an.
; Offene Menüs und Klapplisten der View schließen sich dabei.
; Eingabe: percent = 25 bis 400, am Anfang 100; darunter und darüber wird begrenzt
; Ausgabe: 1, bei Fehler 0
api ViewSetZoom:l uses rbx, view:i, percent:l
  fastcall win_Get,[view]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall win_SetZoom,rbx,[percent]
  mov    eax,1
.failed:
  ret
endp

; Lässt den Benutzer den Zoom der View mit Strg+Mausrad ändern (on <> 0), am Anfang ist es aus. Eine Raste ändert ihn um
; 10 Prozent, die Grenzen sind die von ViewSetZoom. Danach kommt #Event_Zoom mit der View in EventData(), dort ordnet das
; Programm neu an, was nicht in einem Layout liegt. Es gilt überall in der View, auch über einem eigenen Control.
; Ausgeschaltet bekommt das Fenster des Programms #WM_MOUSEWHEEL.
; Ausgabe: 1, bei Fehler 0
api ViewEnableZoom:l, view:i, on:l
  fastcall win_Get,[view]
  test   rax,rax
  jz     .failed
  xor    ecx,ecx
  cmp    [on],0
  setne  cl
  mov    [rax+VIEW.zooming],ecx
  mov    [rax+VIEW.zoom_rest],0
  mov    eax,1
.failed:
  ret
endp

; Ausgabe: Zoom der View in Prozent, bei Fehler 0
api ViewGetZoom:l, view:i
  fastcall win_Get,[view]
  test   rax,rax
  jz     .failed
  mov    eax,[rax+VIEW.zoom]
.failed:
  ret
endp

; Sagt, welches Control der View gerade die Tastatur hat. Ob es sie durch Klick, Tab oder ControlFocus bekam, ist gleich.
; Bei Reitern ist es das Handle aus TabsCreate, ein Control auf einer Seite nennt sich selbst. Hat ein Gadget, eine andere
; View oder ein anderes Programm die Tastatur, ist es 0. Wechselt der Benutzer selbst das Control, meldet das auf Wunsch
; #Event_Focus, siehe ViewEnableFocus. Wer um ein Feld ohne Rahmen einen eigenen zeichnet, will auch wissen, wann es die
; Tastatur verliert: Er fragt in einem Timer nach und zeichnet nur bei einer Änderung neu.
; Ausgabe: Handle des Controls, 0 = keines, auch bei Fehler
api ViewGetFocus:i, view:i
  fastcall win_Get,[view]
  test   rax,rax
  jz     .failed
  cmp    [rax+VIEW.active],0                     ; VIEW.focus bleibt auch ohne Tastatur stehen, siehe win_OnKillFocus
  je     .none
  fastcall win_FocusOwner,rax
  test   rax,rax
  jz     .failed
  mov    rax,[rax+OBJECT.handle]
  ret
.none:
  xor    eax,eax
.failed:
  ret
endp

; Meldet die Eingabetaste in Textfeldern und Zahlenfeldern der View mit #Event_Submit (on <> 0), am Anfang ist es aus.
; EventData() ist das Feld. Das Ereignis kommt einmal je Tastendruck, auch wenn der Benutzer die Taste hält. Ein Zahlenfeld
; übernimmt vorher die getippte Zahl; ändert sich dabei sein Wert, kommt #Event_Change zuerst. Im Editor bleibt die
; Eingabetaste eine neue Zeile. Hat das Fenster mit AddKeyboardShortcut selbst ein Kürzel für sie, geht das vor.
; Ausgabe: 1, bei Fehler 0
api ViewEnableSubmit:l, view:i, on:l
  fastcall win_Get,[view]
  test   rax,rax
  jz     .failed
  xor    ecx,ecx
  cmp    [on],0
  setne  cl
  mov    [rax+VIEW.submits],ecx
  mov    eax,1
.failed:
  ret
endp

; Meldet mit #Event_Focus, wenn der Benutzer in der View zu einem anderen Control wechselt (on <> 0), am Anfang ist es aus.
; Das geht mit Klick, Tab, Pfeiltasten, Alt+Buchstabe oder einem Screenreader. EventData() ist das neue Control, bei Reitern
; das Handle aus TabsCreate. Nach ControlFocus kommt nichts, auch nicht, wenn das Programm das Control mit dem Fokus versteckt,
; sperrt oder freigibt, und nicht, wenn das Fenster wieder nach vorn kommt. Geht der Benutzer zu einem Gadget, meldet
; das PureBasic; kommt er von dort zurück, meldet sich auch dasselbe Control wieder.
; Ausgabe: 1, bei Fehler 0
api ViewEnableFocus:l, view:i, on:l
  fastcall win_Get,[view]
  test   rax,rax
  jz     .failed
  xor    ecx,ecx
  cmp    [on],0
  setne  cl
  mov    [rax+VIEW.tells],ecx
  mov    eax,1
.failed:
  ret
endp

; Meldet mit #Event_Leave, wenn der Benutzer in der View ein Control verlässt (on <> 0), am Anfang ist es aus. So lässt sich eine
; Eingabe prüfen, sobald er damit fertig ist. EventData() ist das verlassene Control, bei Reitern das Handle aus TabsCreate.
; Es kommt beim Wechsel zu einem anderen Control, zu einem Gadget und zu einer anderen View im selben Fenster, nicht beim
; Wechsel in ein anderes Fenster, einen Dialog oder ein anderes Programm. Nach ControlFocus kommt nichts, auch nicht, wenn das
; Programm das Control versteckt, sperrt oder freigibt. Gibt es mit SetActiveGadget einem Gadget den Fokus, meldet sich auch das.
; Ausgabe: 1, bei Fehler 0
api ViewEnableLeave:l, view:i, on:l
  fastcall win_Get,[view]
  test   rax,rax
  jz     .failed
  xor    ecx,ecx
  cmp    [on],0
  setne  cl
  mov    [rax+VIEW.leaves],ecx
  mov    eax,1
.failed:
  ret
endp

; Fensterhandle der View für eigene Windows-Aufrufe. Bei einem Scrollbereich ist es das seiner View.
; Ausgabe: HWND, bei Fehler 0
api ViewWindow:i, view:i
  fastcall wgt_Host,[view]
  test   rax,rax
  jz     .failed
  mov    rax,[rax+VIEW.window]
.failed:
  ret
endp

; Gibt eine View mit allen Controls oder ein einzelnes Control frei. Schließt das Programm das
; Fenster, werden seine Views von selbst frei.
; Ausgabe: 1, bei Fehler 0
api ObjectFree:l, handle:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall obj_Free,[handle]
.failed:
  ret
endp

; --- Fensterklasse und Puffer ---

; Registriert beide Fensterklassen beim ersten Gebrauch. Sie gehören dem Modul, in dem dieser Code
; liegt: Programm und DLL können AsmUI so gleichzeitig benutzen.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func win_Start
  cmp    [win_atom],0
  jne    .popup
  invoke GetModuleHandleExW,GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS+GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,\
         addr win_Proc,addr win_instance
  test   eax,eax
  jz     .failed
  fastcall win_Register,addr win_class_name,0,addr win_Proc
  mov    [win_atom],eax
  test   eax,eax
  jz     .failed
  fastcall thm_Read
  fastcall thm_Apply
.popup:
  cmp    [pop_atom],0
  jne    .ready
  fastcall win_Register,addr pop_class_name,CS_DROPSHADOW,addr win_Proc
  mov    [pop_atom],eax
  test   eax,eax
  jz     .failed
.ready:
  mov    eax,1
  ret
.failed:
  fastcall core_Fail,AUI_ERROR_SYSTEM
  ret
endp

; Ausgabe: eax = Atom der Fensterklasse, bei Fehler 0, zerstört: flüchtige Register
func win_Register, name:i, style:l, proc:i
  locals
    .class WNDCLASSEXW
  endl
  invoke LoadCursorW,0,IDC_ARROW
  mov    [.class.hCursor],rax
  mov    [.class.cbSize],sizeof.WNDCLASSEXW
  mov    eax,[style]
  mov    [.class.style],eax
  mov    rax,[proc]
  mov    [.class.lpfnWndProc],rax
  mov    [.class.cbClsExtra],0
  mov    [.class.cbWndExtra],0
  mov    rax,[win_instance]
  mov    [.class.hInstance],rax
  mov    [.class.hIcon],0
  mov    [.class.hbrBackground],0
  mov    [.class.lpszMenuName],0
  mov    rax,[name]
  mov    [.class.lpszClassName],rax
  mov    [.class.hIconSm],0
  invoke RegisterClassExW,addr .class
  test   eax,eax
  jz     .done
  inc    [mem_count]
.done:
  ret
endp

; Gibt eine Fensterklasse frei. Eingabe: atom = Speicherstelle des Atoms, zerstört: flüchtige Register
func win_Unregister, name:i, atom:i
  mov    rdx,[atom]
  cmp    dword [rdx],0
  je     .done
  mov    dword [rdx],0
  invoke UnregisterClassW,[name],[win_instance]
  test   eax,eax
  jz     .done                                   ; bleibt gezählt, Shutdown meldet es
  dec    [mem_count]
.done:
  ret
endp

; Gibt Klassen und Puffer frei und stellt das helle Design wieder her (Shutdown), die Views sind dann schon weg.
; Zerstört: flüchtige Register
func win_Stop
  fastcall mem_Free,[win_buffer]
  mov    [win_buffer],0
  mov    [fad_on],0
  fastcall drg_Forget
  fastcall thm_Stop
  fastcall win_Unregister,addr pop_class_name,addr pop_atom
  fastcall win_Unregister,addr win_class_name,addr win_atom
  ret
endp

; --- View ---

; core_Enter und Handle prüfen. Aufklappfenster zählen nicht als View.
; Ausgabe: rax = VIEW, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func win_Get, view:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall obj_Get,[view],addr win_class
  test   rax,rax
  jz     .failed
  cmp    [rax+VIEW.popup],0
  je     .failed
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; OBJCLASS.destroy der View. Zerstört: flüchtige Register
func win_Destroy uses rbx, view:i
  mov    rbx,[view]
  mov    [rbx+VIEW.closing],1
  mov    [rbx+VIEW.active],0
  mov    [rbx+VIEW.hover],0
  mov    [rbx+VIEW.capture],0
  mov    [rbx+VIEW.focus],0
  fastcall win_Unhook,rbx
  fastcall drg_Revoke,rbx
  fastcall ltr_Leave,rbx
  fastcall tip_Hide,rbx
  fastcall pop_Leave,rbx
.next:
  mov    rax,[rbx+VIEW.first]
  test   rax,rax
  jz     .no_widgets
  cmp    [rax+OBJECT.handle],0
  je     .leaving
  fastcall obj_Free,[rax+OBJECT.handle]
  jmp    .next
.leaving:                                        ; verschwindet gerade selbst, wgt_Destroy läuft weiter außen
  mov    rdx,[rax+WIDGET.next]
  mov    [rbx+VIEW.first],rdx
  mov    [rax+WIDGET.prev],rax                   ; hängt sich dort nur noch bei sich selbst aus
  test   rdx,rdx
  jz     .next
  mov    [rdx+WIDGET.prev],0
  jmp    .next
.no_widgets:
  fastcall ctl_ViewReset,rbx
  cmp    [rbx+VIEW.window],0
  je     .done
  fastcall acc_Leave,rbx
  invoke SetWindowLongPtrW,[rbx+VIEW.window],GWLP_USERDATA,0
  invoke DestroyWindow,[rbx+VIEW.window]
.done:
  ret
endp

; Merkt sich die logische Lage, negative Größen werden 0. Zerstört: flüchtige Register
func win_SetBox, view:i, x:l, y:l, width:l, height:l
  mov    rcx,[view]
  xor    edx,edx
  mov    eax,[x]
  mov    [rcx+VIEW.x],eax
  mov    eax,[y]
  mov    [rcx+VIEW.y],eax
  mov    eax,[width]
  test   eax,eax
  cmovs  eax,edx
  mov    [rcx+VIEW.width],eax
  mov    eax,[height]
  test   eax,eax
  cmovs  eax,edx
  mov    [rcx+VIEW.height],eax
  ret
endp

; Rechnet die logische Lage in Pixel um: x, y, Breite, Höhe. Der Zoom gilt nur für den Inhalt. Zerstört: flüchtige Register
func win_GetBox uses rbx rsi rdi, view:i, box:i
  mov    rbx,[view]
  mov    rdi,[box]
  xor    esi,esi
.value:
  movsxd rcx,dword [rbx+rsi*4+VIEW.x]
  imul   edx,[rbx+VIEW.screen],WIN_ZOOM
  fastcall win_Scale,rcx,edx
  mov    [rdi+rsi*4],eax
  inc    esi
  cmp    esi,4
  jb     .value
  ret
endp

; So viele logische Einheiten passen bei ihrem Zoom in eine View, abgerundet: Am Rand wird nichts abgeschnitten.
; Eingabe: axis = 0 Breite, 1 Höhe, Ausgabe: eax, zerstört: rcx, rdx
func win_Room, view:i, axis:l
  mov    edx,edx
  mov    eax,[rcx+rdx*4+VIEW.width]
  imul   rax,rax,WIN_ZOOM
  mov    ecx,[rcx+VIEW.zoom]
  xor    edx,edx
  div    rcx
  mov    ecx,7FFFFFFFh
  cmp    rax,rcx
  cmova  rax,rcx
  ret
endp
assert VIEW.height = VIEW.width+4

; Setzt das Fenster an seine Stelle.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func win_Place, view:i
  locals
    .box RECT
  endl
  fastcall win_GetBox,[view],addr .box
  mov    rax,[view]
  invoke SetWindowPos,[rax+VIEW.window],0,[.box.left],[.box.top],[.box.right],[.box.bottom],\
         SWP_NOZORDER+SWP_NOACTIVATE
  test   eax,eax
  jz     .failed
  mov    eax,1
  ret
.failed:
  fastcall core_Fail,AUI_ERROR_SYSTEM
  ret
endp

; Rechnet logische Einheiten in Pixel um, gerundet und auf WIN_MAX begrenzt. Eingabe: dpi wie VIEW.dpi
; Ausgabe: eax, zerstört: rcx, rdx, r8
func win_Scale, value:i, dpi:l
  mov    eax,edx
  imul   rax,rcx
  add    rax,WIN_DPI/2
  mov    ecx,WIN_DPI
  cqo
  idiv   rcx
  sar    rdx,63                                  ; Rest negativ: abrunden statt zur Null hin
  add    rax,rdx
  mov    ecx,WIN_MAX
  cmp    rax,rcx
  cmovg  rax,rcx
  neg    rcx
  cmp    rax,rcx
  cmovl  rax,rcx
  ret
endp

; Stellt ein Aufklappfenster auf Skalierung und Zoom einer View um, wenn es nötig ist. Zerstört: flüchtige Register
func win_SyncDpi, popup:i, view:i
  mov    eax,[rdx+VIEW.dpi]
  cmp    [rcx+VIEW.dpi],eax
  je     .done
  mov    r8d,[rdx+VIEW.zoom]
  mov    edx,[rdx+VIEW.screen]
  fastcall win_SetDpi,rcx,edx,r8d
.done:
  ret
endp

; Der Kern von ViewSetZoom. Ausgabe: eax = 1, wenn sich etwas geändert hat, sonst 0, zerstört: flüchtige Register
func win_SetZoom uses rbx, view:i, percent:l
  mov    rbx,[view]
  mov    eax,[percent]
  mov    ecx,WIN_ZOOM_MIN
  cmp    eax,ecx
  cmovl  eax,ecx
  mov    ecx,WIN_ZOOM_MAX
  cmp    eax,ecx
  cmovg  eax,ecx
  cmp    eax,[rbx+VIEW.zoom]
  je     .same
  fastcall win_SetDpi,rbx,[rbx+VIEW.screen],eax
  fastcall lay_FillAll,rbx
  fastcall win_Rehover,rbx                       ; unter der Maus liegt jetzt etwas anderes
  mov    eax,1
  ret
.same:
  xor    eax,eax
  ret
endp

; Stellt View und Controls auf eine andere Skalierung um.
; Eingabe: screen = DPI des Bildschirms, zoom = Prozent, zerstört: flüchtige Register
func win_SetDpi uses rbx rsi, view:i, screen:l, zoom:l
  mov    rbx,[view]
  fastcall tip_Hide,rbx
  fastcall pop_CloseOf,rbx
  mov    eax,[screen]
  mov    [rbx+VIEW.screen],eax
  mov    ecx,[zoom]
  mov    [rbx+VIEW.zoom],ecx
  imul   eax,ecx
  mov    [rbx+VIEW.dpi],eax
  fastcall ctl_ViewReset,rbx
  cmp    [rbx+VIEW.popup],0                      ; pop_Open bestimmt Lage und Größe
  jne    .placed
  fastcall win_Place,rbx
.placed:
  mov    rsi,[rbx+VIEW.first]
.next:
  test   rsi,rsi
  jz     .done
  cmp    [rsi+WIDGET.area],0                     ; um den Inhalt kümmert sich der Scrollbereich
  jne    .step
  fastcall wgt_Layout,rsi
.step:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .next
.done:
  invoke InvalidateRect,[rbx+VIEW.window],0,0
  ret
endp

; --- Fensterprozedur ---

; LastError() soll nur eigene Aufrufe des Programms zeigen, deshalb bleibt der Fehlercode hier gleich.
func win_Proc uses rbx, window:i, message:l, wparam:i, lparam:i
  mov    ebx,[core_error_ui]
  invoke GetWindowLongPtrW,[window],GWLP_USERDATA
  fastcall obj_Get,rax,addr win_class            ; ungültig vor dem Ende von ViewCreate
  test   rax,rax
  jz     .default
  lea    r10,[win_messages]
  mov    ecx,[message]
.search:
  cmp    [r10],rcx
  je     .found
  add    r10,16
  cmp    qword [r10],0
  jne    .search
.default:
  mov    [core_error_ui],ebx
  invoke DefWindowProcW,[window],[message],[wparam],[lparam]
  ret
.found:
  fastcall qword [r10+8],rax,[message],[wparam],[lparam]
  mov    [core_error_ui],ebx
  ret
endp

; Alle folgenden win_On-Funktionen: Ausgabe rax = Ergebnis der Nachricht, zerstört: flüchtige Register

func win_OnErase, view:i, message:l, wparam:i, lparam:i
  mov    eax,1                                   ; WM_PAINT füllt alles, vorher löschen flackert nur
  ret
endp

func win_OnDpi uses rbx, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  invoke GetDpiForWindow,[rbx+VIEW.window]
  fastcall win_SetDpi,rbx,eax,[rbx+VIEW.zoom]
  xor    eax,eax
  ret
endp

; Das Fenster wird zerstört, ohne dass ObjectFree aufgerufen wurde
func win_OnDestroy uses rbx, view:i, message:l, wparam:i, lparam:i
  mov    [rcx+VIEW.closing],1                    ; sonst holt sich ein Screenreader den Provider dabei gleich wieder
  fastcall acc_Leave,rcx
  mov    rax,[view]
  mov    rbx,[rax+VIEW.window]
  mov    [rax+VIEW.window],0
  fastcall obj_Free,[rax+OBJECT.handle]
  invoke DefWindowProcW,rbx,[message],[wparam],[lparam]
  ret
endp

; --- Zeichnen ---

; Zeichnet jedes ungültige Rechteck für sich: Ändern sich zwei weit entfernte Controls, bleibt alles
; dazwischen unberührt.
func win_OnPaint uses rbx rsi rdi, view:i, message:l, wparam:i, lparam:i
  locals
    .paint  PAINTSTRUCT
    .region dq ?
    .header RGNDATAHEADER
    .rects  rb WIN_RECTS*sizeof.RECT
  endl
  mov    rbx,[view]
  fastcall win_Prepare,rbx                       ; vor BeginPaint, damit gleich alles neu gezeichnet wird
  mov    [message],eax
  test   eax,eax
  js     .gone
  invoke CreateRectRgn,0,0,0,0
  mov    [.region],rax
  invoke GetUpdateRgn,[rbx+VIEW.window],rax,0
  invoke BeginPaint,[rbx+VIEW.window],addr .paint
  test   rax,rax
  jz     .no_paint
  invoke GetRegionData,[.region],sizeof.RGNDATAHEADER+WIN_RECTS*sizeof.RECT,addr .header
  dec    eax                                     ; 0 = Fehler, sonst die nötige Größe
  cmp    eax,sizeof.RGNDATAHEADER+WIN_RECTS*sizeof.RECT
  jae    .whole
  mov    esi,[.header.nCount]
  lea    rdi,[.rects]
.rect:
  dec    esi
  js     .painted
  fastcall win_Paint,rbx,[.paint.hdc],rdi
  add    rdi,sizeof.RECT
  jmp    .rect
.whole:
  fastcall win_Paint,rbx,[.paint.hdc],addr .paint.rcPaint
.painted:
  invoke EndPaint,[rbx+VIEW.window],addr .paint
.no_paint:
  invoke DeleteObject,[.region]
  cmp    [message],0
  je     .gone
  fastcall cst_Late,rbx
.gone:
  xor    eax,eax
  ret
endp

; Was vor dem Malen zu tun ist: Lage und Farben prüfen und eigene Controls zeichnen lassen. Dabei läuft
; fremder Code.
; Ausgabe: eax = Zahl der Controls, die gezeichnet haben, -1 = die View gibt es nicht mehr
; Zerstört: flüchtige Register
func win_Prepare uses rbx, view:i
  mov    rbx,[view]
  fastcall scr_Settle,rbx
  fastcall thm_Check
  fastcall cst_Record,rbx
  test   eax,eax
  jle    .done
  mov    dword [view],eax
  fastcall scr_Settle,rbx                        ; sie können dabei auch etwas verschoben haben
  mov    eax,dword [view]
.done:
  ret
endp

; Zeichnet alles in einen fremden Gerätekontext, zum Beispiel für PrintWindow. Referenz.md sichert es zu
func win_OnPrint uses rbx, view:i, message:l, wparam:i, lparam:i
  locals
    .rect RECT
  endl
  mov    rbx,[view]
  fastcall win_Prepare,rbx
  mov    [message],eax
  test   eax,eax
  js     .gone
  invoke GetClientRect,[rbx+VIEW.window],addr .rect
  fastcall win_Paint,rbx,[wparam],addr .rect
  cmp    [message],0
  je     .gone
  fastcall cst_Late,rbx
.gone:
  xor    eax,eax
  ret
endp

; Zeichnet ein Rechteck der View streifenweise. Fehlt der Speicher für den Puffer, bleibt es leer.
; Zerstört: flüchtige Register
func win_Paint uses rbx rsi rdi r12 r13 r14, view:i, dc:i, rect:i
  locals
    .canvas GFXCANVAS
    .clip   rd 4
    .bitmap BITMAPINFOHEADER
    .left   dd ?
    .ground dd ?
    .bottom dd ?
    .rows   dd ?
    .part   RECT                                 ; der sichtbare Teil eines Controls
  endl
  ; r12d = Breite, r13d = Zeilen im Streifen, r14d = obere Kante
  mov    rbx,[view]
  mov    rdi,[rect]
  mov    r12d,[rdi+RECT.right]
  mov    ecx,[rdi+RECT.left]
  mov    [.left],ecx
  sub    r12d,ecx
  jle    .done
  mov    r14d,[rdi+RECT.top]
  mov    eax,[rdi+RECT.bottom]
  mov    [.bottom],eax
  mov    rsi,[win_buffer]
  test   rsi,rsi
  jnz    .buffer
  fastcall mem_Alloc,WIN_STRIP*4
  test   rax,rax
  jz     .done
  mov    [win_buffer],rax
.buffer:
  mov    eax,[ctl_colors_field]
  cmp    [rbx+VIEW.popup],0
  jne    .tone
  fastcall thm_Ground                            ; 0x00BBGGRR
  bswap  eax
  shr    eax,8
  or     eax,0FF000000h
.tone:
  mov    [.ground],eax
  xor    edx,edx
  mov    eax,WIN_STRIP
  div    r12d
  mov    [.rows],eax
  mov    [.bitmap.biSize],sizeof.BITMAPINFOHEADER
  mov    [.bitmap.biWidth],r12d
  mov    [.bitmap.biPlanes],1
  mov    [.bitmap.biBitCount],32
  mov    [.bitmap.biCompression],BI_RGB
  mov    [.bitmap.biSizeImage],0
  mov    [.bitmap.biXPelsPerMeter],0
  mov    [.bitmap.biYPelsPerMeter],0
  mov    [.bitmap.biClrUsed],0
  mov    [.bitmap.biClrImportant],0

.strip:
  mov    r13d,[.bottom]
  sub    r13d,r14d
  jle    .done
  cmp    r13d,[.rows]
  cmovg  r13d,[.rows]
  mov    edx,r12d
  imul   edx,r13d
  fastcall gfx_SpanSolid,[win_buffer],edx,[.ground]

  ; Die Zeichenfläche hat die Koordinaten der View, der Clip lässt nur den Streifen zu
  lea    ecx,[r12*4]
  mov    [.canvas.stride],ecx
  movsxd rax,r14d
  imul   rax,rcx
  movsxd rdx,[.left]
  lea    rax,[rax+rdx*4]
  mov    rcx,[win_buffer]
  sub    rcx,rax
  mov    [.canvas.bits],rcx
  mov    eax,[.left]
  mov    [.canvas.clip_left],eax
  add    eax,r12d
  mov    [.canvas.clip_right],eax
  mov    [.canvas.clip_top],r14d
  lea    eax,[r14+r13]
  mov    [.canvas.clip_bottom],eax
  movups xmm0,dqword [.canvas.clip_left]
  movups dqword [.clip],xmm0

  mov    rsi,[rbx+VIEW.first]
.widget:
  test   rsi,rsi
  jz     .output
  mov    eax,[rsi+WIDGET.flags]
  and    eax,WGT_VISIBLE+WGT_COVERED
  cmp    eax,WGT_VISIBLE
  jne    .next
  fastcall wgt_Clip,rsi,addr .part
  test   eax,eax
  jz     .next
  mov    r9d,[.part.right]
  sub    r9d,[.part.left]
  mov    eax,[.part.bottom]
  sub    eax,[.part.top]
  fastcall gfx_ClipIntersect,addr .canvas,[.part.left],[.part.top],r9d,eax
  mov    eax,[.canvas.clip_left]
  cmp    eax,[.canvas.clip_right]
  jge    .restore
  mov    eax,[.canvas.clip_top]
  cmp    eax,[.canvas.clip_bottom]
  jge    .restore
  fastcall fad_Seen,rsi
  mov    rax,[rsi+OBJECT.class]
  mov    r10,[rax+WGTCLASS.draw]
  fastcall r10,rsi,addr .canvas
.restore:
  movups xmm0,dqword [.clip]
  movups dqword [.canvas.clip_left],xmm0
.next:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .widget

.output:
  fastcall drg_Paint,rbx,addr .canvas
  mov    eax,r13d
  neg    eax                                     ; negative Höhe: oberste Zeile zuerst
  mov    [.bitmap.biHeight],eax
  invoke SetDIBitsToDevice,[dc],[.left],r14d,r12d,r13d,0,0,0,r13d,[win_buffer],addr .bitmap,DIB_RGB_COLORS
  add    r14d,r13d
  jmp    .strip
.done:
  ret
endp

; --- Maus ---

; Sucht das oberste sichtbare Control an einer Stelle, ohne die mit WGT_PASSIVE.
; Ausgabe: rax = Control oder 0, auch wenn das oberste gesperrt ist; zerstört: flüchtige Register
func win_Hit, view:i, x:l, y:l
  fastcall win_Find,[view],[x],[y],0
  test   rax,rax
  jz     .done
  test   [rax+WIDGET.flags],WGT_ENABLED
  jnz    .done
  xor    eax,eax
.done:
  ret
endp

; Sucht das oberste sichtbare Control an einer Stelle, auch ein gesperrtes.
; Eingabe: wheel = 1 findet auch Scrollbereiche, trotz WGT_PASSIVE
; Ausgabe: rax = Control oder 0, zerstört: flüchtige Register
func win_Find uses rbx, view:i, x:l, y:l, wheel:l
  locals
    .part RECT
  endl
  fastcall scr_Settle,[view]
  mov    rax,[view]
  mov    rbx,[rax+VIEW.last]
.next:
  test   rbx,rbx
  jz     .done
  mov    eax,[rbx+WIDGET.flags]
  mov    ecx,eax
  and    ecx,WGT_VISIBLE+WGT_COVERED
  cmp    ecx,WGT_VISIBLE
  jne    .miss
  mov    edx,[x]
  mov    r8d,[y]
  cmp    edx,[rbx+WIDGET.rect.left]
  jl     .miss
  cmp    edx,[rbx+WIDGET.rect.right]
  jge    .miss
  cmp    r8d,[rbx+WIDGET.rect.top]
  jl     .miss
  cmp    r8d,[rbx+WIDGET.rect.bottom]
  jge    .miss
  mov    rax,[view]
  mov    eax,[rax+VIEW.band]
  or     rax,[rbx+WIDGET.area]
  jz     .inside
  fastcall wgt_Clip,rbx,addr .part               ; den Rest schneiden die Scrollbereiche ab
  test   eax,eax
  jz     .miss
  mov    edx,[x]
  cmp    edx,[.part.left]
  jl     .miss
  cmp    edx,[.part.right]
  jge    .miss
  mov    r8d,[y]
  cmp    r8d,[.part.top]
  jl     .miss
  cmp    r8d,[.part.bottom]
  jge    .miss
.inside:
  test   [rbx+WIDGET.flags],WGT_PASSIVE
  jz     .done
  cmp    [wheel],0
  je     .miss
  fastcall scr_Is,rbx
  test   eax,eax
  jnz    .done
.miss:
  mov    rbx,[rbx+WIDGET.prev]
  jmp    .next
.done:
  mov    rax,rbx
  ret
endp

; Bestimmt das Control unter der Maus. Solange eins die Maus gebunden hat, kommt nur dieses in Frage.
; Zerstört: flüchtige Register
func win_UpdateHover uses rbx, view:i, x:l, y:l
  mov    rbx,[view]
  fastcall win_Hit,rbx,[x],[y]
  mov    rcx,[rbx+VIEW.capture]
  test   rcx,rcx
  jz     .set
  xor    edx,edx
  cmp    rax,rcx
  cmovne rax,rdx
.set:
  fastcall win_SetHover,rbx,rax
  ret
endp

; Unter der Maus liegt vielleicht etwas anderes, obwohl sie sich nicht bewegt hat.
; Zerstört: flüchtige Register
func win_Rehover, view:i
  mov    rcx,[view]
  cmp    [rcx+VIEW.tracking],0                   ; sie ist nicht über der View
  je     .done
  cmp    [rcx+VIEW.popup],0                      ; dort markiert auch die Tastatur, siehe win_IsStill
  jne    .done
  mov    r10,rcx
  fastcall win_UpdateHover,rcx,[r10+VIEW.mouse_x],[r10+VIEW.mouse_y]
  fastcall win_SendHover,[view]
  fastcall tip_Update,[view]
.done:
  ret
endp

; Sagt dem Control unter der Maus, an welcher Stelle sie steht. Zerstört: flüchtige Register
func win_SendHover, view:i
  mov    rax,[view]
  mov    r10,[rax+VIEW.hover]
  test   r10,r10
  jz     .done
  movsxd r8,[rax+VIEW.mouse_x]
  movsxd r9,[rax+VIEW.mouse_y]
  fastcall wgt_Send,r10,WGT_ON_HOVER,r8,r9
.done:
  ret
endp

; Eingabe: widget = Control oder 0, zerstört: flüchtige Register
func win_SetHover uses rbx, view:i, widget:i
  mov    rcx,[view]
  mov    rax,[widget]
  mov    rbx,[rcx+VIEW.hover]
  cmp    rax,rbx
  je     .done
  mov    [rcx+VIEW.hover],rax
  test   rbx,rbx
  jz     .no_old
  fastcall wgt_SetState,rbx,WGT_HOVER,0
.no_old:
  cmp    [widget],0
  je     .done
  fastcall wgt_SetState,[widget],WGT_HOVER,1
.done:
  ret
endp

; Steht die Maus in einem Aufklappfenster noch an derselben Stelle? Windows meldet auch dann eine
; Bewegung, wenn das Fenster gerade erscheint oder darin gescrollt wird.
; Eingabe: point = Stelle im Fenster wie in lParam, Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func win_IsStill, view:i, point:l
  locals
    .point POINT
  endl
  movsx  eax,word [point]
  mov    [.point.x],eax
  movsx  eax,word [point+2]
  mov    [.point.y],eax
  invoke ClientToScreen,[rcx+VIEW.window],addr .point
  xor    eax,eax
  mov    rcx,qword [.point]
  cmp    rcx,qword [pop_mouse]
  mov    qword [pop_mouse],rcx
  sete   al
  ret
endp

func win_OnMouseMove uses rbx, view:i, message:l, wparam:i, lparam:i
  locals
    .track TRACKMOUSEEVENT
  endl
  mov    rbx,[view]
  cmp    [rbx+VIEW.popup],0
  je     .moved
  fastcall win_IsStill,rbx,dword [lparam]
  test   eax,eax
  jnz    .done
  mov    [pop_moved],1
.moved:
  cmp    [rbx+VIEW.tracking],0
  jne    .tracking
  mov    [.track.cbSize],sizeof.TRACKMOUSEEVENT
  mov    [.track.dwFlags],TME_LEAVE
  mov    rax,[rbx+VIEW.window]
  mov    [.track.hwndTrack],rax
  mov    [.track.dwHoverTime],0
  invoke TrackMouseEvent,addr .track
  mov    [rbx+VIEW.tracking],eax                 ; bei Fehler beim nächsten Mal erneut
.tracking:
  movsx  edx,word [lparam]
  movsx  r8d,word [lparam+2]
  mov    [rbx+VIEW.mouse_x],edx
  mov    [rbx+VIEW.mouse_y],r8d
  fastcall win_UpdateHover,rbx,edx,r8d
  fastcall win_SendHover,rbx
  fastcall mnu_Moved,rbx
  fastcall tip_Update,rbx
  fastcall win_ShowCursor,rbx                    ; WM_SETCURSOR kam schon vorher
  mov    rcx,[rbx+VIEW.capture]
  test   rcx,rcx
  jz     .glide
  cmp    [rbx+VIEW.right],0
  jne    .send
  test   [rcx+WIDGET.flags],WGT_PRESSED          ; 0, solange win_OnMouseDown noch läuft
  jz     .done
  movsx  r8,word [lparam]
  movsx  r9,word [lparam+2]
  fastcall wgt_Send,rcx,WGT_ON_MOVE,r8,r9
  jmp    .done
.glide:                                          ; als Letztes, denn hier kann fremder Code laufen
  mov    rcx,[rbx+VIEW.hover]
  test   rcx,rcx
  jz     .done
  mov    [tip_glide],rbx                         ; ein neuer Tooltip beginnt sofort zu warten
.send:
  mov    r10,rcx
  fastcall cst_Is,rcx
  test   eax,eax
  jz     .done
  movsx  r8,word [lparam]
  movsx  r9,word [lparam+2]
  fastcall wgt_Send,r10,WGT_ON_GLIDE,r8,r9
.done:
  mov    [tip_glide],0                           ; die View gibt es hier vielleicht nicht mehr
  xor    eax,eax
  ret
endp

; Windows fragt nach dem Mauszeiger
func win_OnSetCursor, view:i, message:l, wparam:i, lparam:i
  mov    rcx,[view]
  mov    rdx,[rcx+VIEW.window]
  cmp    [wparam],rdx
  jne    .default
  cmp    word [lparam],HTCLIENT
  jne    .default
  fastcall win_ShowCursor,rcx
  mov    eax,1
  ret
.default:
  invoke DefWindowProcW,rdx,[message],[wparam],[lparam]
  ret
endp

; Zeigt den Mauszeiger des Controls, das die Maus gebunden hat oder unter ihr liegt.
; Zerstört: flüchtige Register
func win_ShowCursor, view:i
  mov    edx,IDC_ARROW
  mov    rax,[rcx+VIEW.capture]
  test   rax,rax
  cmovz  rax,[rcx+VIEW.hover]
  test   rax,rax
  jz     .load
  mov    r8,[rax+OBJECT.class]
  lea    r9,[num_class]
  cmp    r8,r9
  jne    .no_number
  cmp    [rax+NUMBER.over],0                     ; über seinen Pfeilen
  jne    .load
.no_number:
  lea    r9,[tbl_class]
  cmp    r8,r9
  jne    .no_table
  cmp    [rax+TABLE.edge],0                      ; am Rand einer Spalte
  jl     .no_table
  mov    edx,IDC_SIZEWE
  jmp    .load
.no_table:
  lea    r9,[cst_Event]                          ; ein eigenes Control hat seinen eigenen
  cmp    [r8+WGTCLASS.event],r9
  mov    r8,[r8+WGTCLASS.cursor]
  jne    .of_class
  mov    r8d,[rax+CUSTOM.cursor]
  mov    rax,[rax+CUSTOM.own]
  test   rax,rax
  jnz    .own
.of_class:
  mov    rax,r8
  test   rax,rax
  cmovnz rdx,rax
.load:
  invoke LoadCursorW,0,rdx
  invoke SetCursor,rax
.done:
  ret
.own:                                            ; Das Programm kann ihn inzwischen zerstört haben. Das merkt nur SetCursor
  mov    [view],rax                              ; selbst: GetCursor nennt einen, der gerade zu sehen war, weiter
  invoke SetLastError,0
  invoke SetCursor,[view]
  test   rax,rax                                 ; 0 heißt auch, dass vorher keiner zu sehen war
  jnz    .done
  invoke GetLastError
  mov    edx,IDC_ARROW
  test   eax,eax
  jnz    .load
  ret
endp

func win_OnMouseLeave, view:i, message:l, wparam:i, lparam:i
  mov    rcx,[view]
  mov    [rcx+VIEW.tracking],0
  fastcall mnu_OpenEntry,rcx                     ; der Eintrag eines offenen Untermenüs bleibt markiert
  fastcall win_SetHover,[view],rax
  fastcall mnu_StopWaiting,[view]
  fastcall mnu_StopRolling,[view]
  fastcall tip_Hide,[view]
  xor    eax,eax
  ret
endp

func win_OnMouseDown uses rbx rsi, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  cmp    [rbx+VIEW.right],0                      ; ein eigenes Control hält die Maus mit der rechten Taste
  jne    .done
  fastcall tip_Dismiss,rbx
  fastcall win_ShowCues,rbx,0
  fastcall ltr_Show,rbx,0
  movsx  edx,word [lparam]
  movsx  r8d,word [lparam+2]
  fastcall win_Hit,rbx,edx,r8d
  mov    rsi,rax
  test   rax,rax
  jz     .done
  fastcall mnu_IsEntry,rsi                       ; Menüs folgen der gedrückten Maus in andere Fenster
  test   eax,eax
  jnz    .menu
  invoke SetCapture,[rbx+VIEW.window]            ; ging ein Loslassen verloren, bricht das den Vorgang ab
  mov    [rbx+VIEW.capture],rsi
  test   [rsi+WIDGET.flags],WGT_FOCUSABLE
  jz     .pressed
  cmp    [rbx+VIEW.popup],0                      ; den Fokus behält das Fenster darunter
  jne    .pressed
  mov    rcx,[rsi+OBJECT.handle]
  mov    [wparam],rcx                            ; wird nicht gebraucht
  fastcall win_FocusWidget,rsi
  ; SetFocus kann fremden Code aufrufen. Gibt er das Control frei, gilt das Handle nicht mehr.
  ; Sperrt oder versteckt er es, zeigt er einen Dialog oder kam das Loslassen schon an, ist die
  ; Mausbindung weg.
  fastcall wgt_Get,[wparam]
  test   rax,rax
  jz     .done
  fastcall win_NoteFocus,rbx,1
  cmp    [rbx+VIEW.capture],rsi
  jne    .done
.pressed:
  movsx  edx,word [lparam]
  movsx  r8d,word [lparam+2]
  fastcall win_UpdateHover,rbx,edx,r8d
  fastcall wgt_SetState,rsi,WGT_PRESSED,1
.send:
  movsx  r8,word [lparam]
  movsx  r9,word [lparam+2]
  fastcall wgt_Send,rsi,WGT_ON_DOWN,r8,r9
.done:
  xor    eax,eax
  ret
.menu:
  mov    [pop_moved],1
  movsx  edx,word [lparam]
  movsx  r8d,word [lparam+2]
  fastcall win_UpdateHover,rbx,edx,r8d
  jmp    .send
endp

func win_OnMouseUp uses rbx rsi, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  mov    rsi,[rbx+VIEW.capture]
  test   rsi,rsi
  jz     .menu
  cmp    [rbx+VIEW.right],0
  jne    .done
  movsx  edx,word [lparam]
  movsx  r8d,word [lparam+2]
  fastcall win_UpdateHover,rbx,edx,r8d
  mov    [rbx+VIEW.capture],0                    ; vorher, damit WM_CAPTURECHANGED nichts abbricht
  invoke ReleaseCapture
  test   [rsi+WIDGET.flags],WGT_PRESSED          ; 0, solange win_OnMouseDown noch läuft
  jz     .released
  fastcall wgt_SetState,rsi,WGT_PRESSED,0
  mov    rax,[rbx+OBJECT.handle]
  mov    [wparam],rax                            ; wird nicht gebraucht
  movsx  r8,word [lparam]
  movsx  r9,word [lparam+2]
  fastcall wgt_Send,rsi,WGT_ON_UP,r8,r9
  fastcall obj_Get,[wparam],addr win_class       ; die Prozedur eines eigenen Controls darf alles freigeben
  test   rax,rax
  jz     .done
.released:
  movsx  edx,word [lparam]
  movsx  r8d,word [lparam+2]
  fastcall win_UpdateHover,rbx,edx,r8d           ; jetzt darf es auch ein anderes sein
.done:
  xor    eax,eax
  ret
.menu:                                           ; gedrückt wurde vielleicht in der Menüleiste
  movsx  edx,word [lparam]
  movsx  r8d,word [lparam+2]
  fastcall mnu_Released,rbx,edx,r8d
  jmp    .done
endp

; Rechte Maustaste: Nur eigene Controls erfahren davon. Benutzt eines sie, bleibt die Maus bis zum Loslassen an es
; gebunden, wie bei der linken. Benutzt es sie nicht, geht alles weiter wie ohne: Beim Loslassen schickt Windows
; WM_CONTEXTMENU.
func win_OnRightDown uses rbx rsi, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  mov    eax,[rbx+VIEW.popup]
  or     rax,[rbx+VIEW.capture]
  jnz    .default
  movsx  edx,word [lparam]
  movsx  r8d,word [lparam+2]
  fastcall win_Hit,rbx,edx,r8d
  mov    rsi,rax
  test   rax,rax
  jz     .default
  fastcall cst_Is,rax
  test   eax,eax
  jz     .default
  fastcall tip_Dismiss,rbx
  invoke SetCapture,[rbx+VIEW.window]            ; vorher, wie in win_OnMouseDown: Zeigt es einen Dialog, bricht das ab
  mov    [rbx+VIEW.capture],rsi
  mov    [rbx+VIEW.right],1
  mov    rax,[rbx+OBJECT.handle]
  mov    [wparam],rax                            ; wird nicht gebraucht
  movsx  r8,word [lparam]
  movsx  r9,word [lparam+2]
  fastcall wgt_Send,rsi,WGT_ON_RIGHTDOWN,r8,r9
  test   eax,eax
  jnz    .done
  fastcall obj_Get,[wparam],addr win_class
  test   rax,rax
  jz     .done
  cmp    [rbx+VIEW.right],0
  je     .done
  mov    [rbx+VIEW.right],0
  mov    [rbx+VIEW.capture],0                    ; vorher, damit WM_CAPTURECHANGED nichts abbricht
  invoke ReleaseCapture
.done:
  xor    eax,eax
  ret
.default:
  invoke DefWindowProcW,[rbx+VIEW.window],[message],[wparam],[lparam]
  ret
endp

; Kommt nur an, wenn das Control die Maus hat. Benutzt es das Loslassen nicht, folgt das Kontextmenü
func win_OnRightUp uses rbx rsi, view:i, message:l, wparam:i, lparam:i
  locals
    .handle dq ?
    .over   dd ?
  endl
  mov    rbx,[view]
  cmp    [rbx+VIEW.right],0
  je     .default
  mov    rax,[rbx+OBJECT.handle]
  mov    [.handle],rax
  mov    rsi,[rbx+VIEW.capture]
  movsx  edx,word [lparam]
  movsx  r8d,word [lparam+2]
  fastcall win_UpdateHover,rbx,edx,r8d
  mov    [rbx+VIEW.right],0
  mov    [rbx+VIEW.capture],0                    ; vorher, damit WM_CAPTURECHANGED nichts abbricht
  invoke ReleaseCapture
  mov    eax,[rsi+WIDGET.flags]
  and    eax,WGT_HOVER
  mov    [.over],eax
  movsx  r8,word [lparam]
  movsx  r9,word [lparam+2]
  fastcall wgt_Send,rsi,WGT_ON_RIGHTUP,r8,r9
  mov    esi,eax
  fastcall obj_Get,[.handle],addr win_class      ; fremder Code darf alles freigeben
  test   rax,rax
  jz     .done
  test   esi,esi
  jnz    .used
  cmp    [.over],0                               ; daneben losgelassen: Dort öffnet auch kein Kontextmenü
  jne    .default
.used:
  movsx  edx,word [lparam]
  movsx  r8d,word [lparam+2]
  fastcall win_UpdateHover,rbx,edx,r8d           ; jetzt darf es auch ein anderes sein
.done:
  xor    eax,eax
  ret
.default:
  invoke DefWindowProcW,[rbx+VIEW.window],[message],[wparam],[lparam]
  ret
endp

; Mittlere Maustaste: Drücken und Loslassen auf demselben Reiter schließt ihn. Alles andere bleibt Windows überlassen
func win_OnMiddle uses rbx rsi, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  mov    rsi,[rbx+VIEW.middle]
  mov    [rbx+VIEW.middle],0
  mov    eax,[rbx+VIEW.popup]
  or     rax,[rbx+VIEW.capture]
  jnz    .default
  movsx  edx,word [lparam]
  movsx  r8d,word [lparam+2]
  fastcall win_Hit,rbx,edx,r8d
  fastcall tab_Closable,rax
  cmp    [message],WM_MBUTTONUP
  je     .up
  test   rax,rax
  jz     .default
  mov    rax,[rax+OBJECT.handle]
  mov    [rbx+VIEW.middle],rax
  fastcall tip_Dismiss,rbx
  jmp    .done
.up:
  test   rsi,rsi
  jz     .default
  test   rax,rax
  jz     .done
  cmp    [rax+OBJECT.handle],rsi
  jne    .done
  fastcall tab_AskClose,rax
.done:
  xor    eax,eax
  ret
.default:
  invoke DefWindowProcW,[rbx+VIEW.window],[message],[wparam],[lparam]
  ret
endp

func win_OnCaptureLost, view:i, message:l, wparam:i, lparam:i
  fastcall win_CancelCapture,[view]
  xor    eax,eax
  ret
endp

; Bricht einen Mausvorgang ab. Zerstört: flüchtige Register
func win_CancelCapture uses rbx, view:i
  mov    rcx,[view]
  mov    rbx,[rcx+VIEW.capture]
  test   rbx,rbx
  jz     .done
  mov    [rcx+VIEW.capture],0
  xor    eax,eax
  xchg   eax,[rcx+VIEW.right]
  test   eax,eax
  jnz    .cancel
  test   [rbx+WIDGET.flags],WGT_PRESSED
  jz     .done
  fastcall wgt_SetState,rbx,WGT_PRESSED,0
.cancel:
  fastcall wgt_Send,rbx,WGT_ON_CANCEL,0,0
.done:
  ret
endp

; Mausrad: Das Control unter der Maus oder einer der Scrollbereiche, in denen es liegt, benutzt es,
; sonst bekommt es das übergeordnete Fenster. Mit Strg ändert es den Zoom, wenn das Programm das mit ViewEnableZoom
; erlaubt, sonst bleibt es ihm überlassen. Mit Umschalt oder als WM_MOUSEHWHEEL scrollt es waagerecht; geht das nirgends, zählt es mit
; Umschalt wie ohne.
func win_OnWheel uses rbx rsi, view:i, message:l, wparam:i, lparam:i
  locals
    .point POINT
    .delta dq ?                                  ; positiv = hoch oder nach links
    .event dd ?
  endl
  mov    rbx,[view]
  fastcall tip_Dismiss,rbx
  test   dword [wparam],MK_CONTROL
  jnz    .zoom
  movsx  eax,word [lparam]
  mov    [.point.x],eax
  movsx  eax,word [lparam+2]
  mov    [.point.y],eax
  invoke ScreenToClient,[rbx+VIEW.window],addr .point
  test   eax,eax
  jz     .unused
  cmp    [rbx+VIEW.capture],0                    ; während die Maus etwas zieht, bleibt alles stehen
  jne    .used
  cmp    [rbx+VIEW.band],0
  jne    .menu
  fastcall win_Find,rbx,[.point.x],[.point.y],1
  mov    rsi,rax
  test   rax,rax
  jz     .unused
  movsx  rax,word [wparam+2]
  mov    [.event],WGT_ON_SIDEWHEEL
  cmp    [message],WM_MOUSEHWHEEL
  jne    .no_side
  neg    rax                                     ; dort heißt positiv nach rechts
.no_side:
  mov    [.delta],rax
  cmp    [message],WM_MOUSEHWHEEL
  je     .send
  test   dword [wparam],MK_SHIFT
  jnz    .send
.straight:
  mov    [.event],WGT_ON_WHEEL
.send:
  test   [rsi+WIDGET.flags],WGT_ENABLED
  jz     .area
  fastcall wgt_Send,rsi,[.event],[.delta],0
  test   eax,eax
  jnz    .used
.area:
  fastcall scr_Bubble,[rsi+WIDGET.area],[.event],[.delta]
  test   eax,eax
  jnz    .used
  cmp    [message],WM_MOUSEHWHEEL
  je     .unused
  cmp    [.event],WGT_ON_SIDEWHEEL
  je     .straight
  jmp    .unused
.menu:
  cmp    [message],WM_MOUSEHWHEEL
  je     .used
  movsx  edx,word [wparam+2]
  fastcall mnu_OnWheel,rbx,edx,[.point.x],[.point.y]
  jmp    .used
.zoom:
  cmp    [message],WM_MOUSEHWHEEL
  je     .unused
  cmp    [rbx+VIEW.zooming],0
  je     .unused
  cmp    [rbx+VIEW.capture],0
  jne    .used
  movsx  edx,word [wparam+2]
  fastcall win_WheelStep,addr rbx+VIEW.zoom_rest,edx,1
  mov    ecx,eax                                 ; Rasten nach unten
  test   ecx,ecx
  jz     .used
  mov    eax,[rbx+VIEW.zoom]
  js     .larger
  add    eax,WIN_ZOOM_STEP-1                     ; von 125 % aus nach unten 120, nach oben 130
.larger:
  cdq
  mov    r8d,WIN_ZOOM_STEP
  idiv   r8d
  sub    eax,ecx
  imul   eax,eax,WIN_ZOOM_STEP
  fastcall win_SetZoom,rbx,eax
  test   eax,eax
  jz     .used
  cmp    [wgt_callback],0
  je     .used
  fastcall [wgt_callback],[rbx+VIEW.parent],AUI_EVENT_ZOOM,[rbx+OBJECT.handle]
.used:
  xor    eax,eax
  ret
.unused:
  cmp    [rbx+VIEW.popup],0                      ; das Fenster darunter soll sich dabei nicht bewegen
  jne    .used
  invoke DefWindowProcW,[rbx+VIEW.window],[message],[wparam],[lparam]
  ret
endp

; Ausgabe: eax = Zeilen je Raste des Mausrads aus den Einstellungen, negativ = eine ganze Seite
; Zerstört: flüchtige Register
func win_WheelLines
  locals
    .lines dd ?
  endl
  mov    [.lines],3
  invoke SystemParametersInfoW,SPI_GETWHEELSCROLLLINES,0,addr .lines,0
  mov    eax,[.lines]
  ret
endp

; Rechnet eine Drehung in ganze Schritte um. Touchpads melden Bruchteile einer Raste, der Rest zählt
; beim nächsten Mal mit, solange die Richtung gleich bleibt.
; Eingabe: rest = DWORD dafür, delta = Drehung, unit = Schritte je Raste
; Ausgabe: rax = Schritte nach unten, zerstört: flüchtige Register
func win_WheelStep, rest:i, delta:l, unit:l
  movsxd rax,edx
  movsxd r8,r8d
  imul   rax,r8
  neg    rax
  movsxd r9,dword [rcx]
  mov    rdx,rax
  xor    rdx,r9
  jns    .same                                   ; die Richtung hat gewechselt
  xor    r9d,r9d
.same:
  add    rax,r9
  mov    r8d,WHEEL_DELTA
  cqo
  idiv   r8
  mov    [rcx],edx
  ret
endp

; Rechtsklick, Menütaste oder Umschalt+F10. Hat das Control kein Kontextmenü, bekommt das
; übergeordnete Fenster die Nachricht, also das Programm.
func win_OnContextMenu uses rbx, view:i, message:l, wparam:i, lparam:i
  locals
    .point POINT
  endl
  mov    rbx,[view]
  cmp    [rbx+VIEW.popup],0
  jne    .done
  cmp    dword [lparam],-1
  je     .key
  movsx  eax,word [lparam]
  mov    [.point.x],eax
  movsx  eax,word [lparam+2]
  mov    [.point.y],eax
  invoke ScreenToClient,[rbx+VIEW.window],addr .point
  test   eax,eax
  jz     .unused
  fastcall win_Hit,rbx,[.point.x],[.point.y]
  test   rax,rax
  jz     .unused
  movsxd r8,[.point.x]
  movsxd r9,[.point.y]
  fastcall wgt_Send,rax,WGT_ON_MENU,r8,r9
  jmp    .sent
.key:
  mov    rcx,[rbx+VIEW.focus]
  test   rcx,rcx
  jz     .unused
  fastcall wgt_Send,rcx,WGT_ON_MENUKEY,0,0
.sent:
  test   eax,eax
  jz     .unused
.done:
  xor    eax,eax
  ret
.unused:
  invoke DefWindowProcW,[rbx+VIEW.window],[message],[wparam],[lparam]
  ret
endp

; Der Benutzer hat im Kontextmenü eines Textfelds gewählt, siehe mnu_Choose
func win_OnCommand, view:i, message:l, wparam:i, lparam:i
  fastcall wgt_Get,[lparam]
  test   rax,rax
  jz     .done
  fastcall wgt_Send,rax,WGT_ON_COMMAND,[wparam],0
.done:
  xor    eax,eax
  ret
endp

; Ein Timer des Tooltips, eines Zahlenfelds, eines Menüs, des Editors oder der Übergänge
func win_OnTimer, view:i, message:l, wparam:i, lparam:i
  cmp    [wparam],NUM_TIMER
  je     .number
  cmp    [wparam],MNU_TIMER
  je     .menu
  cmp    [wparam],MNU_ROLL
  je     .roll
  cmp    [wparam],EDT_TIMER
  je     .editor
  cmp    [wparam],FAD_TIMER
  je     .fade
  fastcall tip_OnTimer,[view],[message],[wparam],[lparam]
  ret
.number:
  fastcall num_OnTimer,[view],[message],[wparam],[lparam]
  ret
.menu:
  fastcall mnu_OnTimer,[view]
  ret
.roll:
  fastcall mnu_OnRoll,[view]
  ret
.editor:
  fastcall edt_OnTimer,[view]
  ret
.fade:
  fastcall fad_OnTimer,[view]
  ret
endp

; Ein Klick aktiviert ein Aufklappfenster nicht
func win_OnActivate, view:i, message:l, wparam:i, lparam:i
  mov    rcx,[view]
  mov    eax,MA_NOACTIVATE
  cmp    [rcx+VIEW.popup],0
  jne    .done
  invoke DefWindowProcW,[rcx+VIEW.window],[message],[wparam],[lparam]
.done:
  ret
endp

; Durch einen Tooltip geht die Maus hindurch
func win_OnHitTest, view:i, message:l, wparam:i, lparam:i
  mov    rcx,[view]
  mov    rax,HTTRANSPARENT
  cmp    [rcx+VIEW.popup],POP_TIP
  je     .done
  invoke DefWindowProcW,[rcx+VIEW.window],[message],[wparam],[lparam]
.done:
  ret
endp

; --- Tastatur und Fokus ---

; Sucht das nächste Control, das den Fokus annimmt. Eine Gruppe aus Optionsfeldern zählt wie eines.
; Eingabe: widget = Ausgangspunkt oder 0 für den Anfang, backwards = 1 rückwärts
; Ausgabe: rax = Control oder 0 am Ende der Liste, zerstört: flüchtige Register
func win_NextFocus uses rbx, view:i, widget:i, backwards:l
  mov    rbx,rdx
  test   rbx,rbx
  jnz    .step
  mov    rbx,[rcx+VIEW.first]
  test   r8d,r8d
  cmovnz rbx,[rcx+VIEW.last]
.check:
  test   rbx,rbx
  jz     .done
  mov    edx,[rbx+WIDGET.flags]
  and    edx,WGT_TABMASK
  cmp    edx,WGT_TABSTOP
  jne    .step
  fastcall opt_IsStop,rbx,[widget]
  test   eax,eax
  jz     .step
  fastcall scr_IsStop,rbx
  test   eax,eax
  jnz    .done
.step:
  mov    rdx,[rbx+WIDGET.next]
  cmp    [backwards],0
  cmovne rdx,[rbx+WIDGET.prev]
  mov    rbx,rdx
  jmp    .check
.done:
  mov    rax,rbx
  ret
endp

; Gibt den Fokus innerhalb der View weiter, widget = Control oder 0.
; Zerstört: flüchtige Register
func win_SetFocus uses rbx, view:i, widget:i
  mov    rcx,[view]
  mov    rax,[widget]
  mov    rbx,[rcx+VIEW.focus]
  cmp    rax,rbx
  je     .done
  mov    [rcx+VIEW.focus],rax
  cmp    [rcx+VIEW.active],0
  je     .done
  test   rbx,rbx
  jz     .no_old
  fastcall wgt_SetState,rbx,WGT_FOCUSED,0
.no_old:
  cmp    [widget],0
  je     .done
  fastcall wgt_SetState,[widget],WGT_FOCUSED,1
.done:
  ret
endp

; Das Control in VIEW.focus, so wie das Programm es kennt: Ein einzelner Reiter ist ihm fremd, es kennt nur TABS.
; Ausgabe: rax = Control oder 0, zerstört: rcx, rdx
func win_FocusOwner, view:i
  mov    rax,[rcx+VIEW.focus]
  test   rax,rax
  jz     .done
  mov    rdx,[rax+OBJECT.class]
  test   [rdx+CTLCLASS.caps],CTL_HEAD
  jz     .done
  mov    rax,[rax+WIDGET.area]
.done:
  ret
endp

; Merkt sich, welches Control den Fokus hat. War es für das Programm bisher ein anderes und hat der Benutzer es selbst
; gewechselt, bekommt es #Event_Focus und davor das verlassene #Event_Leave. Wer den Fokus bewegt, ruft dies danach auf:
; win_SetFocus weiß nicht, für wen es läuft.
; Eingabe: user = 1: der Benutzer, 0 = das Programm; zerstört: flüchtige Register
func win_NoteFocus uses rbx rsi, view:i, user:l
  mov    rbx,[view]
  mov    [rbx+VIEW.lent],0
  cmp    [user],0
  je     .note
  cmp    [rbx+VIEW.active],0                     ; das Fenster nahm ihn nicht an
  je     .done
.note:
  fastcall win_FocusOwner,rbx
  mov    rsi,rax
  xor    ecx,ecx
  test   rax,rax
  jz     .hold
  mov    rcx,[rax+OBJECT.handle]
.hold:
  mov    rdx,[rbx+VIEW.held]
  cmp    [rbx+VIEW.active],0                     ; Ohne Tastatur übernimmt es nur, was das vorige noch hatte: Nach einem
  jne    .take                                   ; Gadget ist nichts mehr zu verlassen
  test   rdx,rdx
  jz     .compare
.take:
  mov    [rbx+VIEW.held],rcx
.compare:
  cmp    rcx,[rbx+VIEW.known]
  je     .done
  mov    [rbx+VIEW.known],rcx
  cmp    [user],0
  je     .done
  cmp    rdx,rcx
  je     .arrived
  fastcall win_PostLeave,rbx,rdx
.arrived:
  cmp    [rbx+VIEW.tells],0
  je     .done
  test   rsi,rsi
  jz     .done
  fastcall wgt_Post,rsi,AUI_EVENT_FOCUS
.done:
  ret
endp

; Meldet, dass der Benutzer ein Control verlassen hat, wenn die View es erlaubt.
; Eingabe: control = Handle oder 0, zerstört: flüchtige Register
func win_PostLeave, view:i, control:i
  cmp    [rcx+VIEW.leaves],0
  je     .done
  test   rdx,rdx
  jz     .done
  fastcall wgt_Get,rdx
  test   rax,rax
  jz     .done
  fastcall wgt_Post,rax,AUI_EVENT_LEAVE
.done:
  ret
endp

; Liegt ein Fenster mit der View im selben Programmfenster, zum Beispiel ein Gadget oder eine andere View? Das Programmfenster
; selbst zählt nicht: Es bekommt den Fokus kurz, wenn es wieder nach vorn kommt.
; Eingabe: other = HWND oder 0, Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func win_IsBeside uses rbx, view:i, other:i
  mov    rbx,[view]
  mov    rax,[other]
  test   rax,rax
  jz     .no
  cmp    rax,[rbx+VIEW.window]
  je     .no
  invoke GetAncestor,rax,GA_ROOT
  cmp    rax,[other]
  je     .no
  mov    [other],rax
  invoke GetAncestor,[rbx+VIEW.window],GA_ROOT
  cmp    rax,[other]
  jne    .no
  mov    eax,1
  ret
.no:
  xor    eax,eax
  ret
endp

; Gibt einem Control den Fokus und holt dafür den Tastaturfokus in die View. Dabei kann fremder Code
; laufen, danach sind Control und View vielleicht schon freigegeben. Danach fehlt noch win_NoteFocus.
; Zerstört: flüchtige Register
func win_FocusWidget uses rbx, widget:i
  mov    rdx,[widget]
  mov    rbx,[rdx+WIDGET.view]
  fastcall win_SetFocus,rbx,rdx
  cmp    [rbx+VIEW.active],0
  jne    .done
  invoke GetFocus
  fastcall win_IsBeside,rbx,rax
  test   eax,eax
  jz     .no_beside
  mov    [rbx+VIEW.known],0                      ; vorher: Was fremder Code danach setzt, soll gelten
.no_beside:
  mov    rcx,[rbx+VIEW.window]
  mov    rax,[rbx+OBJECT.handle]
  mov    rbx,[win_focusing]                      ; fremder Code kann hierher zurückkommen
  mov    [win_focusing],rax
  invoke SetFocus,rcx
  mov    [win_focusing],rbx
.done:
  ret
endp

; Merkt sich, ob der Fokus zu sehen sein soll. Zerstört: flüchtige Register
func win_ShowCues, view:i, on:l
  mov    eax,[on]
  cmp    eax,[rcx+VIEW.cues]
  je     .done
  mov    [rcx+VIEW.cues],eax
  mov    rcx,[rcx+VIEW.focus]
  test   rcx,rcx
  jz     .done
  fastcall wgt_Invalidate,rcx
.done:
  ret
endp

; Das Fenster bekommt den Tastaturfokus. Kam er mit Tab, beginnt er beim ersten oder letzten Control,
; sonst bei dem aus win_FocusWidget oder dort, wo er zuletzt war.
func win_OnSetFocus uses rbx rsi, view:i, message:l, wparam:i, lparam:i
  locals
    .beside dd ?                                 ; 1 = er kommt von einem Gadget oder einer anderen View
    .user   dd ?                                 ; für win_NoteFocus, -1 = nicht aufrufen
  endl
  mov    rbx,[view]
  mov    [rbx+VIEW.active],1
  fastcall win_Hook,rbx
  mov    [.user],-1
  mov    rsi,[rbx+VIEW.focus]
  mov    rax,[rbx+OBJECT.handle]
  cmp    rax,[win_focusing]                      ; das Control steht schon fest, auch wenn Tab unten ist
  je     .set
  mov    rax,[rbx+VIEW.window]                   ; er war schon hier, siehe win_OnKillFocus
  cmp    [wparam],rax
  je     .set
  mov    [.user],0
  fastcall win_IsBeside,rbx,[wparam]
  mov    [.beside],eax
  test   eax,eax
  jz     .no_beside
  mov    [rbx+VIEW.known],0                      ; auch das Control von vorhin ist jetzt wieder ein anderes
.no_beside:
  invoke GetKeyState,VK_TAB
  test   ax,ax
  js     .by_tab
  test   rsi,rsi
  jnz    .set
  xor    eax,eax
  jmp    .search
.by_tab:
  mov    [.user],1
  mov    [rbx+VIEW.cues],1
  invoke GetKeyState,VK_SHIFT
  movsx  eax,ax
  shr    eax,31
.search:
  fastcall win_NextFocus,rbx,0,eax
  mov    rsi,rax
  test   rax,rax
  jz     .set
  fastcall scr_Reveal,rax
.set:
  mov    [rbx+VIEW.focus],rsi
  test   rsi,rsi
  jz     .note
  fastcall wgt_SetState,rsi,WGT_FOCUSED,1
.note:
  cmp    [.user],0
  jl     .given
  fastcall win_NoteFocus,rbx,[.user]
  cmp    [.user],0
  jne    .done
  mov    eax,[.beside]
  mov    [rbx+VIEW.lent],eax                     ; siehe acc_SetFocus
  jmp    .done
.given:
  cmp    [rbx+VIEW.held],0                       ; Hat fremder Code das Control inzwischen gesperrt, kommt kein
  jne    .done                                   ; win_NoteFocus mehr. Verlassen kann der Benutzer das nächste trotzdem
  fastcall win_FocusOwner,rbx
  test   rax,rax
  jz     .done
  mov    rax,[rax+OBJECT.handle]
  mov    [rbx+VIEW.held],rax
.done:
  xor    eax,eax
  ret
endp

; Setzt ein Hilfsmittel den Fokus auf ein Control, gibt UIA ihn vorher manchmal dem Fenster, das ihn schon hat. Es
; verliert ihn dann an sich selbst. Dabei ändert sich nichts: Sonst schlösse sich ein Menü, und ein Screenreader läse
; zuerst noch das alte Control vor.
func win_OnKillFocus uses rbx, view:i, message:l, wparam:i, lparam:i
  locals
    .left dq ?                                   ; Handle des verlassenen Controls oder 0
  endl
  mov    rbx,[view]
  mov    rax,[rbx+VIEW.window]
  cmp    [wparam],rax
  je     .done
  mov    [.left],0
  mov    [rbx+VIEW.active],0
  fastcall win_Unhook,rbx
  fastcall win_IsBeside,rbx,[wparam]             ; Geht er an ein anderes Fenster, kommt er von dort unverändert wieder
  test   eax,eax
  jz     .no_beside
  mov    [rbx+VIEW.known],0
  xor    eax,eax
  cmp    [win_program],0                         ; ControlFocus in einer anderen View
  cmove  rax,[rbx+VIEW.held]
  mov    [.left],rax
  mov    [rbx+VIEW.held],0
.no_beside:
  mov    rcx,[rbx+VIEW.focus]
  test   rcx,rcx
  jz     .left_it
  fastcall wgt_SetState,rcx,WGT_FOCUSED,0
.left_it:
  fastcall win_PostLeave,rbx,[.left]             ; danach: Ein Zahlenfeld meldet zuerst seinen neuen Wert
.done:
  xor    eax,eax
  ret
endp

; Benutzt das Control eine Taste nicht, kann sie seinen Scrollbereich bewegen. Benutzt es sie, soll es
; auch zu sehen sein.
func win_OnKey uses rbx rsi, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  mov    rsi,[rbx+OBJECT.handle]
  fastcall tip_Dismiss,rbx
  fastcall win_ShowCues,rbx,1
  mov    rcx,[rbx+VIEW.focus]
  test   rcx,rcx
  jz     .unused
  cmp    [message],WM_KEYDOWN
  jne    .no_turn
  cmp    [wparam],VK_F4                          ; Strg+F4 schließt sie
  je     .close
  xor    esi,esi
  cmp    [wparam],VK_NEXT                        ; Strg+Bild ab und auf wechseln die Seite, mit Umschalt den Platz
  je     .turn
  inc    esi
  cmp    [wparam],VK_PRIOR
  jne    .no_turn
.turn:
  invoke GetKeyState,VK_CONTROL
  test   ax,ax
  jns    .no_turn
  invoke GetKeyState,VK_SHIFT
  test   ax,ax
  jns    .no_shift
  fastcall tab_ShiftAround,rbx,esi
  test   eax,eax
  jnz    .used
.no_shift:
  fastcall tab_Turn,rbx,esi
  test   eax,eax
  jnz    .used
  jmp    .no_turn
.close:
  invoke GetKeyState,VK_CONTROL
  test   ax,ax
  jns    .no_turn
  xor    edx,edx
  bt     dword [lparam],30                       ; Wiederholung einer gehaltenen Taste
  setnc  dl
  fastcall tab_CloseAround,rbx,edx
  test   eax,eax
  jnz    .used
.no_turn:
  mov    rsi,[rbx+OBJECT.handle]
  mov    rcx,[rbx+VIEW.focus]
  mov    eax,[message]
  sub    eax,WM_KEYDOWN-WGT_ON_KEYDOWN           ; WM_KEYDOWN, WM_KEYUP, WM_CHAR folgen aufeinander
  mov    edx,eax
  fastcall wgt_Send,rcx,edx,[wparam],[lparam]
  test   eax,eax
  jz     .scroll
  cmp    [message],WM_KEYUP
  je     .used
  fastcall obj_Get,rsi,addr win_class            ; Einfügen kann fremden Code ausführen
  test   rax,rax
  jz     .used
  mov    rcx,[rax+VIEW.focus]
  test   rcx,rcx
  jz     .used
  fastcall scr_Reveal,rcx
.used:
  xor    eax,eax
  ret
.scroll:
  cmp    [message],WM_KEYDOWN
  jne    .unused
  mov    rcx,[rbx+VIEW.focus]
  test   rcx,rcx
  jz     .unused
  fastcall scr_Bubble,rcx,WGT_ON_KEYDOWN,[wparam]
  test   eax,eax
  jnz    .used
.unused:
  mov    rcx,[rbx+VIEW.window]
  invoke DefWindowProcW,rcx,[message],[wparam],[lparam]
  ret
endp
; Alt+Pfeil hoch oder runter klappt eine ComboBox auf und zu. Windows bekommt die Taste trotzdem, sonst
; hielte es Alt für allein gedrückt und ginge beim Loslassen in die Menüleiste
func win_OnSysKey uses rbx, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  fastcall tip_Dismiss,rbx
  mov    rax,[wparam]
  cmp    rax,VK_DOWN
  je     .arrow
  cmp    rax,VK_F10
  je     .f10
  cmp    rax,VK_UP
  jne    .default
.arrow:
  bt     dword [lparam],30                       ; Wiederholung einer gehaltenen Taste
  jc     .default
  fastcall win_ShowCues,rbx,1
  mov    rcx,[rbx+VIEW.focus]
  test   rcx,rcx
  jz     .default
  fastcall wgt_Send,rcx,WGT_ON_DROP,0,0
.default:
  invoke DefWindowProcW,[rbx+VIEW.window],[message],[wparam],[lparam]
  ret
  ; Umschalt+F10 wie die Menütaste. Windows macht das auch, geht aber beim Loslassen noch in sein Systemmenü
.f10:
  invoke GetKeyState,VK_SHIFT
  test   ax,ax
  jns    .default
  bt     dword [lparam],30                       ; gehalten
  jc     .handled
  invoke SendMessageW,[rbx+VIEW.window],WM_CONTEXTMENU,[rbx+VIEW.window],-1
.handled:
  xor    eax,eax
  ret
endp
assert WM_KEYUP-WM_KEYDOWN = WGT_ON_KEYUP-WGT_ON_KEYDOWN & WM_CHAR-WM_KEYDOWN = WGT_ON_CHAR-WGT_ON_KEYDOWN

; Beginn, Fortschritt und Ende einer Eingabe mit der Eingabemethode
func win_OnIme uses rbx, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  mov    rcx,[rbx+VIEW.focus]
  test   rcx,rcx
  jz     .unused
  mov    edx,WGT_ON_IME
  mov    r8d,dword [lparam]
  mov    eax,[message]
  sub    eax,WM_IME_COMPOSITION
  jz     .send
  mov    edx,WGT_ON_IMEEDGE
  xor    r8d,r8d
  cmp    [message],WM_IME_STARTCOMPOSITION
  sete   r8b
.send:
  fastcall wgt_Send,rcx,edx,r8,0
  test   eax,eax
  jz     .unused
  xor    eax,eax
  ret
.unused:
  invoke DefWindowProcW,[rbx+VIEW.window],[message],[wparam],[lparam]
  ret
endp

; Die Eingabemethode soll den laufenden Text nicht selbst anzeigen, das macht das Textfeld
func win_OnImeContext, view:i, message:l, wparam:i, lparam:i
  mov    rcx,[view]
  and    dword [lparam],0FFFFFFFFh-ISC_SHOWUICOMPOSITIONWINDOW
  invoke DefWindowProcW,[rcx+VIEW.window],[message],[wparam],[lparam]
  ret
endp

func win_OnTab uses rbx, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  fastcall scr_Settle,rbx
  fastcall win_ShowCues,rbx,1
  cmp    dword [wparam],WIN_TAB_TEXT
  je     .text
  mov    edx,dword [wparam]
  btr    edx,1
  jnc    .no_turn
  fastcall tip_Dismiss,rbx
  mov    edx,dword [wparam]
  and    edx,1
  fastcall tab_Turn,rbx,edx
  jmp    .done
.text:
  fastcall edt_InsertTab,[rbx+VIEW.focus]
  jmp    .reveal
.no_turn:
  fastcall win_NextFocus,rbx,[rbx+VIEW.focus],dword [wparam]
  test   rax,rax
  jnz    .set
  fastcall win_NextFocus,rbx,0,dword [wparam]    ; von vorn, siehe win_HookProc
  test   rax,rax
  jz     .done
.set:
  fastcall win_SetFocus,rbx,rax
  fastcall win_NoteFocus,rbx,1
.reveal:
  fastcall scr_Reveal,[rbx+VIEW.focus]
.done:
  xor    eax,eax
  ret
endp

; PureBasic wertet Tab schon in WaitWindowEvent() aus und wechselt zum nächsten Gadget, die View
; bekäme die Taste nie zu sehen. Solange sie den Fokus hat, wandelt deshalb ein Hook in ihrem Thread
; Tab in WIN_MSG_TAB um, wenn es in dieser Richtung noch ein Control gibt. Sonst übernimmt PureBasic.
; Ist die View der einzige Tabstopp im Fenster, bliebe PureBasic auf ihr stehen, dann geht es in der
; View von vorn los.
; Scheitert der Hook, springt Tab gleich aus der View, alles andere geht weiter.
; Zerstört: flüchtige Register
func win_Hook uses rbx, view:i
  mov    rbx,[view]
  fastcall win_Unhook,[win_hook_view]
  invoke SetWindowsHookExW,WH_GETMESSAGE,addr win_HookProc,0,[core_thread]
  test   rax,rax
  jz     .done
  mov    [win_hook],rax
  mov    [win_hook_view],rbx
  inc    [mem_count]
.done:
  ret
endp

; Entfernt den Hook, wenn er dieser View gehört. Zerstört: flüchtige Register
func win_Unhook, view:i
  cmp    [win_hook],0
  je     .done
  cmp    rcx,[win_hook_view]
  jne    .done
  invoke UnhookWindowsHookEx,[win_hook]
  mov    [win_hook],0
  mov    [win_hook_view],0
  test   eax,eax
  jz     .done                                   ; bleibt gezählt, Shutdown meldet es
  dec    [mem_count]
.done:
  ret
endp

func win_HookProc uses rbx rsi rdi, code:l, removed:i, message:i
  cmp    [code],HC_ACTION
  jne    .next
  cmp    [pop_view],0                            ; die Taste gehört dem Aufklappfenster
  jne    .next
  cmp    [mbr_mark],0                            ; oder der Menüleiste
  jne    .next
  test   [removed],PM_REMOVE                     ; PureBasic liest mit PM_REMOVE+PM_NOYIELD
  jz     .next
  mov    rbx,[message]
  cmp    [rbx+MSG.message],WM_KEYDOWN
  jne    .next
  cmp    [rbx+MSG.wParam],VK_TAB
  jne    .next
  mov    rsi,[win_hook_view]
  test   rsi,rsi
  jz     .next
  mov    rax,[rsi+VIEW.window]
  cmp    [rbx+MSG.hwnd],rax
  jne    .next
  invoke GetKeyState,VK_SHIFT
  movsx  eax,ax
  shr    eax,31
  mov    edi,eax
  invoke GetKeyState,VK_CONTROL
  test   ax,ax
  jns    .no_control
  fastcall tab_Around,[rsi+VIEW.focus]           ; Strg+Tab gehört dem Programm, außer in Reitern
  or     edi,2
  test   rax,rax
  jnz    .inside
  cmp    edi,2                                   ; und im Editor, dort ist es ein Tabulator
  jne    .next
  fastcall edt_TakesTab,[rsi+VIEW.focus]
  test   eax,eax
  jz     .next
  mov    edi,WIN_TAB_TEXT
  jmp    .inside
.no_control:
  fastcall scr_Settle,rsi
  fastcall win_NextFocus,rsi,[rsi+VIEW.focus],edi
  test   rax,rax
  jnz    .inside
  invoke GetAncestor,[rsi+VIEW.window],GA_ROOT
  invoke GetNextDlgTabItem,rax,[rsi+VIEW.window],edi
  test   rax,rax
  jz     .inside
  cmp    rax,[rsi+VIEW.window]
  jne    .next
.inside:
  mov    [rbx+MSG.message],WIN_MSG_TAB
  mov    [rbx+MSG.wParam],rdi
.next:
  invoke CallNextHookEx,0,[code],[removed],[message]
  ret
endp

; --- Von widget.inc aufgerufen ---

; Ein Control ist nicht mehr bedienbar: nimmt ihm Maus und Fokus. Den Fokus bekommt das nächste,
; sonst das vorige. Zerstört: flüchtige Register
func win_Forget uses rbx rsi, view:i, widget:i
  mov    rbx,[view]
  mov    rsi,[widget]
  cmp    [rbx+VIEW.tip],rsi
  jne    .no_tip
  fastcall tip_Hide,rbx
.no_tip:
  cmp    [pop_owner],rsi
  je     .close
  cmp    [mbr_mark],rsi
  jne    .no_popup
.close:
  fastcall pop_Close
.no_popup:
  fastcall mnu_IsEntry,rsi
  test   eax,eax
  jz     .no_entry
  fastcall pop_CloseFrom,[rsi+MNUITEM.sub]
.no_entry:
  cmp    [rbx+VIEW.hover],rsi
  jne    .no_hover
  fastcall win_SetHover,rbx,0
.no_hover:
  cmp    [rbx+VIEW.capture],rsi
  jne    .no_capture
  fastcall win_CancelCapture,rbx
  invoke ReleaseCapture
.no_capture:
  cmp    [rbx+VIEW.focus],rsi
  jne    .done
  fastcall win_NextFocus,rbx,rsi,0
  test   rax,rax
  jnz    .focus
  fastcall win_NextFocus,rbx,rsi,1
.focus:
  fastcall win_SetFocus,rbx,rax
  fastcall win_NoteFocus,rbx,0
.done:
  ret
endp

; Ein Scrollbereich ist verschwunden: Was von seinem Inhalt Maus oder Fokus hatte, gibt sie ab.
; Zerstört: flüchtige Register
func win_ForgetCovered uses rbx, view:i
  mov    rbx,[view]
  mov    rdx,[pop_owner]
  test   rdx,rdx
  cmovz  rdx,[mbr_mark]
  test   rdx,rdx
  jz     .no_popup
  test   [rdx+WIDGET.flags],WGT_COVERED
  jz     .no_popup
  fastcall pop_Close
.no_popup:
  mov    rdx,[rbx+VIEW.tip]
  test   rdx,rdx
  jz     .no_tip
  test   [rdx+WIDGET.flags],WGT_COVERED
  jz     .no_tip
  fastcall tip_Hide,rbx
.no_tip:
  mov    rdx,[rbx+VIEW.hover]
  test   rdx,rdx
  jz     .no_hover
  test   [rdx+WIDGET.flags],WGT_COVERED
  jz     .no_hover
  fastcall win_Forget,rbx,rdx
.no_hover:
  mov    rdx,[rbx+VIEW.capture]
  test   rdx,rdx
  jz     .no_capture
  test   [rdx+WIDGET.flags],WGT_COVERED
  jz     .no_capture
  fastcall win_Forget,rbx,rdx
.no_capture:
  mov    rdx,[rbx+VIEW.focus]
  test   rdx,rdx
  jz     .done
  test   [rdx+WIDGET.flags],WGT_COVERED
  jz     .done
  fastcall win_Forget,rbx,rdx
.done:
  ret
endp

; Tab soll nur in die View führen, wenn dort ein Control den Fokus annimmt.
; Zerstört: flüchtige Register
func win_UpdateTabStop uses rbx rsi, view:i
  mov    rbx,[view]
  cmp    [rbx+VIEW.window],0
  je     .done
  fastcall win_NextFocus,rbx,0,0
  mov    rsi,rax
  invoke GetWindowLongPtrW,[rbx+VIEW.window],GWL_STYLE
  mov    ecx,eax
  and    ecx,not WS_TABSTOP
  mov    r8d,ecx
  or     r8d,WS_TABSTOP
  test   rsi,rsi
  cmovz  r8d,ecx
  cmp    r8d,eax
  je     .done
  invoke SetWindowLongPtrW,[rbx+VIEW.window],GWL_STYLE,r8
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

win_class     OBJCLASS win_Destroy
win_instance  dq 0
win_buffer    dq 0                               ; WIN_STRIP Pixel
win_hook      dq 0
win_hook_view dq 0
win_focusing  dq 0                               ; Handle der View, die win_FocusWidget gerade aktiviert
win_program   dq 0                               ; <> 0: ControlFocus läuft, der Wechsel kommt also vom Programm
win_messages  dq WM_PAINT,win_OnPaint
              dq WM_ERASEBKGND,win_OnErase
              dq WM_THEMECHANGED,win_OnTheme
              dq WM_SYSCOLORCHANGE,win_OnTheme
              dq WM_PRINTCLIENT,win_OnPrint
              dq WM_MOUSEMOVE,win_OnMouseMove
              dq WM_MOUSELEAVE,win_OnMouseLeave
              dq WM_SETCURSOR,win_OnSetCursor
              dq WM_LBUTTONDOWN,win_OnMouseDown
              dq WM_LBUTTONUP,win_OnMouseUp
              dq WM_CAPTURECHANGED,win_OnCaptureLost
              dq WM_MOUSEWHEEL,win_OnWheel
              dq WM_MOUSEHWHEEL,win_OnWheel
              dq WM_CONTEXTMENU,win_OnContextMenu
              dq WM_KEYDOWN,win_OnKey
              dq WM_KEYUP,win_OnKey
              dq WM_RBUTTONDOWN,win_OnRightDown
              dq WM_RBUTTONUP,win_OnRightUp
              dq WM_MBUTTONDOWN,win_OnMiddle
              dq WM_MBUTTONUP,win_OnMiddle
              dq WM_CHAR,win_OnKey
              dq WM_SYSKEYDOWN,win_OnSysKey
              dq WM_TIMER,win_OnTimer
              dq WM_NCHITTEST,win_OnHitTest
              dq WM_MOUSEACTIVATE,win_OnActivate
              dq WIN_MSG_COMMAND,win_OnCommand
              dq WIN_MSG_ACCESS,win_OnAccess
              dq WIN_MSG_NEWS,win_OnNews
              dq WIN_MSG_LETTER,win_OnLetter
              dq WM_GETOBJECT,win_OnGetObject
              dq WM_IME_SETCONTEXT,win_OnImeContext
              dq WM_IME_STARTCOMPOSITION,win_OnIme
              dq WM_IME_COMPOSITION,win_OnIme
              dq WM_IME_ENDCOMPOSITION,win_OnIme
              dq WIN_MSG_TAB,win_OnTab
              dq WM_SETFOCUS,win_OnSetFocus
              dq WM_KILLFOCUS,win_OnKillFocus
              dq WM_DPICHANGED_AFTERPARENT,win_OnDpi
              dq WM_DESTROY,win_OnClosing
              dq WM_NCDESTROY,win_OnDestroy
              dq 0
win_atom      dd 0
win_class_name du 'AsmUI_View',0
}
