; core/object.inc - Objekte und Handles
;
; Ein Handle besteht aus Seriennummer (43 Bit) und Tabellenplatz (20 Bit). Die Seriennummer steigt
; mit jedem Objekt und wird nie zurückgesetzt, auch nicht durch Shutdown. Ein freigegebenes
; Handle wird deshalb nie wieder gültig, selbst wenn sein Platz neu vergeben ist.

OBJ_INDEX_BITS = 20
OBJ_MAX        = 1 shl OBJ_INDEX_BITS            ; Objekte gleichzeitig
OBJ_FIRST      = 256                             ; Anfangsgröße der Tabelle, danach Verdopplung

; Anfang jedes Objekts, die Daten des Typs folgen direkt dahinter
struct OBJECT
  class  dq ?                                    ; Zeiger auf OBJCLASS, zugleich der Typ
  handle dq ?
  grave  dq ?                                    ; nächstes in obj_graves, erst nach der Freigabe
ends

struct OBJCLASS
  destroy dq ?                                   ; func(Objekt) vor der Freigabe oder 0
  gone    dq ?                                   ; func(Objekt), bevor sein Speicher verschwindet, oder 0. Sie darf
                                                 ; fremden Code aufrufen, alles andere ist dann fertig
ends

struct OBJSLOT
  object dq ?                                    ; 0 = frei
  next   dq ?                                    ; nächster freier Eintrag + 1, nur wenn frei
ends

; Legt ein genulltes Objekt an.
; Eingabe: class = OBJCLASS, size = Größe einschließlich OBJECT
; Ausgabe: rax = Zeiger (Handle in OBJECT.handle), bei Fehler 0 mit Fehlercode
; Zerstört: flüchtige Register
func obj_Create uses rbx, class:i, size:i
  cmp    [core_closing],0
  jne    .closing
  cmp    [obj_free],0
  jne    .has_slot
  mov    eax,[obj_used]
  cmp    eax,[obj_capacity]
  jb     .has_slot
  fastcall obj_Grow
  test   eax,eax
  jz     .failed
.has_slot:
  fastcall mem_Alloc,[size]
  test   rax,rax
  jz     .failed

  mov    r8,[obj_table]
  mov    ebx,[obj_free]
  test   ebx,ebx
  jz     .fresh
  dec    ebx
  mov    ecx,ebx
  shl    rcx,4
  mov    rdx,[r8+rcx+OBJSLOT.next]
  mov    [obj_free],edx
  jmp    .store
.fresh:
  mov    ebx,[obj_used]
  inc    [obj_used]
  mov    ecx,ebx
  shl    rcx,4
.store:
  mov    [r8+rcx+OBJSLOT.object],rax
  inc    [obj_serial]
  mov    rdx,[obj_serial]
  shl    rdx,OBJ_INDEX_BITS
  or     rdx,rbx
  mov    [rax+OBJECT.handle],rdx
  mov    rdx,[class]
  mov    [rax+OBJECT.class],rdx
  ret
.closing:
  fastcall core_Fail,AUI_ERROR_BUSY
.failed:
  xor    eax,eax
  ret
endp

; Verdoppelt die Tabelle.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode; die alte Tabelle bleibt dann unverändert
; Zerstört: flüchtige Register
func obj_Grow uses rbx rsi rdi
  mov    ebx,[obj_capacity]
  add    ebx,ebx
  jnz    .sized
  mov    ebx,OBJ_FIRST
.sized:
  cmp    ebx,OBJ_MAX
  ja     .full
  mov    edx,ebx
  shl    rdx,4
  fastcall mem_Alloc,rdx
  test   rax,rax
  jz     .failed
  mov    rsi,[obj_table]
  mov    rdi,rax
  mov    ecx,[obj_used]
  add    ecx,ecx                                 ; zwei QWORD je Eintrag
  rep    movsq
  mov    rcx,[obj_table]
  mov    [obj_table],rax
  mov    [obj_capacity],ebx
  fastcall mem_Free,rcx
  mov    eax,1
  ret
.full:
  fastcall core_Fail,AUI_ERROR_OUT_OF_MEMORY
.failed:
  xor    eax,eax
  ret
endp

; Übersetzt ein Handle in den Zeiger.
; Eingabe: class = erwarteter Typ oder 0 für jeden
; Ausgabe: rax = Zeiger, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func obj_Get, handle:i, class:i
  mov    rcx,[handle]
  mov    eax,ecx
  and    eax,OBJ_MAX-1
  cmp    eax,[obj_used]
  jae    .invalid
  shl    rax,4
  add    rax,[obj_table]
  mov    rax,[rax+OBJSLOT.object]
  test   rax,rax
  jz     .invalid
  cmp    [rax+OBJECT.handle],rcx
  jne    .invalid
  mov    rdx,[class]
  test   rdx,rdx
  jz     .done
  cmp    [rax+OBJECT.class],rdx
  jne    .wrong_type
.done:
  ret
.invalid:
  fastcall core_Fail,AUI_ERROR_INVALID_HANDLE
  ret
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
  ret
endp

; Gibt ein Objekt frei. Das Handle ist schon ungültig, wenn destroy läuft; destroy darf weitere
; Objekte freigeben. Weil dabei fremder Code laufen kann, der zum Beispiel die View eines Controls
; freigibt, das gerade verschwindet, bleibt der Speicher bestehen, bis der äußerste Aufruf fertig ist.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func obj_Free uses rbx, handle:i
  fastcall obj_Get,[handle],0
  test   rax,rax
  jz     .failed
  mov    rbx,rax
  mov    ecx,dword [handle]
  and    ecx,OBJ_MAX-1
  lea    eax,[rcx+1]
  shl    rcx,4
  add    rcx,[obj_table]
  mov    edx,[obj_free]
  mov    [rcx+OBJSLOT.object],0
  mov    [rcx+OBJSLOT.next],rdx
  mov    [obj_free],eax

  inc    [core_busy]                             ; destroy kann fremden Code aufrufen
  mov    rax,[rbx+OBJECT.class]
  mov    rax,[rax+OBJCLASS.destroy]
  test   rax,rax
  jz     .no_destroy
  fastcall rax,rbx
.no_destroy:
  mov    rax,[obj_graves]
  mov    [rbx+OBJECT.grave],rax
  mov    [obj_graves],rbx
  fastcall obj_Leave
  mov    eax,1
.failed:
  ret
endp

; Gegenstück zu inc [core_busy]: Ist alles fertig, wird der Speicher freigegebener Objekte frei. Vorher ruft
; OBJCLASS.gone vielleicht fremden Code auf. Was der freigibt, kommt hier noch mit an die Reihe, nicht in einem
; Aufruf im Aufruf: Bei tausend Objekten reichte der Stack dafür nicht.
; Zerstört: flüchtige Register
func obj_Leave uses rbx
  cmp    [core_busy],1
  jne    .leave
.next:
  mov    rbx,[obj_graves]
  test   rbx,rbx
  jz     .leave
  mov    rax,[rbx+OBJECT.grave]
  mov    [obj_graves],rax
  mov    rax,[rbx+OBJECT.class]
  mov    rax,[rax+OBJCLASS.gone]
  test   rax,rax
  jz     .free
  fastcall rax,rbx
.free:
  fastcall mem_Free,rbx
  jmp    .next
.leave:
  dec    [core_busy]
  ret
endp

; Gibt alle Objekte und die Tabelle frei (Shutdown). Fremder Code aus OBJCLASS.gone läuft erst, wenn kein Handle
; mehr gilt: Dazwischen sähe er Objekte, von denen ein Teil schon fehlt. Zerstört: flüchtige Register
func obj_Reset uses rbx
  inc    [core_busy]
  xor    ebx,ebx
.next:
  cmp    ebx,[obj_used]
  jae    .done
  mov    eax,ebx
  shl    rax,4
  add    rax,[obj_table]
  mov    rax,[rax+OBJSLOT.object]
  inc    ebx
  test   rax,rax
  jz     .next
  fastcall obj_Free,[rax+OBJECT.handle]
  jmp    .next
.done:
  fastcall obj_Leave
  fastcall mem_Free,[obj_table]
  mov    [obj_table],0
  mov    [obj_capacity],0
  mov    [obj_used],0
  mov    [obj_free],0
  ret
endp
