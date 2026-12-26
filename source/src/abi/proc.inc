; abi/proc.inc - Funktionen nach Win64-ABI mit Unwind-Daten
;
;   func txt_Measure uses rbx rsi xmm6, text:s, width:l, scale:f
;     local bounds:XWORD              ; 16-Byte-Typen zuerst, dann liegen sie auf 16 Byte
;     mov    eax,[width]              ; Parameter liegen bereit, l und f als DWORD, sonst QWORD
;     invoke GetTickCount64           ; Aufrufe nur mit invoke oder fastcall
;     ret                             ; enthält den Epilog
;   endp
;
; Parametertypen wie in PureBasic: i, l, f, d, s. Öffentliche Funktionen siehe api.inc.
;
; func baut auf proc und den static_rsp-Makros von FASM auf (FASM.PDF, Abschnitt 3.1.5): Der
; Prolog legt den ganzen Stackframe an, danach bleibt RSP bis zum Epilog unverändert. Dazu kommen:
;   - xmm6 bis xmm15 in der uses-Liste
;   - Unwind-Daten in .pdata, damit Stacktraces durch Assembler-Code funktionieren
;   - "assertion failed" bei den typischen Win64-Fehlern: call außerhalb einer Funktion oder ohne
;     Shadow Space, push im Rumpf, falsches Register in uses, überschriebenes Argument in
;     fastcall/invoke, Frame über 4000 Byte (dafür den Heap benutzen)

include 'macro/struct.inc'
include 'macro/proc64.inc'

prologue@proc equ aui_prologue
epilogue@proc equ aui_epilogue
close@proc    equ aui_close

aui@gpr equ rbx,rbp,rsi,rdi,r12,r13,r14,r15
aui@xmm equ xmm6,xmm7,xmm8,xmm9,xmm10,xmm11,xmm12,xmm13,xmm14,xmm15

; Stack nach dem Prolog, von RSP aufwärts:
;   Argumente eigener Aufrufe | gesicherte XMM | lokale Variablen | gesicherte Register | Rückkehr
macro aui_prologue procname,flag,parmbytes,localbytes,reglist
{ local gprs,xmms,loc,frame,current
  .@start:
  gprs = 0
  xmms = 0
  irps reg, reglist
  \{ if reg in <aui@gpr>
      push reg
      gprs = gprs+1
     else
      assert reg in <aui@xmm>
      xmms = xmms+1
     end if \}
  .@pushed:
  loc = (localbytes+7) and (not 7)
  if ((loc shr 3)+gprs) and 1 = 0
   loc = loc+8
  end if
  framebytes@proc equ (frame+xmms*16+loc)
  xmmbase@proc equ frame
  localbase@proc equ rsp+frame+xmms*16
  regsbase@proc equ rsp+frame+xmms*16+loc
  parmbase@proc equ rsp+frame+xmms*16+loc+gprs*8+8
  assert framebytes@proc <= 4000
  if framebytes@proc
   sub rsp,framebytes@proc
  end if
  .@allocated:
  xmms = 0
  irps reg, reglist
  \{ if reg in <aui@xmm>
      movaps [rsp+xmmbase@proc+xmms*16],reg
      xmms = xmms+1
     end if \}
  .@body:
  current = 0
  current@frame equ current
  size@frame equ frame }

macro aui_epilogue procname,flag,parmbytes,localbytes,reglist
{ local xmms
  xmms = 0
  irps reg, reglist
  \{ if reg in <aui@xmm>
      movaps reg,[rsp+xmmbase@proc+xmms*16]
      xmms = xmms+1
     end if \}
  if framebytes@proc
   add rsp,framebytes@proc
  end if
  irps reg, reglist
  \{ \reverse
     if reg in <aui@gpr>
      pop reg
     end if \}
  retn }

; UNWIND_INFO (Microsoft: "x64 exception handling") direkt hinter den Code der Prozedur
macro aui_close procname,flag,parmbytes,localbytes,reglist
{ local slots,ofs,xmms
  size@frame = current@frame
  restore size@frame,current@frame
  procname#.@end:
  int3                                           ; falls das ret fehlt
  align 4
  procname#.@unwind:
  slots = 0
  if framebytes@proc > 128
   slots = 2
  else if framebytes@proc
   slots = 1
  end if
  irps reg, reglist
  \{ if reg in <aui@gpr>
      slots = slots+1
     else
      slots = slots+2
     end if \}
  db 1, procname#.@body-procname#.@start, slots, 0
  xmms = 0
  irps reg, reglist                              ; UWOP_SAVE_XMM128
  \{ if reg in <aui@xmm>
      aui_regnum reg
      db procname#.@body-procname#.@start, 8 or (regnum@proc shl 4)
      dw xmmbase@proc/16+xmms
      xmms = xmms+1
     end if \}
  if framebytes@proc > 128                       ; UWOP_ALLOC_LARGE / UWOP_ALLOC_SMALL
   db procname#.@allocated-procname#.@start, 1
   dw framebytes@proc/8
  else if framebytes@proc
   db procname#.@allocated-procname#.@start, 2 or ((framebytes@proc/8-1) shl 4)
  end if
  ofs = procname#.@pushed-procname#.@start
  irps reg, reglist                              ; UWOP_PUSH_NONVOL, letzter push zuerst
  \{ \reverse
     if reg in <aui@gpr>
      aui_regnum reg
      db ofs, regnum@proc shl 4
      ofs = ofs-1
      if regnum@proc >= 8                        ; push r12-r15 ist 2 Byte lang
       ofs = ofs-1
      end if
     end if \}
  if slots and 1
   dw 0
  end if
  pdata@list equ procname }

macro aui_regnum reg
{ irp entry, rbx:3,rbp:5,rsi:6,rdi:7,r12:12,r13:13,r14:14,r15:15,\
             xmm6:6,xmm7:7,xmm8:8,xmm9:9,xmm10:10,xmm11:11,xmm12:12,xmm13:13,xmm14:14,xmm15:15
  \{ match name:number, entry
     \\{ if reg eq name
          regnum@proc = number
         end if \\} \} }

; .pdata ganz am Ende der Quelle; doppeltes postpone, damit auch Prozeduren aus anderen
; postpone-Blöcken dabei sind. "rva label" lehnt FASM bei MS64 COFF ab ("invalid use of symbol"),
; der Umweg über "dword label" liefert die nötige ADDR32NB-Relocation.
postpone
{ postpone
  \{ section '.pdata' data readable align 4
     irpv procname, pdata@list
     \\{ \\local first,last,info
        if defined procname\\#.@unwind
         first = dword procname\\#.@start
         last = dword procname\\#.@end
         info = dword procname\\#.@unwind
         dd rva first, rva last, rva info
        end if \\} \} }

func@i equ QWORD
func@l equ DWORD
func@f equ DWORD
func@d equ QWORD
func@s equ QWORD

macro func head,[param]
{ common
    func@line equ head
  forward
    match pname:ptype, param \{ func@line equ func@line,pname:func@\#ptype \}
  common
    match line, func@line \{ proc line \}
    func@index = 0
  forward
    match pname:ptype, param
    \{ func@home 0,pname,ptype,rcx,xmm0
       func@home 1,pname,ptype,rdx,xmm1
       func@home 2,pname,ptype,r8,xmm2
       func@home 3,pname,ptype,r9,xmm3
       func@index = func@index+1 \} }

; Legt einen Registerparameter in seinen Platz im Shadow Space
macro func@home number,pname,ptype,gpr,xmm
{ if func@index = number
   if ptype in <f,d>
    movq qword [pname],xmm
   else
    mov qword [pname],gpr
   end if
  end if }

; fastcall und invoke laden die Argumente der Reihe nach: rcx, rdx, r8, r9, den Rest über rax auf
; den Stack. "fastcall f,rdx,rcx" übergibt deshalb zweimal rdx. Ein Register darf in keinem
; Argument mehr vorkommen, vor dem es schon belegt wurde; das Ziel zählt als letztes Argument.
; Auch eine Konstante wie "float 1.5" läuft über rax.
macro fastcall target,[arg]
{ common
    fastcall@index = 1
    fastcall@rax = 5
  forward
    fastcall@check arg
    match =float value, arg
    \{ if value eqtype 0 | value eqtype 0f | value eqtype byte 0 | value eqtype byte 0f
        if fastcall@index < fastcall@rax
         fastcall@rax = fastcall@index
        end if
       end if \}
    if ~ arg eq
     fastcall@index = fastcall@index+1
    end if
  common
    fastcall@check target
    fastcall target,arg }

macro fastcall@check operand&
{ irp entry, rcx:1,ecx:1,cl:1,xmm0:1,rdx:2,edx:2,dl:2,xmm1:2,r8:3,r8d:3,r8b:3,xmm2:3,\
             r9:4,r9d:4,r9b:4,xmm3:4,rax:fastcall@rax,eax:fastcall@rax,al:fastcall@rax
  \{ match register:last, entry
     \\{ match before =register after, (operand)
         \\\{ assert fastcall@index <= last         ; Register ist schon mit einem Argument belegt
         \\\} \\} \} }

; Typische Win64-Fehler schon beim Assemblieren melden
macro call target&
{ assert defined current@frame                   ; call nur innerhalb einer Funktion
  if defined current@frame
   assert size@frame >= 32                       ; Shadow Space fehlt: invoke/fastcall benutzen
  end if
  call target }

macro push operand&
{ assert ~ defined current@frame                 ; push im Rumpf verschiebt RSP
  push operand }
