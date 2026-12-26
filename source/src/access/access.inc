; access/access.inc - Barrierefreiheit: UI Automation (UIA) für Screenreader und andere Hilfen
;
; Ein Screenreader fragt das Fenster der View mit WM_GETOBJECT nach einem Provider. Erst dann lädt AsmUI
; UIAutomationCore.dll. Ein Provider steht für ein Element: View, Control, Zeile einer Liste oder Teil einer
; Tabelle. Er merkt sich nur Handle und Zeile, nie einen Zeiger. Behält ihn der Screenreader länger, als es das
; Control gibt, bekommt er UIA_E_ELEMENTNOTAVAILABLE.
;
; Jeder COM-Aufruf geht über acc_Enter in den UI-Thread und läuft dort mit acc_Run. Weil der Provider
; UseComThreading verlangt, ist er in den meisten Programmen schon dort.
;
; Die übrigen Dateien: element.inc hat Baum und Eigenschaften, pattern.inc die Bedienung, grid.inc die Tabelle,
; range.inc den Text im Textfeld, news.inc die Ereignisse.

extrn '__imp_GetProcessHeap' as GetProcessHeap:qword
extrn '__imp_AcquireSRWLockExclusive' as AcquireSRWLockExclusive:qword
extrn '__imp_ReleaseSRWLockExclusive' as ReleaseSRWLockExclusive:qword
extrn '__imp_SendMessageW' as SendMessageW:qword
extrn '__imp_IsWindowEnabled' as IsWindowEnabled:qword

; Ein COM-Objekt für UIA. Es liegt im Heap des Prozesses, weil es Shutdown() überleben kann
struct ACCOBJECT
  tables rq 3                                    ; je Schnittstelle ein Zeiger auf ihre Tabelle
  kind   dq ?                                    ; acc_kind_...
  handle dq ?                                    ; View oder Control
  window dq ?                                    ; Fenster seiner View
  root   dq ?                                    ; Provider der View, bei ihr selbst 0
  refs   dd ?
  row    dd ?                                    ; Zeile einer Liste oder ComboBox, sonst -1, siehe grid.inc
  start  dd ?                                    ; Textbereich: Anfang und Ende
  stop   dd ?
ends

; Eine Methode, angelegt von acc_interface
struct ACCMETHOD
  run    dq ?                                    ; func(ACCCALL, VIEW oder CONTROL): eax = HRESULT, bei ACC_ALWAYS
                                                 ; func(ACCCALL)
  slot   db ?                                    ; Platz der Schnittstelle in ACCOBJECT.tables
  result db ?                                    ; der wievielte Parameter das Ergebnis aufnimmt, 0 = keiner
  bytes  db ?                                    ; so viele werden vorher genullt
  flags  db ?                                    ; ACC_...
         dd ?
ends

ACC_DOUBLES = 1                                  ; die ersten beiden Parameter sind Gleitkommazahlen
ACC_ACTION  = 2                                  ; tut, was sonst der Benutzer tut: nur wenn er es auch könnte
ACC_PLAIN   = 4                                  ; nicht bei einem Passwortfeld
ACC_ALWAYS  = 8                                  ; weiß ACCOBJECT allein: geht in jedem Thread und auch nach dem Ende
                                                 ; des Elements, sonst könnte UIA es nicht mehr loslassen

; Ein laufender Aufruf. Die Reihenfolge ist die der Parameter
struct ACCCALL
  object dq ?                                    ; ACCOBJECT
  a      dq ?
  b      dq ?
  c      dq ?
  d      dq ?
  method dq ?                                    ; ACCMETHOD
  result dd ?                                    ; HRESULT
         dd ?
ends

; Legt die Tabelle einer Schnittstelle an. Je Methode: Funktion, dann result, bytes und flags von ACCMETHOD.
; Eingabe: size = Länge der Tabelle aus sdk.inc, slot = Platz in ACCOBJECT.tables
macro acc_interface name,size,slot,[function,result,bytes,flags]
{ common
    assert slot < 3
  forward
    local ..stub,..method
    align 16
    ..stub:
      lea    rax,[..method]
      jmp    acc_Enter
  common
    postpone
    \{
    section '.data' data readable writeable align 16
    name dq acc_Query#slot,acc_AddRef#slot,acc_Release#slot
  forward
    dq ..stub
  common
    assert $-name = size
  forward
    ..method dq function
             db slot,result,bytes,flags
             dd 0
  common
    \} }

; Bereiche für ControlSetAccessibleLandmark
AUI_LANDMARK_NONE       = 0                      ; kein Bereich
AUI_LANDMARK_MAIN       = 1                      ; Hauptteil, davon nur einer je Fenster
AUI_LANDMARK_NAVIGATION = 2                      ; Navigation
AUI_LANDMARK_SEARCH     = 3                      ; Suche
AUI_LANDMARK_FORM       = 4                      ; Formular
AUI_LANDMARK_REGION     = 5                      ; ein anderer, ihn beschreibt sein Name

; Werte für ControlSetAccessibleLive, dieselben wie in LiveSetting von UI Automation
AUI_LIVE_OFF       = 0                           ; nur auf Nachfrage vorlesen
AUI_LIVE_POLITE    = 1                           ; vorlesen, sobald der Screenreader mit seinem Satz fertig ist
AUI_LIVE_ASSERTIVE = 2                           ; sofort, nur für Dringendes

; --- Öffentlich ---

; Gibt einem Control einen Namen für Screenreader. Nötig ist das nur, wenn er sich nicht von selbst
; ergibt, nämlich aus der eigenen Beschriftung, bei Textfeld, Editor, Zahlenfeld, Slider, Drehregler,
; Fortschrittsbalken, Liste, Tabelle und ComboBox aus dem Label, das unmittelbar davor angelegt wurde, und sonst aus dem Tooltip. Zu sehen ist
; er nirgends. Zeilen, Spalten und SVG-Oberflächen haben keinen, ein Diagramm nennt sich selbst.
; Eingabe: text = Name, leer = wieder der von selbst
; Ausgabe: 1, bei Fehler 0
api ControlSetAccessibleName:l uses rbx rsi, control:i, text:s
  fastcall acc_Get,[control]
  test   rax,rax
  jz     .failed
  fastcall cst_Check,rax
  test   rax,rax
  jz     .failed
  fastcall ctl_HeadOf,rax                        ; die Seite heißt wie ihr Reiter
  mov    rbx,rax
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
.set:
  fastcall mem_Free,[rbx+CONTROL.access]
  mov    [rbx+CONTROL.access],rsi
  fastcall acc_Note,rbx,ACC_NEW_NAME
  mov    eax,1
.failed:
  ret
endp

; Macht ein Control, meistens ein Label, für Screenreader zur Überschrift. Ihre Benutzer springen damit von Abschnitt zu
; Abschnitt. Zu sehen ist davon nichts.
; Eingabe: level = Ebene 1 bis 9, 1 ist die oberste, 0 = keine Überschrift; anderes zählt wie der nächste erlaubte Wert
; Ausgabe: 1, bei Fehler 0
api ControlSetAccessibleHeading:l, control:i, level:l
  fastcall acc_Get,[control]
  test   rax,rax
  jz     .failed
  mov    ecx,[level]
  xor    edx,edx
  test   ecx,ecx
  cmovs  ecx,edx
  mov    edx,HeadingLevel9-HeadingLevel_None
  cmp    ecx,edx
  cmovg  ecx,edx
  mov    [rax+CONTROL.heading],ecx
  mov    eax,1
.failed:
  ret
endp

; Macht aus einem Gruppenrahmen, einem Scrollbereich, der Seite eines Reiters oder einer ganzen View einen Bereich, zu
; dem Benutzer eines Screenreaders direkt springen können. Gibt es mehrere derselben Art, unterscheidet sie ihr Name,
; siehe ControlSetAccessibleName. Eine View hat keinen. Zu sehen ist davon nichts.
; Eingabe: control = Control oder View, landmark = AUI::#Landmark_..., andere Werte zählen wie #Landmark_None
; Ausgabe: 1, bei Fehler 0
api ControlSetAccessibleLandmark:l, control:i, landmark:l
  mov    eax,[landmark]
  xor    ecx,ecx
  cmp    eax,AUI_LANDMARK_REGION
  cmova  eax,ecx
  mov    [landmark],eax
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall obj_Get,[control],addr win_class
  test   rax,rax
  jz     .control
  cmp    [rax+VIEW.popup],0
  jne    .control
  mov    ecx,[landmark]
  mov    [rax+VIEW.landmark],ecx
  jmp    .done
.control:
  fastcall acc_Get,[control]
  test   rax,rax
  jz     .failed
  mov    ecx,[landmark]
  mov    [rax+CONTROL.landmark],ecx
.done:
  mov    [core_error_ui],AUI_ERROR_NONE
  mov    eax,1
.failed:
  ret
endp

; Lässt Screenreader jede Änderung am Text eines Controls von selbst vorlesen, zum Beispiel bei einem Label mit dem
; Stand einer Aufgabe oder einer Fehlermeldung. Das gilt für ControlSetText und auch, wenn ein verstecktes Control
; erscheint. Setzt das Programm denselben Text noch einmal, geschieht nichts. Zu oft eingesetzt stört es.
; Eingabe: mode = AUI::#Live_..., andere Werte zählen wie #Live_Off
; Ausgabe: 1, bei Fehler 0
api ControlSetAccessibleLive:l uses rbx, control:i, mode:l
  fastcall acc_Get,[control]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall acc_Name,rbx,-1                       ; das Einschalten selbst ist keine Meldung
  fastcall acc_Hash,rax
  mov    [rbx+WIDGET.said],eax
  mov    ecx,[mode]
  xor    edx,edx
  cmp    ecx,AUI_LIVE_ASSERTIVE
  cmova  ecx,edx
  mov    [rbx+WIDGET.live],ecx
  mov    eax,1
.failed:
  ret
endp

; ctl_Get für alles, was Screenreader sehen, also zum Beispiel keine Layouts.
; Ausgabe: rax = CONTROL, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func acc_Get, control:i
  fastcall ctl_Get,[control],0
  test   rax,rax
  jz     .failed
  mov    rcx,[rax+OBJECT.class]
  cmp    [rcx+CTLCLASS.role],0
  jne    .failed
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; --- Fenster ---

; Lädt UI Automation beim ersten Gebrauch. Ein Screenreader kann seine Provider auch dann noch
; freigeben, wenn eine DLL mit AsmUI längst entladen sein sollte, deshalb bleibt dieses Modul geladen.
; Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func acc_Start
  locals
    .module dq ?
  endl
  cmp    [acc_state],0
  jne    .known
  mov    [acc_state],-1
  fastcall core_Load,addr acc_dll,addr acc_names,addr acc_functions
  test   eax,eax
  jz     .known
  fastcall core_Load,addr acc_ole_dll,addr acc_ole_names,addr acc_ole_functions
  test   eax,eax
  jz     .known
  fastcall core_Load,addr acc_com_dll,addr acc_com_names,addr acc_com_functions
  test   eax,eax
  jz     .known
  invoke GetModuleHandleExW,GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS+GET_MODULE_HANDLE_EX_FLAG_PIN,\
         addr win_Proc,addr .module
  test   eax,eax
  jz     .known
  mov    [acc_state],1
.known:
  xor    eax,eax
  cmp    [acc_state],1
  sete   al
  ret
endp

; Windows fragt im Namen eines anderen Programms nach dem Inhalt. Positive Werte in lParam beziehen sich
; auf Ereignisse, die UIA selbst für ältere Programme übersetzt.
func win_OnGetObject uses rbx, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  cmp    [rbx+VIEW.closing],0
  jne    .default
  mov    eax,dword [lparam]
  cmp    eax,UiaRootObjectId
  je     .ours
  test   eax,eax
  jle    .default
  cmp    [acc_state],1
  jne    .default
.ours:
  fastcall acc_Start
  test   eax,eax
  jz     .default
  fastcall acc_Element,rbx,-1
  test   rax,rax
  jz     .default
  mov    [view],rax
  movsxd r8,dword [lparam]
  fastcall [acc_UiaReturnRawElementProvider],[rbx+VIEW.window],[wparam],r8,[view]
  mov    rbx,rax
  fastcall acc_Release,[view]
  mov    rax,rbx
  ret
.default:
  invoke DefWindowProcW,[rbx+VIEW.window],[message],[wparam],[lparam]
  ret
endp

; UIA soll alles freigeben, was es zu einer View noch hat, denn sie verschwindet.
; Zerstört: flüchtige Register
func acc_Leave uses rbx rsi, view:i
  cmp    [acc_state],1
  jne    .done
  mov    rsi,rcx
  mov    rbx,[rsi+VIEW.first]
.next:
  test   rbx,rbx
  jz     .window
  fastcall acc_Role,rbx
  test   eax,eax
  jz     .step
  xor    ecx,ecx
  xchg   rcx,[rbx+CONTROL.provider]
  fastcall acc_Drop,rcx
.step:
  mov    rbx,[rbx+WIDGET.next]
  jmp    .next
.window:
  cmp    [rsi+VIEW.window],0
  je     .root
  fastcall [acc_UiaReturnRawElementProvider],[rsi+VIEW.window],0,0,0
.root:
  xor    ecx,ecx
  xchg   rcx,[rsi+VIEW.provider]
  fastcall acc_Drop,rcx
.done:
  ret
endp

; Gibt den Provider einer View oder eines Controls ab. Behält ihn noch jemand, soll UIA ihn loslassen.
; Eine Ausnahme ist der einer View, wenn dieser Thread zum MTA gehört: Dann arbeitet UIA zugleich in eigenen
; Threads und stürzt unter Windows 10 ab, sobald sich gerade jetzt ein Client für Ereignisse des Fensters
; anmeldet (EventManager::GetFocusedNodeOnServerSide). UIA gibt ihn dann mit dem Client frei.
; Im STA kommen dabei fremde Aufrufe herein. acc_Run lehnt sie ab, denn beim Freigeben hängt manches schon in der
; Luft, zum Beispiel eine Seite ohne ihren Reiter oder ein Eintrag ohne sein Untermenü.
; Eingabe: object = ACCOBJECT oder 0, zerstört: flüchtige Register
func acc_Drop, object:i
  locals
    .type      dd ?
    .qualifier dd ?
  endl
  test   rcx,rcx
  jz     .done
  cmp    [rcx+ACCOBJECT.refs],1
  je     .release
  cmp    [rcx+ACCOBJECT.root],0
  jne    .disconnect
  fastcall [acc_CoGetApartmentType],addr .type,addr .qualifier
  test   eax,eax                                 ; ohne COM ist es wie im STA
  jnz    .disconnect
  cmp    [.type],APTTYPE_MTA
  je     .release
.disconnect:
  inc    [acc_leaving]
  fastcall [acc_UiaDisconnectProvider],[object]
  dec    [acc_leaving]
.release:
  fastcall acc_Release,[object]
.done:
  ret
endp

; --- Aufrufe ---

; Hierher springen alle Methoden außer QueryInterface, AddRef und Release.
; Eingabe: rax = ACCMETHOD, sonst wie die Methode, Ausgabe: eax = HRESULT, zerstört: flüchtige Register
func acc_Enter uses rbx rsi, this:i, a:i, b:i, c:i, d:i
  locals
    .request ACCCALL
  endl
  mov    rbx,rax
  test   [rbx+ACCMETHOD.flags],ACC_DOUBLES
  jz     .no_doubles
  movq   [a],xmm1
  movq   [b],xmm2
.no_doubles:
  mov    [.request.method],rbx
  movzx  eax,[rbx+ACCMETHOD.slot]
  shl    eax,3
  mov    rsi,[this]
  sub    rsi,rax
  mov    [.request.object],rsi
  mov    rax,[a]
  mov    [.request.a],rax
  mov    rax,[b]
  mov    [.request.b],rax
  mov    rax,[c]
  mov    [.request.c],rax
  mov    rax,[d]
  mov    [.request.d],rax
  mov    [.request.result],UIA_E_ELEMENTNOTAVAILABLE
  test   [rbx+ACCMETHOD.flags],ACC_ALWAYS
  jnz    .here
  invoke GetCurrentThreadId
  cmp    eax,[core_thread]
  je     .here

  ; Fremder Thread: Der UI-Thread erledigt den Aufruf, während dieser wartet. Den Zeiger bekommt er nicht
  ; mit der Nachricht, die könnte jeder schicken
  invoke AcquireSRWLockExclusive,addr acc_lock
  mov    ebx,[core_thread]
  test   ebx,ebx                                 ; 0 nach Shutdown
  jz     .unlock
  invoke GetWindowThreadProcessId,[rsi+ACCOBJECT.window],0
  cmp    eax,ebx
  jne    .unlock
  lea    rax,[.request]
  mov    [acc_call],rax
  invoke SendMessageW,[rsi+ACCOBJECT.window],WIN_MSG_ACCESS,0,0
  mov    [acc_call],0
.unlock:
  invoke ReleaseSRWLockExclusive,addr acc_lock
  jmp    .done
.here:
  fastcall acc_Run,addr .request
.done:
  mov    eax,[.request.result]
  ret
endp

; Der Aufruf eines fremden Threads kommt an
func win_OnAccess, view:i, message:l, wparam:i, lparam:i
  xor    eax,eax
  xchg   rax,[acc_call]
  test   rax,rax
  jz     .done
  fastcall acc_Run,rax
.done:
  xor    eax,eax
  ret
endp

; Führt einen Aufruf aus und trägt den HRESULT ein, bis auf ACC_ALWAYS im UI-Thread. Zerstört: flüchtige Register
func acc_Run uses rbx rsi rdi r12, request:i
  mov    rbx,[request]
  mov    rsi,[rbx+ACCCALL.method]
  movzx  eax,[rsi+ACCMETHOD.result]
  test   eax,eax
  jz     .cleared
  mov    rdi,[rbx+rax*8]
  mov    [rbx+ACCCALL.result],E_INVALIDARG
  test   rdi,rdi
  jz     .done
  movzx  ecx,[rsi+ACCMETHOD.bytes]
  xor    eax,eax
  rep    stosb
.cleared:
  test   [rsi+ACCMETHOD.flags],ACC_ALWAYS
  jz     .alive
  fastcall [rsi+ACCMETHOD.run],rbx
  mov    [rbx+ACCCALL.result],eax
  ret
.alive:
  mov    [rbx+ACCCALL.result],UIA_E_ELEMENTNOTAVAILABLE
  cmp    [acc_leaving],0                         ; mitten im Freigeben ist nicht mehr jedes Objekt vollständig
  jne    .done
  mov    r12d,[core_error_ui]                    ; siehe win_Proc
  mov    rcx,[rbx+ACCCALL.object]
  fastcall obj_Get,[rcx+ACCOBJECT.handle],0
  mov    rdi,rax
  test   rax,rax
  jz     .gone
  fastcall acc_View,rdi
  cmp    [rax+VIEW.closing],0
  jne    .gone
  cmp    [rax+VIEW.window],0
  je     .gone
  inc    [core_busy]                             ; fremder Code kann laufen, sobald ein Fenster den Fokus bekommt
  fastcall scr_Settle,rax
  mov    rax,[rbx+ACCCALL.object]
  cmp    [rax+ACCOBJECT.row],0
  jl     .has_row
  fastcall acc_Exists,rdi,[rax+ACCOBJECT.row]
  test   eax,eax                                 ; diesen Eintrag gibt es nicht mehr
  jz     .leave
.has_row:
  test   [rsi+ACCMETHOD.flags],ACC_PLAIN
  jz     .no_plain
  test   [rdi+FIELD.flags],FLD_PASSWORD
  jnz    .leave
.no_plain:
  test   [rsi+ACCMETHOD.flags],ACC_ACTION
  jz     .run
  fastcall acc_Usable,rdi
  mov    [rbx+ACCCALL.result],eax
  test   eax,eax
  jnz    .leave
.run:
  mov    [core_error_ui],AUI_ERROR_NONE
  fastcall [rsi+ACCMETHOD.run],rbx,rdi
  test   eax,eax
  jnz    .result
  test   [rsi+ACCMETHOD.flags],ACC_ACTION
  jz     .result
  mov    ecx,E_OUTOFMEMORY                       ; der alte Text oder Wert ist geblieben
  cmp    [core_error_ui],AUI_ERROR_OUT_OF_MEMORY
  cmove  eax,ecx
.result:
  mov    [rbx+ACCCALL.result],eax
.leave:
  fastcall obj_Leave
.gone:
  mov    [core_error_ui],r12d
.done:
  ret
endp

; Könnte der Benutzer das Control jetzt bedienen?
; Ausgabe: eax = 0 oder der passende HRESULT, zerstört: flüchtige Register
func acc_Usable uses rbx, item:i
  mov    rbx,[item]
  fastcall acc_IsShown,rbx
  test   eax,eax
  jz     .gone
  test   [rbx+WIDGET.flags],WGT_ENABLED
  jz     .locked
  mov    rbx,[rbx+WIDGET.view]
  cmp    [rbx+VIEW.popup],0
  je     .window
  fastcall pop_IsOpen,rbx
  test   eax,eax
  jz     .gone                                   ; ein geschlossenes Menü
  mov    rbx,[rbx+VIEW.owner]
.window:
  invoke GetAncestor,[rbx+VIEW.window],GA_ROOT   ; gesperrt, solange davor ein Dialog offen ist
  invoke IsWindowEnabled,rax
  test   eax,eax
  jz     .locked
  xor    eax,eax
  ret
.gone:
  mov    eax,UIA_E_ELEMENTNOTAVAILABLE
  ret
.locked:
  mov    eax,UIA_E_ELEMENTNOTENABLED
  ret
endp

; --- COM-Objekte ---

; Legt eines mit einer Referenz an.
; Eingabe: kind = acc_kind_..., item = VIEW oder CONTROL, row = Zeile oder -1
; Ausgabe: rax = ACCOBJECT, bei Fehler 0, zerstört: flüchtige Register
func acc_Make uses rbx, kind:i, item:i, row:l
  match =1, GUARD
  { cmp    [mem_fail],0                          ; siehe mem_Alloc
     je     .try
     dec    [mem_fail]
     jz     .none
   .try: }
  invoke GetProcessHeap
  invoke HeapAlloc,rax,HEAP_ZERO_MEMORY,sizeof.ACCOBJECT
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  lock   inc [acc_objects]
  mov    [rbx+ACCOBJECT.refs],1
  mov    eax,[row]
  mov    [rbx+ACCOBJECT.row],eax
  mov    rcx,[item]
  mov    rax,[rcx+OBJECT.handle]
  mov    [rbx+ACCOBJECT.handle],rax
  fastcall acc_View,rcx
  mov    rax,[rax+VIEW.window]
  mov    [rbx+ACCOBJECT.window],rax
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
.failed:
  ret
.none:
  xor    eax,eax
  ret
endp

; Ausgabe: eax = HRESULT, *result = Schnittstelle oder 0, zerstört: flüchtige Register
func acc_QueryInterface, object:i, iid:i, result:i
  test   r8,r8
  jz     .invalid
  mov    qword [r8],0
  test   rdx,rdx
  jz     .invalid
  movups xmm0,dqword [rdx]
  xor    r9d,r9d
  movups xmm1,dqword [IID_IUnknown]
  pcmpeqb xmm1,xmm0
  pmovmskb eax,xmm1
  cmp    eax,0FFFFh
  je     .found
  mov    r10,[rcx+ACCOBJECT.kind]
.next:
  mov    rax,[r10]
  test   rax,rax
  jz     .none
  movups xmm1,dqword [rax]
  pcmpeqb xmm1,xmm0
  pmovmskb eax,xmm1
  cmp    eax,0FFFFh
  je     .found
  add    r10,16
  add    r9,8
  jmp    .next
.found:
  lock   inc [rcx+ACCOBJECT.refs]
  add    rcx,r9
  mov    [r8],rcx
  xor    eax,eax
  ret
.none:
  mov    eax,E_NOINTERFACE
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
endp

func acc_AddRef, object:i
  mov    eax,1
  lock   xadd [rcx+ACCOBJECT.refs],eax
  inc    eax
  ret
endp

; Gibt eine Referenz zurück und mit der letzten das Objekt. Ausgabe: eax = übrige
; Zerstört: flüchtige Register
func acc_Release uses rbx, object:i
  mov    eax,-1
  lock   xadd [rcx+ACCOBJECT.refs],eax
  dec    eax
  jnz    .done
  mov    rbx,[rcx+ACCOBJECT.root]
  invoke GetProcessHeap
  invoke HeapFree,rax,0,[object]
  lock   dec [acc_objects]
  test   rbx,rbx
  jz     .no_root
  fastcall acc_Release,rbx
.no_root:
  xor    eax,eax
.done:
  ret
endp

; Dieselben drei für eine Schnittstelle, die nicht am Anfang des Objekts liegt
macro acc_unknown slot
{ align 16
  acc_Query#slot:
    sub    rcx,8*slot
    jmp    acc_QueryInterface
  acc_AddRef#slot:
    sub    rcx,8*slot
    jmp    acc_AddRef
  acc_Release#slot:
    sub    rcx,8*slot
    jmp    acc_Release }

acc_unknown 0
acc_unknown 1
acc_unknown 2

; --- Ergebnisse ---

; Trägt ein Element als Ergebnis vom Typ IUnknown oder IRawElementProviderSimple ein.
; Eingabe: result = Adresse, item = VIEW oder CONTROL, 0 = keins, row = Zeile oder -1
; Ausgabe: eax = HRESULT, zerstört: flüchtige Register
func acc_PutElement, result:i, item:i, row:l
  cmp    [item],0
  je     .none
  fastcall acc_Element,[item],[row]
  fastcall acc_Put,[result],rax
  ret
.none:
  xor    eax,eax
  ret
endp

; Dasselbe für ein Ergebnis vom Typ IRawElementProviderFragment, der zweiten Schnittstelle eines Elements
func acc_PutFragment, result:i, item:i, row:l
  fastcall acc_PutElement,rcx,rdx,r8d
  mov    rcx,[result]
  cmp    qword [rcx],0
  je     .done
  add    qword [rcx],8
.done:
  ret
endp

; Trägt einen Zeiger als Ergebnis ein. Ausgabe: eax = HRESULT, 0 zählt als fehlender Speicher
; Zerstört: flüchtige Register
func acc_Put, result:i, pointer:i
  mov    [rcx],rdx
  xor    eax,eax
  mov    ecx,E_OUTOFMEMORY
  test   rdx,rdx
  cmovz  eax,ecx
  ret
endp

; Trägt eine Kopie eines Texts als Ergebnis ein.
; Eingabe: length = Zeichen oder -1 für alle, Ausgabe: eax = HRESULT, zerstört: flüchtige Register
func acc_PutText, result:i, text:s, length:l
  cmp    [length],0
  jge    .copy
  invoke lstrlenW,[text]
  mov    [length],eax
.copy:
  fastcall [acc_SysAllocStringLen],[text],[length]
  fastcall acc_Put,[result],rax
  ret
endp

; Legt ein SAFEARRAY mit höchstens einem COM-Objekt darin an, dessen Referenz verbraucht wird.
; Eingabe: count = 0 oder 1, object = ACCOBJECT, 0 zählt bei count = 1 als fehlender Speicher
; Ausgabe: eax = HRESULT, zerstört: flüchtige Register
func acc_PutArray uses rbx, result:i, count:l, object:i
  locals
    .index dd ?
  endl
  xor    ebx,ebx
  cmp    [count],0
  je     .create
  cmp    [object],0
  je     .put
.create:
  fastcall [acc_SafeArrayCreateVector],VT_UNKNOWN,0,[count]
  mov    rbx,rax
  cmp    [count],0
  je     .put
  test   rax,rax
  jz     .release
  mov    [.index],0
  fastcall [acc_SafeArrayPutElement],rbx,addr .index,[object]
  test   eax,eax
  jns    .release
  fastcall [acc_SafeArrayDestroy],rbx
  xor    ebx,ebx
.release:
  fastcall acc_Release,[object]
.put:
  fastcall acc_Put,[result],rbx
  ret
endp

; Legt ein Element in ein Feld wie das von acc_PutArray.
; Eingabe: array = SAFEARRAY, index = Adresse seiner Stelle, sie rückt um eins weiter
; Ausgabe: eax = 1, bei Fehler 0, zerstört: flüchtige Register
func acc_AddElement uses rbx rsi, array:i, index:i, item:i, row:l
  fastcall acc_Element,[item],[row]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall [acc_SafeArrayPutElement],[array],[index],rbx
  mov    esi,eax
  fastcall acc_Release,rbx
  test   esi,esi
  js     .none
  mov    rax,[index]
  inc    dword [rax]
  mov    eax,1
  ret
.none:
  xor    eax,eax
.failed:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

acc_lock    dq 0                                 ; SRWLOCK: höchstens ein fremder Thread wartet auf den UI-Thread
acc_call    dq 0                                 ; sein ACCCALL
acc_state   dd 0                                 ; 0 = noch nicht geladen, 1 = geladen, -1 = fehlt
acc_leaving dd 0                                 ; UIA lässt gerade einen Provider los, siehe acc_Drop
acc_objects dd 0                                 ; COM-Objekte, die es gerade gibt

align 8
acc_functions:                                   ; Reihenfolge wie acc_names
acc_UiaReturnRawElementProvider            dq 0
acc_UiaHostProviderFromHwnd                dq 0
acc_UiaRaiseAutomationEvent                dq 0
acc_UiaRaiseAutomationPropertyChangedEvent dq 0
acc_UiaRaiseStructureChangedEvent          dq 0
acc_UiaClientsAreListening                 dq 0
acc_UiaGetReservedNotSupportedValue        dq 0
acc_UiaDisconnectProvider                  dq 0
acc_com_functions:
acc_CoGetApartmentType    dq 0
acc_ole_functions:
acc_SysAllocStringLen     dq 0
acc_SysFreeString         dq 0
acc_SafeArrayCreateVector dq 0
acc_SafeArrayPutElement   dq 0
acc_SafeArrayDestroy      dq 0

acc_dll       du 'UIAutomationCore.dll',0
acc_ole_dll   du 'oleaut32.dll',0
acc_com_dll   du 'ole32.dll',0
acc_names     db 'UiaReturnRawElementProvider',0,'UiaHostProviderFromHwnd',0,'UiaRaiseAutomationEvent',0
              db 'UiaRaiseAutomationPropertyChangedEvent',0,'UiaRaiseStructureChangedEvent',0
              db 'UiaClientsAreListening',0,'UiaGetReservedNotSupportedValue',0,'UiaDisconnectProvider',0,0
acc_ole_names db 'SysAllocStringLen',0,'SysFreeString',0,'SafeArrayCreateVector',0,'SafeArrayPutElement',0
              db 'SafeArrayDestroy',0,0
acc_com_names db 'CoGetApartmentType',0,0
}
