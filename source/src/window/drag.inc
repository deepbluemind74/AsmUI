; window/drag.inc - Drag-and-drop mit OLE: annehmen, was der Benutzer zieht, und selbst etwas ziehen lassen
;
; Ziel ist immer das Fenster der View, sie meldet sich mit dem ersten DropEnable bei Windows an. Welches Control
; unter der Maus es annimmt, entscheidet drg_At. Zieht der Benutzer etwas darüber, steht das in den drg_-Variablen:
; Es gibt nur eine Maus. Gemerkt werden Handles, keine Zeiger, denn dazwischen läuft fremder Code.
;
; Als Quelle dient ein COM-Objekt mit einer Kopie der Daten. Windows darf es länger behalten als das Control und sogar
; länger als bis Shutdown(), es liegt deshalb wie die Objekte für Screenreader im Heap des Prozesses. Seine Referenzen
; zählt access.inc.
;
; COM initialisiert AsmUI nicht. Im Hauptthread hat PureBasic das schon getan.

extrn '__imp_RegisterClipboardFormatW' as RegisterClipboardFormatW:qword

; Was ein Ziel annimmt oder eine Quelle anbietet
AUI_DROP_TEXT    = 1                             ; Text
AUI_DROP_FILES   = 2                             ; Dateien und Ordner
AUI_DROP_PRIVATE = 4                             ; Daten nur für das eigene Programm, andere nehmen sie nicht an

; Was mit den Daten geschieht
AUI_DRAG_NONE = 0                                ; nichts, der Benutzer hat abgebrochen
AUI_DRAG_COPY = 1                                ; kopieren
AUI_DRAG_MOVE = 2                                ; verschieben
assert AUI_DRAG_COPY = DROPEFFECT_COPY & AUI_DRAG_MOVE = DROPEFFECT_MOVE

DRG_EDGE  = 20                                   ; so nah am Rand scrollt es von selbst
DRG_WAIT  = 300                                  ; Millisekunden, bis es damit beginnt
DRG_STEP  = 60                                   ; und zwischen zwei Schritten
DRG_FRAME = 2                                    ; Dicke von Rahmen und Strich am Ziel
DRG_FMT   = AUI_DROP_TEXT+AUI_DROP_FILES+AUI_DROP_PRIVATE

DRG_IDLE   = 0                                   ; drg_state: nichts gedrückt
DRG_ARMED  = 1                                   ; gedrückt, es kann ein Ziehen werden
DRG_ASKED  = 2                                   ; AUI_EVENT_DRAG ist gemeldet

; --- Öffentlich: annehmen ---

; Macht ein Control oder eine ganze View zum Ziel für Drag-and-drop. Legt der Benutzer dort etwas ab, kommt
; AUI::#Event_Drop, EventData() ist das Ziel. Was es war und wohin es soll, sagen DropText, DropFormat, DropAction,
; DropSource, DropIndex, DropX und DropY. Liegen mehrere Ziele übereinander, zählt das oberste, das die Daten nimmt.
; Gesperrte Controls und Textfelder, die nur lesbar sind, nehmen nichts an. Zeilen, Spalten, SVG-Oberflächen und Menüs
; können kein Ziel sein.
; Eingabe: target = Control oder View, formats = Summe aus AUI::#Drop_..., 0 = kein Ziel mehr
; Ausgabe: 1, bei Fehler 0
api DropEnable:l uses rbx rsi, target:i, formats:l
  and    [formats],DRG_FMT
  fastcall drg_Item,[target]
  mov    rbx,rax
  mov    rsi,rdx
  test   rax,rax
  jz     .failed
  cmp    [formats],0
  je     .set
  fastcall drg_Register,rsi
  test   eax,eax
  jz     .failed
.set:
  mov    eax,[formats]
  cmp    rbx,rsi
  je     .view
  mov    [rbx+WIDGET.drops],eax
  jmp    .stored
.view:
  mov    [rbx+VIEW.drops],eax
.stored:
  test   eax,eax
  jnz    .done
  mov    rax,[rbx+OBJECT.handle]
  cmp    rax,[drg_over]
  jne    .others
  fastcall drg_Clear
.others:                                         ; das letzte Ziel meldet auch die View ab
  mov    eax,[rsi+VIEW.drops]
  mov    rcx,[rsi+VIEW.first]
.next:
  test   eax,eax
  jnz    .done
  test   rcx,rcx
  jz     .revoke
  mov    eax,[rcx+WIDGET.drops]
  mov    rcx,[rcx+WIDGET.next]
  jmp    .next
.revoke:
  fastcall drg_Revoke,rsi
.done:
  mov    eax,1
.failed:
  ret
endp

; Nur für das Modul AUI, das daraus DropText() macht: Zeiger gehen nicht nach außen.
; Ausgabe: Text, gültig bis zum nächsten Ablegen, bei Fehler 0
api DropTextPointer:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  mov    rax,[drg_text]
  test   rax,rax
  jnz    .failed
  lea    rax,[txt_empty]
.failed:
  ret
endp

; Art der zuletzt abgelegten Daten.
; Ausgabe: AUI::#Drop_..., 0 = noch nichts abgelegt oder Fehler
api DropFormat:l
  mov    ecx,[drg_last_format]
  fastcall drg_Last,rcx
  ret
endp

; Was der Benutzer beim letzten Ablegen wollte. Mit Strg kopiert er, mit Umschalt verschiebt er. Ohne Taste wird
; verschoben, was aus dem eigenen Programm kommt, und kopiert, was von außen kommt. Dateien aus anderen Programmen
; werden immer kopiert.
; Ausgabe: AUI::#Drag_Copy oder AUI::#Drag_Move, 0 = noch nichts abgelegt oder Fehler
api DropAction:l
  mov    ecx,[drg_last_action]
  fastcall drg_Last,rcx
  ret
endp

; Woher das zuletzt Abgelegte kam.
; Ausgabe: Control oder View aus DragStart, 0 = aus einem anderen Programm, noch nichts abgelegt oder Fehler
api DropSource:i
  mov    rcx,[drg_last_source]
  fastcall drg_Last,rcx
  ret
endp

; Stelle, an die das zuletzt Abgelegte gehört. In Liste und Tabelle ist es die Nummer der Zeile, vor der es stehen
; soll, am Ende die Zahl der Zeilen. In Textfeld und Editor ist es die Stelle im Text wie bei TextFieldSelect.
; Ausgabe: Stelle ab 0, bei allen anderen Zielen -1; auch -1, wenn noch nichts abgelegt wurde oder bei Fehler
api DropIndex:l
  fastcall core_Enter
  mov    ecx,-1
  test   eax,eax
  jz     .done
  cmp    [drg_last_format],0
  cmovne ecx,[drg_last_index]
.done:
  mov    eax,ecx
  ret
endp

; Waagerechte Stelle des letzten Ablegens. In View, Scrollbereich, Gruppenrahmen und Seite ist es die Stelle, an der
; dort ein neues Control anzulegen wäre, sonst zählt sie ab der linken Kante des Controls.
; Ausgabe: logische Einheiten, 0 = noch nichts abgelegt oder Fehler
api DropX:l
  movsxd rcx,[drg_last_x]
  fastcall drg_Last,rcx
  ret
endp

; Senkrechte Stelle des letzten Ablegens, siehe DropX.
; Ausgabe: logische Einheiten, 0 = noch nichts abgelegt oder Fehler
api DropY:l
  movsxd rcx,[drg_last_y]
  fastcall drg_Last,rcx
  ret
endp

; --- Öffentlich: ziehen lassen ---

; Lässt den Benutzer aus einer Liste, einer Tabelle, einem Bild oder einem Label etwas herausziehen (on <> 0). Sobald
; er beginnt, kommt AUI::#Event_Drag, EventData() ist das Control. Das Programm antwortet mit DragStart. In Liste und
; Tabelle wählt Ziehen dann keine Zeilen mehr aus. Ein eigenes Control braucht diese Funktion nicht, es kennt die Maus
; selbst.
; Ausgabe: 1, bei Fehler 0
api DragEnable:l uses rbx, control:i, on:l
  fastcall ctl_Get,[control],0
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  xor    r8d,r8d
  cmp    [on],0
  setne  r8b
  mov    rax,[rbx+OBJECT.class]
  irps class, lst_class tbl_class
  { lea    rcx,[class]
     cmp    rax,rcx
     je     .set }
  irps class, ctl_image ctl_label
  { lea    rcx,[class]
     cmp    rax,rcx
     je     .passive }
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
  ret
.passive:                                        ; sonst ginge die Maus hindurch
  or     [rbx+WIDGET.flags],WGT_PASSIVE
  test   r8d,r8d
  jz     .set
  and    [rbx+WIDGET.flags],not WGT_PASSIVE
.set:
  mov    [rbx+WIDGET.drags],r8d
  mov    eax,1
.failed:
  ret
endp

; Beginnt Drag-and-drop und kehrt erst zurück, wenn der Benutzer loslässt oder abbricht, zum Beispiel mit Escape.
; Der richtige Moment dafür ist AUI::#Event_Drag. Ist die Maustaste schon wieder oben, geschieht nichts. Hat ein Ziel
; im eigenen Programm die Daten bekommen, ist DropSource() danach gleich source, und AUI::#Event_Drop kommt erst noch.
; Bis zur Rückkehr geht kein zweites DragStart und kein Shutdown. Wird source freigegeben, bricht das Ziehen ab.
; Eingabe: source = Control oder View, format = AUI::#Drop_..., andere Werte zählen wie #Drop_Text, text = Text, bei
; #Drop_Files die vollen Pfade, getrennt durch Chr(10), actions = AUI::#Drag_Copy, #Drag_Move oder die Summe, was der
; Benutzer damit tun darf, andere Werte zählen wie die Summe
; Ausgabe: AUI::#Drag_Copy, #Drag_Move oder #Drag_None, auch bei Fehler; ob es einer war, sagt LastError
api DragStart:l uses rbx rsi, source:i, format:l, text:s, actions:l
  locals
    .effect dd ?
  endl
  fastcall drg_Item,[source]
  test   rax,rax
  jz     .failed
  cmp    [drg_own],0
  jne    .busy
  mov    eax,[actions]
  mov    ecx,AUI_DRAG_COPY+AUI_DRAG_MOVE
  and    eax,ecx
  cmovz  eax,ecx
  mov    [actions],eax
  fastcall drg_IsDown
  test   eax,eax
  jz     .none
  fastcall drg_Load
  test   eax,eax
  jz     .system
  fastcall drg_Data,[source],[format],[text]
  mov    rbx,rax
  test   rax,rax
  jz     .none                                   ; kein Speicher oder keine Datei
  fastcall drg_Forget                            ; damit DropSource() danach etwas aussagt
  mov    [drg_own],rbx
  mov    [drg_state],DRG_IDLE
  mov    [.effect],0
  inc    [core_busy]
  lea    rcx,[rbx+8]                             ; IDataObject, die zweite Schnittstelle
  fastcall [drg_DoDragDrop],rcx,rbx,[actions],addr .effect
  mov    esi,eax
  mov    [drg_own],0
  fastcall drg_Clear
  fastcall acc_Release,rbx
  fastcall obj_Leave
  mov    [core_error_ui],AUI_ERROR_NONE          ; dazwischen lief fremder Code
  cmp    esi,DRAGDROP_S_DROP
  jne    .no_drop
  mov    eax,[.effect]
  mov    ecx,AUI_DRAG_COPY
  test   eax,DROPEFFECT_LINK
  cmovnz eax,ecx
  test   eax,AUI_DRAG_MOVE
  jz     .copy
  mov    eax,AUI_DRAG_MOVE
.copy:
  and    eax,[actions]
  ret
.no_drop:
  test   esi,esi
  jns    .none
.system:
  fastcall core_Fail,AUI_ERROR_SYSTEM
  ret
.busy:
  fastcall core_Fail,AUI_ERROR_BUSY
.failed:
  ret
.none:
  xor    eax,eax
  ret
endp

; --- Gemeinsames ---

; Hält der Benutzer die linke Maustaste? GetKeyState kennt nur, was dieser Thread schon gelesen hat. Ging das Loslassen
; an ein anderes Fenster, bleibt es bei "gedrückt", und DoDragDrop wartet, bis sich die Maus wieder regt. Deshalb zählt
; auch die Taste selbst. GetAsyncKeyState weiß nichts davon, wenn der Benutzer die Maustasten vertauscht hat.
; Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func drg_IsDown
  invoke GetKeyState,VK_LBUTTON
  test   ax,ax
  jns    .up
  match =1, GUARD
  { cmp    [drg_test_key],0
     je     .real
     mov    eax,[drg_test_key]
     and    eax,1
     ret
   .real: }
  invoke GetSystemMetrics,SM_SWAPBUTTON
  mov    ecx,VK_LBUTTON
  mov    edx,VK_RBUTTON
  test   eax,eax
  cmovnz ecx,edx
  invoke GetAsyncKeyState,ecx
  test   ax,ax
  jns    .up
  mov    eax,1
  ret
.up:
  xor    eax,eax
  ret
endp

; core_Enter, dann value zurück. Ausgabe: rax = value, bei Fehler 0, zerstört: flüchtige Register
func drg_Last, value:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  mov    rax,[value]
.failed:
  ret
endp

; core_Enter, dann das Handle einer View oder eines Controls übersetzen, das Ziel oder Quelle sein kann.
; Ausgabe: rax = VIEW oder WIDGET, bei Fehler 0 mit Fehlercode, rdx = VIEW, zerstört: flüchtige Register
func drg_Item, handle:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall obj_Get,[handle],0
  test   rax,rax
  jz     .failed
  mov    rdx,rax
  mov    rcx,[rax+OBJECT.class]
  lea    r8,[win_class]
  cmp    rcx,r8
  je     .view
  lea    r8,[ctl_Free]
  cmp    [rcx+WGTCLASS.free],r8                  ; nur dann ist es eine CTLCLASS
  jne    .wrong_type
  test   [rcx+CTLCLASS.caps],CTL_LAYOUT+CTL_BOARD+CTL_ITEM+CTL_BAR
  jnz    .wrong_type
  mov    rdx,[rax+WIDGET.view]
.view:
  cmp    [rdx+VIEW.popup],0
  je     .failed
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; Lädt OLE und Shell beim ersten Gebrauch. Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func drg_Load
  cmp    [drg_loaded],0
  jne    .loaded
  fastcall core_Load,addr acc_com_dll,addr drg_ole_names,addr drg_ole_functions
  test   eax,eax
  jz     .failed
  fastcall core_Load,addr drg_shell_dll,addr drg_shell_names,addr drg_shell_functions
  test   eax,eax
  jz     .failed
  invoke RegisterClipboardFormatW,addr drg_format_name
  mov    [drg_private],eax
  test   eax,eax
  jz     .failed
  mov    [drg_loaded],1
.loaded:
  mov    eax,1
.failed:
  ret
endp

; Legt ein COM-Objekt an, siehe ACCOBJECT.
; Eingabe: kind = drg_kind_..., handle = View oder Control, extra = Platz hinter dem Objekt in Byte
; Ausgabe: rax = ACCOBJECT mit einer Referenz, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func drg_Make uses rbx, kind:i, handle:i, extra:i
  match =1, GUARD
  { cmp    [mem_fail],0                          ; siehe mem_Alloc
     je     .try
     dec    [mem_fail]
     jz     .none
   .try: }
  invoke GetProcessHeap
  mov    r8,[extra]
  add    r8,sizeof.ACCOBJECT
  invoke HeapAlloc,rax,HEAP_ZERO_MEMORY,r8
  mov    rbx,rax
  test   rax,rax
  jz     .none
  lock   inc [acc_objects]
  mov    [rbx+ACCOBJECT.refs],1
  mov    rax,[handle]
  mov    [rbx+ACCOBJECT.handle],rax
  mov    rdx,[kind]
  mov    [rbx+ACCOBJECT.kind],rdx
  mov    rcx,rbx
.table:                                          ; Paare aus IID und Tabelle
  mov    rax,[rdx+8]
  mov    [rcx],rax
  add    rcx,8
  add    rdx,16
  cmp    qword [rdx],0
  jne    .table
  mov    rax,rbx
  ret
.none:
  fastcall core_Fail,AUI_ERROR_OUT_OF_MEMORY
  ret
endp

; Meldet das Fenster einer View als Ziel an, wenn es das noch nicht ist.
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func drg_Register uses rbx rsi, view:i
  mov    rbx,[view]
  cmp    [rbx+VIEW.drop],0
  jne    .done
  fastcall drg_Load
  test   eax,eax
  jz     .system
  fastcall drg_Make,addr drg_kind_target,[rbx+OBJECT.handle],0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  fastcall [drg_RegisterDragDrop],[rbx+VIEW.window],rsi
  test   eax,eax
  jnz    .refused
  mov    [rbx+VIEW.drop],rsi
  inc    [mem_count]
.done:
  mov    eax,1
  ret
.refused:                                        ; meist fehlt OleInitialize in diesem Thread
  fastcall acc_Release,rsi
.system:
  fastcall core_Fail,AUI_ERROR_SYSTEM
.failed:
  ret
endp

; Meldet es wieder ab. Zerstört: flüchtige Register
func drg_Revoke uses rbx, view:i
  mov    rax,[rcx+OBJECT.handle]
  cmp    rax,[drg_view]
  jne    .no_mark
  fastcall drg_Clear
.no_mark:
  mov    rcx,[view]
  xor    ebx,ebx
  xchg   rbx,[rcx+VIEW.drop]
  test   rbx,rbx
  jz     .done
  dec    [mem_count]
  cmp    [rcx+VIEW.window],0
  je     .release
  fastcall [drg_RevokeDragDrop],[rcx+VIEW.window]
.release:
  fastcall acc_Release,rbx
.done:
  ret
endp

; Das Fenster verschwindet, ohne dass ObjectFree aufgerufen wurde. Bei WM_NCDESTROY wäre es zu spät
func win_OnClosing, view:i, message:l, wparam:i, lparam:i
  fastcall drg_Revoke,rcx
  mov    rcx,[view]
  invoke DefWindowProcW,[rcx+VIEW.window],[message],[wparam],[lparam]
  ret
endp

; Vergisst das zuletzt Abgelegte, auch bei Shutdown. Zerstört: flüchtige Register
func drg_Forget
  xor    ecx,ecx
  mov    [drg_last_format],ecx
  mov    [drg_last_action],ecx
  mov    [drg_last_source],rcx
  mov    [drg_last_x],ecx
  mov    [drg_last_y],ecx
  xchg   rcx,[drg_text]
  fastcall mem_Free,rcx
  ret
endp

; --- Maus in der Quelle ---

; Die Maustaste ist auf einem Control unten. Eingabe: x, y in Pixeln der View, zerstört: flüchtige Register
func drg_Press, widget:i, x:l, y:l
  mov    [drg_state],DRG_IDLE
  mov    [drg_late],0
  cmp    [rcx+WIDGET.drags],0
  je     .done
  mov    [drg_state],DRG_ARMED
  mov    rax,[rcx+OBJECT.handle]
  mov    [drg_pressed],rax
  mov    [drg_x],edx
  mov    [drg_y],r8d
.done:
  ret
endp

; Die Maus bewegt sich mit gedrückter Taste. Ab der Strecke, die in Windows eingestellt ist, wird es ein Ziehen.
; Ausgabe: eax = 1, wenn das Control Quelle ist und mit der Bewegung sonst nichts anfangen soll, sonst 0
; Zerstört: flüchtige Register
func drg_Pull uses rbx, widget:i, x:l, y:l
  mov    rbx,[widget]
  xor    eax,eax
  cmp    [rbx+WIDGET.drags],0
  je     .done
  cmp    [drg_state],DRG_ARMED
  jne    .used
  mov    rax,[rbx+OBJECT.handle]
  cmp    [drg_pressed],rax
  jne    .used
  invoke GetSystemMetrics,SM_CXDRAG
  fastcall drg_IsFar,[x],[drg_x],eax
  test   eax,eax
  jnz    .drag
  invoke GetSystemMetrics,SM_CYDRAG
  fastcall drg_IsFar,[y],[drg_y],eax
  test   eax,eax
  jz     .used
.drag:
  mov    [drg_state],DRG_ASKED
  fastcall wgt_Post,rbx,AUI_EVENT_DRAG
.used:
  mov    eax,1
.done:
  ret
endp

; Ausgabe: eax = 1, wenn a und b mindestens so weit auseinander liegen, zerstört: rcx
func drg_IsFar, a:l, b:l, far:l
  sub    ecx,edx
  mov    eax,ecx
  neg    ecx
  cmovns eax,ecx
  cmp    eax,r8d
  setae  al
  movzx  eax,al
  ret
endp

; WGTCLASS.event von Label und Bild
func drg_StillEvent uses rbx, control:i, event:l, a:i, b:i
  mov    rbx,[control]
  cmp    [event],WGT_ON_DOWN
  je     .down
  cmp    [event],WGT_ON_MOVE
  je     .move
  fastcall ctl_PassiveEvent,rbx,[event],[a],[b]
  ret
.down:
  fastcall drg_Press,rbx,dword [a],dword [b]
  mov    eax,1
  ret
.move:
  fastcall drg_Pull,rbx,dword [a],dword [b]
  ret
endp

; --- Die View als Ziel ---

; IDropTarget. Alle vier: Ausgabe eax = HRESULT, zerstört: flüchtige Register. OLE ruft sie in dem Thread auf, der das
; Fenster angemeldet hat, also im UI-Thread. Abgelehnt wird mit *effect = 0

func drg_DragEnter uses rbx, this:i, data:i, keys:l, point:i, effect:i
  mov    ebx,[core_error_ui]                     ; siehe win_Proc
  inc    [core_busy]
  fastcall drg_Offers,[data]
  mov    [drg_offer],eax
  fastcall drg_Track,[this],[keys],[point],[effect],0
  fastcall obj_Leave
  mov    [core_error_ui],ebx
  xor    eax,eax
  ret
endp

func drg_DragOver uses rbx, this:i, keys:l, point:i, effect:i
  mov    ebx,[core_error_ui]
  inc    [core_busy]
  fastcall drg_Track,[this],[keys],[point],[effect],1
  fastcall obj_Leave
  mov    [core_error_ui],ebx
  xor    eax,eax
  ret
endp

func drg_DragLeave, this:i
  fastcall drg_Clear
  xor    eax,eax
  ret
endp

func drg_Drop uses rbx rsi rdi, this:i, data:i, keys:l, point:i, effect:i
  locals
    .handle dq ?
    .format dd ?
    .action dd ?
    .index  dd ?
    .x      dd ?
    .y      dd ?
  endl
  mov    ebx,[core_error_ui]
  mov    rdi,[effect]
  inc    [core_busy]
  fastcall drg_Track,[this],[keys],[point],rdi,0
  mov    rax,[drg_over]
  mov    [.handle],rax
  irps member, format action index
  { mov    eax,[drg_#member]
     mov    [.#member],eax }
  mov    eax,[drg_at_x]
  mov    [.x],eax
  mov    eax,[drg_at_y]
  mov    [.y],eax
  fastcall drg_Clear
  cmp    dword [rdi],0
  je     .done
  fastcall drg_Read,[data],[.format]             ; dabei kann fremder Code laufen
  mov    rsi,rax
  test   rax,rax
  jz     .refuse
  fastcall drg_Item,[.handle]
  test   rax,rax
  jz     .free
  mov    [this],rax
  mov    [point],rdx
  fastcall drg_Forget
  mov    [drg_text],rsi
  irps member, format action index x y
  { mov    eax,[.#member]
     mov    [drg_last_#member],eax }
  mov    rax,[drg_own]
  test   rax,rax
  jz     .foreign
  mov    rax,[rax+ACCOBJECT.handle]
.foreign:
  mov    [drg_last_source],rax
  mov    rcx,[point]
  cmp    [this],rcx
  je     .view
  fastcall wgt_Post,[this],AUI_EVENT_DROP
  jmp    .done
.view:
  cmp    [wgt_callback],0
  je     .done
  fastcall [wgt_callback],[rcx+VIEW.parent],AUI_EVENT_DROP,[.handle]
  jmp    .done
.free:
  fastcall mem_Free,rsi
.refuse:
  mov    dword [rdi],0
.done:
  fastcall obj_Leave
  mov    [core_error_ui],ebx
  xor    eax,eax
  ret
endp

; Welche Formate hat das, was der Benutzer zieht? Solange DragStart läuft, sind es die eigenen Daten.
; Ausgabe: eax = Summe aus AUI_DROP_..., zerstört: flüchtige Register
func drg_Offers uses rbx, data:i
  mov    rax,[drg_own]
  test   rax,rax
  jz     .foreign
  mov    eax,[rax+ACCOBJECT.start]
  ret
.foreign:
  xor    ebx,ebx
  fastcall drg_Has,[data],CF_UNICODETEXT
  test   eax,eax
  jnz    .no_text
  or     ebx,AUI_DROP_TEXT
.no_text:
  fastcall drg_Has,[data],CF_HDROP
  test   eax,eax
  jnz    .no_files
  or     ebx,AUI_DROP_FILES
.no_files:
  mov    eax,ebx
  ret
endp

; Ausgabe: eax = 0, wenn ein fremdes IDataObject dieses Format hat, zerstört: flüchtige Register
func drg_Has, data:i, format:l
  locals
    .format FORMATETC
  endl
  fastcall drg_SetFormat,addr .format,[format]
  comcall [data],IDataObject.QueryGetData,addr .format
  ret
endp

; Füllt ein FORMATETC. Zerstört: rax
func drg_SetFormat, target:i, format:l
  mov    [rcx+FORMATETC.cfFormat],dx
  xor    eax,eax
  mov    [rcx+FORMATETC.ptd],rax
  mov    [rcx+FORMATETC.dwAspect],DVASPECT_CONTENT
  mov    [rcx+FORMATETC.lindex],-1
  mov    [rcx+FORMATETC.tymed],TYMED_HGLOBAL
  ret
endp

; Sucht das Ziel unter der Maus, zeigt es an und trägt ein, was dort geschähe.
; Eingabe: point = POINT des Bildschirms, effect = Adresse, vorher das Erlaubte, scroll = 1: am Rand darf es scrollen
; Zerstört: flüchtige Register
func drg_Track uses rbx rsi, object:i, keys:l, point:i, effect:i, scroll:l
  mov    rax,[object]
  fastcall obj_Get,[rax+ACCOBJECT.handle],addr win_class
  mov    rbx,rax
  test   rax,rax
  jz     .none
  cmp    [rbx+VIEW.closing],0
  jne    .none
  invoke GetAncestor,[rbx+VIEW.window],GA_ROOT   ; gesperrt, solange davor ein Dialog offen ist
  invoke IsWindowEnabled,rax
  test   eax,eax
  jz     .none
  invoke ScreenToClient,[rbx+VIEW.window],addr point
  cmp    [scroll],0
  je     .find
  fastcall drg_Scroll,rbx,dword [point],dword [point+4]
.find:
  fastcall drg_At,rbx,dword [point],dword [point+4]
  mov    rsi,rax
  test   rax,rax
  jz     .none
  mov    [object],rdx                            ; Format
  mov    rax,[effect]
  fastcall drg_Choose,edx,[keys],dword [rax]
  test   eax,eax
  jz     .none
  mov    rcx,[effect]
  mov    [rcx],eax
  mov    ecx,AUI_DRAG_COPY
  cmp    eax,DROPEFFECT_LINK
  cmove  eax,ecx
  mov    [drg_action],eax
  mov    eax,dword [object]
  mov    [drg_format],eax
  fastcall drg_Aim,rbx,rsi,dword [point],dword [point+4]
  ret
.none:
  mov    rax,[effect]
  mov    dword [rax],0
  fastcall drg_Unmark
  ret
endp

; Sucht das oberste Ziel an einer Stelle, das die Daten nimmt.
; Ausgabe: rax = WIDGET, VIEW oder 0, edx = AUI_DROP_..., zerstört: flüchtige Register
func drg_At uses rbx rsi, view:i, x:l, y:l
  locals
    .part RECT
  endl
  fastcall scr_Settle,[view]
  mov    rax,[view]
  mov    rbx,[rax+VIEW.last]
.next:
  test   rbx,rbx
  jz     .view
  mov    esi,[rbx+WIDGET.drops]
  test   esi,esi
  jz     .step
  mov    eax,[rbx+WIDGET.flags]
  and    eax,WGT_VISIBLE+WGT_COVERED
  cmp    eax,WGT_VISIBLE
  jne    .step
  fastcall wgt_Clip,rbx,addr .part
  fastcall drg_IsIn,addr .part,[x],[y]
  test   eax,eax
  jz     .step
  test   [rbx+WIDGET.flags],WGT_ENABLED
  jz     .none
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_FIELD
  jz     .writable
  test   [rbx+FIELD.flags],FLD_READONLY
  jnz    .none
.writable:
  mov    rax,rbx
  and    esi,[drg_offer]
  jnz    .found
.step:
  mov    rbx,[rbx+WIDGET.prev]
  jmp    .next
.view:
  mov    rax,[view]
  mov    esi,[rax+VIEW.drops]
  and    esi,[drg_offer]
  jz     .none
.found:                                          ; Dateien gehen vor: Manche Programme bieten dazu den Pfad als Text an
  mov    edx,AUI_DROP_TEXT
  test   esi,AUI_DROP_FILES+AUI_DROP_PRIVATE
  cmovnz edx,esi
  and    edx,DRG_FMT-AUI_DROP_TEXT
  cmovz  edx,esi
  ret
.none:
  xor    eax,eax
  xor    edx,edx
  ret
endp

; Ausgabe: eax = 1, wenn die Stelle im Rechteck liegt, sonst 0, zerstört: nichts weiter
func drg_IsIn, rect:i, x:l, y:l
  xor    eax,eax
  cmp    edx,[rcx+RECT.left]
  jl     .done
  cmp    edx,[rcx+RECT.right]
  jge    .done
  cmp    r8d,[rcx+RECT.top]
  jl     .done
  cmp    r8d,[rcx+RECT.bottom]
  jge    .done
  inc    eax
.done:
  ret
endp

; Kopieren oder verschieben? Siehe DropAction. Dateien aus anderen Programmen löschte die Quelle nach dem Verschieben,
; bevor das Programm sie gelesen hat.
; Eingabe: keys = MK_..., allowed = DROPEFFECT_..., was die Quelle erlaubt
; Ausgabe: eax = DROPEFFECT_..., 0 = geht nicht, zerstört: flüchtige Register
func drg_Choose, format:l, keys:l, allowed:l
  mov    eax,DROPEFFECT_COPY
  mov    r10d,DROPEFFECT_MOVE
  cmp    [drg_own],0
  jne    .own
  cmp    ecx,AUI_DROP_FILES
  jne    .keys
  and    r8d,not DROPEFFECT_MOVE
  jmp    .chosen
.own:
  and    r8d,not DROPEFFECT_LINK
  mov    eax,r10d
.keys:
  test   edx,MK_SHIFT
  cmovnz eax,r10d
  test   edx,MK_CONTROL
  mov    ecx,DROPEFFECT_COPY
  cmovnz eax,ecx
.chosen:
  test   eax,r8d
  jnz    .done
  xor    eax,DROPEFFECT_COPY+DROPEFFECT_MOVE
  test   eax,r8d
  jnz    .done
  mov    eax,DROPEFFECT_LINK
  and    eax,r8d
.done:
  ret
endp

; Merkt sich das Ziel mit der Stelle darin und lässt es hervorheben.
; Eingabe: item = VIEW oder WIDGET, x, y in Pixeln der View, zerstört: flüchtige Register
func drg_Aim uses rbx rsi rdi, view:i, item:i, x:l, y:l
  locals
    .mark RECT
    .line RECT
    .index dd ?
  endl
  mov    rbx,[item]
  mov    [.index],-1
  xorps  xmm0,xmm0
  movups dqword [.line],xmm0
  cmp    rbx,[view]
  jne    .widget
  invoke GetClientRect,[rbx+VIEW.window],addr .mark
  xor    esi,esi                                 ; esi, edi = Ursprung in Pixeln
  xor    edi,edi
  jmp    .place
.widget:
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_FIELD
  jz     .no_field
  fastcall drg_InText,rbx,[x],[y],addr .line
  jmp    .indexed
.no_field:
  fastcall drg_IsRows,rbx
  test   eax,eax
  jz     .no_rows
  fastcall drg_InRows,rbx,[y],addr .line
.indexed:
  mov    [.index],eax
.no_rows:
  fastcall wgt_Clip,rbx,addr .mark
  fastcall wgt_Limit,addr .line,addr .mark
  mov    esi,[rbx+WIDGET.rect.left]
  mov    edi,[rbx+WIDGET.rect.top]
.place:
  mov    r8d,[x]
  sub    r8d,esi
  mov    r9d,[y]
  sub    r9d,edi
  fastcall drg_Logical,[view],r8d,r9d
  cmp    rbx,[view]
  je     .placed
  mov    rcx,[rbx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_AREA            ; dort zählt die Stelle im Inhalt
  jz     .placed
  add    eax,[rbx+SCROLL.left]
  add    edx,[rbx+CONTROL.value]
.placed:
  mov    [drg_at_x],eax
  mov    [drg_at_y],edx
  mov    eax,[.index]
  mov    [drg_index],eax
  mov    rsi,[rbx+OBJECT.handle]
  movups xmm0,dqword [.mark]
  movups xmm1,dqword [.line]
  cmp    rsi,[drg_over]
  jne    .changed
  movups xmm2,dqword [drg_mark]
  movups xmm3,dqword [drg_line]
  pcmpeqb xmm2,xmm0
  pcmpeqb xmm3,xmm1
  pand   xmm2,xmm3
  pmovmskb eax,xmm2
  cmp    eax,0FFFFh
  je     .done
.changed:
  fastcall drg_Unmark
  movups xmm0,dqword [.mark]
  movups xmm1,dqword [.line]
  movups dqword [drg_mark],xmm0
  movups dqword [drg_line],xmm1
  mov    [drg_over],rsi
  mov    rax,[view]
  mov    rax,[rax+OBJECT.handle]
  mov    [drg_view],rax
  fastcall drg_Redraw
.done:
  ret
endp

; Rechnet Pixel in logische Einheiten um. Ausgabe: eax, edx = x, y, zerstört: flüchtige Register
func drg_Logical, view:i, x:l, y:l
  mov    r9d,[rcx+VIEW.dpi]
  movsxd rax,edx
  imul   rax,rax,WIN_DPI
  movsxd rcx,r8d
  imul   rcx,rcx,WIN_DPI
  cqo
  idiv   r9
  mov    r8d,eax
  mov    rax,rcx
  cqo
  idiv   r9
  mov    edx,eax
  mov    eax,r8d
  ret
endp

; Ist es eine Liste oder Tabelle, also keine ComboBox? Ausgabe: eax = 1 oder 0, zerstört: rdx, r8
func drg_IsRows, widget:i
  xor    eax,eax
  mov    rdx,[rcx+OBJECT.class]
  lea    r8,[ctl_Free]
  cmp    [rdx+WGTCLASS.free],r8
  jne    .done
  test   [rdx+CTLCLASS.caps],CTL_LIST
  jz     .done
  cmp    [rcx+LIST.bar],0
  setne  al
.done:
  ret
endp

; Zwischen welche Zeilen einer Liste oder Tabelle gehört es?
; Eingabe: y in Pixeln der View, line = RECT für den Strich dort
; Ausgabe: eax = Nummer der Zeile dahinter, zerstört: flüchtige Register
func drg_InRows uses rbx rsi rdi r12, list:i, y:l, line:i
  mov    rbx,[list]
  mov    rdi,[line]
  xor    esi,esi                                 ; esi = Ergebnis
  cmp    [rbx+LIST.count],0
  je     .found
  fastcall lst_At,rbx,[y]
  test   eax,eax
  cmovns esi,eax
  cmp    esi,[rbx+LIST.count]
  jae    .end
  fastcall lst_Edge,rbx,esi
  mov    r12d,eax
  lea    edx,[rsi+1]
  fastcall lst_Edge,rbx,edx
  add    r12d,eax
  sar    r12d,1
  cmp    [y],r12d
  jl     .found
  inc    esi
  jmp    .found
.end:
  mov    esi,[rbx+LIST.count]
.found:
  fastcall ctl_Px,rbx,LST_FRAME
  mov    r12d,eax
  mov    eax,[rbx+WIDGET.rect.left]
  add    eax,r12d
  mov    [rdi+RECT.left],eax
  mov    eax,[rbx+WIDGET.rect.right]
  sub    eax,r12d
  mov    [rdi+RECT.right],eax
  fastcall bar_Shown,[rbx+LIST.bar]
  test   eax,eax
  jz     .no_bar
  mov    rax,[rbx+LIST.bar]
  mov    eax,[rax+WIDGET.rect.left]
  mov    [rdi+RECT.right],eax
.no_bar:
  fastcall lst_Edge,rbx,esi
  mov    [y],eax
  fastcall ctl_Px,rbx,DRG_FRAME
  mov    r12d,eax                                ; r12d = Dicke
  shr    eax,1
  sub    [y],eax
  mov    eax,[rbx+WIDGET.rect.bottom]            ; ganz unten und ganz oben rückt er in die Liste
  sub    eax,r12d
  sub    eax,r12d
  cmp    [y],eax
  jle    .top
  mov    [y],eax
.top:
  fastcall lst_Head,rbx
  add    eax,LST_FRAME
  fastcall ctl_Px,rbx,eax
  add    eax,[rbx+WIDGET.rect.top]
  cmp    [y],eax
  jge    .set
  mov    [y],eax
.set:
  mov    eax,[y]
  mov    [rdi+RECT.top],eax
  add    eax,r12d
  mov    [rdi+RECT.bottom],eax
  mov    eax,esi
  ret
endp

; Vor welches Zeichen eines Textfelds oder Editors gehört es?
; Eingabe: x, y in Pixeln der View, line = RECT für den Strich dort, bleibt ohne Speicher, wie es ist
; Ausgabe: eax = Stelle im Text, zerstört: flüchtige Register
func drg_InText uses rbx rsi rdi, field:i, x:l, y:l, line:i
  locals
    .hit TXTHIT
  endl
  mov    rbx,[field]
  mov    rdi,[line]
  fastcall fld_Finish,rbx                        ; sonst zählten die Zeichen der Eingabemethode mit
  mov    esi,[rbx+FIELD.length]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .hit_text
  fastcall edt_Inside,rbx,[y]                    ; unter der letzten sichtbaren Reihe wäre der Strich nicht zu sehen
  mov    [y],eax
.hit_text:
  fastcall fld_HitMouse,rbx,[x],[y],addr .hit
  test   eax,eax
  jz     .done
  mov    esi,[.hit.edge]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jnz    .lines
  mov    eax,[.hit.x]
  cmp    esi,[.hit.start]
  cmovne eax,[.hit.right]
  mov    [rdi+RECT.left],eax
  fastcall fld_Px,rbx,FLD_INSET
  add    eax,[rbx+WIDGET.rect.left]
  sub    eax,[rbx+FIELD.scroll]
  add    [rdi+RECT.left],eax
  mov    eax,[.hit.top]
  add    eax,[rbx+WIDGET.rect.top]
  mov    [rdi+RECT.top],eax
  mov    eax,[.hit.bottom]
  add    eax,[rbx+WIDGET.rect.top]
  mov    [rdi+RECT.bottom],eax
  jmp    .width
.lines:
  fastcall edt_LineFor,rbx,esi,rdi
.width:
  fastcall ctl_Px,rbx,DRG_FRAME
  add    eax,[rdi+RECT.left]
  mov    [rdi+RECT.right],eax
.done:
  mov    eax,esi
  ret
endp

; Nah am oberen oder unteren Rand scrollen Liste, Tabelle, Editor und Scrollbereich von selbst, damit der Benutzer jede
; Stelle erreicht. Ist der innere am Ende, kommt der nächste an die Reihe.
; Zerstört: flüchtige Register
func drg_Scroll uses rbx rsi, view:i, x:l, y:l
  locals
    .part RECT
    .now  dq ?
  endl
  fastcall fad_Clock
  mov    [.now],rax
  fastcall win_Find,[view],[x],[y],1
  mov    rbx,rax
.next:
  test   rbx,rbx
  jz     .none
  test   [rbx+WIDGET.flags],WGT_ENABLED
  jz     .step
  fastcall drg_CanScroll,rbx
  test   eax,eax
  jz     .step
  fastcall wgt_Clip,rbx,addr .part
  mov    rax,[view]
  fastcall win_Scale,DRG_EDGE,[rax+VIEW.dpi]
  mov    ecx,[.part.bottom]
  sub    ecx,[.part.top]
  sar    ecx,2                                   ; in einem niedrigen bleibt die Mitte frei
  cmp    eax,ecx
  cmovg  eax,ecx
  mov    esi,-1                                  ; esi = Richtung
  mov    ecx,[.part.top]
  add    ecx,eax
  cmp    [y],ecx
  jl     .edge
  mov    esi,1
  mov    ecx,[.part.bottom]
  sub    ecx,eax
  cmp    [y],ecx
  jl     .step
.edge:
  cmp    [drg_roll],esi
  je     .same
  mov    [drg_roll],esi
  mov    rax,[.now]
  add    rax,DRG_WAIT
  mov    [drg_roll_time],rax
  ret
.same:
  mov    rax,[.now]
  cmp    rax,[drg_roll_time]
  jb     .done
  fastcall drg_ScrollBy,rbx,esi
  test   eax,eax
  jz     .step
  mov    rax,[.now]
  add    rax,DRG_STEP
  mov    [drg_roll_time],rax
.done:
  ret
.step:
  mov    rbx,[rbx+WIDGET.area]
  jmp    .next
.none:
  mov    [drg_roll],0
  ret
endp

; Ausgabe: eax = 0, wenn ein Control nichts zu scrollen hat, zerstört: flüchtige Register
func drg_CanScroll uses rbx, widget:i
  mov    rbx,[widget]
  fastcall drg_IsRows,rbx
  test   eax,eax
  jnz    .done
  mov    rdx,[rbx+OBJECT.class]
  lea    r8,[ctl_Free]
  cmp    [rdx+WGTCLASS.free],r8
  jne    .done
  mov    eax,[rdx+CTLCLASS.caps]
  and    eax,CTL_LINES+CTL_SCROLL
.done:
  ret
endp

; Scrollt um eine Zeile, direction = -1 hoch, 1 runter. Ausgabe: eax = 0, wenn es schon am Ende ist
; Zerstört: flüchtige Register
func drg_ScrollBy uses rbx, widget:i, direction:l
  mov    rbx,[widget]
  mov    rax,[rbx+OBJECT.class]
  mov    eax,[rax+CTLCLASS.caps]
  test   eax,CTL_LINES
  jnz    .lines
  test   eax,CTL_LIST
  jnz    .rows
  movsxd rdx,[direction]
  imul   rdx,rdx,2*SCR_LINE
  fastcall scr_ScrollBy,rbx,rdx,1
  ret
.rows:
  movsxd rdx,[direction]
  imul   rdx,rdx,LST_ROW
  movsxd rax,[rbx+LIST.top]
  add    rdx,rax
  fastcall lst_ScrollTo,rbx,rdx
  ret
.lines:
  fastcall edt_ScrollBy,rbx,[direction]
  ret
endp

; Über dieser View wird nichts mehr gezogen. Zerstört: flüchtige Register
func drg_Clear
  mov    [drg_roll],0
  fastcall drg_Unmark
  ret
endp

; Es gibt kein Ziel mehr. Zerstört: flüchtige Register
func drg_Unmark
  cmp    [drg_over],0
  je     .done
  mov    [drg_over],0
  fastcall drg_Redraw
  mov    [drg_view],0
.done:
  ret
endp

; Lässt neu zeichnen, wo das Ziel hervorgehoben ist oder war. Zerstört: flüchtige Register
func drg_Redraw uses rbx
  mov    ebx,[core_error_ui]
  fastcall obj_Get,[drg_view],addr win_class
  mov    [core_error_ui],ebx
  test   rax,rax
  jz     .done
  cmp    [rax+VIEW.window],0
  je     .done
  invoke InvalidateRect,[rax+VIEW.window],addr drg_mark,0
.done:
  ret
endp

; Zeichnet einen Rahmen um das Ziel und einen Strich an die Stelle darin, über alle Controls.
; Zerstört: flüchtige Register
func drg_Paint uses rbx rsi rdi r12, view:i, canvas:i
  cmp    [drg_over],0
  je     .done
  mov    rax,[rcx+OBJECT.handle]
  cmp    rax,[drg_view]
  jne    .done
  mov    edx,[rcx+VIEW.dpi]
  fastcall win_Scale,DRG_FRAME,edx
  mov    ebx,eax                                 ; ebx = Dicke
  mov    esi,[drg_mark.left]
  mov    edi,[drg_mark.top]
  mov    r12d,[drg_mark.right]
  sub    r12d,esi                                ; r12d = Breite, [view] = Höhe
  mov    eax,[drg_mark.bottom]
  sub    eax,edi
  mov    dword [view],eax
  fastcall drg_Fill,[canvas],esi,edi,r12d,ebx
  fastcall drg_Fill,[canvas],esi,edi,ebx,dword [view]
  mov    r8d,[drg_mark.bottom]
  sub    r8d,ebx
  fastcall drg_Fill,[canvas],esi,r8d,r12d,ebx
  mov    edx,[drg_mark.right]
  sub    edx,ebx
  fastcall drg_Fill,[canvas],edx,edi,ebx,dword [view]
  mov    r9d,[drg_line.right]
  sub    r9d,[drg_line.left]
  mov    r10d,[drg_line.bottom]
  sub    r10d,[drg_line.top]
  fastcall drg_Fill,[canvas],[drg_line.left],[drg_line.top],r9d,r10d
.done:
  ret
endp

; Füllt ein Rechteck mit der Akzentfarbe. Zerstört: flüchtige Register
func drg_Fill, canvas:i, x:l, y:l, width:l, height:l
  locals
    .paint GFXPAINT
  endl
  test   r9d,r9d
  jle    .done
  cmp    [height],0
  jle    .done
  mov    [.paint.type],GFX_SOLID
  mov    eax,[ctl_colors_accent]
  mov    [.paint.color1],eax
  fastcall gfx_Shape,[canvas],[x],[y],[width],[height],0,GFX_FILL,addr .paint
.done:
  ret
endp

; --- Daten lesen ---

; Holt die Daten.
; Ausgabe: rax = Text im eigenen Heap, Dateien durch Chr(10) getrennt, bei Fehler 0, zerstört: flüchtige Register
func drg_Read uses rbx rsi rdi, data:i, format:l
  locals
    .format FORMATETC
    .medium STGMEDIUM
    .count  dd ?
  endl
  mov    rsi,[drg_own]
  test   rsi,rsi
  jz     .foreign
  mov    ebx,[rsi+ACCOBJECT.stop]
  lea    rcx,[rbx*2+2]
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .done
  add    rsi,sizeof.ACCOBJECT
  mov    rdi,rax
  mov    ecx,ebx
  rep    movsw
  ret
.foreign:
  mov    edx,CF_UNICODETEXT
  mov    ecx,CF_HDROP
  cmp    [format],AUI_DROP_FILES
  cmove  edx,ecx
  fastcall drg_SetFormat,addr .format,edx
  xorps  xmm0,xmm0
  movups dqword [.medium],xmm0
  mov    [.medium.pUnkForRelease],0
  comcall [data],IDataObject.GetData,addr .format,addr .medium
  test   eax,eax
  jnz    .none
  xor    ebx,ebx
  cmp    [.medium.tymed],TYMED_HGLOBAL
  jne    .release
  cmp    [.medium.hGlobal],0
  je     .release
  cmp    [format],AUI_DROP_FILES
  je     .files
  fastcall clp_Take,[.medium.hGlobal],addr .count
  jmp    .taken
.files:
  fastcall drg_ReadFiles,[.medium.hGlobal]
.taken:
  mov    rbx,rax
.release:
  fastcall [drg_ReleaseStgMedium],addr .medium
  mov    rax,rbx
.done:
  ret
.none:
  xor    eax,eax
  ret
endp

; Macht aus einem HDROP einen Text. Ausgabe wie drg_Read
func drg_ReadFiles uses rbx rsi rdi r12 r13, drop:i
  fastcall [drg_DragQueryFileW],[drop],-1,0,0
  mov    r12d,eax                                ; r12d = Zahl der Dateien
  test   eax,eax
  jz     .none
  xor    esi,esi
  xor    ebx,ebx                                 ; rbx = Zeichen mit Trennern
.measure:
  fastcall [drg_DragQueryFileW],[drop],esi,0,0
  mov    eax,eax
  lea    rbx,[rbx+rax+1]
  inc    esi
  cmp    esi,r12d
  jb     .measure
  lea    rcx,[rbx*2+2]
  fastcall mem_Alloc,rcx
  mov    r13,rax
  test   rax,rax
  jz     .done
  mov    rdi,rax
  xor    esi,esi
.copy:
  mov    r9d,ebx
  inc    r9d
  fastcall [drg_DragQueryFileW],[drop],esi,rdi,r9d
  mov    eax,eax
  sub    rbx,rax
  dec    rbx
  lea    rdi,[rdi+rax*2+2]
  mov    word [rdi-2],10
  inc    esi
  cmp    esi,r12d
  jb     .copy
  mov    word [rdi-2],0                          ; hinter der letzten steht keiner
  mov    rax,r13
.done:
  ret
.none:
  xor    eax,eax
  ret
endp

; --- Die Quelle ---

; Legt das Objekt für DragStart an. Hinter ACCOBJECT stehen die Daten als Text, start ist das Format, stop die Länge.
; Ausgabe: rax = ACCOBJECT, 0 ohne Fehlercode, wenn keine Datei genannt ist, bei Fehler 0 mit Fehlercode
; Zerstört: flüchtige Register
func drg_Data uses rbx rsi rdi, source:i, format:l, data:s
  mov    eax,[format]
  mov    ecx,AUI_DROP_TEXT
  cmp    eax,AUI_DROP_FILES
  je     .known
  cmp    eax,AUI_DROP_PRIVATE
  cmovne eax,ecx
.known:
  mov    [format],eax
  xor    ebx,ebx
  mov    rsi,[data]
  test   rsi,rsi
  jz     .counted
  invoke lstrlenW,rsi
  mov    ebx,eax
.counted:
  lea    r8,[rbx*2+2]
  fastcall drg_Make,addr drg_kind_data,[source],r8
  test   rax,rax
  jz     .done
  mov    edx,[format]
  mov    [rax+ACCOBJECT.start],edx
  lea    rdi,[rax+sizeof.ACCOBJECT]
  mov    r8,rdi
  cmp    edx,AUI_DROP_FILES
  je     .files
  mov    ecx,ebx
  rep    movsw
  jmp    .copied
.files:                                          ; leere Zeilen fallen weg, auch Chr(13) aus Chr(13) + Chr(10)
  mov    ecx,10                                  ; ecx = Zeichen davor
.char:
  dec    ebx
  js     .last
  movzx  edx,word [rsi]
  add    rsi,2
  cmp    edx,13
  je     .char
  cmp    edx,10
  jne    .put
  cmp    ecx,10
  je     .char
.put:
  mov    [rdi],dx
  add    rdi,2
  mov    ecx,edx
  jmp    .char
.last:
  cmp    rdi,r8
  je     .nothing
  cmp    word [rdi-2],10
  jne    .copied
  sub    rdi,2
  mov    word [rdi],0
.copied:
  sub    rdi,r8
  shr    rdi,1
  mov    [rax+ACCOBJECT.stop],edi
.done:
  ret
.nothing:
  fastcall acc_Release,rax
  xor    eax,eax
  ret
endp

; IDropSource. Loslassen legt ab, Escape und die rechte Maustaste brechen ab, ebenso das Ende der Quelle
func drg_QueryContinue uses rbx, this:i, escape:l, keys:l
  mov    eax,DRAGDROP_S_CANCEL
  cmp    [escape],0
  jne    .done
  test   [keys],MK_RBUTTON
  jnz    .done
  mov    ebx,[core_error_ui]
  mov    rax,[this]
  fastcall obj_Get,[rax+ACCOBJECT.handle],0
  mov    [core_error_ui],ebx
  mov    ecx,DRAGDROP_S_CANCEL
  test   rax,rax
  mov    eax,ecx
  jz     .done
  mov    eax,DRAGDROP_S_DROP
  test   [keys],MK_LBUTTON
  jz     .done
  xor    eax,eax
.done:
  ret
endp

; Den Mauszeiger bestimmt Windows
func drg_GiveFeedback, this:i, effect:l
  mov    eax,DRAGDROP_S_USEDEFAULTCURSORS
  ret
endp

; IDataObject, die zweite Schnittstelle: this zeigt hinter die erste

; Ausgabe: eax = Nummer des Formats für Windows, zerstört: rcx, rdx
func drg_Native, object:i
  mov    edx,[rcx+ACCOBJECT.start]
  mov    eax,CF_HDROP
  cmp    edx,AUI_DROP_FILES
  je     .done
  mov    eax,CF_UNICODETEXT
  cmp    edx,AUI_DROP_PRIVATE
  cmove  eax,[drg_private]
.done:
  ret
endp

func drg_QueryGetData, this:i, format:i
  test   rdx,rdx
  jz     .invalid
  sub    rcx,8
  fastcall drg_Native,rcx
  mov    rdx,[format]
  cmp    [rdx+FORMATETC.cfFormat],ax
  jne    .other
  cmp    [rdx+FORMATETC.dwAspect],DVASPECT_CONTENT
  jne    .other
  test   [rdx+FORMATETC.tymed],TYMED_HGLOBAL
  jz     .other
  xor    eax,eax
  ret
.other:
  mov    eax,DV_E_FORMATETC
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
endp

func drg_GetData uses rbx rsi rdi, this:i, format:i, medium:i
  mov    eax,E_INVALIDARG
  test   r8,r8
  jz     .done
  fastcall drg_QueryGetData,rcx,rdx
  test   eax,eax
  jnz    .done
  mov    rsi,[this]
  sub    rsi,8
  mov    edx,[rsi+ACCOBJECT.stop]                ; mit zwei Nullen am Ende, bei Dateien davor DROPFILES
  lea    rdx,[rdx*2+4+sizeof.DROPFILES]
  invoke GlobalAlloc,GMEM_MOVEABLE,rdx
  mov    rbx,rax
  test   rax,rax
  jz     .no_memory
  invoke GlobalLock,rbx
  mov    rdi,rax
  test   rax,rax
  jz     .free
  mov    ecx,[rsi+ACCOBJECT.stop]
  cmp    [rsi+ACCOBJECT.start],AUI_DROP_FILES
  je     .files
  add    rsi,sizeof.ACCOBJECT
  rep    movsw
  jmp    .end
.files:
  mov    [rdi+DROPFILES.pFiles],sizeof.DROPFILES
  mov    qword [rdi+DROPFILES.pt],0
  mov    [rdi+DROPFILES.fNC],0
  mov    [rdi+DROPFILES.fWide],1
  add    rdi,sizeof.DROPFILES
  add    rsi,sizeof.ACCOBJECT
.char:                                           ; jede Datei endet mit einer Null, die letzte mit zweien
  movzx  eax,word [rsi]
  xor    edx,edx
  cmp    eax,10
  cmove  eax,edx
  mov    [rdi],ax
  add    rsi,2
  add    rdi,2
  dec    ecx
  jnz    .char
.end:
  mov    dword [rdi],0
  invoke GlobalUnlock,rbx
  mov    rdx,[medium]
  mov    [rdx+STGMEDIUM.tymed],TYMED_HGLOBAL
  mov    [rdx+STGMEDIUM.hGlobal],rbx
  mov    [rdx+STGMEDIUM.pUnkForRelease],0
  xor    eax,eax
.done:
  ret
.free:
  invoke GlobalFree,rbx
.no_memory:
  mov    eax,E_OUTOFMEMORY
  ret
endp

func drg_Canonical, this:i, format:i, result:i
  mov    eax,E_INVALIDARG
  test   r8,r8
  jz     .done
  mov    [r8+FORMATETC.ptd],0
  mov    eax,DATA_S_SAMEFORMATETC
.done:
  ret
endp

func drg_EnumFormat, this:i, direction:l, result:i
  locals
    .format FORMATETC
  endl
  cmp    edx,1                                   ; DATADIR_GET
  jne    .none
  sub    rcx,8
  fastcall drg_Native,rcx
  fastcall drg_SetFormat,addr .format,eax
  fastcall [drg_SHCreateStdEnumFmtEtc],1,addr .format,[result]
  ret
.none:
  mov    eax,E_NOTIMPL
  ret
endp

func drg_NotDone, this:i
  mov    eax,E_NOTIMPL
  ret
endp

func drg_NoAdvice, this:i
  mov    eax,OLE_E_ADVISENOTSUPPORTED
  ret
endp

postpone
{
section '.data' data readable writeable align 16

drg_mark   RECT                                  ; Rahmen und Strich, in Pixeln der View
drg_line   RECT
drg_over   dq 0                                  ; Ziel unter der Maus, 0 = keins
drg_view   dq 0                                  ; und seine View
drg_offer  dd 0                                  ; Formate der Daten, solange sie über einer View sind
drg_format dd 0                                  ; das nimmt das Ziel
drg_action dd 0                                  ; AUI_DRAG_...
drg_index  dd 0                                  ; Stelle, siehe DropIndex
drg_at_x   dd 0                                  ; siehe DropX
drg_at_y   dd 0

drg_roll      dd 0                               ; Richtung, in die es am Rand scrollt oder scrollen wird
              dd 0
drg_roll_time dq 0                               ; Zeit des nächsten Schritts

drg_text        dq 0                             ; das zuletzt Abgelegte
drg_last_source dq 0
drg_last_format dd 0                             ; 0 = noch nichts
drg_last_action dd 0
drg_last_index  dd 0
drg_last_x      dd 0
drg_last_y      dd 0

drg_state   dd 0                                 ; DRG_...
drg_pressed dq 0                                 ; Handle der Quelle, auf der die Maustaste unten ist
drg_x       dd 0                                 ; und die Stelle in Pixeln der View
drg_y       dd 0
drg_late    dd 0                                 ; 1 = die Zeile wird erst beim Loslassen gewählt, siehe lst_Event
drg_late_row  dd 0
drg_late_keys dd 0
drg_loaded  dd 0
drg_own     dq 0                                 ; ACCOBJECT mit den eigenen Daten, solange DragStart läuft
drg_private dd 0                                 ; Nummer des Formats für AUI_DROP_PRIVATE
match =1, GUARD
\{ drg_test_key dd 0 \}                           ; für Tests: 0 = die Maustaste selbst zählt, 1 = unten, 2 = oben

align 8
drg_kind_target dq IID_IDropTarget,drg_target_table,0
drg_kind_data   dq IID_IDropSource,drg_source_table,IID_IDataObject,drg_data_table,0
drg_target_table dq acc_Query0,acc_AddRef0,acc_Release0,drg_DragEnter,drg_DragOver,drg_DragLeave,drg_Drop
assert $-drg_target_table = IDropTarget.end
drg_source_table dq acc_Query0,acc_AddRef0,acc_Release0,drg_QueryContinue,drg_GiveFeedback
assert $-drg_source_table = IDropSource.end
drg_data_table dq acc_Query1,acc_AddRef1,acc_Release1,drg_GetData,drg_NotDone,drg_QueryGetData,drg_Canonical
               dq drg_NotDone,drg_EnumFormat,drg_NoAdvice,drg_NoAdvice,drg_NoAdvice
assert $-drg_data_table = IDataObject.end

drg_ole_functions:                               ; Reihenfolge wie drg_ole_names
drg_RegisterDragDrop dq 0
drg_RevokeDragDrop   dq 0
drg_DoDragDrop       dq 0
drg_ReleaseStgMedium dq 0
drg_shell_functions:
drg_DragQueryFileW         dq 0
drg_SHCreateStdEnumFmtEtc  dq 0

drg_shell_dll   du 'shell32.dll',0
drg_format_name du 'AsmUI private data',0
drg_ole_names   db 'RegisterDragDrop',0,'RevokeDragDrop',0,'DoDragDrop',0,'ReleaseStgMedium',0,0
drg_shell_names db 'DragQueryFileW',0,'SHCreateStdEnumFmtEtc',0,0
}
