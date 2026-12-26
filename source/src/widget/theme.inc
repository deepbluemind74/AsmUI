; widget/theme.inc - helles und dunkles Design, eigene Farben, hoher Kontrast
;
; Jedes Design ist eine Farbpalette. Die gezeigte liegt in ctl_palette am Ende von control.inc, dort lesen
; sie die Controls beim Zeichnen. Hat das Programm eigene Farben gesetzt, leitet thm_Build daraus alle ab,
; die davon abhängen; ohne eigene Farben gelten thm_light und thm_dark unverändert.
;
; Folgt das Design Windows, meldet ein unsichtbares Fenster jede Änderung: Views sind Kindfenster und
; erfahren sonst nichts davon.
;
; Hat der Benutzer in Windows hohen Kontrast eingeschaltet, gelten statt des Designs nur noch die Farben,
; die Windows dafür nennt. Lesbar sind sie nur in den vorgesehenen Paaren: Schrift und gesperrte Schrift
; auf der Fläche, Schrift der Auswahl auf der Auswahl. thm_high hält sich daran.

; Werte für ThemeSet, der Build macht daraus zum Beispiel AUI::#Theme_Dark
AUI_THEME_LIGHT = 0                              ; Hintergrund wie die Fenster von Windows
AUI_THEME_DARK  = 1                              ; heller Text auf dunklem Grund
AUI_THEME_SYSTEM = 2                             ; hell oder dunkel, wie in Windows für Apps eingestellt

; Farben für ThemeSetColor und ThemeGetColor, dieselbe Reihenfolge in thm_own und thm_roles
AUI_PALETTE_BACKGROUND    = 0                    ; Hintergrund der Views
AUI_PALETTE_SURFACE       = 1                    ; Flächen, zum Beispiel von Buttons
AUI_PALETTE_FIELD         = 2                    ; Textfelder, Listen, Menüs und Tooltips
AUI_PALETTE_TEXT          = 3                    ; Schrift
AUI_PALETTE_BORDER        = 4                    ; Rahmen
AUI_PALETTE_ACCENT        = 5                    ; Haken, Fortschritt, Auswahl und Fokus
AUI_PALETTE_ACCENT_TEXT   = 6                    ; Schrift auf der Akzentfarbe, nur für ThemeGetColor()
AUI_PALETTE_DISABLED_TEXT = 7                    ; gesperrte Schrift, nur für ThemeGetColor()
AUI_PALETTE_DEFAULT       = 16777216             ; Wert für ThemeSetColor(): die Farbe von AsmUI
AUI_PALETTE_SYSTEM        = 33554432             ; Wert für ThemeSetColor(): die Akzentfarbe von Windows
; Beide liegen außerhalb von RGB() und sind auch kein deckendes RGBA(): Wer das verwechselt, bekommt einen Fehler
assert AUI_PALETTE_DEFAULT > 0FFFFFFh & AUI_PALETTE_SYSTEM > 0FFFFFFh & AUI_PALETTE_SYSTEM < 0FF000000h
THM_ROLES = 6                                    ; so viele lassen sich setzen
THM_KNOWN = 8                                    ; so viele abfragen

extrn '__imp_GetSysColor' as GetSysColor:qword
extrn '__imp_GetWindowInfo' as GetWindowInfo:qword

; Index in thm_colors: Farben von Windows als 0x00BBGGRR
THM_FACE   = 0                                   ; Fläche
THM_TEXT   = 1
THM_MARK   = 2                                   ; Auswahl
THM_MARKED = 3                                   ; Schrift darauf
THM_GRAY   = 4                                   ; gesperrte Schrift

; Schaltet alle Views auf ein anderes Design um. Nach Init gilt das helle. Fenster und Gadgets von
; PureBasic ändern sich nicht mit, dafür gibt es ThemeBackground, ThemeGetColor und ThemeTitleBar. Mit
; #Theme_System folgen die Views Windows auch später, jede meldet das mit #Event_Theme. Bei hohem Kontrast
; ist das Design erst wieder zu sehen, wenn der Benutzer ihn ausschaltet.
; Eingabe: theme = AUI::#Theme_Light, #Theme_Dark oder #Theme_System, andere Werte zählen wie #Theme_Dark
; Ausgabe: 1, bei Fehler 0
api ThemeSet:l uses rbx, theme:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  mov    ebx,[theme]
  mov    eax,AUI_THEME_DARK
  cmp    ebx,AUI_THEME_SYSTEM
  cmova  ebx,eax
  jne    .set
  fastcall thm_Listen
  test   eax,eax
  jz     .failed
.set:
  mov    [thm_current],ebx
  fastcall thm_Look
  fastcall thm_Apply
  fastcall thm_Redraw,0
  mov    eax,1
.failed:
  ret
endp

; Ausgabe: der Wert von ThemeSet, bei Fehler 0. Ob es gerade hell oder dunkel ist, sagt ThemeIsDark
api ThemeGet:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  mov    eax,[thm_current]
.failed:
  ret
endp

; Hintergrundfarbe der Views, passend für SetWindowColor() und SetGadgetColor(). Sie ändert sich mit
; ThemeSet und mit #Event_Theme.
; Ausgabe: Farbe wie von RGB(), bei Fehler 0
api ThemeBackground:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall thm_Check
  fastcall thm_Ground
.failed:
  ret
endp

; Hat der Benutzer in Windows hohen Kontrast eingeschaltet? Dann zeigen alle Views nur noch dessen
; Farben. Eigene Gadgets und Bilder sollte das Programm anpassen, wenn #Event_Theme kommt.
; Ausgabe: 1 oder 0, bei Fehler 0
api ThemeHighContrast:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall thm_Check
  mov    eax,[thm_contrast]
.failed:
  ret
endp

; Haben die Views gerade einen dunklen Hintergrund? Das berücksichtigt auch #Theme_System, eigene Farben und
; hohen Kontrast, zum Beispiel für die Wahl passender Bilder.
; Ausgabe: 1 oder 0, bei Fehler 0
api ThemeIsDark:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall thm_Check
  fastcall thm_IsDark
.failed:
  ret
endp

; Setzt eine Farbe des hellen oder dunklen Designs. Daraus leitet AsmUI alle ab, die davon abhängen, etwa
; die unter der Maus und die Schrift auf der Akzentfarbe. Bei hohem Kontrast gelten weiter die von Windows.
; Eingabe: theme = AUI::#Theme_Light oder #Theme_Dark, mit #Theme_System beide; index = AUI::#Palette_Background
; bis #Palette_Accent; color = Farbe von RGB(), nicht von RGBA(), oder #Palette_Default, für #Palette_Accent auch
; #Palette_System. Andere Werte für theme zählen wie #Theme_Dark
; Ausgabe: 1, bei Fehler 0
api ThemeSetColor:l uses rbx, theme:l, index:l, color:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  mov    ebx,[index]
  cmp    ebx,THM_ROLES
  jae    .invalid
  mov    eax,[color]
  cmp    eax,AUI_PALETTE_DEFAULT
  je     .valid
  cmp    eax,0FFFFFFh
  jbe    .valid
  cmp    eax,AUI_PALETTE_SYSTEM
  jne    .invalid
  cmp    ebx,AUI_PALETTE_ACCENT
  jne    .invalid
  fastcall thm_Listen
  test   eax,eax
  jz     .failed
.valid:
  mov    eax,[color]
  lea    rdx,[thm_own]
  cmp    [theme],AUI_THEME_LIGHT
  je     .light
  mov    [rdx+rbx*4+THM_ROLES*4],eax
  cmp    [theme],AUI_THEME_SYSTEM
  jne    .stored
.light:
  mov    [rdx+rbx*4],eax
.stored:
  fastcall thm_Look
  fastcall thm_Apply
  fastcall thm_Redraw,0
  mov    eax,1
  ret
.invalid:
  fastcall core_Fail,AUI_ERROR_INVALID_COLOR
.failed:
  ret
endp

; Eine Farbe, mit der die Views gerade zeichnen, passend für SetGadgetColor(): So sehen auch Gadgets von
; PureBasic zum Design passend aus. Sie ändert sich mit ThemeSet, ThemeSetColor und #Event_Theme.
; Eingabe: index = AUI::#Palette_Background bis #Palette_DisabledText
; Ausgabe: Farbe wie von RGB(), bei Fehler 0
api ThemeGetColor:l, index:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  cmp    [index],THM_KNOWN
  jae    .invalid
  fastcall thm_Check
  mov    ecx,[index]
  lea    rdx,[thm_roles]
  movzx  ecx,byte [rdx+rcx]
  lea    rdx,[ctl_palette]
  mov    eax,[rdx+rcx*4]
  bswap  eax
  shr    eax,8
  ret
.invalid:
  fastcall core_Fail,AUI_ERROR_INVALID_COLOR
.failed:
  ret
endp

; Der kleinste Kontrast zwischen Schrift und Grund, der in einem Design vorkommt, von 1 (unsichtbar) bis 21
; (Schwarz auf Weiß). Gut lesbar ist Schrift ab 4,5. Damit lassen sich eigene Farben prüfen; die Farben von
; AsmUI liegen darüber. Gesperrte Schrift zählt nicht mit.
; Eingabe: theme = AUI::#Theme_Light oder #Theme_Dark, mit #Theme_System der kleinere Wert von beiden. Andere Werte
; zählen wie #Theme_Dark
; Ausgabe: Kontrast nach WCAG 2, bei Fehler 0
api ThemeContrast:f uses rbx xmm6, theme:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall thm_Check
  xor    ebx,ebx
  cmp    [theme],AUI_THEME_LIGHT
  setne  bl
  fastcall thm_Weakest,ebx
  movsd  xmm6,xmm0
  cmp    [theme],AUI_THEME_SYSTEM
  jne    .done
  fastcall thm_Weakest,AUI_THEME_LIGHT
  minsd  xmm6,xmm0
.done:
  cvtsd2ss xmm0,xmm6
  ret
.failed:
  xorps  xmm0,xmm0
  ret
endp

; Macht die Titelleiste eines Fensters hell oder dunkel, passend zu den Views. Das gilt bis zum nächsten
; Aufruf, also nach ThemeSet und bei #Event_Theme wieder aufrufen. Von selbst ändert AsmUI kein Fenster. Geht
; ab Windows 10 Version 2004.
; Eingabe: window = WindowID()
; Ausgabe: 1, bei Fehler 0
api ThemeTitleBar:l uses rbx, window:i
  locals
    .info WINDOWINFO
    .dark dd ?
  endl
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  invoke GetWindowThreadProcessId,[window],0
  test   eax,eax
  jz     .no_window
  cmp    eax,[core_thread]
  jne    .wrong_thread
  invoke GetAncestor,[window],GA_ROOT
  cmp    rax,[window]                            ; Gadgets haben keine Titelleiste
  jne    .no_window
  cmp    [thm_SetAttribute],0
  jne    .loaded
  fastcall core_Load,addr thm_dwm_dll,addr thm_dwm_names,addr thm_SetAttribute
  test   eax,eax
  jz     .no_system
.loaded:
  fastcall thm_Check
  fastcall thm_IsDark
  cmp    [thm_contrast],0                        ; dann färbt Windows die Titelleiste selbst
  je     .set
  xor    eax,eax
.set:
  mov    [.dark],eax
  fastcall [thm_SetAttribute],[window],DWMWA_USE_IMMERSIVE_DARK_MODE,addr .dark,4
  test   eax,eax
  js     .no_system
  mov    [.info.cbSize],sizeof.WINDOWINFO        ; Windows 10 zeichnet die Titelleiste erst neu, wenn das Fenster
  invoke GetWindowInfo,[window],addr .info       ; aktiv oder inaktiv wird, also einmal hin und zurück
  test   eax,eax
  jz     .no_system
  mov    ebx,[.info.dwWindowStatus]
  and    ebx,WS_ACTIVECAPTION
  mov    eax,ebx
  xor    eax,WS_ACTIVECAPTION
  invoke SendMessageW,[window],WM_NCACTIVATE,rax,0
  invoke SendMessageW,[window],WM_NCACTIVATE,rbx,0
  mov    [core_error_ui],AUI_ERROR_NONE          ; das Programm sieht die Nachrichten und kann AsmUI aufrufen
  mov    eax,1
  ret
.no_window:
  fastcall core_Fail,AUI_ERROR_INVALID_WINDOW
  ret
.wrong_thread:
  fastcall core_Fail,AUI_ERROR_WRONG_THREAD
  ret
.no_system:
  fastcall core_Fail,AUI_ERROR_SYSTEM
.failed:
  ret
endp

; Ausgabe: eax = Hintergrund als 0x00BBGGRR, zerstört: nichts weiter
func thm_Ground
  mov    eax,[ctl_color_ground]
  bswap  eax
  shr    eax,8
  ret
endp

; Ausgabe: eax = 1, wenn die Schrift heller ist als der Hintergrund, sonst 0, zerstört: flüchtige Register
func thm_IsDark uses xmm6
  fastcall thm_Luminance,[ctl_color_ground]
  movsd  xmm6,xmm0
  fastcall thm_Luminance,[ctl_colors_text]
  xor    eax,eax
  comisd xmm0,xmm6
  seta   al
  ret
endp

; --- Windows folgen ---

; Legt das Fenster an, das Änderungen in Windows erfährt. Shutdown gibt es frei.
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func thm_Listen
  cmp    [thm_window],0
  jne    .ready
  fastcall win_Start
  test   eax,eax
  jz     .failed
  cmp    [thm_atom],0
  jne    .create
  fastcall win_Register,addr thm_class_name,0,addr thm_Proc
  mov    [thm_atom],eax
  test   eax,eax
  jz     .no_window
.create:
  invoke CreateWindowExW,WS_EX_TOOLWINDOW,addr thm_class_name,0,WS_POPUP,0,0,0,0,0,0,[win_instance],0
  mov    [thm_window],rax
  test   rax,rax
  jz     .no_window
  inc    [mem_count]
.ready:
  mov    eax,1
  ret
.no_window:
  fastcall core_Fail,AUI_ERROR_SYSTEM
.failed:
  ret
endp

; Das Fenster wird nie sichtbar. Den Inhalt der Nachricht braucht es nicht, thm_Look fragt selbst nach.
func thm_Proc uses rbx, window:i, message:l, wparam:i, lparam:i
  mov    ebx,[core_error_ui]                     ; wie in win_Proc
  cmp    [message],WM_SETTINGCHANGE
  je     .changed
  cmp    [message],WM_DWMCOLORIZATIONCOLORCHANGED
  jne    .default
.changed:
  fastcall thm_Look
  test   eax,eax
  jz     .same
  fastcall thm_Apply
  fastcall thm_Redraw,1
.same:
  fastcall thm_Check                             ; vielleicht war es der hohe Kontrast
  mov    [core_error_ui],ebx
.default:
  invoke DefWindowProcW,[window],[message],[wparam],[lparam]
  ret
endp

; Stellt den Zustand nach Init wieder her (Shutdown), die Views sind schon weg. Zerstört: flüchtige Register
func thm_Stop uses rdi
  cmp    [thm_window],0
  je     .closed
  invoke DestroyWindow,[thm_window]
  test   eax,eax
  jz     .closed                                 ; bleibt gezählt, Shutdown meldet es
  dec    [mem_count]
.closed:
  mov    [thm_window],0
  fastcall win_Unregister,addr thm_class_name,addr thm_atom
  mov    [thm_current],AUI_THEME_LIGHT
  lea    rdi,[thm_own]
  mov    eax,AUI_PALETTE_DEFAULT
  mov    ecx,THM_ROLES*2
  rep    stosd
  fastcall thm_Look
  fastcall thm_Apply
  ret
endp

; Bestimmt das gezeigte Design und die Akzentfarbe von Windows. Gefragt wird Windows nur, wenn das Programm
; ihm folgen will. Ausgabe: eax = 1, wenn sich etwas geändert hat, sonst 0, zerstört: flüchtige Register
func thm_Look uses rbx rsi
  mov    ebx,[thm_current]
  cmp    ebx,AUI_THEME_SYSTEM
  jne    .accent
  fastcall thm_Registry,addr thm_mode_key,addr thm_mode_name,1
  match =1, GUARD
  { cmp    [thm_test_system],0
     cmovne eax,[thm_test_mode] }
  xor    ebx,ebx
  test   eax,eax
  setz   bl
.accent:
  or     esi,-1
  cmp    [thm_own+AUI_PALETTE_ACCENT*4],AUI_PALETTE_SYSTEM
  je     .ask
  cmp    [thm_own+(THM_ROLES+AUI_PALETTE_ACCENT)*4],AUI_PALETTE_SYSTEM
  jne    .compare
.ask:
  fastcall thm_Registry,addr thm_accent_key,addr thm_accent_name,-1
  match =1, GUARD
  { cmp    [thm_test_system],0
     cmovne eax,[thm_test_accent] }
  cmp    eax,-1                                  ; unbekannt: Es bleibt die von AsmUI
  je     .compare
  and    eax,0FFFFFFh
  mov    esi,eax
.compare:
  xor    eax,eax
  cmp    [thm_shown],ebx
  je     .shown
  mov    [thm_shown],ebx
  mov    eax,1
.shown:
  cmp    [thm_accent],esi
  je     .done
  mov    [thm_accent],esi
  mov    eax,1
.done:
  ret
endp

; Liest eine Zahl aus den Einstellungen des Benutzers.
; Ausgabe: eax = Zahl, missing, wenn es sie nicht gibt, zerstört: flüchtige Register
func thm_Registry, key:i, name:i, missing:l
  locals
    .value dd ?
    .size  dd ?
  endl
  cmp    [thm_GetValue],0
  jne    .loaded
  fastcall core_Load,addr thm_reg_dll,addr thm_reg_names,addr thm_GetValue
  test   eax,eax
  jz     .missing
.loaded:
  mov    [.size],4
  fastcall [thm_GetValue],HKEY_CURRENT_USER-1 shl 32,[key],[name],RRF_RT_REG_DWORD,0,addr .value,addr .size
  test   eax,eax
  jnz    .missing
  mov    eax,[.value]
  ret
.missing:
  mov    eax,[missing]
  ret
endp

; Fragt Windows nach hohem Kontrast und Farben. Haben sie sich geändert, werden alle Views neu gezeichnet
; und das Programm bekommt #Event_Theme. Aufgerufen wird das vor jedem Zeichnen, denn nach einem Wechsel
; zeichnet Windows alles neu. Zerstört: flüchtige Register
func thm_Check
  fastcall thm_Read
  test   eax,eax
  jz     .done
  fastcall thm_Apply
  fastcall thm_Redraw,1
.done:
  ret
endp

; Ausgabe: eax = 1, wenn sich etwas geändert hat, sonst 0, zerstört: flüchtige Register
func thm_Read uses rbx rsi rdi
  locals
    .high   HIGHCONTRASTW
    .colors rd 5
  endl
  mov    [.high.cbSize],sizeof.HIGHCONTRASTW
  mov    [.high.dwFlags],0                       ; scheitert der Aufruf, gilt das gewählte Design
  invoke SystemParametersInfoW,SPI_GETHIGHCONTRAST,sizeof.HIGHCONTRASTW,addr .high,0
  mov    ebx,[.high.dwFlags]
  match =1, GUARD
  { cmp    [thm_test],0                          ; der Test ersetzt nur die Antworten von Windows
     cmovne ebx,[thm_test_flags] }
  and    ebx,HCF_HIGHCONTRASTON
  xor    esi,esi
.color:
  xor    eax,eax                                 ; ohne hohen Kontrast zählt nur die Fläche
  test   esi,esi
  jz     .get
  test   ebx,ebx
  jz     .store
.get:
  lea    rax,[thm_indices]
  movzx  ecx,byte [rax+rsi]
  invoke GetSysColor,ecx
  match =1, GUARD
  { lea    rcx,[thm_test_colors]
     cmp    [thm_test],0
     cmovne eax,[rcx+rsi*4] }
.store:
  mov    [.colors+rsi*4],eax
  inc    esi
  cmp    esi,5
  jb     .color
  xor    eax,eax
  cmp    [thm_contrast],ebx
  setne  al
  mov    [thm_contrast],ebx
  lea    rsi,[.colors]
  lea    rdi,[thm_colors]
  mov    ecx,5
.compare:
  mov    edx,[rsi]
  cmp    [rdi],edx
  je     .same
  mov    eax,1
.same:
  mov    [rdi],edx
  add    rsi,4
  add    rdi,4
  dec    ecx
  jnz    .compare
  ret
endp
assert HCF_HIGHCONTRASTON = 1

; Zeichnet alle Views neu. Eingabe: tell = 1 meldet das jeder View als #Event_Theme
; Zerstört: flüchtige Register
func thm_Redraw uses rbx rsi, tell:l
  xor    ebx,ebx
.next:
  cmp    ebx,[obj_used]                          ; das Programm kann beim Ereignis Views anlegen und freigeben
  jae    .done
  mov    eax,ebx
  shl    rax,4
  add    rax,[obj_table]
  mov    rsi,[rax+OBJSLOT.object]
  inc    ebx
  test   rsi,rsi
  jz     .next
  lea    rcx,[win_class]
  cmp    [rsi+OBJECT.class],rcx
  jne    .next
  mov    rcx,[rsi+VIEW.window]
  test   rcx,rcx                                 ; 0, solange ViewCreate noch läuft
  jz     .next
  invoke InvalidateRect,rcx,0,0
  cmp    [tell],0
  je     .next
  cmp    [rsi+VIEW.popup],0
  jne    .next
  cmp    [wgt_callback],0
  je     .next
  fastcall [wgt_callback],[rsi+VIEW.parent],AUI_EVENT_THEME,[rsi+OBJECT.handle]
  jmp    .next
.done:
  ret
endp

; Windows meldet andere Farben. Nicht jede Änderung kommt bei einem Kindfenster an, siehe thm_Check
func win_OnTheme, view:i, message:l, wparam:i, lparam:i
  fastcall thm_Check
  mov    rax,[view]
  invoke DefWindowProcW,[rax+VIEW.window],[message],[wparam],[lparam]
  ret
endp

; Setzt die Palette. Zerstört: flüchtige Register
func thm_Apply uses rsi rdi
  inc    [thm_epoch]                             ; eigene Controls zeichnen neu, siehe cst_IsStale
  cmp    [thm_contrast],0
  jne    .high
  fastcall thm_Build,[thm_shown],addr ctl_palette
  jmp    .share
.high:
  lea    rsi,[thm_high]
  lea    rdi,[thm_colors]
  lea    rdx,[ctl_palette]
  xor    ecx,ecx
.color:
  movzx  eax,byte [rsi+rcx]
  mov    eax,[rdi+rax*4]
  bswap  eax
  shr    eax,8
  or     eax,0FF000000h
  mov    [rdx+rcx*4],eax
  inc    ecx
  cmp    ecx,CTL_COLORS
  jb     .color
.share:                                          ; für Bilder mit Farben des Designs
  inc    [pic_epoch]
  lea    rsi,[thm_roles]
  lea    rdi,[pic_colors]
  lea    rdx,[ctl_palette]
  xor    ecx,ecx
.role:
  movzx  eax,byte [rsi+rcx]
  mov    eax,[rdx+rax*4]
  mov    [rdi+rcx*4],eax
  inc    ecx
  cmp    ecx,THM_KNOWN
  jb     .role
  ret
endp
assert THM_KNOWN = PIC_ROLES

; Berechnet die Palette eines Designs, ohne hohen Kontrast zu beachten.
; Eingabe: theme = AUI_THEME_LIGHT oder AUI_THEME_DARK, colors = CTL_COLORS Farben
; Zerstört: flüchtige Register
func thm_Build uses rbx rsi rdi r12 r13, theme:l, colors:i
  mov    rdi,[colors]
  lea    rsi,[thm_dark]
  lea    rbx,[thm_own+THM_ROLES*4]
  cmp    [theme],AUI_THEME_LIGHT
  jne    .copy
  lea    rsi,[thm_light]
  lea    rbx,[thm_own]
.copy:
  mov    ecx,CTL_COLORS
  rep    movsd
  mov    rdi,[colors]
  cmp    [theme],AUI_THEME_LIGHT
  jne    .own
  cmp    [thm_contrast],0
  jne    .own                                    ; dann gehört die Fläche nicht zum hellen Design
  mov    eax,[thm_colors+THM_FACE*4]
  bswap  eax
  shr    eax,8
  or     eax,0FF000000h
  mov    [rdi+PAL_GROUND*4],eax
.own:
  xor    esi,esi
  xor    r12d,r12d                               ; Bit je Farbe, die das Programm gesetzt hat
.role:
  mov    eax,[rbx+rsi*4]
  cmp    eax,AUI_PALETTE_SYSTEM
  jne    .known
  mov    eax,[thm_accent]
.known:
  cmp    eax,0FFFFFFh                            ; AUI_PALETTE_DEFAULT oder Windows kennt keine
  ja     .skip
  bts    r12d,esi
  bswap  eax
  shr    eax,8
  or     eax,0FF000000h
  lea    rdx,[thm_roles]
  movzx  ecx,byte [rdx+rsi]
  mov    [rdi+rcx*4],eax
.skip:
  inc    esi
  cmp    esi,THM_ROLES
  jb     .role
  test   r12d,r12d
  jz     .done
  test   r12d,1 shl AUI_PALETTE_ACCENT-1
  jz     .accent
  fastcall thm_Derive,rdi,addr thm_neutral
.accent:
  bt     r12d,AUI_PALETTE_ACCENT
  jnc    .tint
  or     esi,-1                                  ; Schrift auf der Akzentfarbe, wenn möglich wie im Design
  mov    r13d,0FF000000h
  cmp    [theme],AUI_THEME_LIGHT
  je     .contrast
  xchg   esi,r13d
.contrast:
  fastcall thm_Ratio,dword [rdi+PAL_ACCENT*4],esi
  comisd xmm0,[thm_readable]
  jae    .found
  cmp    dword [rbx+AUI_PALETTE_ACCENT*4],AUI_PALETTE_SYSTEM
  jne    .other
  fastcall thm_Mix,dword [rdi+PAL_ACCENT*4],r13d,6     ; die von Windows rückt so weit wie nötig ab
  mov    [rdi+PAL_ACCENT*4],eax
  jmp    .contrast
.other:
  xchg   esi,r13d                                ; dann ist der Kontrast hier größer als 4,5
.found:
  mov    [rdi+PAL_ON_ACCENT*4],esi
  fastcall thm_Mix,dword [rdi+PAL_ACCENT*4],r13d,12    ; weg von der Schrift, sie wird nur besser lesbar
  mov    [rdi+(PAL_ACCENT+CTL_HOVER)*4],eax
  fastcall thm_Mix,dword [rdi+PAL_ACCENT*4],r13d,24
  mov    [rdi+(PAL_ACCENT+CTL_PRESSED)*4],eax
  fastcall thm_Derive,rdi,addr thm_on_accent
.tint:
  fastcall thm_Derive,rdi,addr thm_tints
.done:
  ret
endp

; Mischt Farben einer Palette. Eingabe: table = je Farbe Ziel, a, b und Prozent wie bei thm_Mix, am Ende 255
; Zerstört: flüchtige Register
func thm_Derive uses rsi rdi, colors:i, table:i
  mov    rdi,[colors]
  mov    rsi,[table]
.next:
  movzx  eax,byte [rsi+1]
  mov    r10d,[rdi+rax*4]
  movzx  eax,byte [rsi+2]
  mov    r11d,[rdi+rax*4]
  movzx  eax,byte [rsi+3]
  fastcall thm_Mix,r10d,r11d,eax
  movzx  ecx,byte [rsi]
  mov    [rdi+rcx*4],eax
  add    rsi,4
  cmp    byte [rsi],255
  jne    .next
  ret
endp

; Ausgabe: eax = Farbe, die percent Prozent des Wegs von a nach b liegt, zerstört: flüchtige Register
func thm_Mix uses rbx, a:l, b:l, percent:l
  mov    r9d,[a]
  mov    r10d,[b]
  mov    ebx,4                                   ; auch die Deckkraft, sie ist bei beiden gleich
.channel:
  rol    r9d,8
  rol    r10d,8
  movzx  eax,r9b
  movzx  ecx,r10b
  sub    ecx,eax
  imul   ecx,[percent]
  mov    r8d,eax
  mov    eax,ecx
  cdq
  mov    ecx,100
  idiv   ecx
  add    eax,r8d
  shl    r11d,8
  or     r11d,eax
  dec    ebx
  jnz    .channel
  mov    eax,r11d
  ret
endp

; Relative Leuchtdichte nach WCAG 2. Eingabe: color = 0xAARRGGBB
; Ausgabe: xmm0 = 0 (Schwarz) bis 1 (Weiß) als double, zerstört: flüchtige Register, x87
func thm_Luminance, color:l
  locals
    .value dq ?
  endl
  xorps  xmm0,xmm0
  lea    r8,[thm_weights]
  mov    edx,3
.channel:
  movzx  eax,byte [color+rdx-1]
  cvtsi2sd xmm1,eax
  divsd  xmm1,[thm_numbers]                      ; 255
  comisd xmm1,[thm_numbers+8]                    ; 0,04045
  ja     .curve
  divsd  xmm1,[thm_numbers+16]                   ; 12,92
  jmp    .add
.curve:
  addsd  xmm1,[thm_numbers+24]                   ; ((c + 0,055) / 1,055) ^ 2,4
  divsd  xmm1,[thm_numbers+32]
  movsd  [.value],xmm1
  fld    [thm_numbers+40]
  fld    [.value]
  fyl2x                                          ; x^y = 2^(y * log2 x)
  fld    st0
  frndint
  fsub   st1,st0
  fxch   st1
  f2xm1
  fld1
  faddp  st1,st0
  fscale
  fstp   st1
  fstp   [.value]
  movsd  xmm1,[.value]
.add:
  mulsd  xmm1,[r8+rdx*8-8]
  addsd  xmm0,xmm1
  dec    edx
  jnz    .channel
  ret
endp

; Ausgabe: xmm0 = Kontrast zweier Farben nach WCAG 2, 1 bis 21, zerstört: flüchtige Register, x87
func thm_Ratio uses xmm6, a:l, b:l
  fastcall thm_Luminance,[a]
  movsd  xmm6,xmm0
  fastcall thm_Luminance,[b]
  movsd  xmm1,xmm0
  maxsd  xmm0,xmm6
  minsd  xmm1,xmm6
  addsd  xmm0,[thm_numbers+48]                   ; 0,05
  addsd  xmm1,[thm_numbers+48]
  divsd  xmm0,xmm1
  ret
endp

; Eingabe: theme wie bei thm_Build. Ausgabe: xmm0 = kleinster Kontrast von Schrift, zerstört: flüchtige Register
func thm_Weakest uses rsi xmm6, theme:l
  locals
    .colors rd CTL_COLORS
  endl
  fastcall thm_Build,[theme],addr .colors
  movsd  xmm6,[thm_numbers+56]                   ; 21
  lea    rsi,[thm_pairs]
.next:
  movzx  eax,byte [rsi]
  mov    r10d,[.colors+rax*4]
  movzx  eax,byte [rsi+1]
  mov    r11d,[.colors+rax*4]
  fastcall thm_Ratio,r10d,r11d
  minsd  xmm6,xmm0
  add    rsi,2
  cmp    byte [rsi],255
  jne    .next
  movsd  xmm0,xmm6
  ret
endp

; Stelle in der Palette
PAL_FILL      = (ctl_colors_fill-ctl_palette)/4
PAL_LINE      = (ctl_colors_line-ctl_palette)/4
PAL_MARK      = (ctl_colors_mark-ctl_palette)/4
PAL_TEXT      = (ctl_colors_text-ctl_palette)/4
PAL_ACCENT    = (ctl_colors_accent-ctl_palette)/4
PAL_RAIL      = (ctl_colors_rail-ctl_palette)/4
PAL_KNOB      = (ctl_colors_knob-ctl_palette)/4
PAL_FIELD     = (ctl_colors_field-ctl_palette)/4
PAL_ON_ACCENT = (ctl_colors_on_accent-ctl_palette)/4
PAL_ROW       = (ctl_colors_row-ctl_palette)/4
PAL_ROW_TEXT  = (ctl_colors_row_text-ctl_palette)/4
PAL_ITEM      = (ctl_colors_item-ctl_palette)/4
PAL_ITEM_TEXT = (ctl_colors_item_text-ctl_palette)/4
PAL_STRIPE    = (ctl_color_stripe-ctl_palette)/4
PAL_GROUND    = (ctl_color_ground-ctl_palette)/4

postpone
{
section '.data' data readable writeable align 16

; Farben 0xAARRGGBB: normal, Maus darüber, gedrückt, gesperrt. Reihenfolge wie ctl_palette
thm_light:
  dd 0xFFFDFDFD,0xFFEAF3FB,0xFFD3E5F5,0xFFF5F5F5 ; fill
  dd 0xFFC4C4C4,0xFF7FB3DF,0xFF0067C0,0xFFDEDEDE ; line
  dd 0xFF767676,0xFF0067C0,0xFF0067C0,0xFFC8C8C8 ; mark
  dd 0xFF1B1B1B,0xFF1B1B1B,0xFF1B1B1B,0xFFA0A0A0 ; text
  dd 0xFF0067C0,0xFF1975C5,0xFF00559E,0xFFBDBDBD ; accent
  dd 0xFFCDCDCD,0xFFCDCDCD,0xFFCDCDCD,0xFFDEDEDE ; rail
  dd 0xFFFFFFFF,0xFFFFFFFF,0xFFFFFFFF,0xFFFFFFFF ; knob
  dd 0xFFFFFFFF,0xFFFFFFFF,0xFFFFFFFF,0xFFF5F5F5 ; field
  dd 0xFFFFFFFF,0xFFFFFFFF,0xFFFFFFFF,0xFFFFFFFF ; on_accent
  dd 0xFFFDFDFD,0xFFEAF3FB,0xFFD3E5F5,0xFFDEDEDE ; row
  dd 0xFF1B1B1B,0xFF1B1B1B,0xFF1B1B1B,0xFFA0A0A0 ; row_text
  dd 0xFFFDFDFD,0xFFEAF3FB,0xFFD3E5F5,0xFFF5F5F5 ; item
  dd 0xFF1B1B1B,0xFF1B1B1B,0xFF1B1B1B,0xFFA0A0A0 ; item_text
  dd 0xFF0067C0                                  ; stripe
  dd 0xFFF0F0F0                                  ; ground, statt dessen gilt die Fläche von Windows
assert $-thm_light = CTL_COLORS*4

thm_dark:
  dd 0xFF343434,0xFF2F4250,0xFF27506B,0xFF2A2A2A ; fill
  dd 0xFF555555,0xFF4A8DB5,0xFF60CDFF,0xFF3A3A3A ; line
  dd 0xFF9E9E9E,0xFF60CDFF,0xFF60CDFF,0xFF505050 ; mark
  dd 0xFFF3F3F3,0xFFF3F3F3,0xFFF3F3F3,0xFF797979 ; text
  dd 0xFF60CDFF,0xFF5ABCE9,0xFF52A9D0,0xFF5A5A5A ; accent
  dd 0xFF5C5C5C,0xFF5C5C5C,0xFF5C5C5C,0xFF3A3A3A ; rail
  dd 0xFF1B1B1B,0xFF1B1B1B,0xFF1B1B1B,0xFF2A2A2A ; knob
  dd 0xFF2B2B2B,0xFF2B2B2B,0xFF2B2B2B,0xFF262626 ; field
  dd 0xFF101010,0xFF101010,0xFF101010,0xFF101010 ; on_accent
  dd 0xFF343434,0xFF2F4250,0xFF27506B,0xFF3A3A3A ; row
  dd 0xFFF3F3F3,0xFFF3F3F3,0xFFF3F3F3,0xFF797979 ; row_text
  dd 0xFF343434,0xFF2F4250,0xFF27506B,0xFF2A2A2A ; item
  dd 0xFFF3F3F3,0xFFF3F3F3,0xFFF3F3F3,0xFF797979 ; item_text
  dd 0xFF60CDFF                                  ; stripe
  dd 0xFF202020                                  ; ground
assert $-thm_dark = CTL_COLORS*4

; Wo die Farben von ThemeSetColor und ThemeGetColor stehen
thm_roles db PAL_GROUND,PAL_FILL,PAL_FIELD,PAL_TEXT,PAL_LINE,PAL_ACCENT,PAL_ON_ACCENT,PAL_TEXT+CTL_DISABLED
assert $-thm_roles = THM_KNOWN

; Ableitungen für thm_Derive: Ziel, a, b, Prozent. Gewählt so, dass aus den Farben von thm_light und
; thm_dark ungefähr wieder dieselben entstehen
thm_neutral:                                     ; hängen nicht von der Akzentfarbe ab
  irp state, 1,2 \{ db PAL_TEXT+state,PAL_TEXT,PAL_TEXT,0, PAL_FIELD+state,PAL_FIELD,PAL_FIELD,0 \}
  irp state, 0,1,2
  \{ db PAL_ROW_TEXT+state,PAL_TEXT,PAL_TEXT,0, PAL_ITEM_TEXT+state,PAL_TEXT,PAL_TEXT,0
     db PAL_RAIL+state,PAL_TEXT,PAL_GROUND,80 \}
  irp group, PAL_TEXT,PAL_ROW_TEXT,PAL_ITEM_TEXT \{ db group+CTL_DISABLED,PAL_TEXT,PAL_GROUND,60 \}
  db PAL_ROW,PAL_FILL,PAL_FILL,0, PAL_ITEM,PAL_FILL,PAL_FILL,0, PAL_MARK,PAL_TEXT,PAL_GROUND,42
  db PAL_FILL+CTL_DISABLED,PAL_FILL,PAL_GROUND,60, PAL_ITEM+CTL_DISABLED,PAL_FILL,PAL_GROUND,60
  db PAL_FIELD+CTL_DISABLED,PAL_FIELD,PAL_GROUND,50, PAL_LINE+CTL_DISABLED,PAL_LINE,PAL_GROUND,60
  db PAL_ROW+CTL_DISABLED,PAL_TEXT,PAL_GROUND,90, PAL_RAIL+CTL_DISABLED,PAL_TEXT,PAL_GROUND,90
  db PAL_MARK+CTL_DISABLED,PAL_TEXT,PAL_GROUND,80, PAL_ACCENT+CTL_DISABLED,PAL_TEXT,PAL_GROUND,75
  db PAL_KNOB+CTL_DISABLED,PAL_GROUND,PAL_GROUND,0, PAL_ON_ACCENT+CTL_DISABLED,PAL_GROUND,PAL_GROUND,0
  db 255
thm_on_accent:                                   ; eigene Akzentfarbe
  irp state, 1,2 \{ db PAL_ON_ACCENT+state,PAL_ON_ACCENT,PAL_ON_ACCENT,0 \}
  irp state, 0,1,2 \{ db PAL_KNOB+state,PAL_ON_ACCENT,PAL_ON_ACCENT,0 \}
  db 255
thm_tints:                                       ; hängen von beidem ab
  irp group, PAL_FILL,PAL_ROW,PAL_ITEM
  \{ db group+CTL_HOVER,PAL_FILL,PAL_ACCENT,8, group+CTL_PRESSED,PAL_FILL,PAL_ACCENT,17 \}
  db PAL_LINE+CTL_HOVER,PAL_LINE,PAL_ACCENT,60, PAL_LINE+CTL_PRESSED,PAL_ACCENT,PAL_ACCENT,0
  db PAL_MARK+CTL_HOVER,PAL_ACCENT,PAL_ACCENT,0, PAL_MARK+CTL_PRESSED,PAL_ACCENT,PAL_ACCENT,0
  db PAL_STRIPE,PAL_ACCENT,PAL_ACCENT,0, 255

; Schrift und Grund, die zusammen vorkommen, für ThemeContrast
thm_pairs:
  db PAL_TEXT,PAL_GROUND, PAL_TEXT,PAL_FIELD
  irp state, 0,1,2
  \{ db PAL_TEXT+state,PAL_FILL+state, PAL_ROW_TEXT+state,PAL_ROW+state, PAL_ITEM_TEXT+state,PAL_ITEM+state
     db PAL_ON_ACCENT+state,PAL_ACCENT+state \}
  db 255

align 8
thm_numbers  dq 255.0,0.04045,12.92,0.055,1.055,2.4,0.05,21.0
thm_weights  dq 0.0722,0.7152,0.2126             ; Blau, Grün, Rot
thm_readable dq 4.5

thm_window   dq 0                                ; erfährt Änderungen in Windows, siehe thm_Listen
thm_atom     dd 0
thm_current  dd AUI_THEME_LIGHT                  ; Wert von ThemeSet
thm_shown    dd AUI_THEME_LIGHT                  ; das Design, das daraus folgt: hell oder dunkel
thm_accent   dd -1                               ; Akzentfarbe von Windows oder -1, solange sie niemand braucht
thm_own      dd THM_ROLES*2 dup (AUI_PALETTE_DEFAULT) ; Farben des Programms, erst hell, dann dunkel
thm_contrast dd 0                                ; 1 = hoher Kontrast
thm_epoch    dd 0                                ; zählt, wie oft sich die Palette geändert hat
thm_colors   dd 5 dup (-1)                       ; Farben von Windows, THM_...; anfangs keine gültigen

match =1, GUARD
\{ thm_test        dd 0                          ; 1 = statt der Antworten von Windows gelten diese:
   thm_test_flags  dd 0
   thm_test_colors rd 5
   thm_test_system dd 0                          ; dasselbe für hell oder dunkel und die Akzentfarbe
   thm_test_mode   dd 0                          ; 0 = dunkel
   thm_test_accent dd 0 \}

align 8
thm_GetValue     dq 0                            ; RegGetValueW
thm_SetAttribute dq 0                            ; DwmSetWindowAttribute
thm_reg_names    db 'RegGetValueW',0,0
thm_dwm_names    db 'DwmSetWindowAttribute',0,0
align 2
thm_reg_dll      du 'advapi32.dll',0
thm_dwm_dll      du 'dwmapi.dll',0
thm_mode_key     du 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize',0
thm_mode_name    du 'AppsUseLightTheme',0
thm_accent_key   du 'Software\Microsoft\Windows\DWM',0
thm_accent_name  du 'AccentColor',0              ; 0xAABBGGRR
thm_class_name   du 'AsmUI_Theme',0

; Dasselbe Bild mit den Farben von Windows, je Farbe ein THM_...
thm_high:
  db THM_FACE,THM_FACE,THM_FACE,THM_FACE         ; fill, auch mit der Maus darüber: das zeigt der Rahmen
  db THM_TEXT,THM_MARK,THM_MARK,THM_GRAY         ; line
  db THM_TEXT,THM_MARK,THM_MARK,THM_GRAY         ; mark
  db THM_TEXT,THM_TEXT,THM_TEXT,THM_GRAY         ; text
  db THM_MARK,THM_MARK,THM_MARK,THM_GRAY         ; accent
  db THM_TEXT,THM_TEXT,THM_TEXT,THM_GRAY         ; rail
  db THM_MARKED,THM_MARKED,THM_MARKED,THM_FACE   ; knob
  db THM_FACE,THM_FACE,THM_FACE,THM_FACE         ; field
  db THM_MARKED,THM_MARKED,THM_MARKED,THM_FACE   ; on_accent
  db THM_FACE,THM_FACE,THM_MARK,THM_GRAY         ; row
  db THM_TEXT,THM_TEXT,THM_MARKED,THM_FACE       ; row_text
  db THM_MARK,THM_MARK,THM_MARK,THM_GRAY         ; item
  db THM_MARKED,THM_MARKED,THM_MARKED,THM_FACE   ; item_text
  db THM_MARK                                    ; stripe, die Farbe der Auswahl genügt
  db THM_FACE                                    ; ground
assert $-thm_high = CTL_COLORS
thm_indices db COLOR_3DFACE,COLOR_BTNTEXT,COLOR_HIGHLIGHT,COLOR_HIGHLIGHTTEXT,COLOR_GRAYTEXT ; wie THM_...
}
