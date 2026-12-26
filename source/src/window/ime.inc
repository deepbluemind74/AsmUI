; window/ime.inc - Eingabemethoden (IME) für Chinesisch, Japanisch, Koreanisch und andere
;
; Eine Eingabemethode setzt den Text erst zusammen und fügt ihn dann ein. AsmUI zeigt ihn dabei selbst
; im Textfeld an, das Fenster mit den Vorschlägen kommt vom System. Fehlt imm32.dll, gibt es nur keine
; Eingabemethode, alles andere geht.

; Lädt imm32.dll beim ersten Gebrauch. In einem Programm mit Fenstern hat Windows sie schon geladen.
; Ausgabe: rax = 1 oder 0, zerstört: flüchtige Register
func ime_Start
  cmp    [ime_state],0
  jne    .known
  mov    [ime_state],-1
  fastcall core_Load,addr ime_dll,addr ime_names,addr ime_functions
  test   eax,eax
  jz     .known
  mov    [ime_state],1
.known:
  xor    eax,eax
  cmp    [ime_state],1
  sete   al
  ret
endp

; Schaltet die Eingabemethode für das Fenster der View ein oder aus. Aus ist sie, solange kein
; Textfeld den Fokus hat: Sonst bekäme sie zum Beispiel die Leertaste für einen Button.
; Zerstört: flüchtige Register
func ime_Enable, view:i, on:l
  fastcall ime_Start
  test   eax,eax
  jz     .done
  xor    r8d,r8d
  mov    eax,IACE_DEFAULT
  cmp    [on],0
  cmovne r8d,eax
  mov    rcx,[view]
  mov    rcx,[rcx+VIEW.window]
  fastcall [ime_AssociateContextEx],rcx,0,r8d
.done:
  ret
endp

; Holt den Eingabekontext der View, ime_Close gibt ihn zurück.
; Ausgabe: rax = Kontext oder 0, wenn es keine Eingabemethode gibt, zerstört: flüchtige Register
func ime_Open, view:i
  fastcall ime_Start
  test   eax,eax
  jz     .done
  mov    rcx,[view]
  mov    rcx,[rcx+VIEW.window]
  fastcall [ime_GetContext],rcx
.done:
  ret
endp

; Zerstört: flüchtige Register
func ime_Close, view:i, context:i
  mov    rcx,[view]
  mov    rcx,[rcx+VIEW.window]
  fastcall [ime_ReleaseContext],rcx,[context]
  ret
endp

; Liest einen Teil der laufenden Eingabe.
; Eingabe: what = GCS_COMPSTR, GCS_RESULTSTR oder GCS_COMPATTR, size = DWORD für die Größe in Byte
; Ausgabe: rax = Block, den der Aufrufer mit mem_Free freigibt, oder 0, wenn es nichts gibt; dann gilt
; auch die Größe nicht
; Zerstört: flüchtige Register
func ime_Read uses rbx rsi rdi, view:i, what:l, size:i
  mov    rdi,[size]
  xor    ebx,ebx
  fastcall ime_Open,[view]
  mov    rsi,rax
  test   rax,rax
  jz     .done
  fastcall [ime_GetCompositionString],rsi,[what],0,0
  test   eax,eax                                 ; negativ = Fehler
  jle    .release
  mov    [rdi],eax
  add    eax,2                                   ; mem_Alloc nullt, das ergibt das Ende des Texts
  fastcall mem_Alloc,rax
  mov    rbx,rax
  test   rax,rax
  jz     .release
  fastcall [ime_GetCompositionString],rsi,[what],rbx,dword [rdi]
  cmp    eax,[rdi]
  je     .release
  fastcall mem_Free,rbx
  xor    ebx,ebx
.release:
  fastcall ime_Close,[view],rsi
.done:
  mov    rax,rbx
  ret
endp

; Ausgabe: eax = Stelle des Cursors in der laufenden Eingabe, zerstört: flüchtige Register
func ime_Cursor uses rsi rdi, view:i
  xor    edi,edi
  fastcall ime_Open,[view]
  mov    rsi,rax
  test   rax,rax
  jz     .done
  fastcall [ime_GetCompositionString],rsi,GCS_CURSORPOS,0,0
  movzx  edi,ax                                  ; nur das untere Wort zählt
  fastcall ime_Close,[view],rsi
.done:
  mov    eax,edi
  ret
endp

; Bricht die laufende Eingabe ab. Windows kann dabei sofort WM_IME_-Nachrichten schicken.
; Zerstört: flüchtige Register
func ime_Cancel uses rsi, view:i
  fastcall ime_Open,[view]
  mov    rsi,rax
  test   rax,rax
  jz     .done
  fastcall [ime_NotifyIME],rsi,NI_COMPOSITIONSTR,CPS_CANCEL,0
  fastcall ime_Close,[view],rsi
.done:
  ret
endp

; Sagt der Eingabemethode, wo der Cursor steht, damit ihr Fenster dort und nicht über dem Text
; erscheint. Pixel der View, zerstört: flüchtige Register
func ime_Place uses rsi, view:i, x:l, top:l, bottom:l
  locals
    .composition COMPOSITIONFORM
    .candidate   CANDIDATEFORM
  endl
  fastcall ime_Open,[view]
  mov    rsi,rax
  test   rax,rax
  jz     .done
  mov    [.composition.dwStyle],CFS_POINT
  mov    [.candidate.dwIndex],0
  mov    [.candidate.dwStyle],CFS_EXCLUDE
  mov    eax,[x]
  mov    [.composition.ptCurrentPos.x],eax
  mov    [.candidate.ptCurrentPos.x],eax
  mov    [.candidate.rcArea.left],eax
  inc    eax
  mov    [.candidate.rcArea.right],eax
  mov    eax,[top]
  mov    [.composition.ptCurrentPos.y],eax
  mov    [.candidate.rcArea.top],eax
  mov    eax,[bottom]
  mov    [.candidate.ptCurrentPos.y],eax
  mov    [.candidate.rcArea.bottom],eax
  fastcall [ime_SetCompositionWindow],rsi,addr .composition
  fastcall [ime_SetCandidateWindow],rsi,addr .candidate
  fastcall ime_Close,[view],rsi
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

; Reihenfolge wie ime_names
ime_functions:
ime_AssociateContextEx   dq 0
ime_GetContext           dq 0
ime_ReleaseContext       dq 0
ime_GetCompositionString dq 0
ime_NotifyIME            dq 0
ime_SetCompositionWindow dq 0
ime_SetCandidateWindow   dq 0
ime_state     dd 0                               ; 0 = noch nicht geladen, 1 = geladen, -1 = fehlt
ime_dll       du 'imm32.dll',0
ime_names     db 'ImmAssociateContextEx',0,'ImmGetContext',0,'ImmReleaseContext',0
              db 'ImmGetCompositionStringW',0,'ImmNotifyIME',0,'ImmSetCompositionWindow',0
              db 'ImmSetCandidateWindow',0,0
}
