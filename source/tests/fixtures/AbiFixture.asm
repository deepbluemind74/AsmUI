; Prüfkörper für proc.inc, api.inc und guard.inc: Funktionen, die sich richtig verhalten, und
; solche, die absichtlich gegen die ABI verstoßen. Wird immer mit ABI-Wächter gebaut, die
; Auswertung steht in tests\AbiTests.pb.

format MS64 COFF

include '../../src/abi/proc.inc'
include '../../src/abi/api.inc'

extrn '__imp_AddVectoredExceptionHandler' as AddVectoredExceptionHandler:qword
extrn '__imp_RemoveVectoredExceptionHandler' as RemoveVectoredExceptionHandler:qword
extrn '__imp_RtlLookupFunctionEntry' as RtlLookupFunctionEntry:qword
extrn '__imp_RtlVirtualUnwind' as RtlVirtualUnwind:qword

section '.text' code readable executable align 16

; --- Parameter und Rückgabewerte -----------------------------------------------------------------

; Summe aller Parameter; das erste Zeichen von t zählt mal 10^9
api Params:i, a:l, b:i, c:f, d:d, e:l, f:f, g:d, h:i, t:s
  mov    r8,[t]
  movzx  eax,word [r8]
  imul   rax,rax,1000000000
  movsxd rcx,[a]
  add    rax,rcx
  add    rax,[b]
  cvttss2si rcx,[c]
  add    rax,rcx
  cvttsd2si rcx,[d]
  add    rax,rcx
  movsxd rcx,[e]
  add    rax,rcx
  cvttss2si rcx,[f]
  add    rax,rcx
  cvttsd2si rcx,[g]
  add    rax,rcx
  add    rax,[h]
  ret
endp

api ReturnLong:l, value:l
  mov    eax,[value]
  ret
endp

api ReturnQuad:i, value:i
  mov    rax,[value]
  ret
endp

api ReturnFloat:f, value:f
  movss  xmm0,[value]
  ret
endp

api ReturnDouble:d, value:d
  movsd  xmm0,[value]
  ret
endp

; --- Füllwerte: was undefiniert ist, darf nicht zufällig brauchbar aussehen ------------------------

api RawLong:i, value:l
  mov    rax,rcx
  ret
endp

api RawStackLong:i, a:l, b:l, c:l, d:l, value:l
  mov    rax,qword [value]
  ret
endp

api UnusedRegister:i, value:l
  mov    rax,rdx
  ret
endp

api FloatInteger:i, value:d                      ; bei d steht der Wert nur in xmm0
  mov    rax,rcx
  ret
endp

api Uninitialized:i
  local garbage:QWORD
  mov    rax,[garbage]
  ret
endp

; --- Stackframes ---------------------------------------------------------------------------------

macro frame_probe name,registers,bytes
{ func name registers
    locals
      buffer rb bytes
    endl
    mov    eax,esp
    and    eax,15
    ret
  endp }

frame_probe probe0,,0
frame_probe probe1,,8
frame_probe probe2,uses rbx,0
frame_probe probe3,uses rbx,8
frame_probe probe4,uses rbx rsi,0
frame_probe probe5,uses rbx rsi,20
frame_probe probe6,uses rbx xmm6,0
frame_probe probe7,uses xmm6 xmm7,40
frame_probe probe8,uses rbx rbp rsi rdi r12 r13 r14 r15 xmm15,3000

; Liefert 0, wenn der Stack in allen Varianten auf 16 Byte ausgerichtet ist
api FrameAlignment:i uses rbx
  xor    ebx,ebx
  irp probe, probe0,probe1,probe2,probe3,probe4,probe5,probe6,probe7,probe8
  { fastcall probe
    or     ebx,eax }
  mov    eax,ebx
  ret
endp

; --- Unwind-Daten ---------------------------------------------------------------------------------
;
; Eine Funktion läuft im Einzelschritt. Nach jedem Befehl, auch mitten in Prolog und Epilog, geht
; Windows von dort einen Frame zurück und muss die Register des Aufrufers finden. Das sind die
; Füllwerte des Wächters, denn UnwindSteps ändert sie nicht.

; Offsets in CONTEXT, ausgelesen aus winnt.h (SDK 10.0.26100)
CONTEXT_SIZE   = 4D0h
CONTEXT_EFLAGS = 44h
CONTEXT_RSP    = 98h
CONTEXT_RIP    = 0F8h
CONTEXT_XMM6   = 200h

func step0                                       ; Frame nur für die Ausrichtung
  nop
  ret
endp

func step1 uses rbx                              ; Frame mit 0 Byte
  not    rbx
  ret
endp

func step2 uses rbx r12 xmm6
  not    rbx
  not    r12
  pxor   xmm6,xmm6
  test   rsp,rsp
  jnz    .skip                                   ; nur, damit der Frame Platz für Aufrufe hat
  invoke RtlLookupFunctionEntry,0,0,0
.skip:
  ret
endp

func step3 uses rbx rbp rsi rdi r12 r13 r14 r15 \
                xmm6 xmm7 xmm8 xmm9 xmm10 xmm11 xmm12 xmm13 xmm14 xmm15
  local buffer[3000]:BYTE
  irps reg, rbx rbp rsi rdi r12 r13 r14 r15 { not reg }
  rept 10 n:6 { pxor xmm#n,xmm#n }
  test   rsp,rsp
  jnz    .skip
  invoke RtlVirtualUnwind,0,0,0,0,0,0,0,0
.skip:
  ret
endp

; which = Nummer der Funktion
; Ausgabe: untere Hälfte Fehlermaske wie beim Wächter (Bit 0 = kein Eintrag in .pdata, Bit 1 =
; RIP falsch), obere Hälfte Anzahl der geprüften Befehle
api UnwindSteps:i, which:l
  locals
    handle dq ?
  endl
  invoke AddVectoredExceptionHandler,1,addr step_handler
  mov    [handle],rax
  mov    [steps],0
  mov    [step_errors],0
  mov    [expected_rsp],rsp
  lea    rax,[.returned]
  mov    [expected_rip],rax
  lea    rdx,[step_functions]
  mov    eax,[which]
  mov    rax,[rdx+rax*8]
  pushfq
  or     qword [rsp],100h                        ; Einzelschritt ab dem ersten Befehl der Funktion
  popfq
  call   rax
.returned:
  invoke RemoveVectoredExceptionHandler,[handle]
  mov    eax,[steps]
  shl    rax,32
  mov    ecx,[step_errors]
  or     rax,rcx
  ret
endp

func step_handler uses rsi rdi, info:i
  mov    rax,[info]
  mov    rcx,[rax]                               ; EXCEPTION_RECORD
  mov    rsi,[rax+8]                             ; CONTEXT
  xor    eax,eax                                 ; EXCEPTION_CONTINUE_SEARCH
  cmp    dword [rcx],80000004h                   ; STATUS_SINGLE_STEP
  jne    .done
  mov    rax,[expected_rip]
  cmp    [rsi+CONTEXT_RIP],rax
  je     .resume                                 ; die Funktion ist zurückgekehrt
  or     dword [rsi+CONTEXT_EFLAGS],100h
  lea    rdi,[context]
  mov    ecx,CONTEXT_SIZE/8
  rep    movsq
  inc    [steps]
  fastcall unwind_context
  or     [step_errors],eax
.resume:
  mov    eax,-1                                  ; EXCEPTION_CONTINUE_EXECUTION
.done:
  ret
endp

macro check_gpr offset,number
{ local ..ok
  mov    rax,[guard_fill+8*(32+number)]
  cmp    qword [context+offset],rax
  je     ..ok
  or     edx,1 shl number
 ..ok: }

; Geht von context einen Frame zurück und vergleicht mit dem Aufrufer
; Ausgabe: eax = Fehlermaske
func unwind_context
  invoke RtlLookupFunctionEntry,qword [context+CONTEXT_RIP],addr imagebase,0
  mov    edx,1
  test   rax,rax
  jz     .finished
  invoke RtlVirtualUnwind,0,[imagebase],qword [context+CONTEXT_RIP],rax,\
         addr context,addr handlerdata,addr establisher,0
  xor    edx,edx
  check_gpr 90h,3
  check_gpr 0A0h,5
  check_gpr 0A8h,6
  check_gpr 0B0h,7
  check_gpr 0D8h,12
  check_gpr 0E0h,13
  check_gpr 0E8h,14
  check_gpr 0F0h,15
  rept 10 n:6
  { local ..ok
    movdqa xmm0,dqword [context+CONTEXT_XMM6+(n-6)*16]
    pcmpeqd xmm0,dqword [guard_fill+8*(64+2*n)]
    pmovmskb ecx,xmm0
    cmp    ecx,0FFFFh
    je     ..ok
    or     edx,1 shl (16+n)
  ..ok: }
  mov    rax,[expected_rsp]
  cmp    qword [context+CONTEXT_RSP],rax
  je     .rsp_ok
  or     edx,1 shl 4
.rsp_ok:
  mov    rax,[expected_rip]
  cmp    qword [context+CONTEXT_RIP],rax
  je     .finished
  or     edx,1 shl 1
.finished:
  mov    eax,edx
  ret
endp

; --- Wächter -------------------------------------------------------------------------------------

api PreserveAll:i uses rbx rbp rsi rdi r12 r13 r14 r15 \
                       xmm6 xmm7 xmm8 xmm9 xmm10 xmm11 xmm12 xmm13 xmm14 xmm15
  irps reg, rbx rbp rsi rdi r12 r13 r14 r15 { not reg }
  rept 10 n:6 { pxor xmm#n,xmm#n }
  mov    eax,1
  ret
endp

macro damage number,instruction&
{ local ..skip
  cmp    [what],number
  jne    ..skip
  instruction
 ..skip: }

; Zerstört genau das, was zur Bitnummer what in der Fehlermaske gehört, bei xmm nur die obere
; Hälfte. 40 = x87-Steuerwort (Bit 2), 41 = Shadow Space (erlaubt, also kein Fehler)
api Destroy:i, what:l
  damage 3,xor rbx,1
  damage 5,xor rbp,1
  damage 6,xor rsi,1
  damage 7,xor rdi,1
  damage 12,xor r12,1
  damage 13,xor r13,1
  damage 14,xor r14,1
  damage 15,xor r15,1
  rept 10 n:6 { damage 16+n,movlhps xmm#n,xmm#n }
  damage 1,ldmxcsr [round_down]
  damage 2,movd mm0,eax
  damage 8,mov qword [parmbase@proc+32],0
  damage 40,fldcw [single_precision]
  cmp    [what],41
  jne    .shadow_done
  mov    qword [parmbase@proc+8],0
  mov    qword [parmbase@proc+16],0
  mov    qword [parmbase@proc+24],0
.shadow_done:
  xor    eax,eax
  cmp    [what],4
  jne    .rsp_done
  add    rsp,framebytes@proc
  retn   8                                       ; 8 Byte zu viel vom Stack
.rsp_done:
  cmp    [what],0
  jne    .df_done
  std
.df_done:
  ret
endp

; Wie Destroy, aber aus einer selbst überwachten Funktion heraus: Der innere Wächter muss den
; Schaden vollständig beheben, sonst meldet ihn der äußere.
api NestedDestroy:i, what:l
  fastcall guard_Destroy,[what]
  ret
endp

api NestedReturn:d, value:d
  movsd  xmm0,[value]
  fastcall guard_ReturnDouble,float xmm0
  ret
endp

section '.data' data readable writeable align 16

context          rb CONTEXT_SIZE
step_functions   dq step0,step1,step2,step3
expected_rsp     dq ?
expected_rip     dq ?
steps            dd ?
step_errors      dd ?
imagebase        dq ?
handlerdata      dq ?
establisher      dq ?
round_down       dd 3F80h                        ; Standard 1F80h, Rundung nach unten
single_precision dw 007Fh                        ; Standard 027Fh, einfache Genauigkeit
