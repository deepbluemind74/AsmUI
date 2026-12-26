; Fehler, die der Build ablehnen muss. tools\Test.ps1 wählt den Fall mit -d CASE=...
; Ohne CASE ist die Datei fehlerfrei; das beweist, dass wirklich der Fall abgelehnt wird.

format MS64 COFF

include '../../src/abi/proc.inc'
include '../../src/abi/api.inc'

extrn '__imp_GetTickCount64' as GetTickCount64:qword

section '.text' code readable executable align 16

api Control:i uses rbx, value:l
  lea    rbx,[table]
  fastcall five,rcx,rdx,r8,r9,rax
  fastcall qword [rax+8],qword [rbx],float xmm1,qword [r8+8],addr rbx+8
  fastcall qword [rcx+8]
  fastcall five,float xmm0,rax,float 1.5,qword [rbx],5
  invoke GetTickCount64
  mov    eax,[value]
  mov    rax,[rbx+rax*8]
  ret
endp

func five, a:i, b:i, c:i, d:i, e:i
  ret
endp

match =CALL_OUTSIDE, CASE
{ public case
  case:
    call   [GetTickCount64]
    ret }

match =CALL_WITHOUT_SHADOW, CASE
{ api Case:i
    call   [GetTickCount64]
    ret
  endp }

match =PUSH_IN_BODY, CASE
{ api Case:i
    push   rax
    pop    rax
    ret
  endp }

match =FRAME_TOO_BIG, CASE
{ api Case:i
    locals
      buffer rb 5000
    endl
    ret
  endp }

match =WRONG_REGISTER, CASE
{ api Case:i uses rax
    ret
  endp }

match =WIDE_READ, CASE
{ api Case:i, value:l
    mov    rax,[value]
    ret
  endp }

match =ARGUMENT_ORDER, CASE
{ api Case:i
    fastcall five,rdx,rcx,0,0,0
    ret
  endp }

match =ARGUMENT_MEMORY, CASE
{ api Case:i
    fastcall five,0,0,0,qword [rbx+r8*8],0
    ret
  endp }

match =ARGUMENT_STACK, CASE
{ api Case:i
    fastcall five,0,0,0,0,qword [rbx],rax
    ret
  endp }

match =ARGUMENT_FLOAT, CASE
{ api Case:i
    fastcall five,float 1.5,rax,0,0,0
    ret
  endp }

match =ARGUMENT_TARGET, CASE
{ api Case:i
    fastcall qword [rcx+8],0
    ret
  endp }

match =ADDR32, CASE
{ api Case:i, index:i
    mov    rax,[table+rcx*8]
    ret
  endp }

section '.data' data readable writeable align 16

table dq 1,2,3
