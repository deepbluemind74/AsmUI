; core/com.inc - COM-Aufrufe und Referenzen
;
; Jedes erzeugte COM-Objekt zählt wie ein Speicherblock in mem_count, Shutdown meldet vergessene.
; Offsets der Methoden stehen in abi\sdk.inc.

; Ruft eine Methode auf, zum Beispiel: comcall [layout],IDWriteTextLayout.GetMetrics,addr metrics
; Das Objekt landet in rcx, r10 wird zerstört. Für die übrigen Argumente gilt dasselbe wie bei
; fastcall, rcx darf also nicht mehr vorkommen.
macro comcall object,method,[arg]
{ common
    mov    rcx,object
    mov    r10,[rcx]
    if arg eq
     fastcall qword [r10+method],rcx
    else
     fastcall qword [r10+method],rcx,arg
    end if }

; Wertet einen HRESULT aus.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func com_Check, result:l
  match =1, GUARD
  { cmp    [com_fail],0
     je     .real
     dec    [com_fail]
     jnz    .real
     mov    [result],E_FAIL
   .real: }
  cmp    [result],0
  jl     .failed
  mov    eax,1
  ret
.failed:
  mov    ecx,AUI_ERROR_SYSTEM
  mov    eax,AUI_ERROR_OUT_OF_MEMORY
  cmp    [result],E_OUTOFMEMORY
  cmove  ecx,eax
  fastcall core_Fail,ecx
  ret
endp

; Wertet den HRESULT einer Funktion aus, die ein Objekt liefert, und zählt es.
; Eingabe: slot = Adresse des Zeigers, vor dem Aufruf 0; der Aufrufer gibt ihn auch nach einem
; Fehler mit com_Release frei
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func com_Created, result:l, slot:i
  mov    rcx,[slot]
  cmp    qword [rcx],0
  je     .check
  inc    [mem_count]
.check:
  fastcall com_Check,[result]
  ret
endp

; Gibt ein Objekt frei und löscht den Zeiger, 0 ist erlaubt.
; Zerstört: flüchtige Register
func com_Release, slot:i
  mov    rdx,[slot]
  mov    rcx,[rdx]
  test   rcx,rcx
  jz     .done
  mov    qword [rdx],0
  dec    [mem_count]
  comcall rcx,IUnknown.Release
.done:
  ret
endp
