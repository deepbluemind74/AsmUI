; gfx/photo.inc - Fotos laden: Dateien mit WIC aus Windows, Bilder von PureBasic mit GDI
;
; Ein Foto ist ein Bild wie jedes andere (PICTURE), nur stehen in PICDATA.photo fertige Pixel statt Formen. scale.inc
; zeichnet sie. Die Datei liegt beim Lesen ganz im Speicher: WIC füllt abgeschnittene PNG-, JPEG- und GIF-Dateien stumm
; auf, bei TIFF fehlende Zeilen. Deshalb prüft pho_Complete vorher selbst, ob alles da ist.
;
; WIC braucht hier kein CoInitialize, die Fabrik kommt direkt aus der DLL. Sie bleibt bis Shutdown: Mit der letzten räumt
; WIC alles weg, was es über seine Formate weiß, und jede Datei dauerte Millisekunden länger.

extrn '__imp_CreateFileW' as CreateFileW:qword
extrn '__imp_GetFileSizeEx' as GetFileSizeEx:qword
extrn '__imp_ReadFile' as ReadFile:qword
extrn '__imp_CloseHandle' as CloseHandle:qword
extrn '__imp_GetObjectType' as GetObjectType:qword
extrn '__imp_GetObjectW' as GetObjectW:qword
extrn '__imp_CreateCompatibleDC' as CreateCompatibleDC:qword
extrn '__imp_DeleteDC' as DeleteDC:qword
extrn '__imp_GetDIBits' as GetDIBits:qword

PHO_PIXELS_MAX = 64000000
PHO_FILE_MAX   = 1 shl 30                        ; Bytes
PHO_COLUMNS    = 16                              ; so breit sind die Streifen beim Drehen, sonst träfe jedes Pixel
                                                 ; eine Zeile, die nicht mehr im Cache liegt

; Drehung aus EXIF, je Wert von 1 bis 8 ein Bit
PHO_FLIP_X = 1 shl 2+1 shl 3+1 shl 7+1 shl 8     ; im Foto von rechts nach links
PHO_FLIP_Y = 1 shl 3+1 shl 4+1 shl 6+1 shl 7     ; von unten nach oben
PHO_SWAP   = 5                                   ; ab hier Zeilen und Spalten vertauscht

; --- Öffentlich ---

; Liest ein Foto oder ein anderes Bild aus einer Datei: PNG, JPEG, BMP, TIFF oder GIF, davon das erste Bild. Es geht überall, wo
; auch ein Bild aus SVG geht. Handyfotos kommen aufrecht, transparente Stellen bleiben transparent.
; Ausgabe: Handle, frei mit ObjectFree(), bei Fehler 0
api PictureLoad:i uses rbx rsi, file:s
  locals
    .size dq ?
  endl
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall pho_Read,[file],addr .size
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall pho_Open,rbx,[.size]
  mov    rsi,rax
  fastcall mem_Free,rbx
  mov    rax,rsi
.failed:
  ret
endp

; Macht aus einem Bild von PureBasic eines für AsmUI, zum Beispiel nach CatchImage() oder wenn das Programm es selbst
; gezeichnet hat, dann erst nach StopDrawing(). Es ist eine Kopie, FreeImage() darf danach kommen.
; Eingabe: image = ImageID() eines Bildes. Bei 32 Bit gilt sein Alphakanal; ist er überall 0, zählt das Bild als deckend
; Ausgabe: Handle, frei mit ObjectFree(), bei Fehler 0
api PictureFromImage:i uses rbx rsi rdi, image:i
  locals
    .bitmap BITMAP
    .info   BITMAPINFOHEADER
  endl
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  invoke GetObjectType,[image]
  cmp    eax,OBJ_BITMAP
  jne    .invalid
  invoke GetObjectW,[image],sizeof.BITMAP,addr .bitmap
  test   eax,eax
  jz     .invalid
  fastcall pho_Create,[.bitmap.bmWidth],[.bitmap.bmHeight]
  mov    rsi,rax                                 ; rsi = PICPHOTO
  test   rax,rax
  jz     .failed
  xor    eax,eax
  lea    rdi,[.info]
  mov    ecx,sizeof.BITMAPINFOHEADER/4
  rep    stosd
  mov    [.info.biSize],sizeof.BITMAPINFOHEADER
  mov    eax,[rsi+PICPHOTO.width]
  mov    [.info.biWidth],eax
  mov    eax,[rsi+PICPHOTO.height]
  neg    eax                                     ; die erste Zeile oben
  mov    [.info.biHeight],eax
  mov    [.info.biPlanes],1
  mov    [.info.biBitCount],32
  assert BI_RGB = 0
  invoke CreateCompatibleDC,0
  mov    rbx,rax
  test   rax,rax
  jz     .system
  invoke GetDIBits,rbx,[image],0,[rsi+PICPHOTO.height],addr rsi+sizeof.PICPHOTO,addr .info,DIB_RGB_COLORS
  mov    edi,eax
  invoke DeleteDC,rbx
  cmp    edi,[rsi+PICPHOTO.height]
  jne    .system
  test   eax,eax
  jz     .system
  movzx  edx,[.bitmap.bmBitsPixel]
  fastcall pho_Multiply,rsi,edx
  fastcall pho_Wrap,rsi
  ret
.system:
  fastcall mem_Free,rsi
  fastcall core_Fail,AUI_ERROR_SYSTEM
  ret
.invalid:
  fastcall core_Fail,AUI_ERROR_INVALID_PICTURE
.failed:
  xor    eax,eax
  ret
endp

; --- Pixel ---

; Platz für ein Foto. Ausgabe: rax = PICPHOTO, die Pixel sind 0, bei Fehler 0 mit Fehlercode
; Zerstört: flüchtige Register
func pho_Create uses rbx, width:l, height:l
  cmp    ecx,0
  jle    .invalid
  cmp    edx,0
  jle    .invalid
  imul   rcx,rdx
  cmp    rcx,PHO_PIXELS_MAX
  ja     .too_big
  lea    rcx,[rcx*4+sizeof.PICPHOTO]
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .failed
  mov    ecx,[width]
  mov    [rax+PICPHOTO.width],ecx
  mov    ecx,[height]
  mov    [rax+PICPHOTO.height],ecx
.failed:
  ret
.invalid:
  fastcall core_Fail,AUI_ERROR_INVALID_PICTURE
  ret
.too_big:
  fastcall core_Fail,AUI_ERROR_PICTURE_TOO_BIG
  ret
endp

; Legt das Handle für ein fertiges Foto an, es gehört danach dazu. Ausgabe: rax = Handle, bei Fehler 0 mit Fehlercode,
; dann ist das Foto frei. Zerstört: flüchtige Register
func pho_Wrap uses rbx, photo:i
  cvtsi2ss xmm0,[rcx+PICPHOTO.width]
  cvtsi2ss xmm1,[rcx+PICPHOTO.height]
  fastcall api_PictureCreate,float xmm0,float xmm1
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall obj_Get,rax,addr pic_class
  mov    rax,[rax+PICTURE.data]
  mov    rcx,[photo]
  mov    [rax+PICDATA.photo],rcx
  mov    rax,rbx
  ret
.failed:
  fastcall mem_Free,[photo]
  xor    eax,eax
  ret
endp

; Rechnet das Alpha in die Farben ein. Eingabe: photo = PICPHOTO, bits = Farbtiefe der Vorlage
; Zerstört: flüchtige Register
func pho_Multiply, photo:i, bits:l
  mov    eax,[rcx+PICPHOTO.width]
  mov    r8d,[rcx+PICPHOTO.height]
  imul   r8,rax                                  ; r8 = Pixel
  add    rcx,sizeof.PICPHOTO
  cmp    edx,32
  jne    .opaque
  xor    eax,eax
  mov    r9,r8
.look:
  or     eax,[rcx+r9*4-4]
  dec    r9
  jnz    .look
  cmp    eax,0FFFFFFh
  ja     .pixel
.opaque:                                         ; GDI zeichnet ohne Alpha und lässt dort 0 stehen
  or     dword [rcx+r8*4-4],0FF000000h
  dec    r8
  jnz    .opaque
  ret

.pixel:                                          ; je Kanal rund(Farbe * Alpha / 255), zwei zugleich
  mov    edx,[rcx]
  mov    r9d,edx
  shr    r9d,24
  cmp    r9d,255
  je     .next
  mov    eax,edx
  and    eax,0FF00FFh
  imul   eax,r9d
  add    eax,800080h
  mov    r10d,eax
  shr    r10d,8
  and    r10d,0FF00FFh
  add    eax,r10d
  shr    eax,8
  and    eax,0FF00FFh
  movzx  edx,dh
  imul   edx,r9d
  add    edx,128
  mov    r10d,edx
  shr    r10d,8
  add    edx,r10d
  and    edx,0FF00h
  or     eax,edx
  shl    r9d,24
  or     eax,r9d
  mov    [rcx],eax
.next:
  add    rcx,4
  dec    r8
  jnz    .pixel
  ret
endp

; Dreht oder spiegelt ein Foto, wie EXIF es angibt. Eingabe: turn = 2 bis 8
; Ausgabe: rax = neues PICPHOTO, bei Fehler 0; das alte ist immer frei. Zerstört: flüchtige Register
func pho_Turned uses rbx rsi rdi r12 r13 r14 r15, photo:i, turn:l
  mov    rbx,rcx
  mov    ecx,[rbx+PICPHOTO.width]
  mov    edx,[rbx+PICPHOTO.height]
  cmp    [turn],PHO_SWAP
  jb     .create
  xchg   ecx,edx
.create:
  fastcall pho_Create,ecx,edx
  mov    [photo],rax
  test   rax,rax
  jz     .failed

  ; rsi = Pixel im Foto für links oben, r12 = Schritt im Foto für ein Pixel nach rechts, r13 = nach unten
  lea    rsi,[rbx+sizeof.PICPHOTO]
  mov    eax,[rbx+PICPHOTO.width]
  mov    r12d,4
  lea    r13,[rax*4]
  mov    ecx,[turn]
  mov    edx,PHO_FLIP_X
  bt     edx,ecx
  jnc    .no_flip_x
  lea    rsi,[rsi+rax*4-4]
  neg    r12
.no_flip_x:
  mov    edx,PHO_FLIP_Y
  bt     edx,ecx
  jnc    .no_flip_y
  mov    eax,[rbx+PICPHOTO.height]
  dec    eax
  imul   rax,r13
  add    rsi,rax
  neg    r13
.no_flip_y:
  cmp    ecx,PHO_SWAP
  jb     .straight
  xchg   r12,r13
.straight:
  mov    r8,[photo]
  lea    rdi,[r8+sizeof.PICPHOTO]
  mov    r14d,[r8+PICPHOTO.width]                ; r14d = Spalten, die noch fehlen
  lea    r15,[r14*4]                             ; r15 = Bytes je Zeile
.strip:
  mov    r9d,PHO_COLUMNS
  cmp    r9d,r14d
  cmova  r9d,r14d
  mov    r10,rsi
  mov    r11,rdi
  mov    r8,[photo]
  mov    r8d,[r8+PICPHOTO.height]
.row:
  xor    ecx,ecx
  mov    rdx,r10
.pixel:
  mov    eax,[rdx]
  mov    [r11+rcx*4],eax
  add    rdx,r12
  inc    ecx
  cmp    ecx,r9d
  jb     .pixel
  add    r10,r13
  add    r11,r15
  dec    r8d
  jnz    .row
  lea    rdi,[rdi+r9*4]
  mov    rax,r12
  imul   rax,r9
  add    rsi,rax
  sub    r14d,r9d
  jnz    .strip
.failed:
  fastcall mem_Free,rbx
  mov    rax,[photo]
  ret
endp

; --- Datei ---

; Liest eine ganze Datei. Eingabe: size = Platz für die Länge (QWORD)
; Ausgabe: rax = Inhalt, mem_Free gibt ihn frei, bei Fehler 0 mit Fehlercode. Zerstört: flüchtige Register
func pho_Read uses rbx rsi, file:s, size:i
  locals
    .read dd ?
  endl
  cmp    [file],0                                ; so übergibt PureBasic oft einen leeren Text
  je     .not_found
  invoke CreateFileW,[file],GENERIC_READ,FILE_SHARE_READ+FILE_SHARE_WRITE+FILE_SHARE_DELETE,0,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,0
  mov    rbx,rax
  cmp    rax,INVALID_HANDLE_VALUE
  je     .not_found
  xor    esi,esi
  invoke GetFileSizeEx,rbx,[size]
  test   eax,eax
  jz     .unreadable
  mov    rax,[size]
  mov    rcx,[rax]
  mov    eax,AUI_ERROR_INVALID_PICTURE
  test   rcx,rcx
  jz     .close
  mov    eax,AUI_ERROR_PICTURE_TOO_BIG
  cmp    rcx,PHO_FILE_MAX
  ja     .close
  fastcall mem_Alloc,rcx
  mov    rsi,rax
  mov    eax,AUI_ERROR_OUT_OF_MEMORY
  test   rsi,rsi
  jz     .close
  mov    rax,[size]
  mov    r8d,[rax]
  invoke ReadFile,rbx,rsi,r8d,addr .read,0
  test   eax,eax
  jz     .unreadable
  mov    rax,[size]
  mov    ecx,[.read]
  xor    edx,edx                                 ; 0 = gelesen
  cmp    ecx,[rax]
  mov    eax,AUI_ERROR_FILE_NOT_FOUND
  cmove  eax,edx
  jmp    .close
.unreadable:
  mov    eax,AUI_ERROR_FILE_NOT_FOUND
.close:
  mov    dword [file],eax
  invoke CloseHandle,rbx
  cmp    dword [file],0
  jne    .failed
  mov    rax,rsi
  ret
.failed:
  fastcall mem_Free,rsi
  fastcall core_Fail,dword [file]
  ret
.not_found:
  fastcall core_Fail,AUI_ERROR_FILE_NOT_FOUND
  ret
endp

; Macht aus dem Inhalt einer Datei ein Bild. Ausgabe: rax = Handle, bei Fehler 0 mit Fehlercode
; Zerstört: flüchtige Register
func pho_Open, bytes:i, size:i
  fastcall pho_Complete,rcx,rdx
  test   eax,eax
  jz     .invalid
  fastcall pho_Decode,[bytes],[size]
  test   rax,rax
  jz     .failed
  mov    [core_error_ui],AUI_ERROR_NONE          ; ein Foto ohne Angaben zur Drehung ist kein Fehler
  fastcall pho_Wrap,rax
.failed:
  ret
.invalid:
  fastcall core_Fail,AUI_ERROR_INVALID_PICTURE
  ret
endp

; Ist eine PNG-, JPEG-, GIF- oder TIFF-Datei vollständig? Bei anderen merkt es WIC selbst.
; Ausgabe: eax = 1, 0 = abgeschnitten. Zerstört: flüchtige Register
func pho_Complete, bytes:i, size:i
  lea    r8,[rcx+rdx]                            ; rcx = Stelle, r8 = Ende der Datei
  cmp    rdx,16
  jb     .cut                                    ; so kurz ist keine
  cmp    dword [rcx],474E5089h                   ; 89 "PNG"
  je     .png
  cmp    word [rcx],0D8FFh
  je     .jpeg
  cmp    dword [rcx],'GIF8'
  je     .gif
  cmp    dword [rcx],002A4949h                   ; "II", 42
  je     .tiff
  cmp    dword [rcx],2A004D4Dh                   ; "MM", 42
  je     .tiff
.whole:
  mov    eax,1
  ret
.cut:
  xor    eax,eax
  ret
.tiff:
  fastcall pho_CompleteTiff,rcx,rdx
  ret

  ; Länge, Name, Daten, Prüfsumme, zuletzt kommt IEND
.png:
  add    rcx,8
.chunk:
  lea    rdx,[rcx+12]
  cmp    rdx,r8
  ja     .cut
  mov    eax,[rcx]
  bswap  eax
  mov    r9d,[rcx+4]
  lea    rcx,[rdx+rax]
  cmp    rcx,r8
  ja     .cut
  cmp    r9d,'IEND'
  jne    .chunk
  jmp    .whole

  ; Abschnitte aus FF, Art und Länge. In den Bilddaten dazwischen steht nach jedem FF eine 0 oder D0 bis D7
.jpeg:
  add    rcx,2
.marker:
  cmp    rcx,r8
  jae    .cut
  mov    al,[rcx]
  inc    rcx
  cmp    al,0FFh
  jne    .marker
.fill:
  cmp    rcx,r8
  jae    .cut
  movzx  eax,byte [rcx]
  inc    rcx
  cmp    eax,0FFh
  je     .fill
  cmp    eax,0D9h                                ; Ende des Bildes
  je     .whole
  cmp    eax,1
  jbe    .marker
  lea    edx,[rax-0D0h]
  cmp    edx,8                                   ; RST0 bis RST7 und SOI haben keine Länge
  jbe    .marker
  lea    rdx,[rcx+2]
  cmp    rdx,r8
  ja     .cut
  movzx  eax,word [rcx]
  xchg   al,ah
  add    rcx,rax
  jmp    .marker

  ; Vorspann und Farben, dann Blöcke. Es zählt nur das erste Bild
.gif:
  lea    rdx,[rcx+13]                            ; rdx = Stelle, r10d = 1: im Bild
  xor    r10d,r10d
  movzx  eax,byte [rcx+10]
.colors:                                         ; Bit 7 = eigene Farben, Bit 0 bis 2 = wie viele
  test   al,80h
  jz     .colored
  mov    ecx,eax
  and    ecx,7
  mov    eax,6
  shl    eax,cl
  add    rdx,rax
.colored:
  test   r10d,r10d
  jnz    .parts
.block:
  cmp    rdx,r8
  jae    .cut
  movzx  eax,byte [rdx]
  inc    rdx
  test   eax,eax                                 ; manche Programme lassen Nullen dazwischen
  jz     .block
  cmp    eax,'!'
  je     .parts
  cmp    eax,','
  jne    .cut
  lea    rax,[rdx+9]
  cmp    rax,r8
  jae    .cut
  movzx  eax,byte [rdx+8]
  add    rdx,9
  inc    r10d
  jmp    .colors
.parts:                                          ; ein Byte, dann Stücke mit ihrer Länge davor, das letzte ist leer
  inc    rdx
.part:
  cmp    rdx,r8
  jae    .cut
  movzx  eax,byte [rdx]
  lea    rdx,[rdx+rax+1]
  test   eax,eax
  jnz    .part
  test   r10d,r10d
  jnz    .whole
  jmp    .block
endp

; Eine Zahl aus einem TIFF, so breit wie ihr Typ: SHORT oder LONG. r8d = 1: höchstes Byte zuerst
macro pho_number target,address,wide
{ local .word,.read
  test   wide,wide
  jz     .word
  mov    target,[address]
  test   r8d,r8d
  jz     .read
  bswap  target
  jmp    .read
 .word:
  movzx  target,word [address]
  test   r8d,r8d
  jz     .read
  bswap  target
  shr    target,16
 .read: }

; Liegen alle Bilddaten eines TIFF in der Datei? Das erste Verzeichnis nennt Anfang und Länge jedes Streifens oder jeder
; Kachel. Was darin nicht zu verstehen ist, überlässt es WIC.
; Eingabe: bytes = mindestens 16 Byte. Ausgabe: eax = 1, 0 = abgeschnitten. Zerstört: flüchtige Register
func pho_CompleteTiff uses rbx rsi rdi r12 r13, bytes:i, size:i
  locals
    .places  dq ?                                ; Anfänge, dann Längen: Adresse, Anzahl und 1 = LONG
    .lengths dq ?
    .count   rd 2
    .wide    rd 2
  endl
  xor    eax,eax
  mov    [.places],rax
  mov    [.lengths],rax
  mov    rbx,rcx                                 ; rbx = Datei, rsi = Länge
  mov    rsi,rdx
  xor    r8d,r8d
  cmp    byte [rcx],'M'
  sete   r8b
  mov    r9d,1
  lea    rdx,[rbx+4]
  pho_number edi,rdx,r9d
  lea    rax,[rdi+2]                             ; rdi = Eintrag, r12d = so viele kommen noch
  cmp    rax,rsi
  ja     .cut
  add    rdi,rbx
  xor    r9d,r9d
  pho_number r12d,rdi,r9d
  add    rdi,2
  imul   rax,r12,12
  add    rax,rdi
  sub    rax,rbx
  cmp    rax,rsi
  ja     .cut
.entry:
  dec    r12d
  js     .check
  xor    r9d,r9d
  pho_number eax,rdi,r9d                         ; 273, 279: Streifen, 324, 325: Kacheln
  xor    r13d,r13d                               ; r13d = 0: Anfänge, 1: Längen
  cmp    eax,273
  je     .found
  cmp    eax,324
  je     .found
  inc    r13d
  cmp    eax,279
  je     .found
  cmp    eax,325
  jne    .next
.found:
  lea    rdx,[rdi+2]
  pho_number eax,rdx,r9d
  sub    eax,3                                   ; SHORT = 3, LONG = 4
  cmp    eax,1
  ja     .whole
  mov    [.wide+r13*4],eax
  mov    r10d,eax
  mov    r9d,1
  lea    rdx,[rdi+4]
  pho_number ecx,rdx,r9d
  mov    [.count+r13*4],ecx
  lea    r11,[rcx*2]                             ; Bytes. Passen sie in vier, stehen sie gleich hier
  test   r10d,r10d
  jz     .short
  add    r11,r11
.short:
  lea    rdx,[rdi+8]
  cmp    r11,4
  jbe    .placed
  pho_number eax,rdx,r9d
  lea    rdx,[rbx+rax]
  add    rax,r11
  cmp    rax,rsi
  ja     .cut
.placed:
  mov    [.places+r13*8],rdx
.next:
  add    rdi,12
  jmp    .entry

.check:
  mov    r12,[.places]
  mov    r13,[.lengths]
  test   r12,r12
  jz     .whole
  test   r13,r13
  jz     .whole
  mov    ecx,[.count]
  cmp    ecx,[.count+4]
  jne    .whole
.part:
  dec    ecx
  js     .whole
  mov    r9d,[.wide]
  pho_number eax,r12,r9d
  lea    r12,[r12+r9*2+2]
  mov    r9d,[.wide+4]
  pho_number edx,r13,r9d
  lea    r13,[r13+r9*2+2]
  add    rax,rdx
  cmp    rax,rsi
  jbe    .part
.cut:
  xor    eax,eax
  ret
.whole:
  mov    eax,1
  ret
endp

; --- WIC ---

; Startet WIC beim ersten Gebrauch, die DLL bleibt danach geladen. Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode
; Zerstört: flüchtige Register
func pho_Start
  cmp    [pho_factory],0
  jne    .ready
  cmp    [pho_clear],0
  jne    .loaded
  fastcall core_Load,addr pho_dll,addr pho_names,addr pho_create
  test   eax,eax
  jz     .failed
  fastcall core_Load,addr acc_com_dll,addr pho_com_names,addr pho_clear
  test   eax,eax
  jz     .failed
.loaded:
  fastcall [pho_create],WINCODEC_SDK_VERSION1,addr pho_factory
  fastcall com_Created,eax,addr pho_factory
  ret
.ready:
  mov    eax,1
  ret
.failed:
  fastcall core_Fail,AUI_ERROR_SYSTEM
  ret
endp

; Gibt WIC frei (Shutdown). Zerstört: flüchtige Register
func pho_Stop
  fastcall com_Release,addr pho_factory
  ret
endp

; Entpackt eine Datei. Eingabe: bytes = ihr Inhalt, Ausgabe: rax = PICPHOTO, bei Fehler 0 mit Fehlercode
; Zerstört: flüchtige Register
func pho_Decode uses rsi rdi, bytes:i, size:i
  locals
    .stream    dq ?
    .converter dq ?
    .decoder   dq ?
    .frame     dq ?
    .width     dd ?
    .height    dd ?
  endl
  xor    esi,esi                                 ; rsi = PICPHOTO
  mov    [.stream],rsi
  mov    [.converter],rsi
  mov    [.decoder],rsi
  mov    [.frame],rsi
  fastcall pho_Start
  test   eax,eax
  jz     .done
  comcall [pho_factory],IWICImagingFactory.CreateStream,addr .stream
  fastcall com_Created,eax,addr .stream
  test   eax,eax
  jz     .done
  comcall [pho_factory],IWICImagingFactory.CreateFormatConverter,addr .converter
  fastcall com_Created,eax,addr .converter
  test   eax,eax
  jz     .done
  comcall [.stream],IWICStream.InitializeFromMemory,[bytes],dword [size]
  fastcall com_Check,eax
  test   eax,eax
  jz     .done

  comcall [pho_factory],IWICImagingFactory.CreateDecoderFromStream,[.stream],0,WICDecodeMetadataCacheOnDemand,addr .decoder
  fastcall com_Created,eax,addr .decoder
  test   eax,eax
  jz     .bad
  comcall [.decoder],IWICBitmapDecoder.GetFrame,0,addr .frame
  fastcall com_Created,eax,addr .frame
  test   eax,eax
  jz     .bad
  comcall [.frame],IWICBitmapFrameDecode.GetSize,addr .width,addr .height
  fastcall com_Check,eax
  test   eax,eax
  jz     .bad
  fastcall pho_Create,[.width],[.height]         ; ist es zu groß, wird gar nicht erst entpackt
  mov    rsi,rax
  test   rax,rax
  jz     .done
  comcall [.converter],IWICFormatConverter.Initialize,[.frame],addr GUID_WICPixelFormat32bppPBGRA,WICBitmapDitherTypeNone,\
          0,0,WICBitmapPaletteTypeCustom
  fastcall com_Check,eax
  test   eax,eax
  jz     .bad
  mov    r8d,[.width]
  shl    r8d,2
  mov    r9d,r8d
  imul   r9d,[.height]
  comcall [.converter],IWICFormatConverter.CopyPixels,0,r8d,r9d,addr rsi+sizeof.PICPHOTO
  fastcall com_Check,eax
  test   eax,eax
  jz     .bad
  fastcall pho_Direction,[.frame]
  cmp    eax,1
  jb     .drop
  je     .done
  fastcall pho_Turned,rsi,eax
  mov    rsi,rax
  jmp    .done
.bad:                                            ; an Windows liegt es nicht, wenn die Datei kaputt ist
  cmp    [core_error_ui],AUI_ERROR_SYSTEM
  jne    .drop
  fastcall core_Fail,AUI_ERROR_INVALID_PICTURE
.drop:
  fastcall mem_Free,rsi
  xor    esi,esi
.done:
  fastcall com_Release,addr .frame
  fastcall com_Release,addr .decoder
  fastcall com_Release,addr .converter
  fastcall com_Release,addr .stream
  mov    rax,rsi
  ret
endp

; Drehung aus EXIF. Fehlt sie oder ist sie ungültig, bleibt das Foto, wie es ist; der Fehlercode kann danach gesetzt sein.
; Eingabe: source = IWICBitmapFrameDecode, Ausgabe: eax = 1 bis 8, 0 = der Speicher hat nicht gereicht
; Zerstört: flüchtige Register
func pho_Direction uses rsi rdi, source:i
  locals
    .reader dq ?
    .value  rq 3                                 ; PROPVARIANT: Typ im ersten Wort, Wert ab Byte 8
  endl
  mov    edi,1
  mov    [.reader],0
  comcall [source],IWICBitmapFrameDecode.GetMetadataQueryReader,addr .reader
  fastcall com_Created,eax,addr .reader
  test   eax,eax
  jz     .checked
  lea    rsi,[pho_paths]
.path:
  xorps  xmm0,xmm0
  movups dqword [.value],xmm0
  movlps qword [.value+16],xmm0
  mov    r8,[rsi]
  comcall [.reader],IWICMetadataQueryReader.GetMetadataByName,r8,addr .value
  fastcall com_Check,eax
  test   eax,eax
  jz     .next
  movzx  edi,word [.value+8]
  cmp    word [.value],VT_UI2
  jne    .unknown
  lea    eax,[rdi-1]
  cmp    eax,8
  jb     .known
.unknown:
  mov    edi,1
.known:
  fastcall [pho_clear],addr .value
  fastcall com_Check,eax
  jmp    .checked
.next:
  add    rsi,8
  cmp    qword [rsi],0
  jne    .path
.checked:
  fastcall com_Release,addr .reader
  mov    eax,edi
  xor    ecx,ecx
  cmp    [core_error_ui],AUI_ERROR_OUT_OF_MEMORY
  cmove  eax,ecx
  ret
endp

postpone
{
section '.data' data readable writeable align 16

pho_paths     dq pho_jpeg_path,pho_tiff_path,0
pho_factory   dq 0                               ; IWICImagingFactory
pho_create    dq 0                               ; WICCreateImagingFactory_Proxy
pho_clear     dq 0                               ; PropVariantClear, zuletzt geladen
pho_dll       du 'windowscodecs.dll',0
pho_jpeg_path du '/app1/ifd/{ushort=274}',0
pho_tiff_path du '/ifd/{ushort=274}',0
pho_names     db 'WICCreateImagingFactory_Proxy',0,0
pho_com_names db 'PropVariantClear',0,0
}
