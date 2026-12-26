; core/mem.inc - Speicher aus einem eigenen Heap, jeder Block wird gezählt

HEAP_ZERO_MEMORY = 8                             ; winnt.h, SDK 10.0.26100

extrn '__imp_HeapAlloc' as HeapAlloc:qword
extrn '__imp_HeapFree' as HeapFree:qword
match =1, GUARD { extrn '__imp_HeapSize' as HeapSize:qword }

; Belegt einen genullten Block, ausgerichtet auf 16 Byte.
; Ausgabe: rax = Zeiger, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func mem_Alloc, size:i
  match =1, GUARD
  { cmp    [mem_fail],0
     je     .try
     dec    [mem_fail]
     jz     .failed
   .try: }
  invoke HeapAlloc,[mem_heap],HEAP_ZERO_MEMORY,[size]
  test   rax,rax
  jz     .failed
  inc    [mem_count]
  ret
.failed:
  inc    [mem_missed]
  fastcall core_Fail,AUI_ERROR_OUT_OF_MEMORY
  ret
endp

; Gibt einen Block frei, 0 ist erlaubt. Scheitert Windows, bleibt der Block gezählt, und
; Shutdown meldet ihn als Leck. Der Testbuild überschreibt ihn vorher: Wer ihn danach noch benutzt,
; stürzt ab, statt zufällig Glück zu haben.
; Zerstört: flüchtige Register
func mem_Free, block:i
  cmp    [block],0
  je     .done
  match =1, GUARD
  { invoke HeapSize,[mem_heap],0,[block]
    cmp    rax,-1
    je     .free
    mov    rcx,rax
    mov    r8,rdi
    mov    rdi,[block]
    mov    al,0DDh
    rep    stosb
    mov    rdi,r8
   .free: }
  invoke HeapFree,[mem_heap],0,[block]
  test   eax,eax
  jz     .failed
  dec    [mem_count]
.done:
  ret
.failed:
  fastcall core_Fail,AUI_ERROR_SYSTEM
  ret
endp
