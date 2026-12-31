; widget/control.inc - die Controls: Label, Button, Bild, Checkbox, Schalter, Slider, Fortschrittsbalken.
; Das Textfeld baut darauf auf und steht in field.inc.
;
; Alle sind ein CONTROL und unterscheiden sich nur durch ihre CTLCLASS: wie sie zeichnen, was sie mit
; Eingaben machen und welche Eigenschaften sie haben. Maße stehen hier in logischen Einheiten,
; ctl_Px rechnet sie um. Die Farben kommen aus theme.inc, je Zustand eine. Das Optionsfeld steht in
; option.inc.

; Öffentliche Flags für LabelCreate, der Build macht daraus zum Beispiel AUI::#Label_Center
AUI_LABEL_LEFT   = 0                             ; linksbündig
AUI_LABEL_RIGHT  = 1                             ; rechtsbündig
AUI_LABEL_CENTER = 2                             ; zentriert
AUI_LABEL_WRAP   = 16                            ; mehrzeilig ab der Oberkante, sonst senkrecht mittig
assert AUI_LABEL_LEFT = TXT_LEFT & AUI_LABEL_RIGHT = TXT_RIGHT & AUI_LABEL_CENTER = TXT_CENTER
assert AUI_LABEL_WRAP = TXT_WRAP

; CTLCLASS.caps
CTL_TEXT  = 1                                    ; ControlSetText
CTL_VALUE = 2                                    ; ControlSetValue, ControlGetValue
CTL_RANGE = 4                                    ; ControlSetRange
CTL_FIELD = 8                                    ; Textfeld: FIELD statt CONTROL, siehe field.inc
CTL_SHOW  = 256                                  ; ControlShow
CTL_STATE = 16+CTL_SHOW                          ; dazu ControlEnable
CTL_LAYOUT = 32                                  ; Zeile oder Spalte: LAYOUT, siehe layout.inc
CTL_PICTURE = 64                                 ; ControlSetPicture
CTL_BOARD = 128                                  ; Brett: BOARD, siehe board.inc
CTL_SCROLL = 512                                 ; Scrollbereich: SCROLL, siehe scroll.inc
CTL_LIST   = 1024                                ; Liste oder ComboBox: LIST, siehe list.inc
CTL_ITEM   = 2048                                ; Eintrag eines Menüs: MNUITEM, siehe menu.inc
CTL_AREA   = 4096                                ; enthält andere Controls: SCROLL, siehe scroll.inc
CTL_TABS   = 8192                                ; Reiter: TABS, siehe tabs.inc
CTL_HEAD   = 16384                               ; ein einzelner davon: TABHEAD
CTL_PAGE   = 32768                               ; und seine Seite: TABPAGE
CTL_BAR    = 65536                               ; Menüleiste: MBAR, siehe menubar.inc
CTL_CUSTOM = 131072                              ; eigenes Control: CUSTOM, siehe custom.inc
CTL_TABLE  = 262144                              ; Tabelle: TABLE statt LIST, siehe table.inc
CTL_LETTER = 524288                              ; Alt+Buchstabe, siehe letter.inc
CTL_LINES  = 1048576                             ; mehrzeilig: EDITOR statt FIELD, siehe editor.inc
CTL_FADE   = 2097152                             ; weiche Übergänge zwischen den Zuständen, siehe fade.inc
CTL_GLIDE  = 4194304                             ; und auch zwischen den Werten, nur zusammen mit CTL_FADE
CTL_CLOSE  = 8388608                             ; schließt einen Reiter: TABCLOSE, siehe tabs.inc
CTL_FONT   = 16777216                            ; ControlSetFont
CTL_ROWS   = 33554432                            ; eigenes Control mit Zeilen, AsmUI fragt nach ihnen, siehe custom.inc

CTL_FONT_SIZE = 12                               ; Schriftgröße, entspricht 9 Punkt
CTL_MARK_SIZE = 14                               ; Haken der Checkbox
CTL_CHEVRON   = 10                               ; Pfeil der ComboBox
CTL_CROSS     = 9                                ; Kreuz in einem Reiter
CTL_INSET     = 4                                ; Platz für den Fokusrahmen neben Box und Schalter
CTL_BOX       = 18                               ; Kantenlänge der Checkbox
CTL_ROUND     = 1 shl 20                         ; Radius, aus dem immer ein Kreis wird
CTL_TRACK     = 40                               ; Schalter: Breite, Höhe und Knopf
CTL_TRACK_Y   = 20
CTL_KNOB      = 12
CTL_THUMB     = 20                               ; Slider: Knopf und Dicke der Schiene
CTL_RAIL      = 4
CTL_ICON      = 16                               ; Bild neben der Beschriftung eines Buttons
CTL_ICON_GAP  = 8                                ; Abstand dazwischen, auch zum Rand
CTL_FADED     = 102                              ; Deckkraft gesperrter Bilder, 40 %

; Zustand, zugleich Index in den Farbtabellen
CTL_NORMAL   = 0
CTL_HOVER    = 1
CTL_PRESSED  = 2
CTL_DISABLED = 3

CTL_COLORS = 13*4+2                              ; Farben in ctl_palette

struct CONTROL
  base    WIDGET
  text    dq ?                                   ; eigene Kopie oder 0
  shown   dq ?                                   ; Textfeld: wird statt text angezeigt, wenn nicht 0
  layout  dq ?                                   ; TXTLAYOUT oder 0, wenn neu zu setzen ist
  value   dd ?
  minimum dd ?
  maximum dd ?
  style   dd ?                                   ; TXT_...
  grab    dd ?                                   ; Slider: Maus relativ zur linken Kante des Knopfs
  mouse   dd ?                                   ; Slider: letzte Mausposition
  key     dd ?                                   ; 1 = Leertaste ist unten
          dd ?
  picture dq ?                                   ; PICDATA oder 0, dieses Control zählt als Benutzer
  raster  dq ?                                   ; PICRASTER dazu oder 0
  tooltip dq ?                                   ; Text oder 0, siehe tip.inc
  access  dq ?                                   ; Name für Screenreader oder 0, siehe access.inc
  provider dq ?                                  ; für Screenreader oder 0, siehe element.inc
  heading dd ?                                   ; Ebene einer Überschrift, 0 = keine
  landmark dd ?                                  ; AUI_LANDMARK_...
  fade    dq ?                                   ; FADE, solange ein Übergang läuft, sonst 0
  seen    dd ?                                   ; 1 = die nächsten beiden gelten:
  seen_state dd ?                                ; Zustand und Wert, wie sie zuletzt gezeichnet wurden
  seen_value dd ?
  wheel   dd ?                                   ; Slider: Rest des Mausrads, siehe win_WheelStep
  font    dq ?                                   ; FNTDATA oder 0 = Schrift der View, dieses Control zählt als Benutzer
  font_size dd ?                                 ; dazu die logische Größe als FLOAT
          dd ?
ends

struct CTLCLASS
  base  WGTCLASS
  caps  dd ?
  flags dd ?                                     ; WGT_FOCUSABLE oder WGT_PASSIVE
  left  dd ?                                     ; Abstand des Textes zu den Seiten, logisch
  right dd ?
  size  dd ?                                     ; sizeof.CONTROL oder mehr
  role  dd ?                                     ; für Screenreader: UIA_...ControlTypeId, 0 = unsichtbar
  patterns dd ?                                  ; und was er damit tun kann, siehe pattern.inc
        dd ?
ends

; --- Öffentlich: Anlegen ---

; Text ohne Bedienung. Zu langer Text endet mit "…". Enthält er selbst Zeilenumbrüche und reicht die
; Höhe nicht, fehlen die letzten Zeilen ohne Hinweis.
; Eingabe: view = Handle der View, flags = AUI::#Label_...; rechtsbündig und zentriert zugleich zählt wie linksbündig
; Ausgabe: Handle, bei Fehler 0
api LabelCreate:i, view:i, x:l, y:l, width:l, height:l, text:s, flags:l
  mov    eax,[flags]
  and    eax,TXT_LEFT+TXT_RIGHT+TXT_CENTER+TXT_WRAP
  mov    ecx,eax
  or     ecx,TXT_MIDDLE+TXT_ELLIPSIS
  or     eax,TXT_ELLIPSIS
  test   eax,TXT_WRAP
  cmovz  eax,ecx
  mov    [flags],eax
  fastcall ctl_Create,addr ctl_label,[view],[x],[y],[width],[height],[text],[flags]
  ret
endp

; Schaltfläche, meldet AUI::#Event_Click.
; Ausgabe: Handle, bei Fehler 0
api ButtonCreate:i, view:i, x:l, y:l, width:l, height:l, text:s
  fastcall ctl_Create,addr ctl_button,[view],[x],[y],[width],[height],[text],\
           TXT_CENTER+TXT_MIDDLE+TXT_ELLIPSIS
  ret
endp

; Zeigt ein Bild, so groß es in die Fläche passt, mittig und ohne es zu verzerren.
; Eingabe: picture = Handle von PictureLoad(), PictureFromImage(), AUISvg::Load() oder AUISvg::Parse(), 0 = noch
; keins
; Ausgabe: Handle, bei Fehler 0
api ImageCreate:i uses rbx, view:i, x:l, y:l, width:l, height:l, picture:i
  cmp    [picture],0
  je     .create
  fastcall pic_Get,[picture]
  test   rax,rax
  jz     .failed
.create:
  fastcall ctl_Create,addr ctl_image,[view],[x],[y],[width],[height],0,0
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall ctl_Get,rbx,0
  fastcall ctl_SetPicture,rax,[picture]
  mov    rax,rbx
.failed:
  ret
endp

; Kästchen mit Haken, Wert 0 oder 1, meldet AUI::#Event_Change.
; Ausgabe: Handle, bei Fehler 0
api CheckboxCreate:i, view:i, x:l, y:l, width:l, height:l, text:s
  fastcall ctl_Create,addr ctl_checkbox,[view],[x],[y],[width],[height],[text],\
           TXT_LEFT+TXT_MIDDLE+TXT_ELLIPSIS
  ret
endp

; Schalter, Wert 0 oder 1, meldet AUI::#Event_Change.
; Ausgabe: Handle, bei Fehler 0
api SwitchCreate:i, view:i, x:l, y:l, width:l, height:l, text:s
  fastcall ctl_Create,addr ctl_switch,[view],[x],[y],[width],[height],[text],\
           TXT_LEFT+TXT_MIDDLE+TXT_ELLIPSIS
  ret
endp

; Waagerechter Schieberegler, meldet AUI::#Event_Change. Der Wert beginnt bei minimum. Hat er den Fokus, ändert ihn
; auch das Mausrad über ihm, je Raste um ein Fünfzigstel des Bereichs, mindestens um 1.
; Ausgabe: Handle, bei Fehler 0
api SliderCreate:i, view:i, x:l, y:l, width:l, height:l, minimum:l, maximum:l
  fastcall ctl_CreateRange,addr ctl_slider,[view],[x],[y],[width],[height],[minimum],[maximum]
  ret
endp

; Fortschrittsbalken. Der Wert beginnt bei minimum.
; Ausgabe: Handle, bei Fehler 0
api ProgressCreate:i, view:i, x:l, y:l, width:l, height:l, minimum:l, maximum:l
  fastcall ctl_CreateRange,addr ctl_progress,[view],[x],[y],[width],[height],[minimum],[maximum]
  ret
endp

; --- Öffentlich: gemeinsame Eigenschaften ---

; Ändert die Beschriftung von Label, Button, Checkbox, Optionsfeld, Schalter, Gruppenrahmen oder Reiter
; (dafür die Seite angeben) oder den Inhalt eines Textfelds oder Editors.
; Scheitert es, bleibt der alte Text. Ein Ereignis gibt es dafür nicht.
; Ausgabe: 1, bei Fehler 0
api ControlSetText:l, control:i, text:s
  fastcall ctl_Get,[control],CTL_TEXT
  test   rax,rax
  jz     .failed
  fastcall ctl_SetText,rax,[text]
.failed:
  ret
endp

; Nur für das Modul AUI, das daraus ControlGetText() macht: Zeiger gehen nicht nach außen.
; Ausgabe: Text, gültig bis zur nächsten Änderung, bei Fehler 0
api ControlTextPointer:i, control:i
  fastcall ctl_Get,[control],0
  test   rax,rax
  jz     .failed
  fastcall ctl_HeadOf,rax
  mov    rcx,[rax+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_LIST
  jnz    .list
  test   [rcx+CTLCLASS.caps],CTL_TEXT+CTL_FIELD
  jz     .wrong_type
  mov    rax,[rax+CONTROL.text]
  ret
.list:                                           ; der gewählte Eintrag
  mov    ecx,[rax+CONTROL.value]
  test   ecx,ecx
  js     .none
  mov    rax,[rax+LIST.rows]
  mov    rax,[rax+rcx*8]
  ret
.none:
  lea    rax,[txt_empty]
  ret
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; Gibt einem Button oder Bild ein anderes Bild. Im Button steht es klein vor der Beschriftung, ohne
; Beschriftung füllt es ihn. Formen mit der Farbe currentColor bekommen die Textfarbe des Designs.
; Das Bild darf danach mit ObjectFree() freigegeben werden, das Control zeigt es weiter.
; Eingabe: picture = Handle von PictureLoad(), PictureFromImage(), AUISvg::Load() oder AUISvg::Parse(), 0 = keins
; Ausgabe: 1, bei Fehler 0
api ControlSetPicture:l uses rbx, control:i, picture:i
  fastcall ctl_Get,[control],CTL_PICTURE
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  cmp    [picture],0
  je     .set
  fastcall pic_Get,[picture]
  test   rax,rax
  jz     .failed
.set:
  fastcall ctl_SetPicture,rbx,[picture]
  mov    eax,1
.failed:
  ret
endp

; Gibt einem Label, Button, Optionsfeld, Textfeld, Zahlenfeld oder Editor, einer Checkbox oder einem Schalter eine andere Schrift
; oder nur eine andere Größe. Lage und Größe des Controls ändern sich dadurch nicht. Im Textfeld und im Editor bleiben
; Cursor und Auswahl. Die Schrift darf danach mit ObjectFree() freigegeben werden, das Control behält sie.
; Eingabe: font = Handle von FontCreate(), 0 = die übliche; size = Schriftgröße in denselben Einheiten wie die Maße,
; 0 = die übliche (12)
; Ausgabe: 1, bei Fehler 0
api ControlSetFont:l uses rbx rsi rdi, control:i, font:i, size:f
  fastcall ctl_Get,[control],CTL_FONT
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall fnt_Get,[font]
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  fastcall fnt_Size,dword [size]
  mov    edi,eax
  mov    rcx,[rbx+WIDGET.view]
  mov    r9d,[rcx+VIEW.dpi]
  fastcall fnt_Sized,rsi,edi,0,r9d               ; scheitert das, bleibt alles, wie es war
  test   rax,rax
  jz     .failed
  cmp    [font],0
  jne    .own
  cmp    edi,[fnt_twelve]
  jne    .own
  xor    esi,esi
  jmp    .set
.own:
  inc    [rsi+FNTDATA.users]                     ; zuerst, es kann dieselbe Schrift sein
.set:
  mov    rcx,[rbx+CONTROL.font]
  mov    [rbx+CONTROL.font],rsi
  mov    [rbx+CONTROL.font_size],edi
  fastcall fnt_Release,rcx
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  mov    [rbx+EDITOR.dpi],0                      ; die Höhe der Reihen gilt nicht mehr
.no_lines:
  fastcall wgt_Send,rbx,WGT_ON_LAYOUT,0,0
  fastcall wgt_Invalidate,rbx
  mov    eax,1
  ret
.failed:
  xor    eax,eax
  ret
endp

; Setzt den Wert, begrenzt auf den erlaubten Bereich (Checkbox, Optionsfeld und Schalter: 0 und 1). Ein
; Optionsfeld mit dem Wert 1 schaltet die anderen seiner Gruppe aus. Bei Liste und ComboBox ist es die
; Nummer des gewählten Eintrags, -1 = keiner, bei Reitern die Nummer der sichtbaren Seite. Ein Ereignis
; gibt es dafür nicht, das melden nur Eingaben des Benutzers.
; Ausgabe: 1, bei Fehler 0
api ControlSetValue:l, control:i, value:l
  fastcall ctl_Get,[control],CTL_VALUE
  test   rax,rax
  jz     .failed
  mov    rcx,[rax+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_SCROLL
  jz     .no_scroll
  movsxd rdx,[value]
  fastcall scr_ScrollTo,rax,rdx,1
  mov    eax,1
  ret
.no_scroll:
  test   [rcx+CTLCLASS.caps],CTL_TABS
  jz     .no_tabs
  fastcall tab_Select,rax,[value]
  mov    eax,1
  ret
.no_tabs:
  test   [rcx+CTLCLASS.caps],CTL_FIELD
  jz     .no_field
  movsxd rdx,[value]
  fastcall num_SetValue,rax,rdx
  ret
.no_field:
  test   [rcx+CTLCLASS.caps],CTL_LIST
  jz     .no_list
  fastcall lst_Select,rax,[value]
  mov    eax,1
  ret
.no_list:
  movsxd rdx,[value]
  fastcall ctl_SetValue,rax,rdx
  mov    eax,1
.failed:
  ret
endp

; Ausgabe: Wert, bei Fehler 0; ob es ein Fehler war, sagt LastError
api ControlGetValue:l, control:i
  fastcall ctl_Get,[control],CTL_VALUE
  test   rax,rax
  jz     .failed
  mov    [control],rax
  fastcall scr_Settle,[rax+WIDGET.view]          ; die Stelle eines Scrollbereichs kann sich ändern
  mov    rcx,[control]
  mov    eax,[rcx+CONTROL.value]
  mov    rdx,[rcx+OBJECT.class]
  test   [rdx+CTLCLASS.caps],CTL_TABS
  jz     .failed
  fastcall tab_Index,rcx
.failed:
  ret
endp

; Ändert den Bereich von Slider, Drehregler, Zahlenfeld oder Fortschrittsbalken, der Wert wird darauf
; begrenzt. Ist maximum kleiner als minimum, zählt es wie minimum.
; Ausgabe: 1, bei Fehler 0
api ControlSetRange:l, control:i, minimum:l, maximum:l
  fastcall ctl_Get,[control],CTL_RANGE
  test   rax,rax
  jz     .failed
  fastcall cst_Check,rax
  test   rax,rax
  jz     .failed
  mov    rcx,[rax+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_FIELD
  jnz    .field
  fastcall ctl_SetRange,rax,[minimum],[maximum]
  mov    eax,1
  ret
.field:
  fastcall num_SetRange,rax,[minimum],[maximum]
.failed:
  ret
endp

; Ändert Lage und Größe innerhalb der View. Was in einem Layout liegt, bekommt von diesem bei der
; nächsten Änderung wieder seinen Platz. Die Seite eines Reiters liegt immer unter den Reitern.
; Ausgabe: 1, bei Fehler 0
api ControlResize:l uses rbx, control:i, x:l, y:l, width:l, height:l
  fastcall ctl_Get,[control],0
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    rcx,[rbx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_PAGE
  jnz    .wrong_type
  fastcall wgt_Resize,rbx,[x],[y],[width],[height]
  fastcall lay_Is,rbx
  test   eax,eax
  jz     .resized
  mov    [rbx+LAYOUT.fills],0
  fastcall lay_Arrange,rbx
.resized:
  mov    eax,1
  ret
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; Waagerechte Lage eines Controls, gezählt wie bei ControlResize: ab der Ecke der View oder dessen, worin es liegt, also des
; Scrollbereichs, der Seite oder des Gruppenrahmens. Es zählt, wo es gerade liegt, auch wenn ein Layout es dorthin gelegt hat.
; Zoom und Scrollen ändern daran nichts.
; Ausgabe: x, bei Fehler 0
api ControlGetX:l, control:i
  fastcall ctl_Settled,[control]
  test   rax,rax
  jz     .failed
  mov    eax,[rax+WIDGET.x]
.failed:
  ret
endp

; Senkrechte Lage eines Controls, sonst wie ControlGetX.
; Ausgabe: y, bei Fehler 0
api ControlGetY:l, control:i
  fastcall ctl_Settled,[control]
  test   rax,rax
  jz     .failed
  mov    eax,[rax+WIDGET.y]
.failed:
  ret
endp

; Breite eines Controls, auch wenn ein Layout sie bestimmt.
; Ausgabe: Breite, bei Fehler 0
api ControlGetWidth:l, control:i
  fastcall ctl_Settled,[control]
  test   rax,rax
  jz     .failed
  mov    eax,[rax+WIDGET.width]
.failed:
  ret
endp

; Höhe eines Controls, sonst wie ControlGetWidth.
; Ausgabe: Höhe, bei Fehler 0
api ControlGetHeight:l, control:i
  fastcall ctl_Settled,[control]
  test   rax,rax
  jz     .failed
  mov    eax,[rax+WIDGET.height]
.failed:
  ret
endp

; Sagt, ob ein Control zu sehen ist. Ob es gerade aus dem Bild gescrollt oder verdeckt ist, zählt nicht. Bei der Seite eines
; Reiters heißt 1, dass sie gewählt ist.
; Ausgabe: 1 = zu sehen; 2 = nicht selbst versteckt, aber es liegt auf einer Seite oder in einem Bereich, der nicht zu sehen
; ist; 0 = versteckt mit ControlShow, auch bei Fehler
api ControlGetVisible:l, control:i
  fastcall ctl_Get,[control],0
  test   rax,rax
  jz     .failed
  mov    ecx,[rax+WIDGET.flags]
  xor    eax,eax
  test   ecx,WGT_VISIBLE
  jz     .failed
  inc    eax
  test   ecx,WGT_COVERED
  jz     .failed
  inc    eax
.failed:
  ret
endp

; Zeigt (visible <> 0) oder versteckt ein Control. In einem Layout rücken die übrigen nach. Für ein
; Layout selbst geht es nicht, dort die Controls darin verstecken, und auch nicht für die Seite eines Reiters.
; Ausgabe: 1, bei Fehler 0
api ControlShow:l uses rbx, control:i, visible:l
  fastcall ctl_Get,[control],CTL_SHOW
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall wgt_Allow,rbx,WGT_VISIBLE,[visible]
  fastcall lay_Update,[rbx+WIDGET.holder]
  mov    eax,1
.failed:
  ret
endp

; Entsperrt (enabled <> 0) oder sperrt ein Control, aber nichts, worin andere liegen: kein Layout, keinen
; Scrollbereich, keinen Gruppenrahmen, keine Menüleiste und nicht das, was TabsCreate liefert. Bei der Seite eines
; Reiters lässt sich nur der Reiter nicht mehr wählen.
; Ausgabe: 1, bei Fehler 0
api ControlEnable:l, control:i, enabled:l
  fastcall ctl_Get,[control],CTL_STATE
  test   rax,rax
  jz     .failed
  fastcall wgt_Allow,rax,WGT_ENABLED,[enabled]
  mov    eax,1
.failed:
  ret
endp

; Gibt einem Control den Tastaturfokus, bei Reitern dem gewählten. Nimmt sein Fenster ihn gerade nicht an, zum Beispiel hinter
; einem modalen Dialog, ist das ein Fehler.
; Ausgabe: 1, bei Fehler 0
api ControlFocus:l, control:i
  fastcall ctl_Get,[control],0
  test   rax,rax
  jz     .failed
  mov    rcx,[rax+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_TABS
  jz     .no_tabs
  mov    rax,[rax+TABS.shown]
  test   rax,rax
  jz     .refused
.no_tabs:
  mov    ecx,[rax+WIDGET.flags]
  and    ecx,WGT_TABMASK
  cmp    ecx,WGT_TABSTOP
  jne    .refused
  mov    [control],rax
  fastcall scr_Settle,[rax+WIDGET.view]
  fastcall scr_IsStop,[control]                  ; ein Scrollbereich nicht immer
  test   eax,eax
  jz     .refused
  mov    rax,[control]
  mov    rcx,[rax+OBJECT.handle]
  mov    [control],rcx
  inc    [win_program]
  fastcall win_FocusWidget,rax
  dec    [win_program]
  mov    [core_error_ui],AUI_ERROR_NONE          ; fremder Code kann ihn inzwischen gesetzt haben
  fastcall wgt_Get,[control]
  test   rax,rax
  jz     .failed
  mov    rcx,[rax+WIDGET.view]
  fastcall win_NoteFocus,rcx,0
  fastcall wgt_Get,[control]
  mov    rax,[rax+WIDGET.view]
  cmp    [rax+VIEW.active],0
  je     .refused
  fastcall wgt_Get,[control]
  fastcall scr_Reveal,rax
  mov    eax,1
  ret
.refused:
  fastcall core_Fail,AUI_ERROR_NOT_FOCUSABLE
.failed:
  ret
endp

; --- Grundlage ---

; Legt ein Control an.
; Eingabe: class = CTLCLASS, view = Handle der View oder eines Scrollbereichs, text nur bei CTL_TEXT, style = TXT_...
; Ausgabe: rax = Handle, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func ctl_Create, class:i, view:i, x:l, y:l, width:l, height:l, text:s, style:l
  fastcall wgt_Host,[view]
  test   rax,rax
  jz     .failed
  mov    r8,rdx
  fastcall ctl_CreateIn,[class],rax,r8,[x],[y],[width],[height],[text],[style]
.failed:
  ret
endp

; Wie ctl_Create, aber view = VIEW, auch ein Aufklappfenster, und area = SCROLL oder 0.
func ctl_CreateIn uses rbx rsi, class:i, view:i, area:i, x:l, y:l, width:l, height:l, text:s, style:l
  mov    rsi,[class]
  mov    edx,[rsi+CTLCLASS.size]
  fastcall wgt_Create,rsi,rdx,[view],[x],[y],[width],[height],[rsi+CTLCLASS.flags],[area]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    [rbx+CONTROL.maximum],1
  mov    eax,[style]
  mov    [rbx+CONTROL.style],eax
  test   [rsi+CTLCLASS.caps],CTL_TEXT
  jz     .done
  fastcall ctl_SetText,rbx,[text]
  test   eax,eax
  jnz    .done
  fastcall obj_Free,[rbx+OBJECT.handle]
  xor    eax,eax
  ret
.done:
  mov    rax,[rbx+OBJECT.handle]
.failed:
  ret
endp

; Legt ein Control mit Wertebereich an, der Wert beginnt bei minimum. Sonst wie ctl_Create
func ctl_CreateRange uses rbx, class:i, view:i, x:l, y:l, width:l, height:l, minimum:l, maximum:l
  fastcall ctl_Create,[class],[view],[x],[y],[width],[height],0,0
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall ctl_Get,rbx,0
  mov    ecx,[minimum]
  mov    [rax+CONTROL.value],ecx
  fastcall ctl_SetRange,rax,[minimum],[maximum]
  mov    rax,rbx
.failed:
  ret
endp

; core_Enter, Handle und Eigenschaften prüfen. Beschriftung, Tooltip und Sperre einer Seite sind die ihres
; Reiters, dann kommt dieser zurück.
; Eingabe: caps = 0 oder CTL_..., Ausgabe: rax = CONTROL, bei Fehler 0 mit Fehlercode
; Zerstört: flüchtige Register
func ctl_Get, control:i, caps:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall wgt_Get,[control]
  test   rax,rax
  jz     .failed
  mov    rcx,[rax+OBJECT.class]
  lea    rdx,[ctl_Free]
  cmp    [rcx+WGTCLASS.free],rdx                 ; nur dann ist es eine CTLCLASS
  jne    .wrong_type
  test   [caps],CTL_TEXT+(CTL_STATE-CTL_SHOW)
  jz     .check
  fastcall ctl_HeadOf,rax
  mov    rcx,[rax+OBJECT.class]
.check:
  mov    edx,[caps]
  and    edx,[rcx+CTLCLASS.caps]
  cmp    edx,[caps]
  je     .failed
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; ctl_Get für Lage und Größe, die ein Scrollbereich noch ändern kann.
; Ausgabe: rax = CONTROL, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func ctl_Settled uses rbx, control:i
  fastcall ctl_Get,[control],0
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall scr_Settle,[rbx+WIDGET.view]
  mov    rax,rbx
.failed:
  ret
endp

; Ausgabe: rax = TABHEAD, wenn das Control die Seite eines Reiters ist, sonst das Control selbst. Werden die
; Reiter gerade freigegeben, kann der Reiter schon fehlen und seine Seite noch da sein: Dann ist es die Seite.
; Zerstört: rcx
func ctl_HeadOf, control:i
  mov    rax,rcx
  mov    rcx,[rcx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_PAGE
  jz     .done
  mov    rcx,[rax+TABPAGE.head]
  test   rcx,rcx
  cmovnz rax,rcx
.done:
  ret
endp

; WGTCLASS.free aller Controls. Zerstört: flüchtige Register
func ctl_Free uses rbx, control:i
  mov    rbx,[control]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_FIELD
  jz     .no_field
  fastcall fld_Free,rbx
.no_field:
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LAYOUT
  jz     .no_layout
  fastcall lay_Free,rbx
.no_layout:
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_BOARD
  jz     .no_board
  fastcall brd_Free,rbx
.no_board:
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_AREA
  jz     .no_area
  fastcall scr_Free,rbx
.no_area:
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_HEAD
  jz     .no_head
  fastcall tab_HeadFree,rbx
.no_head:
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_CLOSE
  jz     .no_close
  fastcall tab_CloseFree,rbx
.no_close:
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LIST
  jz     .no_list
  fastcall lst_Free,rbx
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_TABLE
  jz     .no_list
  fastcall tbl_Free,rbx
.no_list:
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_ITEM
  jz     .no_item
  fastcall mnu_Free,rbx
.no_item:
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_BAR
  jz     .no_bar
  fastcall mbr_Free,rbx
.no_bar:
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_CUSTOM
  jz     .no_custom
  fastcall cst_Free,rbx
.no_custom:
  fastcall fad_Drop,rbx
  fastcall tip_Free,rbx
  fastcall mem_Free,[rbx+CONTROL.access]
  fastcall acc_Drop,[rbx+CONTROL.provider]
  fastcall mem_Free,[rbx+CONTROL.raster]
  fastcall pic_Release,[rbx+CONTROL.picture]
  fastcall fnt_Release,[rbx+CONTROL.font]
  fastcall txt_LayoutFree,[rbx+CONTROL.layout]
  fastcall mem_Free,[rbx+CONTROL.shown]
  fastcall mem_Free,[rbx+CONTROL.text]
  ret
endp

; Tauscht das Bild. Eingabe: picture = gültiges Handle oder 0, zerstört: flüchtige Register
func ctl_SetPicture uses rbx rsi, control:i, picture:i
  mov    rbx,[control]
  xor    esi,esi
  cmp    [picture],0
  je     .set
  fastcall pic_Get,[picture]
  mov    rsi,rax
  inc    [rsi+PICDATA.users]                     ; zuerst, es kann dasselbe Bild sein
.set:
  fastcall mem_Free,[rbx+CONTROL.raster]
  mov    [rbx+CONTROL.raster],0
  mov    rcx,[rbx+CONTROL.picture]
  mov    [rbx+CONTROL.picture],rsi
  fastcall pic_Release,rcx
  fastcall txt_LayoutFree,[rbx+CONTROL.layout]   ; der Platz für den Text ändert sich
  mov    [rbx+CONTROL.layout],0
  fastcall wgt_Invalidate,rbx
  ret
endp

; Platz links vom Text für das Bild eines Buttons.
; Ausgabe: eax = Pixel, zerstört: flüchtige Register
func ctl_IconRoom, control:i
  xor    eax,eax
  cmp    [rcx+CONTROL.picture],0
  je     .done
  mov    rdx,[rcx+OBJECT.class]
  test   [rdx+CTLCLASS.caps],CTL_ITEM            ; dort ist immer Platz
  jnz    .done
  fastcall ctl_Px,rcx,CTL_ICON+CTL_ICON_GAP
.done:
  ret
endp

; Rechnet logische Einheiten in Pixel um. Was größer als 0 ist, wird mindestens ein Pixel: Sonst verschwänden unter
; 50 % alle dünnen Linien.
; Ausgabe: eax, zerstört: flüchtige Register
func ctl_Px, control:i, value:l
  mov    rax,[rcx+WIDGET.view]
  movsxd rcx,edx
  mov    edx,[rax+VIEW.dpi]
  fastcall win_Scale,rcx,edx
  test   eax,eax
  jnz    .done
  cmp    [value],0
  setg   al
.done:
  ret
endp

; Setzt den Text neu, 0 zählt als leer. Bei einem Fehler bleibt der alte.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func ctl_SetText uses rsi rdi, control:i, text:s
  locals
    .text dq ?
  endl
  mov    rcx,[control]
  mov    rax,[rcx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_FIELD
  jz     .no_field
  fastcall fld_SetText,rcx,[text]
  ret
.no_field:
  lea    rax,[txt_empty]
  cmp    [text],0
  cmovne rax,[text]
  mov    [text],rax
  invoke lstrlenW,[text]
  lea    rsi,[rax*2+2]
  mov    rcx,[control]
  mov    rcx,[rcx+OBJECT.class]
  mov    ecx,[rcx+CTLCLASS.caps]
  and    ecx,CTL_ITEM+CTL_LETTER
  neg    ecx
  sbb    rcx,rcx                                 ; dahinter noch einmal so viel für mnu_Label
  and    rcx,rsi
  add    rcx,rsi
  fastcall mem_Alloc,rcx
  mov    [.text],rax
  test   rax,rax
  jz     .failed
  mov    rcx,rsi
  mov    rsi,[text]
  mov    rdi,rax
  rep    movsb
  mov    rcx,[control]
  mov    rcx,[rcx+OBJECT.class]
  mov    ecx,[rcx+CTLCLASS.caps]
  test   ecx,CTL_ITEM+CTL_LETTER
  jz     .no_mark
  xor    r8d,r8d
  mov    edx,9                                   ; dahinter steht bei einem Menü das Tastenkürzel
  test   ecx,CTL_ITEM
  cmovnz r8d,edx
  fastcall mnu_Parse,[.text],rdi,r8d
.no_mark:
  mov    rdx,[control]
  add    rdx,CONTROL.text
  fastcall ctl_SwapText,[control],rdx,addr .text
  mov    rdi,rax
  fastcall mem_Free,[.text]                      ; der alte, bei einem Fehler der neue
  mov    rax,rdi
.failed:
  ret
endp

; Tauscht den Text eines Controls und setzt ihn sofort. Bei einem Fehler ändert sich nichts.
; Eingabe: member = Adresse von CONTROL.text oder CONTROL.shown, text = Adresse eines Zeigers auf
; den neuen Text, danach steht dort der alte
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func ctl_SwapText uses rbx rsi, control:i, member:i, text:i
  mov    rbx,[control]
  mov    rcx,[member]
  mov    rdx,[text]
  mov    rax,[rcx]
  xchg   rax,[rdx]
  mov    [rcx],rax
  mov    rsi,[rbx+CONTROL.layout]
  mov    [rbx+CONTROL.layout],0
  fastcall ctl_Layout,rbx
  test   rax,rax
  jz     .undo
  fastcall txt_LayoutFree,rsi
  fastcall wgt_Invalidate,rbx
  lea    rax,[rbx+CONTROL.text]
  cmp    [member],rax
  jne    .done
  mov    rax,[rbx+OBJECT.class]                  ; bei einem Textfeld ist der Text der Wert
  mov    edx,ACC_NEW_NAME
  mov    ecx,ACC_NEW_VALUE
  test   [rax+CTLCLASS.caps],CTL_FIELD
  cmovnz edx,ecx
  fastcall acc_Note,rbx,edx
  mov    rax,[rbx+OBJECT.class]
  mov    ecx,[rax+CTLCLASS.caps]
  mov    rax,rbx
  test   ecx,CTL_AREA                            ; ein Rahmen mit Titel lässt weniger Platz
  jnz    .touch
  mov    rax,[rbx+WIDGET.area]                   ; ein Reiter und ein Eintrag der Menüleiste sind so breit wie
  test   ecx,CTL_HEAD+CTL_ITEM                   ; ihr Text, in anderen Menüs ist das 0
  jz     .done
.touch:
  fastcall scr_Touch,rax
.done:
  mov    eax,1
  ret
.undo:
  mov    [rbx+CONTROL.layout],rsi
  mov    rcx,[member]
  mov    rdx,[text]
  mov    rax,[rcx]
  xchg   rax,[rdx]
  mov    [rcx],rax
  xor    eax,eax
  ret
endp

; Setzt den Text in seinen Kasten, falls das seit der letzten Änderung noch nicht geschehen ist.
; Ausgabe: rax = TXTLAYOUT, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func ctl_Layout uses rbx rsi rdi r12, control:i
  mov    rbx,[control]
  mov    rax,[rbx+CONTROL.layout]
  test   rax,rax
  jnz    .done
  fastcall ctl_FontOf,rbx
  mov    rsi,rax
  test   rax,rax
  jz     .done
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_FIELD
  jnz    .field
  mov    edi,[rax+CTLCLASS.right]
  fastcall ctl_Px,rbx,[rax+CTLCLASS.left]
  xchg   eax,edi
  fastcall ctl_Px,rbx,eax
  jmp    .insets
.field:
  fastcall fld_Px,rbx,[rax+CTLCLASS.left]
  mov    edi,eax
  fastcall fld_Right,rbx
.insets:
  add    edi,eax                                 ; edi = Abstand links und rechts zusammen
  fastcall ctl_IconRoom,rbx
  add    edi,eax
  fastcall tab_CloseRoom,rbx
  add    edi,eax
  neg    edi
  add    edi,[rbx+WIDGET.rect.right]
  sub    edi,[rbx+WIDGET.rect.left]              ; edi, r12d = Kasten für den Text
  mov    r12d,[rbx+WIDGET.rect.bottom]
  sub    r12d,[rbx+WIDGET.rect.top]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_ITEM
  jz     .no_item
  fastcall mnu_DropKeys,rbx
  fastcall mnu_Label,rbx
  fastcall txt_LayoutCreate,rsi,rax,edi,r12d,[rbx+CONTROL.style]
  mov    [rbx+CONTROL.layout],rax
  ret
.no_item:
  fastcall ctl_Shown,rbx
  fastcall txt_LayoutCreate,rsi,rax,edi,r12d,[rbx+CONTROL.style]
  mov    [rbx+CONTROL.layout],rax
  test   rax,rax
  jz     .done
  mov    rcx,[rbx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_FIELD
  jz     .done
  test   [rbx+FIELD.flags],FLD_PASSWORD
  jz     .done

  ; Passwort: Aus dem Layout des Texts entsteht eins mit Punkten. Scheitert das, bleibt keins übrig,
  ; der Text ist also nie zu sehen
  fastcall txt_Mask,rax,[rbx+CONTROL.text]
  mov    [control],rax
  fastcall txt_LayoutFree,[rbx+CONTROL.layout]
  mov    [rbx+CONTROL.layout],0
  mov    rax,[control]
  test   rax,rax
  jz     .done
  fastcall txt_LayoutCreate,rsi,rax,edi,r12d,[rbx+CONTROL.style]
  mov    [rbx+CONTROL.layout],rax
  fastcall mem_Free,[control]
  mov    rax,[rbx+CONTROL.layout]
.done:
  ret
endp

; Der Text, wie er zu sehen ist: beim Textfeld der Platzhalter oder die laufende Eingabe, sonst bei eingeschaltetem
; Alt+Buchstabe der ohne &. Nicht für Einträge von Menüs, siehe mnu_Label.
; Ausgabe: rax, zerstört: rcx, rdx
func ctl_Shown, control:i
  mov    rax,[rcx+CONTROL.shown]
  test   rax,rax
  jnz    .done
  mov    rdx,[rcx+OBJECT.class]
  test   [rdx+CTLCLASS.caps],CTL_LETTER
  jz     .text
  mov    rdx,[rcx+WIDGET.view]
  cmp    [rdx+VIEW.letters],0
  je     .text
  fastcall mnu_Label,rcx
  ret
.text:
  mov    rax,[rcx+CONTROL.text]
.done:
  ret
endp

; Setzt den Wert, begrenzt auf den Bereich.
; Eingabe: value mit 64 Bit, damit Rechnungen des Aufrufers nicht überlaufen
; Ausgabe: rax = 1, wenn er sich geändert hat, zerstört: flüchtige Register
func ctl_SetValue, control:i, value:i
  mov    rcx,[control]
  mov    rax,[value]
  movsxd rdx,[rcx+CONTROL.maximum]
  cmp    rax,rdx
  cmovg  rax,rdx
  movsxd rdx,[rcx+CONTROL.minimum]
  cmp    rax,rdx
  cmovl  rax,rdx
  cmp    eax,[rcx+CONTROL.value]
  je     .same
  mov    [rcx+CONTROL.value],eax
  fastcall wgt_Invalidate,rcx
  fastcall opt_ClearOthers,[control]
  fastcall acc_NoteValue,[control]
  mov    eax,1
  ret
.same:
  xor    eax,eax
  ret
endp

; Setzt den Bereich und begrenzt den Wert darauf. Zerstört: flüchtige Register
func ctl_SetRange uses rbx, control:i, minimum:l, maximum:l
  mov    rbx,[control]
  mov    eax,[minimum]
  mov    ecx,[maximum]
  cmp    ecx,eax
  cmovl  ecx,eax
  mov    [rbx+CONTROL.minimum],eax
  mov    [rbx+CONTROL.maximum],ecx
  movsxd rdx,[rbx+CONTROL.value]
  fastcall ctl_SetValue,rbx,rdx
  fastcall wgt_Invalidate,rbx
  ret
endp

; Der Benutzer hat den Wert geändert: setzt ihn und meldet das, wenn er wirklich anders ist.
; Zerstört: flüchtige Register
func ctl_Change uses rbx, control:i, value:i
  mov    rbx,[control]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_HEAD
  jnz    .head
  test   [rax+CTLCLASS.caps],CTL_FIELD
  jnz    .field
  fastcall ctl_SetValue,rbx,[value]
  test   eax,eax
  jz     .done
  fastcall wgt_Post,rbx,AUI_EVENT_CHANGE
.done:
  ret
.head:
  fastcall tab_Take,rbx
  ret
.field:
  fastcall num_Enter,rbx,[value]
  ret
endp

; Breite eines einzeiligen Texts in der Schrift der Controls.
; Ausgabe: eax = logische Einheiten, aufgerundet, bei Fehler 0, zerstört: flüchtige Register
func ctl_TextWidth uses rbx rsi, view:i, text:s
  locals
    .size TXTSIZE
  endl
  mov    rbx,[view]
  fastcall ctl_Font,rbx
  test   rax,rax
  jz     .failed
  fastcall txt_LayoutCreate,rax,[text],1 shl 20,100,0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  mov    [.size.width],0
  fastcall txt_Measure,rsi,addr .size
  fastcall txt_LayoutFree,rsi
  fastcall pop_Unscale,[.size.width],[rbx+VIEW.dpi]
.failed:
  ret
endp

; --- Was sich die Controls einer View teilen ---

; Schrift der View, beim ersten Gebrauch angelegt.
; Ausgabe: rax = TXTFONT, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func ctl_Font uses rbx, view:i
  mov    rbx,[view]
  mov    rax,[rbx+VIEW.font]
  test   rax,rax
  jnz    .done
  fastcall ctl_FontCreate,rbx,addr ctl_font_name,CTL_FONT_SIZE
  mov    [rbx+VIEW.font],rax
.done:
  ret
endp

; Schrift eines Controls: seine eigene oder die der View.
; Ausgabe: rax = TXTFONT, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func ctl_FontOf, control:i
  mov    rax,[rcx+WIDGET.view]
  cmp    [rcx+CONTROL.font],0
  je     .usual
  mov    r9d,[rax+VIEW.dpi]
  mov    edx,[rcx+CONTROL.font_size]
  fastcall fnt_Sized,[rcx+CONTROL.font],edx,0,r9d
  ret
.usual:
  fastcall ctl_Font,rax
  ret
endp

; Legt eine Schrift passend zur DPI der View an, size = logische Größe.
; Ausgabe: rax = TXTFONT, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func ctl_FontCreate, view:i, family:s, size:l
  mov    rcx,[view]
  mov    eax,[rcx+VIEW.dpi]
  imul   eax,[size]
  cvtsi2ss xmm1,eax
  divss  xmm1,[ctl_dpi]
  fastcall txt_FontCreate,[family],float xmm1,400,0,DWRITE_FONT_STRETCH_NORMAL
  ret
endp

; Haken der Checkbox als fertiges Layout, beim ersten Gebrauch angelegt.
; Ausgabe: rax = TXTLAYOUT, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func ctl_Mark, view:i
  mov    r10,rcx
  fastcall ctl_Glyph,r10,addr r10+VIEW.mark,addr ctl_mark_font,addr ctl_mark_text,CTL_MARK_SIZE
  ret
endp

; Ebenso der Pfeil der ComboBox
func ctl_Chevron, view:i
  mov    r10,rcx
  fastcall ctl_Glyph,r10,addr r10+VIEW.chevron,addr ctl_chevron_font,addr ctl_chevron_text,CTL_CHEVRON
  ret
endp

; Der Pfeil nach rechts für Untermenüs, sonst wie ctl_Chevron
func ctl_Side, view:i
  mov    r10,rcx
  fastcall ctl_Glyph,r10,addr r10+VIEW.side,addr ctl_chevron_font,addr ctl_side_text,CTL_CHEVRON
  ret
endp

; Das Kreuz in einem Reiter, sonst wie ctl_Chevron
func ctl_Cross, view:i
  mov    r10,rcx
  fastcall ctl_Glyph,r10,addr r10+VIEW.cross,addr ctl_chevron_font,addr ctl_cross_text,CTL_CROSS
  ret
endp

; Ein Zeichen mittig in einem Quadrat der Kantenlänge CTL_BOX.
; Eingabe: slot = Speicherstelle in der VIEW für das Layout, size = logische Schriftgröße
; Ausgabe: rax = TXTLAYOUT, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func ctl_Glyph uses rbx rsi, view:i, slot:i, family:s, text:s, size:l
  mov    rbx,[view]
  mov    rax,[rdx]
  test   rax,rax
  jnz    .done
  fastcall ctl_FontCreate,rbx,[family],[size]
  mov    rsi,rax
  test   rax,rax
  jz     .done
  fastcall win_Scale,CTL_BOX,[rbx+VIEW.dpi]
  mov    r8d,eax
  mov    r9d,eax
  fastcall txt_LayoutCreate,rsi,[text],r8d,r9d,TXT_CENTER+TXT_MIDDLE
  mov    rdx,[slot]
  mov    [rdx],rax
  fastcall txt_FontFree,rsi
  mov    rax,[slot]
  mov    rax,[rax]
.done:
  ret
endp

; Die DPI hat sich geändert oder die View verschwindet. Zerstört: flüchtige Register
func ctl_ViewReset uses rbx, view:i
  mov    rbx,[view]
  fastcall txt_LayoutFree,[rbx+VIEW.mark]
  mov    [rbx+VIEW.mark],0
  fastcall txt_LayoutFree,[rbx+VIEW.chevron]
  mov    [rbx+VIEW.chevron],0
  fastcall txt_LayoutFree,[rbx+VIEW.more]
  mov    [rbx+VIEW.more],0
  fastcall txt_LayoutFree,[rbx+VIEW.less]
  mov    [rbx+VIEW.less],0
  fastcall txt_LayoutFree,[rbx+VIEW.side]
  mov    [rbx+VIEW.side],0
  fastcall txt_LayoutFree,[rbx+VIEW.cross]
  mov    [rbx+VIEW.cross],0
  fastcall txt_FontFree,[rbx+VIEW.font]
  mov    [rbx+VIEW.font],0
  ret
endp

; --- Eingaben ---

; Label und Fortschrittsbalken: nur die Lage zählt
func ctl_PassiveEvent, control:i, event:l, a:i, b:i
  fastcall ctl_Common,[control],[event],[a]
  xor    eax,eax
  ret
endp

; Was für alle Controls gilt. Zerstört: flüchtige Register
func ctl_Common uses rbx, control:i, event:l, a:i
  mov    rbx,[control]
  cmp    [event],WGT_ON_LAYOUT
  jne    .no_layout
  fastcall txt_LayoutFree,[rbx+CONTROL.layout]   ; ctl_Layout setzt den Text beim Zeichnen neu
  mov    [rbx+CONTROL.layout],0
  ret
.no_layout:
  cmp    [event],WGT_ON_STATE
  jne    .done
  test   [rbx+WIDGET.flags],WGT_FOCUSED          ; ohne Fokus kommt kein Loslassen der Taste mehr
  jnz    .done
  mov    [rbx+CONTROL.key],0
.done:
  ret
endp

; Button, Checkbox und Schalter: Maus oder Leertaste lösen beim Loslassen aus, beim Button auch die
; Eingabetaste beim Drücken.
func ctl_PressEvent uses rbx, control:i, event:l, a:i, b:i
  mov    rbx,[control]
  mov    eax,[event]
  cmp    eax,WGT_ON_UP
  je     .up
  cmp    eax,WGT_ON_KEYDOWN
  je     .key_down
  cmp    eax,WGT_ON_KEYUP
  je     .key_up
  fastcall ctl_Common,rbx,eax,[a]
.unused:
  xor    eax,eax
  ret
.up:
  test   [rbx+WIDGET.flags],WGT_HOVER
  jz     .used
  fastcall ctl_Press,rbx
.used:
  mov    eax,1
  ret
.key_down:
  cmp    [a],VK_SPACE
  je     .space_down
  cmp    [a],VK_RETURN
  jne    .unused
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_VALUE
  jnz    .unused
  bt     dword [b],30                            ; Wiederholung einer gehaltenen Taste
  jc     .used
  fastcall ctl_Press,rbx
  jmp    .used
.space_down:
  bt     dword [b],30
  jc     .used
  mov    [rbx+CONTROL.key],1
  fastcall wgt_Invalidate,rbx
  jmp    .used
.key_up:
  cmp    [a],VK_SPACE
  jne    .unused
  cmp    [rbx+CONTROL.key],0                     ; hier gedrückt oder schon vor dem Fokuswechsel?
  je     .used
  mov    [rbx+CONTROL.key],0
  fastcall wgt_Invalidate,rbx
  fastcall ctl_Press,rbx
  jmp    .used
endp

; Ausgelöst: Button meldet einen Klick, Checkbox und Schalter wechseln den Wert, ein Optionsfeld geht
; nur an. Das Zeichen in einem Reiter will ihn schließen.
; Zerstört: flüchtige Register
func ctl_Press, control:i
  mov    rcx,[control]
  mov    rax,[rcx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_CLOSE
  jnz    .close
  test   [rax+CTLCLASS.caps],CTL_VALUE
  jz     .click
  mov    edx,[rcx+CONTROL.value]
  xor    edx,1
  mov    eax,1
  cmp    [rcx+WIDGET.group],0
  cmovne edx,eax
  fastcall ctl_Change,rcx,rdx
  ret
.close:
  fastcall tab_AskClose,[rcx+TABCLOSE.head]
  jmp    .invoked
.click:
  fastcall wgt_Post,rcx,AUI_EVENT_CLICK
.invoked:
  fastcall acc_Note,[control],ACC_NEW_INVOKED
  ret
endp

; Slider: ein Klick auf die Schiene holt den Knopf unter die Maus, ein Klick auf den Knopf bewegt ihn
; erst mit der Maus. Tasten: Pfeile um 1, Bild auf und ab um ein Zehntel, Pos1 und Ende. Eine Raste am Mausrad
; ist ein Fünfzigstel. Tasten und Mausrad gelten auch für Drehregler und eigene Controls mit AUI_ROLE_SLIDER.
func ctl_SliderEvent uses rbx rsi, control:i, event:l, a:i, b:i
  mov    rbx,[control]
  mov    eax,[event]
  cmp    eax,WGT_ON_DOWN
  je     .down
  cmp    eax,WGT_ON_MOVE
  je     .move
  cmp    eax,WGT_ON_KEYDOWN
  je     .key
  cmp    eax,WGT_ON_WHEEL
  je     .wheel
  fastcall ctl_Common,rbx,eax,[a]
.unused:
  xor    eax,eax
  ret

.down:
  mov    eax,dword [a]
  mov    [rbx+CONTROL.mouse],eax
  fastcall ctl_ThumbLeft,rbx
  mov    esi,dword [a]
  sub    esi,eax
  fastcall ctl_Px,rbx,CTL_THUMB
  mov    [rbx+CONTROL.grab],esi
  cmp    esi,eax
  jb     .used                                   ; auf dem Knopf
  shr    eax,1
  mov    [rbx+CONTROL.grab],eax
  jmp    .drag
.move:
  mov    eax,dword [a]
  cmp    eax,[rbx+CONTROL.mouse]                 ; Windows meldet Bewegungen auch ohne Bewegung
  je     .used
  mov    [rbx+CONTROL.mouse],eax
.drag:
  fastcall ctl_ThumbRoom,rbx
  test   eax,eax
  jle    .used
  mov    ecx,eax                                 ; Wert = minimum + Stelle * Bereich / Platz
  mov    eax,dword [a]
  sub    eax,[rbx+CONTROL.grab]
  sub    eax,[rbx+WIDGET.rect.left]
  xor    edx,edx
  test   eax,eax
  cmovs  eax,edx
  movsxd rdx,[rbx+CONTROL.maximum]
  movsxd rsi,[rbx+CONTROL.minimum]
  sub    rdx,rsi
  imul   rax,rdx
  mov    edx,ecx
  shr    edx,1
  add    rax,rdx
  xor    edx,edx
  div    rcx
  add    rsi,rax
  jmp    .change

.key:
  movsxd rsi,[rbx+CONTROL.value]
  movsxd rax,[rbx+CONTROL.maximum]
  movsxd rcx,[rbx+CONTROL.minimum]
  sub    rax,rcx
  xor    edx,edx
  mov    ecx,10
  div    rcx
  mov    r8d,1
  cmp    rax,r8
  cmovb  rax,r8                                  ; rax = Sprung mit Bild auf und ab
  mov    rcx,[a]
  cmp    rcx,VK_LEFT
  je     .less
  cmp    rcx,VK_DOWN
  je     .less
  cmp    rcx,VK_RIGHT
  je     .more
  cmp    rcx,VK_UP
  je     .more
  cmp    rcx,VK_PRIOR
  je     .page_up
  cmp    rcx,VK_NEXT
  je     .page_down
  cmp    rcx,VK_HOME
  je     .home
  cmp    rcx,VK_END
  jne    .unused
  movsxd rsi,[rbx+CONTROL.maximum]
  jmp    .change
.home:
  movsxd rsi,[rbx+CONTROL.minimum]
  jmp    .change
.less:
  dec    rsi
  jmp    .change
.more:
  inc    rsi
  jmp    .change
.page_up:
  add    rsi,rax
  jmp    .change
.page_down:
  sub    rsi,rax
  jmp    .change

.wheel:                                          ; ohne Fokus scrollt, worin er liegt
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .unused
  movsxd rax,[rbx+CONTROL.maximum]
  movsxd rcx,[rbx+CONTROL.minimum]
  sub    rax,rcx
  xor    edx,edx
  mov    ecx,50
  div    rcx
  mov    ecx,1
  cmp    eax,ecx
  cmovb  eax,ecx
  mov    r8d,eax
  fastcall win_WheelStep,addr rbx+CONTROL.wheel,dword [a],r8d
  movsxd rsi,[rbx+CONTROL.value]
  sub    rsi,rax                                 ; 64 Bit: viele Rasten auf einmal laufen auch im größten
.change:                                         ; Bereich nicht über
  fastcall ctl_Change,rbx,rsi
.used:
  mov    eax,1
  ret
endp

; Platz, um den sich der Knopf des Sliders bewegen kann.
; Ausgabe: eax = Pixel, mindestens 0, zerstört: flüchtige Register
func ctl_ThumbRoom, control:i
  fastcall ctl_Px,[control],CTL_THUMB
  mov    rcx,[control]
  mov    edx,[rcx+WIDGET.rect.right]
  sub    edx,[rcx+WIDGET.rect.left]
  sub    edx,eax
  xor    eax,eax
  cmp    edx,eax
  cmovg  eax,edx
  ret
endp

; Linke Kante des Knopfs in Pixeln der View.
; Ausgabe: eax, zerstört: flüchtige Register
func ctl_ThumbLeft, control:i
  fastcall ctl_ThumbRoom,[control]
  fastcall ctl_Part,[control],eax
  mov    rcx,[control]
  add    eax,[rcx+WIDGET.rect.left]
  ret
endp

; Anteil des Werts am Bereich, übertragen auf eine Länge und gerundet. Mitten in einem Übergang zählt der Wert
; dazwischen.
; Ausgabe: eax = 0 bis length, zerstört: flüchtige Register
func ctl_Part, control:i, length:l
  mov    r8,[control]
  mov    r9,[r8+CONTROL.fade]
  test   r9,r9
  jnz    .fading
  movsxd rcx,[r8+CONTROL.maximum]
  movsxd rdx,[r8+CONTROL.minimum]
  movsxd rax,[r8+CONTROL.value]
  sub    rax,rdx
  sub    rcx,rdx
  jz     .done                                   ; leerer Bereich, der Wert ist dann minimum
  mov    edx,[length]
  imul   rax,rdx
  mov    rdx,rcx
  shr    rdx,1
  add    rax,rdx
  xor    edx,edx
  div    rcx
.done:
  ret
.fading:
  movsxd rcx,[r8+CONTROL.maximum]
  movsxd rdx,[r8+CONTROL.minimum]
  sub    rcx,rdx
  shl    rcx,FAD_BITS
  shl    rdx,FAD_BITS
  xor    eax,eax
  mov    r10,[r9+FADE.level]
  sub    r10,rdx
  jle    .done                                   ; der Bereich kann sich inzwischen geändert haben
  cmp    r10,rcx
  cmovg  r10,rcx
  test   rcx,rcx
  jz     .done
  mov    eax,[length]
  mul    r10                                     ; bis zu 68 Bit
  mov    r11,rcx
  shr    r11,1
  add    rax,r11
  adc    rdx,0
  div    rcx
  ret
endp

; --- Zeichnen ---

func ctl_LabelDraw, control:i, canvas:i
  fastcall ctl_DrawText,[control],[canvas]
  ret
endp

func ctl_ButtonDraw uses rbx, control:i, canvas:i
  mov    rbx,[control]
  fastcall ctl_DrawButton,rbx,[canvas]
  fastcall ctl_DrawIcon,rbx,[canvas]
  fastcall ctl_DrawText,rbx,[canvas]
  fastcall ctl_DrawFocus,rbx,[canvas]
  ret
endp

; Zeichnet Fläche und Rahmen von Button und ComboBox. Zerstört: flüchtige Register
func ctl_DrawButton uses rbx rsi rdi, control:i, canvas:i
  mov    rbx,[control]
  fastcall ctl_Px,rbx,4
  mov    edi,eax
  fastcall ctl_Color,rbx,addr ctl_colors_fill
  mov    esi,eax
  fastcall ctl_Frame,rbx,[canvas],edi,GFX_FILL,esi
  fastcall ctl_Color,rbx,addr ctl_colors_line
  mov    esi,eax
  fastcall ctl_Px,rbx,1
  fastcall ctl_Frame,rbx,[canvas],edi,eax,esi
  ret
endp

func ctl_ImageDraw, control:i, canvas:i
  mov    r8d,[rcx+WIDGET.rect.left]
  mov    r9d,[rcx+WIDGET.rect.top]
  mov    r10d,[rcx+WIDGET.rect.right]
  sub    r10d,r8d
  mov    r11d,[rcx+WIDGET.rect.bottom]
  sub    r11d,r9d
  fastcall ctl_DrawPicture,rcx,rdx,r8d,r9d,r10d,r11d
  ret
endp

func ctl_CheckboxDraw uses rbx rsi rdi r12, control:i, canvas:i
  mov    rbx,[control]
  fastcall ctl_Px,rbx,CTL_BOX
  mov    r12d,eax
  fastcall ctl_Px,rbx,CTL_INSET
  mov    esi,eax
  add    esi,[rbx+WIDGET.rect.left]              ; esi, edi = linke obere Ecke der Box
  fastcall ctl_Middle,rbx,r12d
  mov    edi,eax
  cmp    [rbx+CONTROL.fade],0
  jne    .fading
  cmp    [rbx+CONTROL.value],0
  je     .empty
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r12d,3,0,addr ctl_colors_accent
.mark:
  mov    rcx,[rbx+WIDGET.view]
  fastcall ctl_Mark,rcx
  test   rax,rax
  jz     .text
  mov    [control],rax
  fastcall fad_Level,rbx
  mov    r12d,eax
  fastcall ctl_Color,rbx,addr ctl_colors_on_accent
  fastcall fad_Alpha,eax,r12d
  mov    r10d,eax
  fastcall txt_Draw,[canvas],[control],esi,edi,r10d
  jmp    .text
.fading:
  fastcall ctl_ShapeFade,rbx,[canvas],esi,edi,r12d,r12d,3
  jmp    .mark
.empty:
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r12d,3,0,addr ctl_colors_fill
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r12d,3,1,addr ctl_colors_mark
.text:
  fastcall ctl_DrawText,rbx,[canvas]
  fastcall ctl_DrawFocus,rbx,[canvas]
  ret
endp

func ctl_SwitchDraw uses rbx rsi rdi r12 r13 r14, control:i, canvas:i
  mov    rbx,[control]
  fastcall ctl_Px,rbx,CTL_TRACK
  mov    r12d,eax
  fastcall ctl_Px,rbx,CTL_TRACK_Y
  mov    r13d,eax
  fastcall ctl_Px,rbx,CTL_KNOB
  mov    r14d,eax
  fastcall ctl_Px,rbx,CTL_INSET
  mov    esi,eax
  add    esi,[rbx+WIDGET.rect.left]
  fastcall ctl_Middle,rbx,r13d
  mov    edi,eax
  mov    eax,r13d                                ; Abstand des Knopfs zum Rand der Schiene
  sub    eax,r14d
  shr    eax,1
  cmp    [rbx+CONTROL.fade],0
  jne    .fading
  cmp    [rbx+CONTROL.value],0
  je     .off
  mov    [control],rax
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r13d,CTL_TRACK_Y,0,addr ctl_colors_accent
  mov    rax,[control]
  add    edi,eax
  add    esi,r12d
  sub    esi,r14d
  sub    esi,eax
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r14d,r14d,CTL_KNOB,0,addr ctl_colors_knob
  jmp    .text
.off:
  mov    [control],rax
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r13d,CTL_TRACK_Y,0,addr ctl_colors_fill
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r13d,CTL_TRACK_Y,1,addr ctl_colors_mark
  mov    rax,[control]
  add    edi,eax
  add    esi,eax
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r14d,r14d,CTL_KNOB,0,addr ctl_colors_mark
  jmp    .text
.fading:                                         ; der Knopf ist unterwegs
  mov    [control],rax
  fastcall ctl_ShapeFade,rbx,[canvas],esi,edi,r12d,r13d,CTL_TRACK_Y
  mov    rax,[control]
  add    edi,eax
  add    esi,eax
  sub    r12d,r14d
  sub    r12d,eax
  sub    r12d,eax                                ; so weit kann er
  fastcall fad_Level,rbx
  imul   r12d,eax
  shr    r12d,FAD_BITS
  add    esi,r12d
  fastcall fad_Blend,rbx,addr ctl_colors_mark,addr ctl_colors_knob,eax
  mov    r10d,eax
  fastcall ctl_Fill,rbx,[canvas],esi,edi,r14d,r14d,CTL_KNOB,r10d
.text:
  fastcall ctl_DrawText,rbx,[canvas]
  fastcall ctl_DrawFocus,rbx,[canvas]
  ret
endp

func ctl_SliderDraw uses rbx rsi rdi r12 r13 r14, control:i, canvas:i
  mov    rbx,[control]
  fastcall ctl_Px,rbx,CTL_THUMB
  mov    r12d,eax                                ; r12d = Knopf, r13d = Schiene
  fastcall ctl_Px,rbx,CTL_RAIL
  mov    r13d,eax
  fastcall ctl_ThumbLeft,rbx
  mov    esi,eax
  fastcall ctl_Middle,rbx,r13d
  mov    edi,eax
  mov    r14d,[rbx+WIDGET.rect.right]
  sub    r14d,[rbx+WIDGET.rect.left]
  fastcall ctl_Shape,rbx,[canvas],[rbx+WIDGET.rect.left],edi,r14d,r13d,CTL_RAIL,0,addr ctl_colors_rail
  mov    eax,r12d
  shr    eax,1
  add    eax,esi
  sub    eax,[rbx+WIDGET.rect.left]
  mov    r14d,eax                                ; bis zur Mitte des Knopfs
  fastcall ctl_Shape,rbx,[canvas],[rbx+WIDGET.rect.left],edi,r14d,r13d,CTL_RAIL,0,addr ctl_colors_accent
  fastcall ctl_Middle,rbx,r12d
  mov    edi,eax
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r12d,CTL_THUMB,0,addr ctl_colors_knob
  fastcall ctl_ShowFocus,rbx
  mov    r14d,eax
  test   eax,eax
  jnz    .focus
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r12d,CTL_THUMB,1,addr ctl_colors_line
  jmp    .core
.focus:
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r12d,CTL_THUMB,2,addr ctl_colors_text
.core:
  mov    eax,r12d
  shr    eax,2                                   ; der farbige Kern ist halb so groß
  add    esi,eax
  add    edi,eax
  add    eax,eax
  sub    r12d,eax
  fastcall ctl_Shape,rbx,[canvas],esi,edi,r12d,r12d,CTL_THUMB,0,addr ctl_colors_accent
  ret
endp

func ctl_ProgressDraw uses rbx rsi rdi, control:i, canvas:i
  mov    rbx,[control]
  mov    esi,[rbx+WIDGET.rect.right]
  sub    esi,[rbx+WIDGET.rect.left]
  mov    edi,[rbx+WIDGET.rect.bottom]
  sub    edi,[rbx+WIDGET.rect.top]
  lea    rdx,[ctl_colors_rail]
  cmp    [thm_contrast],0
  je     .rail
  lea    rdx,[ctl_colors_field]                  ; neben dem Balken wäre die Schiene dann nicht zu erkennen,
.rail:                                           ; sie bekommt dafür einen Rahmen
  fastcall ctl_Color,rbx,rdx
  fastcall ctl_Frame,rbx,[canvas],edi,GFX_FILL,eax
  cmp    [thm_contrast],0
  je     .part
  fastcall ctl_Px,rbx,1
  mov    [control],rax
  fastcall ctl_TextColor,rbx
  fastcall ctl_Frame,rbx,[canvas],edi,dword [control],eax
.part:
  ; Der farbige Teil ist dieselbe Form, beim Wert abgeschnitten. Den Clip stellt win_Paint wieder her
  fastcall ctl_Part,rbx,esi
  fastcall gfx_ClipIntersect,[canvas],[rbx+WIDGET.rect.left],[rbx+WIDGET.rect.top],eax,edi
  fastcall ctl_Color,rbx,addr ctl_colors_accent
  fastcall ctl_Frame,rbx,[canvas],edi,GFX_FILL,eax
  ret
endp

; Zeichnet die Box der Checkbox, die Schiene des Schalters oder den Kreis des Optionsfelds zwischen aus und an.
; Eingabe: wie bei ctl_Shape, zerstört: flüchtige Register
func ctl_ShapeFade uses rbx rsi, control:i, canvas:i, x:l, y:l, width:l, height:l, radius:l
  locals
    .paint GFXPAINT
  endl
  mov    rbx,[control]
  fastcall fad_Level,rbx
  mov    esi,eax
  fastcall fad_Blend,rbx,addr ctl_colors_fill,addr ctl_colors_accent,esi
  mov    r10d,eax
  fastcall ctl_Fill,rbx,[canvas],[x],[y],[width],[height],[radius],r10d
  fastcall fad_Blend,rbx,addr ctl_colors_mark,addr ctl_colors_accent,esi
  mov    [.paint.type],GFX_SOLID
  mov    [.paint.color1],eax
  fastcall ctl_Px,rbx,1
  mov    esi,eax
  fastcall ctl_Px,rbx,[radius]
  mov    r10d,eax
  fastcall gfx_Shape,[canvas],[x],[y],[width],[height],r10d,esi,addr .paint
  ret
endp

; Zeichnet eine Form in der Farbe des Zustands.
; Eingabe: x bis height in Pixeln, radius und line logisch, line = 0 füllt sie, colors = Tabelle
; Zerstört: flüchtige Register
func ctl_Shape uses rbx rsi rdi, control:i, canvas:i, x:l, y:l, width:l, height:l, radius:l,\
     line:l, colors:i
  locals
    .paint GFXPAINT
  endl
  mov    rbx,[control]
  fastcall ctl_Color,rbx,[colors]
  mov    [.paint.type],GFX_SOLID
  mov    [.paint.color1],eax
  fastcall ctl_Px,rbx,[radius]
  mov    esi,eax
  mov    edi,GFX_FILL
  cmp    [line],0
  je     .draw
  fastcall ctl_Px,rbx,[line]
  mov    edi,eax
.draw:
  fastcall gfx_Shape,[canvas],[x],[y],[width],[height],esi,edi,addr .paint
  ret
endp

; Zeichnet die ganze Fläche des Controls, radius und thickness in Pixeln.
; Zerstört: flüchtige Register
func ctl_Frame uses rbx, control:i, canvas:i, radius:l, thickness:l, color:l
  locals
    .paint GFXPAINT
  endl
  mov    rbx,[control]
  mov    [.paint.type],GFX_SOLID
  mov    eax,[color]
  mov    [.paint.color1],eax
  mov    r9d,[rbx+WIDGET.rect.right]
  sub    r9d,[rbx+WIDGET.rect.left]
  mov    eax,[rbx+WIDGET.rect.bottom]
  sub    eax,[rbx+WIDGET.rect.top]
  fastcall gfx_Shape,[canvas],[rbx+WIDGET.rect.left],[rbx+WIDGET.rect.top],r9d,eax,\
           [radius],[thickness],addr .paint
  ret
endp

; Zeichnet ein Rechteck in einer Farbe, radius logisch. Zerstört: flüchtige Register
func ctl_Fill, control:i, canvas:i, x:l, y:l, width:l, height:l, radius:l, color:l
  locals
    .paint GFXPAINT
  endl
  mov    [.paint.type],GFX_SOLID
  mov    eax,[color]
  mov    [.paint.color1],eax
  fastcall ctl_Px,rcx,[radius]
  mov    r10d,eax
  fastcall gfx_Shape,[canvas],[x],[y],[width],[height],r10d,GFX_FILL,addr .paint
  ret
endp

; Zeichnet Fläche und Rahmen von Textfeld und Liste.
; Eingabe: locked = 1: Fläche wie gesperrt, zerstört: flüchtige Register
func ctl_DrawField uses rbx rsi rdi, control:i, canvas:i, locked:l
  mov    rbx,[control]
  fastcall ctl_Px,rbx,4
  mov    edi,eax
  fastcall ctl_Color,rbx,addr ctl_colors_field
  cmp    [locked],0
  je     .background
  mov    eax,[ctl_colors_field+CTL_DISABLED*4]
.background:
  fastcall ctl_Frame,rbx,[canvas],edi,GFX_FILL,eax
  fastcall ctl_Color,rbx,addr ctl_colors_mark
  mov    edx,1
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .border
  mov    eax,[ctl_colors_accent]
  mov    edx,2
.border:
  mov    esi,eax
  fastcall ctl_Px,rbx,edx
  fastcall ctl_Frame,rbx,[canvas],edi,eax,esi
  ret
endp

; Zeichnet die Beschriftung. Fehlt der Speicher dafür, bleibt sie dieses Mal weg.
; Zerstört: flüchtige Register
func ctl_DrawText uses rbx rsi rdi, control:i, canvas:i
  mov    rbx,[control]
  fastcall ctl_Layout,rbx
  mov    rsi,rax
  test   rax,rax
  jz     .done
  mov    rax,[rbx+OBJECT.class]
  fastcall ctl_Px,rbx,[rax+CTLCLASS.left]
  mov    edi,eax
  add    edi,[rbx+WIDGET.rect.left]
  fastcall ctl_IconRoom,rbx
  add    edi,eax
  fastcall ctl_TextColor,rbx
  mov    [control],rax
  fastcall txt_Draw,[canvas],rsi,edi,[rbx+WIDGET.rect.top],eax
  mov    rax,[rbx+WIDGET.view]
  cmp    [rax+VIEW.letters],0
  je     .done
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LETTER
  jz     .done
  fastcall mnu_DrawMark,rbx,[canvas],edi,dword [control]
.done:
  ret
endp

; Zeichnet das Bild eines Buttons: vor dem Text, beide zusammen mittig, oder allein.
; Zerstört: flüchtige Register
func ctl_DrawIcon uses rbx rsi rdi r12, control:i, canvas:i
  locals
    .size TXTSIZE
  endl
  mov    rbx,[control]
  cmp    [rbx+CONTROL.picture],0
  je     .done
  mov    esi,[rbx+WIDGET.rect.right]
  sub    esi,[rbx+WIDGET.rect.left]
  mov    rax,[rbx+CONTROL.text]
  cmp    word [rax],0
  je     .alone
  fastcall ctl_Layout,rbx                        ; die Fläche für den Text ist so breit wie der Rest
  test   rax,rax
  jz     .done
  fastcall txt_Measure,rax,addr .size
  test   eax,eax
  jz     .done
  mov    rax,[rbx+OBJECT.class]
  fastcall ctl_Px,rbx,[rax+CTLCLASS.left]
  mov    edi,eax
  mov    rax,[rbx+OBJECT.class]
  fastcall ctl_Px,rbx,[rax+CTLCLASS.right]
  sub    esi,eax
  sub    esi,edi
  fastcall ctl_IconRoom,rbx
  sub    esi,eax
  sub    esi,[.size.width]
  mov    eax,0
  cmovs  esi,eax
  shr    esi,1
  add    edi,esi
  add    edi,[rbx+WIDGET.rect.left]
  fastcall ctl_Px,rbx,CTL_ICON
  mov    r12d,eax
  jmp    .draw
.alone:
  mov    r12d,[rbx+WIDGET.rect.bottom]
  sub    r12d,[rbx+WIDGET.rect.top]
  cmp    r12d,esi
  cmovg  r12d,esi
  fastcall ctl_Px,rbx,2*CTL_ICON_GAP
  sub    r12d,eax
  mov    edi,esi
  sub    edi,r12d
  sar    edi,1
  add    edi,[rbx+WIDGET.rect.left]
.draw:
  fastcall ctl_Middle,rbx,r12d
  fastcall ctl_DrawPicture,rbx,[canvas],edi,eax,r12d,r12d
.done:
  ret
endp

; Zeichnet das Bild in ein Rechteck, gesperrt nur schwach. Zerstört: flüchtige Register
func ctl_DrawPicture uses rbx, control:i, canvas:i, x:l, y:l, width:l, height:l
  mov    rbx,[control]
  cmp    [rbx+CONTROL.picture],0
  je     .done
  mov    r10d,CTL_FADED
  mov    r11d,[ctl_colors_text]
  test   [rbx+WIDGET.flags],WGT_ENABLED
  jz     .draw
  fastcall ctl_Plain,rbx,addr ctl_colors_text    ; ohne Übergang, sonst entstünde das Bild bei jedem Schritt neu
  mov    r11d,eax
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_ITEM
  jz     .full
  fastcall ctl_TextColor,rbx
  mov    r11d,eax
.full:
  mov    r10d,255
.draw:
  lea    rcx,[rbx+CONTROL.raster]
  fastcall pic_Draw,rcx,[rbx+CONTROL.picture],[canvas],[x],[y],[width],[height],r11d,r10d
.done:
  ret
endp

; Zeichnet den Fokusrahmen um das ganze Control, wenn er zu sehen sein soll.
; Zerstört: flüchtige Register
func ctl_DrawFocus uses rbx rsi, control:i, canvas:i
  mov    rbx,[control]
  fastcall ctl_ShowFocus,rbx
  test   eax,eax
  jz     .done
  fastcall ctl_Px,rbx,4
  mov    esi,eax
  fastcall ctl_Px,rbx,2
  fastcall ctl_Frame,rbx,[canvas],esi,eax,[ctl_colors_text]
.done:
  ret
endp

; Wie unter Windows üblich ist der Fokus nur zu sehen, wenn zuletzt die Tastatur benutzt wurde.
; Ausgabe: eax = 1 oder 0, zerstört: rcx
func ctl_ShowFocus, control:i
  xor    eax,eax
  test   [rcx+WIDGET.flags],WGT_FOCUSED
  jz     .done
  mov    rcx,[rcx+WIDGET.view]
  mov    eax,[rcx+VIEW.cues]
.done:
  ret
endp

; Obere Kante für etwas, das senkrecht mittig stehen soll.
; Eingabe: height in Pixeln, Ausgabe: eax in Pixeln der View, zerstört: nichts weiter
func ctl_Middle, control:i, height:l
  mov    eax,[rcx+WIDGET.rect.bottom]
  sub    eax,[rcx+WIDGET.rect.top]
  sub    eax,edx
  sar    eax,1
  add    eax,[rcx+WIDGET.rect.top]
  ret
endp

; Farbe der Beschriftung und einfarbiger Bilder. Ausgabe: eax, zerstört: rcx, rdx, r8
func ctl_TextColor, control:i
  lea    rdx,[ctl_colors_text]
  mov    rax,[rcx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_ITEM
  jz     .color
  lea    rax,[ctl_colors_item_text]
  test   [rcx+WIDGET.flags],WGT_HOVER
  cmovnz rdx,rax
.color:
  fastcall ctl_Color,rcx,rdx
  ret
endp

; Farbe für den Zustand des Controls, mitten in einem Übergang eine Mischung.
; Eingabe: colors = vier Farben, Ausgabe: eax, zerstört: rcx, rdx, r8
func ctl_Color, control:i, colors:i
  cmp    [rcx+CONTROL.fade],0
  jne    .fading
  fastcall ctl_Plain,rcx,rdx
  ret
.fading:
  fastcall fad_Color,rcx,rdx
  ret
endp

; Wie ctl_Color, aber ohne Übergang
func ctl_Plain, control:i, colors:i
  fastcall ctl_State,rcx
  mov    eax,[rdx+rax*4]
  ret
endp

; Ausgabe: eax = CTL_NORMAL bis CTL_DISABLED, zerstört: r8
func ctl_State, control:i
  mov    r8d,[rcx+WIDGET.flags]
  mov    eax,CTL_DISABLED
  test   r8d,WGT_ENABLED
  jz     .done
  mov    eax,CTL_PRESSED
  cmp    [rcx+CONTROL.key],0
  jne    .done
  and    r8d,WGT_HOVER+WGT_PRESSED
  cmp    r8d,WGT_HOVER+WGT_PRESSED
  je     .done
  mov    eax,CTL_HOVER
  test   r8d,r8d                                 ; auch gedrückt und aus dem Control gezogen
  jnz    .done
  xor    eax,eax
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

; Zeichnen, Eingaben, Freigabe, Mauszeiger, Eigenschaften, Flags, Textabstand links und rechts, Größe,
; Rolle und Muster für Screenreader
ctl_label    CTLCLASS <<wgt_Destroy>,ctl_LabelDraw,drg_StillEvent,ctl_Free,0>,CTL_FONT+CTL_STATE+CTL_TEXT+CTL_LETTER,WGT_PASSIVE,0,0,\
                      sizeof.CONTROL,UIA_TextControlTypeId,0
ctl_button   CTLCLASS <<wgt_Destroy>,ctl_ButtonDraw,ctl_PressEvent,ctl_Free,0>,CTL_FONT+CTL_STATE+CTL_TEXT+CTL_PICTURE+CTL_LETTER+\
                      CTL_FADE,WGT_FOCUSABLE,8,8,sizeof.CONTROL,UIA_ButtonControlTypeId,ACC_INVOKE
ctl_image    CTLCLASS <<wgt_Destroy>,ctl_ImageDraw,drg_StillEvent,ctl_Free,0>,CTL_STATE+CTL_PICTURE,\
                      WGT_PASSIVE,0,0,sizeof.CONTROL,UIA_ImageControlTypeId,0
ctl_checkbox CTLCLASS <<wgt_Destroy>,ctl_CheckboxDraw,ctl_PressEvent,ctl_Free,0>,CTL_FONT+CTL_STATE+CTL_TEXT+CTL_VALUE+CTL_LETTER+\
                      CTL_FADE+CTL_GLIDE,WGT_FOCUSABLE,CTL_INSET+CTL_BOX+8,CTL_INSET,sizeof.CONTROL,UIA_CheckBoxControlTypeId,\
                      ACC_TOGGLE
ctl_switch   CTLCLASS <<wgt_Destroy>,ctl_SwitchDraw,ctl_PressEvent,ctl_Free,0>,CTL_FONT+CTL_STATE+CTL_TEXT+CTL_VALUE+CTL_LETTER+\
                      CTL_FADE+CTL_GLIDE,WGT_FOCUSABLE,CTL_INSET+CTL_TRACK+8,CTL_INSET,sizeof.CONTROL,UIA_ButtonControlTypeId,\
                      ACC_TOGGLE
ctl_slider   CTLCLASS <<wgt_Destroy>,ctl_SliderDraw,ctl_SliderEvent,ctl_Free,0>,CTL_STATE+CTL_VALUE+CTL_RANGE+CTL_FADE,\
                      WGT_FOCUSABLE,0,0,sizeof.CONTROL,UIA_SliderControlTypeId,ACC_RANGE
ctl_progress CTLCLASS <<wgt_Destroy>,ctl_ProgressDraw,ctl_PassiveEvent,ctl_Free,0>,CTL_STATE+CTL_VALUE+CTL_RANGE+\
                      CTL_FADE+CTL_GLIDE,WGT_PASSIVE,0,0,sizeof.CONTROL,UIA_ProgressBarControlTypeId,ACC_RANGE

; Farben 0xAARRGGBB: normal, Maus darüber, gedrückt, gesperrt. Die Werte setzt thm_Apply
ctl_palette:
ctl_colors_fill     rd 4                         ; Flächen
ctl_colors_line     rd 4                         ; Rahmen von Button und Knopf
ctl_colors_mark     rd 4                         ; Rahmen von Box und Schalter
ctl_colors_text     rd 4
ctl_colors_accent   rd 4
ctl_colors_rail     rd 4                         ; Schiene, Fortschrittsbalken
ctl_colors_knob     rd 4
ctl_colors_field    rd 4                         ; Textfeld
ctl_colors_on_accent rd 4                        ; Haken der Checkbox, ausgewählter Text
ctl_colors_row      rd 4                         ; Zeile einer Liste: unter der Maus, gewählt, gewählt und gesperrt
ctl_colors_row_text rd 4
ctl_colors_item     rd 4                         ; markierter Eintrag eines Menüs
ctl_colors_item_text rd 4
ctl_color_stripe    rd 1                         ; Strich vor der gewählten Zeile
ctl_color_ground    rd 1                         ; Hintergrund der Views
assert $-ctl_palette = CTL_COLORS*4

ctl_dpi       dd 9600.0                          ; WIN_DPI
assert WIN_DPI = 9600
ctl_font_name du 'Segoe UI',0
ctl_mark_font du 'Segoe UI Symbol',0
ctl_mark_text du '✓',0
ctl_chevron_font du 'Segoe MDL2 Assets',0         ; gehört zu Windows 10 und 11
ctl_chevron_text dw 0E70Dh,0
ctl_side_text dw 0E76Ch,0
ctl_cross_text dw 0E711h,0
}
