; Prüfkörper für src\core: macht die internen Funktionen für tests\CoreTests.pb aufrufbar.
; Wird immer mit ABI-Wächter gebaut.

format MS64 COFF

include '../../src/abi/proc.inc'
include '../../src/abi/api.inc'
include '../../src/abi/sdk.inc'

section '.text' code readable executable align 16

include '../../src/core/core.inc'
include '../../src/gfx/gfx.inc'
include '../../src/text/text.inc'

func win_Stop                                    ; Shutdown ruft beide auf, die Module fehlen hier
  ret
endp

func fnt_Stop
  ret
endp

func pho_Stop
  ret
endp

struct TESTOBJECT
  base  OBJECT
  child dq ?                                     ; Handle, das destroy mit freigibt
ends

; kind: 0 = ohne destroy, 1 = mit destroy; size = zusätzliche Bytes
; Ausgabe: Handle
api ObjectCreate:i, kind:l, size:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  lea    rcx,[plain_class]
  lea    rdx,[parent_class]
  cmp    [kind],0
  cmovne rcx,rdx
  mov    rdx,[size]
  add    rdx,sizeof.TESTOBJECT
  fastcall obj_Create,rcx,rdx
  test   rax,rax
  jz     .failed
  mov    rax,[rax+OBJECT.handle]
.failed:
  ret
endp

api ObjectFree:l, handle:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall obj_Free,[handle]
.failed:
  ret
endp

; kind: wie ObjectCreate, -1 = jeder Typ. Ausgabe: Zeiger
api ObjectGet:i, handle:i, kind:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  xor    edx,edx
  cmp    [kind],-1
  je     .any
  lea    rdx,[plain_class]
  lea    rax,[parent_class]
  cmp    [kind],0
  cmovne rdx,rax
.any:
  fastcall obj_Get,[handle],rdx
.failed:
  ret
endp

api ObjectSetChild:l, handle:i, child:i
  lea    rdx,[parent_class]
  fastcall obj_Get,[handle],rdx
  test   rax,rax
  jz     .failed
  mov    rcx,[child]
  mov    [rax+TESTOBJECT.child],rcx
  mov    eax,1
.failed:
  ret
endp

func parent_Destroy uses rbx, object:i
  mov    rbx,[object]
  inc    [destroyed]
  fastcall obj_Get,[rbx+OBJECT.handle],0         ; muss hier schon ungültig sein
  test   rax,rax
  jz     .invalid
  add    [destroyed],1000000
.invalid:
  cmp    [rbx+TESTOBJECT.child],0
  je     .done
  fastcall obj_Free,[rbx+TESTOBJECT.child]
.done:
  ret
endp

; Verliert absichtlich einen Block
api Leak:l
  fastcall mem_Alloc,100
  test   rax,rax
  setne  al
  movzx  eax,al
  ret
endp

api FailAlloc:l, number:l
  mov    eax,[number]
  mov    [mem_fail],eax
  ret
endp

; 0 = belegte Blöcke, 1 = Tabellengröße, 2 = Aufrufe von destroy
api Counter:l, which:l
  mov    eax,[mem_count]
  cmp    [which],1
  cmove  eax,[obj_capacity]
  cmp    [which],2
  cmove  eax,[destroyed]
  ret
endp

section '.data' data readable writeable align 16

plain_class  OBJCLASS 0
parent_class OBJCLASS parent_Destroy
destroyed    dd 0
