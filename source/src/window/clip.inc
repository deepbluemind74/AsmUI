; window/clip.inc - Text in der Zwischenablage
;
; Alle Funktionen können fremde Fensterprozeduren aufrufen, auch die des PureBasic-Programms, zum
; Beispiel wenn dort noch Daten für die Zwischenablage angekündigt sind. Der Aufrufer prüft sein Handle
; danach neu.

extrn '__imp_OpenClipboard' as OpenClipboard:qword
extrn '__imp_CloseClipboard' as CloseClipboard:qword
extrn '__imp_EmptyClipboard' as EmptyClipboard:qword
extrn '__imp_GetClipboardData' as GetClipboardData:qword
extrn '__imp_SetClipboardData' as SetClipboardData:qword
extrn '__imp_GlobalAlloc' as GlobalAlloc:qword
extrn '__imp_GlobalFree' as GlobalFree:qword
extrn '__imp_GlobalLock' as GlobalLock:qword
extrn '__imp_GlobalUnlock' as GlobalUnlock:qword
extrn '__imp_GlobalSize' as GlobalSize:qword
extrn '__imp_Sleep' as Sleep:qword

CLP_TRIES = 10                                   ; so oft, je 5 ms: ein anderes Programm hat sie offen

; Öffnet die Zwischenablage.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func clp_Open uses rbx, window:i
  mov    ebx,CLP_TRIES
.try:
  invoke OpenClipboard,[window]
  test   eax,eax
  jnz    .open
  dec    ebx
  jz     .failed
  invoke Sleep,5
  jmp    .try
.open:
  mov    eax,1
  ret
.failed:
  fastcall core_Fail,AUI_ERROR_SYSTEM
  ret
endp

; Legt Text in die Zwischenablage, count = Anzahl der Zeichen.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func clp_Write uses rbx rsi rdi, window:i, text:i, count:l
  mov    eax,[count]
  lea    rdx,[rax*2+2]
  invoke GlobalAlloc,GMEM_MOVEABLE,rdx
  mov    rbx,rax
  test   rax,rax
  jz     .no_memory
  invoke GlobalLock,rbx
  test   rax,rax
  jz     .failed
  mov    rdi,rax
  mov    rsi,[text]
  mov    ecx,[count]
  rep    movsw
  mov    word [rdi],0
  invoke GlobalUnlock,rbx
  fastcall clp_Open,[window]
  test   eax,eax
  jz     .free
  invoke EmptyClipboard
  invoke SetClipboardData,CF_UNICODETEXT,rbx     ; ab jetzt gehört der Speicher Windows
  mov    rsi,rax
  invoke CloseClipboard
  test   rsi,rsi
  jz     .failed
  mov    eax,1
  ret
.failed:
  fastcall core_Fail,AUI_ERROR_SYSTEM
.free:
  invoke GlobalFree,rbx
  xor    eax,eax
  ret
.no_memory:
  fastcall core_Fail,AUI_ERROR_OUT_OF_MEMORY
  ret
endp

; Holt Text aus der Zwischenablage.
; Eingabe: count = DWORD für die Anzahl der Zeichen
; Ausgabe: rax = Block, den der Aufrufer mit mem_Free freigibt, oder 0 ohne Text
; Zerstört: flüchtige Register
func clp_Read uses rbx, window:i, count:i
  xor    ebx,ebx
  fastcall clp_Open,[window]
  test   eax,eax
  jz     .done
  invoke GetClipboardData,CF_UNICODETEXT
  test   rax,rax
  jz     .close
  fastcall clp_Take,rax,[count]
  mov    rbx,rax
.close:
  invoke CloseClipboard
.done:
  mov    rax,rbx
  ret
endp

; Kopiert Text aus einem Block von Windows, auch für drag.inc.
; Eingabe: data = HGLOBAL mit UTF-16, count = DWORD für die Anzahl der Zeichen, Ausgabe und zerstört wie clp_Read
func clp_Take uses rbx rsi rdi, data:i, count:i
  xor    ebx,ebx
  invoke GlobalLock,[data]
  mov    rsi,rax
  test   rax,rax
  jz     .done
  invoke GlobalSize,[data]                       ; das Ende des Texts kann fehlen
  shr    rax,1
  mov    ecx,7FFFFFFFh
  cmp    rax,rcx
  cmova  rax,rcx
  xor    edi,edi
.length:
  cmp    rdi,rax
  jae    .measured
  cmp    word [rsi+rdi*2],0
  je     .measured
  inc    rdi
  jmp    .length
.measured:
  lea    rcx,[rdi*2+2]                           ; mem_Alloc nullt, das ergibt das Ende
  fastcall mem_Alloc,rcx
  mov    rbx,rax
  test   rax,rax
  jz     .unlock
  mov    rcx,[count]
  mov    [rcx],edi
  mov    ecx,edi
  mov    rdi,rax
  rep    movsw
.unlock:
  invoke GlobalUnlock,[data]
.done:
  mov    rax,rbx
  ret
endp
