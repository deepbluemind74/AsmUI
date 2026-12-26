; abi/guard.inc - ABI-Wächter, nur im Testbuild (fasm -d GUARD=1)
;
; Jeder Aufruf einer öffentlichen Funktion läuft über guard_enter. Vor dem Aufruf bekommt alles,
; worauf sich die Funktion nicht verlassen darf, einen Füllwert: freie Register, die obere
; Hälfte von l und f, der Shadow Space und der Stack unter ihr. Nach dem Aufruf muss alles, was
; sie nicht ändern darf, noch seinen Füllwert haben.
;
; Je Funktion gibt es einen Eintrag mit Aufrufzähler und Fehlermaske. AUI_GuardRecords liefert
; die Tabelle; sie endet mit einem Nullzeiger:
;   dq Name (ASCII), dq Typen (ASCII), dd Aufrufe, dd Fehlermaske
;
; Fehlermaske: Bit 3, 5, 6, 7, 12-15 = rbx, rbp, rsi, rdi, r12-r15; Bit 22-31 = xmm6-xmm15
GUARD_DF    = 1 shl 0                            ; Richtungsflag gesetzt
GUARD_MXCSR = 1 shl 1                            ; SSE-Rundung oder -Ausnahmen verstellt
GUARD_X87   = 1 shl 2                            ; x87-Steuerwort verstellt oder emms vergessen
GUARD_RSP   = 1 shl 4                            ; RSP nach der Rückkehr falsch
GUARD_STACK = 1 shl 8                            ; Stack des Aufrufers überschrieben

GUARD_FILL  = 0BAD0C0DE00000000h                 ; als Adresse ungültig, als Zahl auffällig
GUARD_LOCAL = 0BAD0C0DEBAD0C0DEh                 ; Inhalt uninitialisierter lokaler Variablen
GUARD_SLOTS = 16                                 ; höchstens so viele Parameter

; Füllwerte: 0-17 Stackparameter, 32-47 Register, 64-95 xmm0-xmm15 (je zwei)
macro guard_gpr do
{ do rbx,3
  do rbp,5
  do rsi,6
  do rdi,7
  do r12,12
  do r13,13
  do r14,14
  do r15,15 }

macro guard_xmm do
{ rept 10 n:6 \{ do xmm\#n,n \} }

macro guard_fillgpr reg,number { mov reg,[guard_fill+8*(32+number)] }
macro guard_fillxmm reg,number { movaps reg,[guard_fill+8*(64+2*number)] }

macro guard_testgpr reg,number
{ local ..ok
  cmp    reg,[guard_fill+8*(32+number)]
  je     ..ok
  or     edx,1 shl number
 ..ok: }

macro guard_testxmm reg,number
{ local ..ok
  pcmpeqd reg,[guard_fill+8*(64+2*number)]
  pmovmskb ecx,reg
  cmp    ecx,0FFFFh
  je     ..ok
  or     edx,1 shl (16+number)
 ..ok: }

; Ersetzt den direkten Export aus api.inc
macro api@export name,[param]
{ common
    public guard_#name as 'AUI_'#`name
    guard_#name:
      lea    r10,[api_#name]
      lea    r11,[guard_#name#.record]
      jmp    guard_enter
    guard_#name#.name db `name,0
    guard_#name#.types:
  forward
    match pname:ptype, param \{ db \`ptype \}
  common
    db 0
    assert $-guard_#name#.types <= GUARD_SLOTS+1
    guard@list equ name }

postpone
{
section '.text' code readable executable align 16

public guard_records_get as 'AUI_GuardRecords'
guard_records_get:
  lea    rax,[guard_records]
  retn

; Eingabe: r10 = Funktion, r11 = Tabelleneintrag, sonst wie beim Aufruf der Funktion selbst
; Ausgabe: wie die Funktion
proc guard_enter uses rbx rbp rsi rdi r12 r13 r14 r15 \
                      xmm6 xmm7 xmm8 xmm9 xmm10 xmm11 xmm12 xmm13 xmm14 xmm15
  locals                                         ; "local" gehört in postpone dem Präprozessor
    state   rb 512                               ; Abbild von fxsave64, braucht 16 Byte Ausrichtung
    result  rq 2
    floats  rq 4
    ints    rq 4
    target  dq ?
    record  dq ?
    self    dq ?
    count   dd ?
    mxcsr   dd ?
    x87cw   dd ?
  endl
  if current@frame < (GUARD_SLOTS+2)*8
   current@frame = (GUARD_SLOTS+2)*8
  end if

  mov    [target],r10
  mov    [record],r11
  mov    [self],rsp
  stmxcsr [mxcsr]
  fnstcw word [x87cw]
  mov    [parmbase@proc],rcx                     ; Registerparameter zu den übrigen legen
  mov    [parmbase@proc+8],rdx
  mov    [parmbase@proc+16],r8
  mov    [parmbase@proc+24],r9
  movq   [floats],xmm0
  movq   [floats+8],xmm1
  movq   [floats+16],xmm2
  movq   [floats+24],xmm3

  lea    rdi,[rsp-4000]                          ; hier liegen gleich die lokalen Variablen
  mov    ecx,4000/8
  mov    rax,GUARD_LOCAL
  rep    stosq
  lea    rsi,[guard_fill]
  mov    rdi,rsp
  mov    ecx,GUARD_SLOTS+2
  rep    movsq

  ; Parameter übertragen
  mov    r8,[r11+8]
  lea    r9,[guard_fill]
  mov    r10,GUARD_FILL
  xor    ecx,ecx
.param:
  movzx  edx,byte [r8+rcx]
  test   edx,edx
  jz     .params_done
  mov    rax,[parmbase@proc+rcx*8]
  cmp    ecx,4
  jae    .width
  cmp    edx,'f'
  je     .from_xmm
  cmp    edx,'d'
  jne    .width
.from_xmm:
  mov    rax,[floats+rcx*8]
.width:
  cmp    edx,'l'
  je     .narrow
  cmp    edx,'f'
  jne    .store
.narrow:
  mov    eax,eax
  or     rax,r10
.store:
  cmp    ecx,4
  jae    .to_stack
  mov    r11,[r9+rcx*8]                          ; das jeweils andere Register bleibt ungültig
  mov    [ints+rcx*8],rax
  mov    [floats+rcx*8],r11
  cmp    edx,'f'
  je     .to_xmm
  cmp    edx,'d'
  jne    .next
.to_xmm:
  mov    [ints+rcx*8],r11
  mov    [floats+rcx*8],rax
  jmp    .next
.to_stack:
  mov    [rsp+rcx*8],rax
.next:
  inc    ecx
  jmp    .param
.params_done:
  mov    [count],ecx
.unused:                                         ; Register ohne Parameter
  cmp    ecx,4
  jae    .call
  mov    rax,[r9+rcx*8]
  mov    [ints+rcx*8],rax
  mov    [floats+rcx*8],rax
  inc    ecx
  jmp    .unused

.call:
  guard_gpr guard_fillgpr
  guard_xmm guard_fillxmm
  movaps xmm4,[guard_fill+8*(64+2*4)]
  movaps xmm5,[guard_fill+8*(64+2*5)]
  movaps xmm0,xmm4                               ; obere Hälften sind ebenfalls undefiniert
  movaps xmm1,xmm4
  movaps xmm2,xmm4
  movaps xmm3,xmm4
  movlps xmm0,[floats]
  movlps xmm1,[floats+8]
  movlps xmm2,[floats+16]
  movlps xmm3,[floats+24]
  mov    rcx,[ints]
  mov    rdx,[ints+8]
  mov    r8,[ints+16]
  mov    r9,[ints+24]
  mov    rax,[guard_fill+8*(32+0)]
  mov    r10,[guard_fill+8*(32+10)]
  mov    r11,[guard_fill+8*(32+11)]
  call   [target]

  ; edx sammelt die Fehler. [self] enthält seinen eigenen Stackzeiger: Stimmt er nicht mit RSP
  ; überein, wird der Frame in der Nähe gesucht.
  mov    edx,0
  cmp    [self],rsp
  je     .rsp_ok
  mov    edx,GUARD_RSP
  lea    r10,[rsp-256]
.search:
  add    r10,8
  cmp    [self-rsp+r10],r10
  jne    .search
  mov    rsp,r10
.rsp_ok:
  mov    [ints],rax
  movups dqword [result],xmm0
  pushfq
  pop    rax
  cld
  test   eax,400h
  jz     .df_ok
  or     edx,GUARD_DF
.df_ok:
  guard_gpr guard_testgpr
  guard_xmm guard_testxmm

  lea    rax,[state]
  fxsave64 [rax]
  mov    eax,dword [state+24]                    ; MXCSR; Bit 0-5 darf sich ändern
  xor    eax,[mxcsr]
  test   eax,0FFC0h
  jz     .mxcsr_ok
  or     edx,GUARD_MXCSR
.mxcsr_ok:
  mov    ax,word [state]                         ; x87-Steuerwort
  xor    ax,word [x87cw]
  or     al,[state+4]                            ; belegte x87-Register
  test   ax,ax
  jz     .x87_ok
  or     edx,GUARD_X87
.x87_ok:
  emms
  fldcw  word [x87cw]
  ldmxcsr [mxcsr]

  mov    ecx,[count]                             ; Stack oberhalb der Parameter
  cmp    ecx,4
  jae    .slot
  mov    ecx,4
.slot:
  lea    r9,[guard_fill]
  mov    rax,[r9+rcx*8]
  cmp    [rsp+rcx*8],rax
  je     .slot_ok
  or     edx,GUARD_STACK
.slot_ok:
  inc    ecx
  cmp    ecx,GUARD_SLOTS+2
  jb     .slot

  mov    rcx,[record]
  lock   inc dword [rcx+16]
  lock   or [rcx+20],edx
  mov    rax,[ints]
  movups xmm0,dqword [result]
  ret
endp

section '.data' data readable writeable align 16

guard_fill:
  repeat 96
    dq GUARD_FILL+%-1
  end repeat

guard_records:
  irpv name, guard@list
  \{ guard_\#name\#.record:
     dq guard_\#name\#.name,guard_\#name\#.types
     dd 0,0 \}
  dq 0
}
