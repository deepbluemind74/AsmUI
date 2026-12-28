; text/embed.inc - Schriften aus dem Speicher
;
; Ein Programm bringt seine Schrift mit, ohne sie zu installieren. DirectWrite hält sie im Speicher, ab Windows 10
; Version 1703 hat es dafür einen eigenen Lader. Alle zusammen ergeben eine IDWriteFontCollection (txt_collection), dort
; sucht txt_FontCreate zuerst. So findet auch Text in SVG sie. Sie bleiben bis Shutdown, denn wer eine Schrift nach ihrem
; Namen sucht, hat kein Handle, das zählen könnte. Dieselbe Datei wird deshalb nur einmal geladen.

struct EMBFONT                                   ; dahinter steht der Name der Familie
  next    dq ?
  hash    dq ?                                   ; zusammen mit size erkennt er dieselbe Datei wieder
  size    dd ?                                   ; Byte
  weight  dd ?                                   ; wie die Schrift in der Datei ist
  style   dd ?
  stretch dd ?
ends

; Lädt eine Schrift aus dem Speicher, zum Beispiel aus IncludeBinary oder ReadFile(), und legt sie an wie FontCreate().
; Installiert wird nichts, kein anderes Programm sieht sie. Danach finden auch FontCreate() und Text in SVG sie unter
; ihrem Namen, vor einer installierten. Der Speicher darf sofort wieder frei werden.
; Eingabe: memory = Adresse einer Datei im Format TTF, OTF oder TTC, size = ihre Länge in Byte; weight = Stärke von 1 bis
; 999, 0 = wie in der Datei; spacing und flags wie bei FontCreate(), eine kursive Datei bleibt ohne #Font_Italic kursiv
; Ausgabe: Handle, bei Fehler 0
api FontFromMemory:i, memory:i, size:l, weight:l, spacing:f, flags:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall emb_Get,[memory],[size]
  test   rax,rax
  jz     .failed
  mov    ecx,[weight]
  test   ecx,ecx
  cmovle ecx,[rax+EMBFONT.weight]
  mov    [weight],ecx
  cmp    [rax+EMBFONT.style],DWRITE_FONT_STYLE_NORMAL
  je     .upright
  or     [flags],AUI_FONT_ITALIC
.upright:
  mov    r10d,[rax+EMBFONT.stretch]
  fastcall fnt_New,addr rax+sizeof.EMBFONT,[weight],float dword [spacing],[flags],r10d
.failed:
  ret
endp

; Eine Schrift aus dem Speicher, geladen wird sie nur beim ersten Mal.
; Ausgabe: rax = EMBFONT, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func emb_Get uses rbx, memory:i, size:l
  locals
    .hash dq ?
  endl
  test   rcx,rcx
  jz     .invalid
  test   edx,edx
  jle    .invalid
  fastcall emb_Hash,rcx,edx
  mov    [.hash],rax
  mov    ecx,[size]
  mov    rbx,[emb_first]
.next:
  test   rbx,rbx
  jz     .load
  cmp    [rbx+EMBFONT.hash],rax
  jne    .step
  cmp    [rbx+EMBFONT.size],ecx
  je     .found
.step:
  mov    rbx,[rbx+EMBFONT.next]
  jmp    .next
.load:
  fastcall emb_Start
  test   eax,eax
  jz     .failed
  fastcall emb_Load,[memory],[size]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    rax,[.hash]
  mov    [rbx+EMBFONT.hash],rax
  mov    eax,[size]
  mov    [rbx+EMBFONT.size],eax
  mov    rax,[emb_first]
  mov    [rbx+EMBFONT.next],rax
  mov    [emb_first],rbx
.found:
  mov    rax,rbx
  ret
.invalid:
  fastcall core_Fail,AUI_ERROR_INVALID_FONT
.failed:
  xor    eax,eax
  ret
endp

; Prüfsumme über alle Bytes, je acht auf einmal. Ausgabe: rax, zerstört: rcx, rdx, r8, r9
func emb_Hash, memory:i, size:l
  mov    edx,edx
  mov    rax,rdx
  mov    r8,9E3779B97F4A7C15h
.next:
  cmp    rdx,8
  jb     .rest
  xor    rax,[rcx]
  imul   rax,r8
  mov    r9,rax
  shr    r9,32
  xor    rax,r9
  add    rcx,8
  sub    rdx,8
  jmp    .next
.rest:
  test   rdx,rdx
  jz     .done
  movzx  r9d,byte [rcx]
  xor    rax,r9
  imul   rax,r8
  mov    r9,rax
  shr    r9,32
  xor    rax,r9
  inc    rcx
  dec    rdx
  jmp    .rest
.done:
  ret
endp

; Holt beim ersten Mal den Lader von DirectWrite. Vor Windows 10 Version 1703 gibt es ihn nicht.
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func emb_Start
  cmp    [emb_loader],0
  jne    .ready
  fastcall txt_Start
  test   eax,eax
  jz     .failed
  comcall [txt_factory],IDWriteFactory2.QueryInterface,addr IID_IDWriteFactory5,addr emb_factory
  fastcall com_Created,eax,addr emb_factory
  test   eax,eax
  jz     .undo
  comcall [emb_factory],IDWriteFactory5.CreateInMemoryFontFileLoader,addr emb_loader
  fastcall com_Created,eax,addr emb_loader
  test   eax,eax
  jz     .undo
  comcall [emb_factory],IDWriteFactory5.RegisterFontFileLoader,[emb_loader]
  fastcall com_Check,eax
  test   eax,eax
  jz     .undo
.ready:
  mov    eax,1
.failed:
  ret
.undo:
  fastcall com_Release,addr emb_loader
  fastcall com_Release,addr emb_factory
  xor    eax,eax
  ret
endp

; Lädt eine Schrift und nimmt sie in txt_collection auf.
; Ausgabe: rax = EMBFONT mit Name, Stärke, Lage und Breite, bei Fehler 0 mit Fehlercode, dann bleibt alles, wie es war
; Zerstört: flüchtige Register
func emb_Load uses rbx rsi rdi, memory:i, size:l
  locals
    .file       dq ?
    .set        dq ?
    .collection dq ?
    .family     dq ?
    .names      dq ?
    .font       dq ?
    .supported  dd ?
    .file_type  dd ?
    .face_type  dd ?
    .faces      dd ?
    .length     dd ?
  endl
  xor    ebx,ebx                                 ; rbx = EMBFONT, rsi = 1, wenn alles geklappt hat
  xor    esi,esi
  mov    [.file],rbx
  mov    [.set],rbx
  mov    [.collection],rbx
  mov    [.family],rbx
  mov    [.names],rbx
  mov    [.font],rbx
  mov    [.supported],ebx
  comcall [emb_loader],IDWriteInMemoryFontFileLoader.CreateInMemoryFontFileReference,[emb_factory],[memory],[size],\
          0,addr .file                           ; 0: DirectWrite legt eine Kopie an
  fastcall com_Created,eax,addr .file
  test   eax,eax
  jz     .done
  comcall [.file],IDWriteFontFile.Analyze,addr .supported,addr .file_type,addr .face_type,addr .faces
  fastcall emb_Check,eax
  test   eax,eax
  jz     .done
  cmp    [.supported],0
  je     .invalid

  ; Erst allein: So heißt sie, und so sieht sie aus
  fastcall emb_Build,[.file],0,addr .set,addr .collection
  test   eax,eax
  jz     .done
  comcall [.collection],IDWriteFontCollection.GetFontFamilyCount
  test   eax,eax
  jz     .invalid
  comcall [.collection],IDWriteFontCollection.GetFontFamily,0,addr .family
  fastcall com_Created,eax,addr .family
  test   eax,eax
  jz     .done
  comcall [.family],IDWriteFontFamily.GetFamilyNames,addr .names
  fastcall com_Created,eax,addr .names
  test   eax,eax
  jz     .done
  comcall [.names],IDWriteLocalizedStrings.GetStringLength,0,addr .length
  fastcall com_Check,eax
  test   eax,eax
  jz     .done
  mov    edi,[.length]
  inc    edi
  fastcall mem_Alloc,addr rdi*2+sizeof.EMBFONT
  mov    rbx,rax
  test   rax,rax
  jz     .done
  comcall [.names],IDWriteLocalizedStrings.GetString,0,addr rbx+sizeof.EMBFONT,edi
  fastcall com_Check,eax
  test   eax,eax
  jz     .done
  comcall [.family],IDWriteFontFamily.GetFirstMatchingFont,400,DWRITE_FONT_STRETCH_NORMAL,DWRITE_FONT_STYLE_NORMAL,\
          addr .font
  fastcall com_Created,eax,addr .font
  test   eax,eax
  jz     .done
  comcall [.font],IDWriteFont.GetWeight
  mov    [rbx+EMBFONT.weight],eax
  comcall [.font],IDWriteFont.GetStyle
  mov    [rbx+EMBFONT.style],eax
  comcall [.font],IDWriteFont.GetStretch
  mov    [rbx+EMBFONT.stretch],eax

  ; Dann zusammen mit allen früheren
  cmp    [emb_set],0
  je     .take
  fastcall com_Release,addr .collection
  fastcall com_Release,addr .set
  fastcall emb_Build,[.file],[emb_set],addr .set,addr .collection
  test   eax,eax
  jz     .done
.take:
  fastcall com_Release,addr txt_collection
  fastcall com_Release,addr emb_set
  xor    eax,eax
  mov    rcx,[.collection]
  mov    [txt_collection],rcx
  mov    [.collection],rax
  mov    rcx,[.set]
  mov    [emb_set],rcx
  mov    [.set],rax
  inc    [txt_epoch]
  mov    esi,1
  jmp    .done
.invalid:
  fastcall core_Fail,AUI_ERROR_INVALID_FONT
.done:
  fastcall com_Release,addr .font
  fastcall com_Release,addr .names
  fastcall com_Release,addr .family
  fastcall com_Release,addr .collection
  fastcall com_Release,addr .set
  fastcall com_Release,addr .file
  test   esi,esi
  jnz    .loaded
  fastcall mem_Free,rbx
  xor    ebx,ebx
.loaded:
  mov    rax,rbx
  ret
endp

; Macht aus einer Datei und den Schriften, die es schon gibt, eine neue Sammlung.
; Eingabe: old = IDWriteFontSet oder 0, set und collection = Adressen der Zeiger, vorher 0; der Aufrufer gibt sie frei
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func emb_Build uses rbx, file:i, old:i, set:i, collection:i
  locals
    .builder dq ?
  endl
  xor    ebx,ebx
  mov    [.builder],rbx
  comcall [emb_factory],IDWriteFactory5.CreateFontSetBuilder,addr .builder
  fastcall com_Created,eax,addr .builder
  test   eax,eax
  jz     .done
  cmp    [old],0
  je     .alone
  comcall [.builder],IDWriteFontSetBuilder1.AddFontSet,[old]
  fastcall com_Check,eax
  test   eax,eax
  jz     .done
.alone:
  comcall [.builder],IDWriteFontSetBuilder1.AddFontFile,[file]
  fastcall emb_Check,eax
  test   eax,eax
  jz     .done
  comcall [.builder],IDWriteFontSetBuilder1.CreateFontSet,[set]
  fastcall com_Created,eax,[set]
  test   eax,eax
  jz     .done
  mov    r11,[set]
  mov    r11,[r11]
  comcall [emb_factory],IDWriteFactory5.CreateFontCollectionFromFontSet,r11,[collection]
  fastcall com_Created,eax,[collection]
  mov    ebx,eax
.done:
  fastcall com_Release,addr .builder
  mov    eax,ebx
  ret
endp

; Wie com_Check, wenn ein Fehler an der Datei liegt: Außer bei Speichermangel ist sie dann keine Schrift.
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func emb_Check, result:l
  fastcall com_Check,ecx
  test   eax,eax
  jnz    .done
  cmp    [result],E_OUTOFMEMORY
  je     .done
  fastcall core_Fail,AUI_ERROR_INVALID_FONT
.done:
  ret
endp

; Gibt alle geladenen Schriften frei (Shutdown). Zerstört: flüchtige Register
func emb_Stop uses rbx
  fastcall com_Release,addr txt_collection
  fastcall com_Release,addr emb_set
.next:
  mov    rbx,[emb_first]
  test   rbx,rbx
  jz     .freed
  mov    rax,[rbx+EMBFONT.next]
  mov    [emb_first],rax
  fastcall mem_Free,rbx
  jmp    .next
.freed:
  cmp    [emb_loader],0
  je     .done
  comcall [emb_factory],IDWriteFactory5.UnregisterFontFileLoader,[emb_loader]
  test   eax,eax
  jns    .unregistered
  inc    [mem_count]                             ; Shutdown meldet ihn als Leck
.unregistered:
  fastcall com_Release,addr emb_loader
  fastcall com_Release,addr emb_factory
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

emb_factory dq 0                                 ; IDWriteFactory5, dasselbe Objekt wie txt_factory
emb_loader  dq 0                                 ; IDWriteInMemoryFontFileLoader, angemeldet bei emb_factory
emb_set     dq 0                                 ; IDWriteFontSet mit allen geladenen Schriften
emb_first   dq 0                                 ; EMBFONT
}
