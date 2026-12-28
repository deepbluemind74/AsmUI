; core/core.inc - Zustand des Frameworks: Fehlercode, Thread, Start und Ende

; Der Build macht daraus die PureBasic-Konstanten, zum Beispiel AUI::#ErrorCode_WrongThread
AUI_ERROR_NONE                = 0                ; alles in Ordnung
AUI_ERROR_NOT_INITIALIZED     = 1                ; Init() fehlt
AUI_ERROR_ALREADY_INITIALIZED = 2                ; zweites Init() ohne Shutdown()
AUI_ERROR_WRONG_THREAD        = 3                ; nicht der Thread, der Init() aufgerufen hat
AUI_ERROR_INVALID_HANDLE      = 4                ; Handle war nie gültig oder ist freigegeben
AUI_ERROR_WRONG_TYPE          = 5                ; Handle gehört zu einem anderen Objekttyp
AUI_ERROR_OUT_OF_MEMORY       = 6                ; Speicher reicht nicht, oder es passt nichts mehr hinein
AUI_ERROR_SYSTEM              = 7                ; eine Windows-Funktion ist fehlgeschlagen
AUI_ERROR_INVALID_WINDOW      = 8                ; das übergebene Fensterhandle gibt es nicht
AUI_ERROR_NOT_FOCUSABLE       = 9                ; Control oder Fenster nimmt den Fokus gerade nicht an
AUI_ERROR_TEXT_TOO_LONG       = 10               ; zu viel für ein Textfeld (32767 Zeichen) oder einen Editor
AUI_ERROR_LAYOUT_CONFLICT     = 11               ; passt nicht in dieses Layout, siehe LayoutAdd()
AUI_ERROR_BUSY                = 12               ; ViewCreate(), ObjectFree() oder Shutdown() läuft noch
AUI_ERROR_FILE_NOT_FOUND      = 13               ; Datei fehlt oder ist nicht lesbar
AUI_ERROR_INVALID_SVG         = 14               ; kein gültiges SVG
AUI_ERROR_PICTURE_TOO_BIG     = 15               ; mehr Punkte, Elemente, Text, Schachtelung oder Pixel, als AsmUI zeichnet
AUI_ERROR_NAME_NOT_FOUND      = 16               ; die Oberfläche hat kein Control mit diesem Namen
AUI_ERROR_WRONG_VIEW          = 17               ; die Gruppe des Optionsfelds liegt in einer anderen View
AUI_ERROR_INVALID_INDEX       = 18               ; diesen Eintrag, diese Reihe oder diese Stelle gibt es nicht
AUI_ERROR_INVALID_COLOR       = 19               ; diese Farbe gibt es im Design nicht, oder ihr Wert ist ungültig
AUI_ERROR_INVALID_CALLBACK    = 20               ; CustomCreate() bekam nicht die Adresse einer Prozedur
AUI_ERROR_NOT_PAINTING        = 21               ; Paint- und Path-Funktionen gehen nur während #Custom_Paint
AUI_ERROR_WRONG_VERSION       = 22               ; asmui_svg.dll und asmui.dll stammen aus verschiedenen Versionen
AUI_ERROR_INVALID_PICTURE     = 23               ; kein Bild, das sich lesen lässt, oder abgeschnitten
AUI_ERROR_NOT_ASKED           = 24               ; CustomRow() geht nur während #Custom_Row
AUI_ERROR_INVALID_FONT        = 25               ; keine Schrift, die sich lesen lässt, oder abgeschnitten

extrn '__imp_GetCurrentThreadId' as GetCurrentThreadId:qword
extrn '__imp_HeapCreate' as HeapCreate:qword
extrn '__imp_HeapDestroy' as HeapDestroy:qword

include 'mem.inc'
include 'com.inc'
include 'object.inc'

; Liefert die Speicherstelle des Fehlercodes. Der UI-Thread hat eine eigene, damit ein Aufruf aus
; einem fremden Thread seinen Fehlercode nicht überschreibt; alle anderen teilen sich eine.
; Ausgabe: rax = Adresse, zerstört: flüchtige Register
func core_ErrorSlot
  invoke GetCurrentThreadId
  lea    rdx,[core_error_other]
  lea    rcx,[core_error_ui]
  cmp    eax,[core_thread]
  cmove  rdx,rcx
  mov    rax,rdx
  ret
endp

; Setzt den Fehlercode.
; Eingabe: code, Ausgabe: rax = 0 (Rückgabewert der gescheiterten Funktion), zerstört: flüchtige
func core_Fail, code:l
  fastcall core_ErrorSlot
  mov    ecx,[code]
  mov    [rax],ecx
  xor    eax,eax
  ret
endp

; Beginn jeder öffentlichen Funktion: prüft Init und Thread, setzt den Fehlercode zurück.
; Ausgabe: rax = 1 oder 0 mit gesetztem Fehlercode, zerstört: flüchtige Register
func core_Enter
  invoke GetCurrentThreadId
  mov    ecx,[core_thread]
  test   ecx,ecx
  jz     .not_initialized
  cmp    eax,ecx
  jne    .wrong_thread
  mov    [core_error_ui],AUI_ERROR_NONE
  mov    eax,1
  ret
.not_initialized:
  fastcall core_Fail,AUI_ERROR_NOT_INITIALIZED
  ret
.wrong_thread:
  fastcall core_Fail,AUI_ERROR_WRONG_THREAD
  ret
endp

; Lädt eine DLL aus dem Systemordner und sucht ihre Funktionen. Sie bleibt danach geladen.
; Eingabe: names = Namen (ASCII), jeder mit Null am Ende, nach dem letzten noch eine, functions = Platz
; für ebenso viele Adressen
; Ausgabe: eax = 1, 0 = DLL oder Funktion fehlt, zerstört: flüchtige Register
func core_Load uses rbx rsi rdi, dll:i, names:i, functions:i
  invoke LoadLibraryExW,[dll],0,LOAD_LIBRARY_SEARCH_SYSTEM32
  test   rax,rax
  jz     .failed
  mov    rbx,rax
  mov    rsi,[names]
  mov    rdi,[functions]
.next:
  invoke GetProcAddress,rbx,rsi
  test   rax,rax
  jz     .failed
  mov    [rdi],rax
  add    rdi,8
.skip:
  inc    rsi
  cmp    byte [rsi-1],0
  jne    .skip
  cmp    byte [rsi],0
  jne    .next
  mov    eax,1
  ret
.failed:
  xor    eax,eax
  ret
endp

; Startet das Framework; der aufrufende Thread wird zum UI-Thread.
; Ausgabe: 1, bei Fehler 0
api Init:l
  invoke GetCurrentThreadId
  mov    ecx,eax
  xor    eax,eax
  lock   cmpxchg [core_thread],ecx
  jnz    .running
  mov    [core_error_ui],AUI_ERROR_NONE
  invoke HeapCreate,0,0,0
  test   rax,rax
  jz     .no_heap
  mov    [mem_heap],rax
  mov    eax,1
  ret
.no_heap:
  mov    [core_thread],0
  fastcall core_Fail,AUI_ERROR_SYSTEM
  ret
.running:
  cmp    eax,ecx                                 ; eax = Thread, der Init aufgerufen hat
  jne    .wrong_thread
  fastcall core_Fail,AUI_ERROR_ALREADY_INITIALIZED
  ret
.wrong_thread:
  fastcall core_Fail,AUI_ERROR_WRONG_THREAD
  ret
endp

; Gibt alle noch vorhandenen Objekte frei und beendet das Framework. Danach ist Init wieder möglich.
; Während ViewCreate oder ObjectFree noch läuft, zum Beispiel in einem SetWindowCallback(), geht es
; nicht: Dann ist der Fehlercode AUI::#ErrorCode_Busy.
; Ausgabe: Anzahl der Speicherblöcke und Windows-Objekte, die trotzdem übrig waren (0 = kein Leck),
; bei Fehler -1
api Shutdown:l uses rbx
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  cmp    [core_busy],0
  jne    .busy
  mov    [core_closing],1
  fastcall obj_Reset
  fastcall fnt_Stop
  fastcall pho_Stop
  fastcall txt_Stop
  fastcall win_Stop
  mov    ebx,[mem_count]
  mov    [mem_count],0
  mov    [core_closing],0
  mov    [core_error_other],AUI_ERROR_NONE       ; gilt ab jetzt auch für diesen Thread
  invoke HeapDestroy,[mem_heap]
  mov    [mem_heap],0
  mov    [core_thread],0
  test   eax,eax
  jz     .no_heap
  mov    eax,ebx
  ret
.no_heap:
  fastcall core_Fail,AUI_ERROR_SYSTEM
  jmp    .failed
.busy:
  fastcall core_Fail,AUI_ERROR_BUSY
.failed:
  mov    eax,-1
  ret
endp

; Fehlercode des letzten Aufrufs, 0 = erfolgreich. Ändert ihn nicht.
api LastError:l
  fastcall core_ErrorSlot
  mov    eax,[rax]
  ret
endp

; Nur für die Module AUISvg und AUIChart: prüft Init und Thread und setzt den Fehlercode.
; Ausgabe: 1, bei Fehler 0
api ErrorSet:l, code:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  mov    ecx,[code]
  mov    [core_error_ui],ecx
.failed:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

mem_heap         dq 0
obj_table        dq 0                            ; Zeiger auf die OBJSLOT-Einträge
obj_graves       dq 0                            ; freigegebene Objekte, deren Speicher noch gebraucht wird
obj_serial       dq 0                            ; zuletzt vergeben, überlebt Shutdown
core_thread      dd 0                            ; UI-Thread, 0 = nicht gestartet
core_error_ui    dd 0
core_error_other dd 0
core_busy        dd 0                            ; Aufrufe, in denen kein Shutdown sein darf
core_closing     dd 0                            ; 1 = Shutdown läuft, es entstehen keine Objekte mehr
mem_count        dd 0                            ; belegte Blöcke, COM- und Windows-Objekte
mem_missed       dd 0                            ; so oft hat der Speicher nicht gereicht
obj_capacity     dd 0                            ; Einträge in der Tabelle
obj_used         dd 0                            ; davon schon einmal benutzt
obj_free         dd 0                            ; erster freier Eintrag + 1, 0 = keiner
mem_fail         dd 0                            ; nur Testbuild: der wievielte mem_Alloc scheitert
com_fail         dd 0                            ; ebenso für com_Check
}
