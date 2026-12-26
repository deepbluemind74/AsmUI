; gfx/path.inc - Pfade: beliebige Flächen und Konturen mit geglätteten Kanten
;
; Ablauf: pth_Begin, pth_Flatten, dann je Farbe pth_FillEdges oder pth_StrokeEdges und pth_Render,
; am Ende pth_End.
;
;   - pth_Flatten macht aus Linien und Kurven Punkte, noch im Koordinatensystem des Pfads.
;   - pth_FillEdges und pth_StrokeEdges rechnen sie in 1/256 Pixel um und legen Kanten an. Eine
;     Kontur ist die Vereinigung einfacher Teile (Rechtecke, Ecken, Kreise), die alle denselben
;     Umlaufsinn haben. Überlappungen stören deshalb nicht.
;   - Soll die Kontur gestrichelt sein, macht pth_Dash vor pth_StrokeEdges aus jedem Strich einen eigenen
;     Teilpfad, pth_Undash holt danach den ganzen Pfad zurück.
;   - pth_Render teilt jede Zeile in 16 Unterzeilen, wie gfx_EdgeRow. Je Unterzeile werden die
;     Schnittpunkte sortiert und die Deckung waagerecht auf 1/256 Pixel genau gezählt. Meistens stimmt die
;     Reihenfolge noch fast, dann genügt Einfügen. Kreuzen sich Tausende Kanten, wie bei einer dicken Linie aus
;     lauter runden Punkten, wird nach Ziffern sortiert, sonst stiege der Aufwand mit dem Quadrat.
;
; Alle Zahlen dürfen beliebig sein, auch unendlich oder NaN: Vor der Umrechnung in ganze Zahlen
; werden sie begrenzt. MINPS liefert bei NaN den zweiten Operanden, also die Grenze.

PTH_SUBLINES = 16                                ; je Pixelzeile
PTH_PIECES   = 256                               ; höchstens so viele Strecken je Kurve
PTH_RIGHT    = 1 shl 29                          ; größte Koordinate in 1/256 Pixel

PTH_NONZERO  = -1                                ; Füllregel, zugleich Maske für die Windungszahl
PTH_EVENODD  = 1

; Kommandos eines Pfads und die Punkte, die sie verbrauchen
PTH_MOVE  = 0                                    ; 1
PTH_LINE  = 1                                    ; 1
PTH_CUBIC = 2                                    ; 3
PTH_CLOSE = 3                                    ; 0

PTH_BUTT   = 0                                   ; Enden
PTH_ROUND  = 1
PTH_SQUARE = 2
PTH_MITER  = 0                                   ; Ecken, PTH_ROUND gibt es auch hier
PTH_BEVEL  = 2
PTH_AUTO   = 3                                   ; innerhalb einer Kurve: rund, wenn man es sähe

; PTHPOINT.flags
PTH_START  = 1                                   ; hier beginnt ein Teilpfad
PTH_CLOSED = 2                                   ; nur mit PTH_START: er ist geschlossen
PTH_SMOOTH = 4                                   ; Zwischenpunkt einer Kurve
PTH_TANGENT = 8                                  ; nur von pth_Dash: kein Punkt, sondern eine Richtung mit Länge 1.
                                                 ; Der Strich geht dort weiter, aber zu kurz, um sie zu berechnen

PTH_DASHES = 65536                               ; höchstens so viele Striche und Lücken, sonst durchgezogen

struct PTHPOINT
  x     dd ?
  y     dd ?
  flags dd ?
        dd ?
ends

struct PTHEDGE
  x       dq ?                                   ; Schnittpunkt mit der nächsten Unterzeile, 32.32
  step    dq ?                                   ; Änderung je Unterzeile
  last    dd ?                                   ; erste Unterzeile, die sie nicht mehr schneidet
  winding dd ?                                   ; 1 oder -1
  next    dd ?                                   ; Nummer der nächsten Kante im selben Fach + 1
  key     dd ?                                   ; erst die erste Unterzeile, dann x ab Clip-Rand
ends

struct PTHLIST
  data     dq ?
  count    dd ?
  capacity dd ?
ends

struct PTH
  matrix rd 8                                    ; a b c d, e f 0 0: x' = a*x + c*y + e in 1/256 Pixel
  canvas dq ?
  points PTHLIST
  whole  PTHLIST                                 ; nach pth_Dash: die Punkte des ganzen Pfads
  edges  PTHLIST
  left   dd ?                                    ; Clip
  top    dd ?
  right  dd ?
  bottom dd ?
  failed dd ?                                    ; 1 = der Speicher hat nicht gereicht
  fine   dd ?                                    ; 1 = Kurven sechsmal so fein zerlegen, setzt der Aufrufer
ends

struct PTHSTROKE
  half  dd ?                                     ; halbe Breite im Koordinatensystem des Pfads, > 0
  miter dd ?                                     ; längste Spitze im Verhältnis zur Breite
  cap   dd ?
  join  dd ?
ends

; Muster einer gestrichelten Linie im Koordinatensystem des Pfads. Es beginnt in jedem Teilpfad von vorn
struct PTHDASH
  lengths dq ?                                   ; count FLOAT >= 0, abwechselnd Strich und Lücke
  count   dd ?                                   ; gerade, 0 = durchgezogen
  offset  dd ?                                   ; so weit ist das Muster am Anfang schon, >= 0
  path    dd ?                                   ; > 0: lengths und offset zählen so, als wäre der Pfad so lang
          dd ?
ends

PTH_SOLID  = 0
PTH_LINEAR = 1                                   ; Farbe an der Stelle x im Verlauf
PTH_RADIAL = 2                                   ; Farbe im Abstand vom Nullpunkt des Verlaufs

struct PTHPAINT
  type   dd ?
  color  dd ?
  colors dq ?                                    ; 256 Farben für die Stellen 0 bis 1
  matrix rd 6                                    ; Pixel der Zeichenfläche -> Verlauf
ends

; Was für alle Teile einer Kontur gleich ist
struct PTHCONTEXT
  pth    dq ?
  half   dd ?
  miter  dd ?
  cap    dd ?
  join   dd ?
  cosine dd ?                                    ; Drehung um eine Ecke des Vielecks, das den Kreis ersetzt
  sine   dd ?
  sides  dd ?
  flat   dd ?                                    ; ab diesem Kosinus sieht man keine Ecke
ends

; Bereitet das Zeichnen auf eine Zeichenfläche vor, der Clip ist ihrer. Die Matrix setzt der
; Aufrufer. Zerstört: flüchtige Register
func pth_Begin uses rdi, pth:i, canvas:i
  mov    rdi,rcx
  xor    eax,eax
  mov    ecx,sizeof.PTH/8
  rep    stosq
  mov    rcx,[pth]
  mov    rdx,[canvas]
  mov    [rcx+PTH.canvas],rdx
  mov    eax,[rdx+GFXCANVAS.clip_left]
  mov    [rcx+PTH.left],eax
  mov    eax,[rdx+GFXCANVAS.clip_top]
  mov    [rcx+PTH.top],eax
  mov    eax,[rdx+GFXCANVAS.clip_right]
  mov    [rcx+PTH.right],eax
  mov    eax,[rdx+GFXCANVAS.clip_bottom]
  mov    [rcx+PTH.bottom],eax
  ret
endp

; Gibt den Speicher frei. Zerstört: flüchtige Register
func pth_End uses rbx, pth:i
  mov    rbx,[pth]
  fastcall mem_Free,[rbx+PTH.points.data]
  fastcall mem_Free,[rbx+PTH.whole.data]
  fastcall mem_Free,[rbx+PTH.edges.data]
  mov    [rbx+PTH.points.data],0
  mov    [rbx+PTH.whole.data],0
  mov    [rbx+PTH.edges.data],0
  ret
endp

; Platz für einen weiteren Eintrag, der Zähler ist danach erhöht.
; Eingabe: list = PTHLIST im PTH, shift = Größe eines Eintrags als Zweierpotenz
; Ausgabe: rax = Zeiger auf den Eintrag, bei Fehler 0, zerstört: flüchtige Register
func pth_Append uses rbx rsi rdi, pth:i, list:i, shift:l
  mov    eax,[rdx+PTHLIST.count]
  cmp    eax,[rdx+PTHLIST.capacity]
  jae    .grow
.append:
  inc    [rdx+PTHLIST.count]
  mov    ecx,[shift]
  shl    rax,cl
  add    rax,[rdx+PTHLIST.data]
  ret
.grow:
  mov    rbx,rdx
  add    eax,eax
  mov    ecx,64
  cmovz  eax,ecx
  test   eax,0F0000000h                          ; mehr als 268 Millionen gibt es nicht
  jnz    .failed
  mov    edi,eax
  mov    ecx,[shift]
  shl    rax,cl
  fastcall mem_Alloc,rax
  test   rax,rax
  jz     .failed
  mov    [rbx+PTHLIST.capacity],edi
  mov    rsi,[rbx+PTHLIST.data]
  mov    [rbx+PTHLIST.data],rax
  mov    rdi,rax
  mov    eax,[rbx+PTHLIST.count]
  mov    ecx,[shift]
  shl    rax,cl
  mov    rcx,rax
  shr    rcx,3
  mov    rdx,rsi
  rep    movsq
  fastcall mem_Free,rdx
  mov    rdx,rbx
  mov    eax,[rdx+PTHLIST.count]
  jmp    .append
.failed:
  mov    rcx,[pth]
  mov    [rcx+PTH.failed],1
  xor    eax,eax
  ret
endp

; Hängt einen Punkt an. Eingabe: xy = zwei FLOAT, zerstört: flüchtige Register
func pth_AddPoint, pth:i, xy:i, flags:l
  lea    rdx,[rcx+PTH.points]
  fastcall pth_Append,rcx,rdx,4
  test   rax,rax
  jz     .done
  mov    rdx,[xy]
  mov    qword [rax+PTHPOINT.x],rdx
  mov    edx,[flags]
  mov    [rax+PTHPOINT.flags],edx
.done:
  ret
endp

; Zerlegt einen Pfad in Punkte. Kurven weichen höchstens 1/16 Pixel ab.
; Eingabe: commands = count Bytes PTH_..., points = FLOAT-Paare. Das erste Kommando muss PTH_MOVE
;          sein, und die Punkte müssen reichen
; Zerstört: flüchtige Register
func pth_Flatten uses rbx rsi rdi r12 r13 r14 xmm6 xmm7 xmm8 xmm9 xmm10 xmm11, \
     pth:i, commands:i, count:l, points:i
  ; r13 = Punkt, an dem der Teilpfad beginnt, r14 = letzter Punkt. ebx zählt die Teile einer Kurve
  ; r12d = 0: Anfang steht schon in der Liste, 1: noch nicht, 2: ebenso, gerade geschlossen
  locals
    .start dd ?                                  ; Nummer des ersten Punkts in der Liste
    .step  dd ?
  endl
  mov    rsi,rdx
  mov    rdi,r9
  mov    [rcx+PTH.points.count],0
  mov    r12d,2
  xor    r13d,r13d
  xor    r14d,r14d
  mov    [.start],0
.command:
  dec    [count]
  js     .done
  movzx  eax,byte [rsi]
  inc    rsi
  cmp    eax,PTH_MOVE
  je     .move
  cmp    eax,PTH_CLOSE
  jne    .draw
  cmp    r12d,2
  je     .command                                ; zweimal geschlossen
.draw:
  test   r12d,r12d
  jz     .started
  mov    rcx,[pth]
  mov    edx,[rcx+PTH.points.count]
  mov    [.start],edx
  xor    r12d,r12d
  fastcall pth_AddPoint,rcx,r13,PTH_START
  mov    r14,r13
.started:
  movzx  eax,byte [rsi-1]
  cmp    eax,PTH_LINE
  je     .line
  cmp    eax,PTH_CUBIC
  je     .cubic

  mov    rcx,[pth]                               ; schließen
  cmp    [rcx+PTH.failed],0
  jne    .done
  mov    edx,[.start]
  shl    rdx,4
  add    rdx,[rcx+PTH.points.data]
  or     [rdx+PTHPOINT.flags],PTH_CLOSED
  mov    r14,r13
  mov    r12d,2
  jmp    .command

.move:
  mov    r13,[rdi]
  add    rdi,8
  mov    r12d,1
  jmp    .command

.line:
  mov    r14,[rdi]
  add    rdi,8
  fastcall pth_AddPoint,[pth],r14,0
  jmp    .command

  ; Kurve als Polynom: p(t) = ((xmm9*t + xmm8)*t + xmm7)*t + xmm6
.cubic:
  movq   xmm6,r14                                ; p0
  movq   xmm0,[rdi]                              ; p1
  movq   xmm1,[rdi+8]                            ; p2
  movq   xmm2,[rdi+16]                           ; p3
  movaps xmm3,xmm0
  subps  xmm3,xmm6                               ; p1 - p0
  movaps xmm4,xmm1
  subps  xmm4,xmm0                               ; p2 - p1
  movaps xmm5,xmm2
  subps  xmm5,xmm1                               ; p3 - p2
  movaps xmm8,xmm4
  subps  xmm8,xmm3                               ; p0 - 2*p1 + p2
  movaps xmm11,xmm5
  subps  xmm11,xmm4                              ; p1 - 2*p2 + p3
  movaps xmm9,xmm11
  subps  xmm9,xmm8
  movaps xmm10,dqword [pth_three]
  movaps xmm7,xmm3
  mulps  xmm7,xmm10

  ; Die größere der beiden zweiten Differenzen, in 1/256 Pixel gemessen, bestimmt die Zahl der Teile:
  ; n = Wurzel(3/4 * Differenz / Abweichung), also n^4 = (3/4 / 16)^2 * Quadrat der Länge
  mov    rcx,[pth]
  movq   xmm0,qword [rcx+PTH.matrix]
  movq   xmm1,qword [rcx+PTH.matrix+8]
  pshufd xmm2,xmm8,0
  pshufd xmm3,xmm8,055h
  mulps  xmm2,xmm0
  mulps  xmm3,xmm1
  addps  xmm2,xmm3
  mulps  xmm2,xmm2
  pshufd xmm3,xmm2,055h
  addss  xmm2,xmm3
  pshufd xmm4,xmm11,0
  pshufd xmm5,xmm11,055h
  mulps  xmm4,xmm0
  mulps  xmm5,xmm1
  addps  xmm4,xmm5
  mulps  xmm4,xmm4
  pshufd xmm5,xmm4,055h
  addss  xmm4,xmm5
  maxss  xmm2,xmm4
  mulss  xmm2,[pth_flatness]
  sqrtss xmm2,xmm2
  sqrtss xmm2,xmm2
  cmp    [rcx+PTH.fine],0
  je     .counted
  mulss  xmm2,[pth_fine]                         ; jeder Strich steht quer zu seinem Stück der Kurve, also muss
.counted:                                        ; auch dessen Richtung stimmen und nicht nur seine Lage
  minss  xmm2,[pth_pieces]
  cvttss2si ebx,xmm2
  inc    ebx
  mulps  xmm8,xmm10
  mov    r14,[rdi+16]
  add    rdi,24
  mov    [.step],1
.piece:
  mov    eax,[.step]
  cmp    eax,ebx
  jae    .last_piece
  inc    [.step]
  cvtsi2ss xmm0,eax
  cvtsi2ss xmm1,ebx
  divss  xmm0,xmm1
  pshufd xmm0,xmm0,0
  movaps xmm1,xmm9
  mulps  xmm1,xmm0
  addps  xmm1,xmm8
  mulps  xmm1,xmm0
  addps  xmm1,xmm7
  mulps  xmm1,xmm0
  addps  xmm1,xmm6
  movq   rdx,xmm1
  fastcall pth_AddPoint,[pth],rdx,PTH_SMOOTH
  jmp    .piece
.last_piece:
  fastcall pth_AddPoint,[pth],r14,0
  jmp    .command
.done:
  ret
endp

; Rechnet einen Punkt in 1/256 Pixel um.
; Eingabe: xy = zwei FLOAT, Ausgabe: rax = x und darüber y als LONG, zerstört: xmm0-xmm2
func pth_Map, pth:i, xy:i
  movq   xmm0,rdx
  pshufd xmm1,xmm0,055h
  pshufd xmm0,xmm0,0
  movq   xmm2,qword [rcx+PTH.matrix]
  mulps  xmm0,xmm2
  movq   xmm2,qword [rcx+PTH.matrix+8]
  mulps  xmm1,xmm2
  addps  xmm0,xmm1
  movq   xmm2,qword [rcx+PTH.matrix+16]
  addps  xmm0,xmm2
  minps  xmm0,dqword [pth_largest]
  maxps  xmm0,dqword [pth_smallest]
  cvtps2dq xmm0,xmm0
  movq   rax,xmm0
  ret
endp

; Legt eine Kante an. Waagerechte und solche, die im Clip nichts ändern, fallen weg.
; Eingabe: p0 und p1 wie von pth_Map, zerstört: flüchtige Register
func pth_AddEdge uses rbx rsi rdi r12, pth:i, p0:i, p1:i
  locals
    .last    dd ?
    .winding dd ?
  endl
  ; r8 = x0, r9 = y0, r10 = x1, r11 = y1, rsi = erste Unterzeile, rdi = Clip oben in 1/256
  mov    rbx,rcx
  movsxd r10,r8d
  mov    r11,r8
  sar    r11,32
  movsxd r8,edx
  mov    r9,rdx
  sar    r9,32
  mov    [.winding],1
  cmp    r9,r11
  je     .done
  jl     .down
  xchg   r8,r10
  xchg   r9,r11
  mov    [.winding],-1
.down:
  movsxd rax,[rbx+PTH.right]
  shl    rax,8
  cmp    r8,rax
  jl     .in_sight
  cmp    r10,rax
  jge    .done                                   ; rechts vom Clip: ändert links davon nichts
.in_sight:
  movsxd rdi,[rbx+PTH.top]
  movsxd rcx,[rbx+PTH.bottom]
  sub    rcx,rdi
  shl    rcx,4
  shl    rdi,8
  lea    rsi,[r9+7]                              ; Unterzeile k liegt bei k*16+8
  sub    rsi,rdi
  sar    rsi,4
  lea    rax,[r11+7]
  sub    rax,rdi
  sar    rax,4
  cmp    rax,rcx
  cmovg  rax,rcx
  mov    [.last],eax
  xor    ecx,ecx
  test   rsi,rsi
  cmovs  rsi,rcx
  cmp    rsi,rax
  jge    .done

  mov    rax,r10
  sub    rax,r8
  shl    rax,32
  mov    rcx,r11
  sub    rcx,r9
  cqo
  idiv   rcx                                     ; Steigung 32.32 je 1/256 Pixel
  mov    r12,rax
  mov    rcx,rsi
  shl    rcx,4
  lea    rcx,[rcx+rdi+8]
  sub    rcx,r9
  imul   rcx,rax
  shl    r8,32
  lea    rdi,[r8+rcx]
  shl    r12,4
  lea    rdx,[rbx+PTH.edges]
  fastcall pth_Append,rbx,rdx,5
  test   rax,rax
  jz     .done
  mov    [rax+PTHEDGE.x],rdi
  mov    [rax+PTHEDGE.step],r12
  mov    [rax+PTHEDGE.key],esi
  mov    ecx,[.last]
  mov    [rax+PTHEDGE.last],ecx
  mov    ecx,[.winding]
  mov    [rax+PTHEDGE.winding],ecx
.done:
  ret
endp

; Kanten der Fläche. Offene Teilpfade schließt eine gerade Linie. Zerstört: flüchtige Register
func pth_FillEdges uses rbx rsi rdi r12 r13, pth:i
  mov    rbx,[pth]
  mov    [rbx+PTH.edges.count],0
  mov    rsi,[rbx+PTH.points.data]
  mov    edi,[rbx+PTH.points.count]
  xor    r12d,r12d                               ; r12 = Anfang des Teilpfads, r13 = letzter Punkt
  xor    r13d,r13d
.point:
  dec    edi
  js     .last
  fastcall pth_Map,rbx,qword [rsi+PTHPOINT.x]
  test   [rsi+PTHPOINT.flags],PTH_START
  jnz    .start
  mov    rdx,r13
  mov    r13,rax
  fastcall pth_AddEdge,rbx,rdx,rax
  jmp    .next
.start:
  mov    rdx,r13
  mov    r8,r12
  mov    r12,rax
  mov    r13,rax
  fastcall pth_AddEdge,rbx,rdx,r8
.next:
  add    rsi,sizeof.PTHPOINT
  jmp    .point
.last:
  fastcall pth_AddEdge,rbx,r13,r12
  ret
endp

; Länge eines Teilpfads, geschlossen mit der Strecke zurück zum Anfang.
; Eingabe: point = sein erster PTHPOINT, limit = Ende der Liste
; Ausgabe: xmm0 = Länge als double, rax = erster Punkt des nächsten Teilpfads oder limit, zerstört: xmm1-xmm3
func pth_Length, point:i, limit:i
  macro pth_distance                             ; von xmm2 nach xmm3
  { subpd  xmm2,xmm3
     mulpd  xmm2,xmm2
     pshufd xmm1,xmm2,0EEh
     addsd  xmm1,xmm2
     sqrtsd xmm1,xmm1
     addsd  xmm0,xmm1 }
  xorps  xmm0,xmm0
  mov    rax,rcx
  cvtps2pd xmm3,qword [rcx+PTHPOINT.x]
.next:
  add    rax,sizeof.PTHPOINT
  cmp    rax,rdx
  jae    .end
  test   [rax+PTHPOINT.flags],PTH_START
  jnz    .end
  movaps xmm2,xmm3
  cvtps2pd xmm3,qword [rax+PTHPOINT.x]
  pth_distance
  jmp    .next
.end:
  test   [rcx+PTHPOINT.flags],PTH_CLOSED
  jz     .done
  cvtps2pd xmm2,qword [rcx+PTHPOINT.x]
  pth_distance
.done:
  ret
endp

; Tauscht die Punkte mit den beiseitegelegten. Zerstört: xmm0, xmm1
func pth_Swap, pth:i
  movups xmm0,dqword [rcx+PTH.points]
  movups xmm1,dqword [rcx+PTH.whole]
  movups dqword [rcx+PTH.points],xmm1
  movups dqword [rcx+PTH.whole],xmm0
  ret
endp

; Holt nach pth_Dash die Punkte des ganzen Pfads zurück. Zerstört: flüchtige Register
func pth_Undash, pth:i
  fastcall pth_Swap,rcx
  mov    rcx,[pth]
  mov    [rcx+PTH.whole.count],0
  ret
endp

; Zerlegt den Pfad in Striche, jeder wird ein offener Teilpfad. Liegt der Anfang eines geschlossenen Teilpfads
; mitten in einem Strich, geht dieser über ihn hinweg. Gerechnet wird in double, weil sich die Längen summieren.
;
; Beginnt oder endet ein Strich bis auf Rundungsfehler genau an einer Ecke, zählt er als genau dort: Sonst
; entschiede der Zufall, ob die Ecke mit zu sehen ist. Das letzte Stück vor oder erste nach einem Punkt kann so
; kurz sein, dass sich aus zwei FLOAT keine Richtung mehr ergibt, dann steht dort ein PTH_TANGENT.
;
; Eingabe: dash = PTHDASH, seine Längen >= 0 und endlich
; Ausgabe: eax = 1, danach braucht es pth_Undash; 0 = die Linie bleibt durchgezogen: das Muster hat keine Länge,
;          oder es wären mehr als PTH_DASHES Striche
; Zerstört: flüchtige Register
func pth_Dash uses rbx rsi rdi r12 r13 r14 r15 xmm6 xmm7 xmm8 xmm9 xmm10 xmm11 xmm12 xmm13 xmm14 xmm15, \
     pth:i, dash:i
  ; rsi = Punkt des ganzen Pfads, r12 = Ende der Liste, r13 = PTHDASH, edi = Stelle im Muster
  ; r14d = 0: Lücke, 1: Strich, 2: Strich, sein Anfang fehlt noch; r15d = Nummer seines ersten Punkts
  ; xmm6 = Maßstab des Musters, xmm7 = Rest von Strich oder Lücke, xmm8 = Weg bis zum Anfang der Strecke
  ; xmm9 = so nah gilt als genau, xmm10 = Anfang der Strecke, xmm11 = ihre Richtung, xmm12 = ihre Länge
  ; xmm13 = Weg darauf, xmm14 = Weg seit dem letzten Punkt des Strichs, xmm15 = kürzester mit einer Richtung
  locals
    .rest   dq ?                                 ; edi und xmm7 am Anfang jedes Teilpfads
    .place  dd ?
    .flags  dd ?                                 ; vom Ende der Strecke
    .target dq ?                                 ; Ende der Strecke
    .part   dq ?                                 ; so viel von Strich oder Lücke liegt darauf
    .limit  dq ?                                 ; ab diesem Weg beginnt kein Strich mehr
    .start  dq ?                                 ; erster PTHPOINT des Teilpfads
    .next   dq ?                                 ; und der des nächsten
    .closed dd ?                                 ; PTH_CLOSED, 1 auf der schließenden Strecke, 0 = offen
    .whole  dd ?                                 ; 1 = bisher nur der Strich am Anfang
    .first  dd ?                                 ; Strich am Anfang: Nummer seines ersten Punkts
    .count  dd ?                                 ; und Zahl der Punkte, 0 = dort ist eine Lücke
  endl
  macro pth_along                                ; rdx = Punkt auf der Strecke
  { movaps xmm0,xmm13
     unpcklpd xmm0,xmm0
     mulpd  xmm0,xmm11
     addpd  xmm0,xmm10
     cvtpd2ps xmm0,xmm0
     movq   rdx,xmm0 }
  macro pth_begin_dash
  { pth_along
     mov    r15d,[rbx+PTH.points.count]
     mov    r14d,1
     xorps  xmm14,xmm14
     fastcall pth_AddPoint,rbx,rdx,PTH_START }
  macro pth_extend                               ; rdx = Punkt, r8d = seine flags
  { local ..far,..add
     comisd xmm14,xmm15
     jae    ..far
     cvtpd2ps xmm0,xmm11
     movq   rdx,xmm0
     or     r8d,PTH_TANGENT
     jmp    ..add
   ..far:
     xorps  xmm14,xmm14
   ..add:
     fastcall pth_AddPoint,rbx,rdx,r8d }
  macro pth_pattern target                       ; Länge an der Stelle edi
  { mov    rax,[r13+PTHDASH.lengths]
     cvtss2sd target,dword [rax+rdi*4]
     mulsd  target,xmm6 }

  mov    rbx,rcx
  mov    r13,rdx
  mov    rsi,[rbx+PTH.points.data]
  mov    r12d,[rbx+PTH.points.count]
  shl    r12,4
  jz     .solid
  add    r12,rsi
  xorps  xmm6,xmm6
  mov    rdi,rsi
.total:
  fastcall pth_Length,rdi,r12
  addsd  xmm6,xmm0
  mov    rdi,rax
  cmp    rdi,r12
  jb     .total
  movsd  xmm0,[pth_longest]
  comisd xmm0,xmm6
  jb     .solid                                  ; auch NaN
  xorps  xmm0,xmm0
  mov    rax,rsi
.largest:
  movq   xmm1,qword [rax+PTHPOINT.x]
  andps  xmm1,dqword [pth_absolute]
  maxps  xmm0,xmm1
  add    rax,sizeof.PTHPOINT
  cmp    rax,r12
  jb     .largest
  pshufd xmm1,xmm0,055h
  maxss  xmm0,xmm1
  cvtss2sd xmm15,xmm0
  mulsd  xmm15,[pth_near]

  xorps  xmm1,xmm1                               ; xmm1 = Länge des Musters
  mov    rax,[r13+PTHDASH.lengths]
  mov    ecx,[r13+PTHDASH.count]
  test   ecx,ecx
  jle    .solid
.period:
  cvtss2sd xmm2,dword [rax]
  addsd  xmm1,xmm2
  add    rax,4
  dec    ecx
  jnz    .period
  movaps xmm4,xmm6                               ; xmm4 = Länge des Pfads
  movsd  xmm6,[pth_same]
  cvtss2sd xmm0,[r13+PTHDASH.path]
  xorps  xmm2,xmm2
  comisd xmm0,xmm2
  jbe    .scaled
  movaps xmm6,xmm4
  divsd  xmm6,xmm0
.scaled:
  mulsd  xmm1,xmm6
  mulsd  xmm1,[pth_dashes]
  cvtsi2sd xmm2,[r13+PTHDASH.count]
  mulsd  xmm2,xmm4
  comisd xmm1,xmm2
  jb     .solid

  xor    edi,edi
  cvtss2sd xmm1,[r13+PTHDASH.offset]
  mulsd  xmm1,xmm6
.phase:
  pth_pattern xmm7
  comisd xmm1,xmm7
  jb     .phased
  ja     .pass
  test   edi,1
  jnz    .pass
  xorps  xmm2,xmm2                               ; ein Punkt genau am Anfang ist zu sehen
  comisd xmm7,xmm2
  je     .phased
.pass:
  subsd  xmm1,xmm7
  inc    edi
  cmp    edi,[r13+PTHDASH.count]
  jb     .phase
  xor    edi,edi                                 ; so weit nur durch Rundung
  xorps  xmm1,xmm1
  jmp    .phase
.phased:
  subsd  xmm7,xmm1
  movsd  [.rest],xmm7
  mov    [.place],edi
  fastcall pth_Swap,rbx
  mov    [rbx+PTH.points.count],0

.subpath:
  cmp    rsi,r12
  jae    .done
  cmp    [rbx+PTH.failed],0
  jne    .done
  mov    [.start],rsi
  fastcall pth_Length,rsi,r12
  mov    [.next],rax
  comisd xmm0,[pth_nothing]
  jbe    .copy                                   ; ohne Länge: nur die Enden sind zu sehen
  movaps xmm9,xmm0
  mulsd  xmm9,[pth_exact]
  subsd  xmm0,xmm9
  movsd  [.limit],xmm0
  mov    edi,[.place]
  movsd  xmm7,[.rest]
  mov    r14d,edi
  not    r14d
  and    r14d,1
  mov    [.whole],r14d
  add    r14d,r14d
  mov    [.count],0
  mov    eax,[rsi+PTHPOINT.flags]
  and    eax,PTH_CLOSED
  mov    [.closed],eax
  cvtps2pd xmm10,qword [rsi+PTHPOINT.x]
  xorps  xmm8,xmm8

.segment:
  add    rsi,sizeof.PTHPOINT
  cmp    rsi,[.next]
  jae    .back
  mov    rax,qword [rsi+PTHPOINT.x]
  mov    ecx,[rsi+PTHPOINT.flags]
  jmp    .measure
.back:
  cmp    [.closed],PTH_CLOSED
  jne    .end
  mov    [.closed],1
  mov    rax,[.start]
  mov    rax,qword [rax+PTHPOINT.x]
  xor    ecx,ecx
.measure:
  mov    [.target],rax
  mov    [.flags],ecx
  cvtps2pd xmm11,qword [.target]
  subpd  xmm11,xmm10
  movaps xmm0,xmm11
  mulpd  xmm0,xmm0
  pshufd xmm1,xmm0,0EEh
  addsd  xmm0,xmm1
  sqrtsd xmm12,xmm0
  comisd xmm12,[pth_nothing]
  ja     .long
  cmp    r14d,1                                  ; eine Ecke bleibt eine, wie bei .skipped in pth_StrokeEdges
  jne    .segment
  cmp    [rbx+PTH.failed],0
  jne    .done
  mov    eax,[rbx+PTH.points.count]
  dec    eax
  shl    rax,4
  add    rax,[rbx+PTH.points.data]
  mov    ecx,[.flags]
  or     ecx,not PTH_SMOOTH
  and    [rax+PTHPOINT.flags],ecx
  jmp    .segment
.long:
  movaps xmm0,xmm12
  unpcklpd xmm0,xmm0
  divpd  xmm11,xmm0
  xorps  xmm13,xmm13

.walk:
  cmp    r14d,2
  jne    .started
  movaps xmm0,xmm12
  subsd  xmm0,xmm13
  comisd xmm0,xmm9
  jbe    .started                                ; so nah am Ende beginnt er erst dort
  pth_begin_dash
.started:
  movaps xmm5,xmm12                              ; xmm5 = Rest der Strecke
  subsd  xmm5,xmm13
  movaps xmm0,xmm5
  addsd  xmm0,xmm9
  comisd xmm7,xmm0
  ja     .vertex
  movaps xmm0,xmm7                               ; Strich oder Lücke endet hier. Was dabei wegfällt,
  minsd  xmm0,xmm5                               ; kommt zum Nächsten
  subsd  xmm7,xmm0
  movsd  [.part],xmm0
  test   r14d,r14d
  jz     .gap
  cmp    r14d,2
  jne    .stop
  pth_begin_dash
.stop:
  addsd  xmm13,[.part]
  addsd  xmm14,[.part]
  pth_along
  xor    r8d,r8d
  pth_extend
  xor    r14d,r14d
  cmp    [.whole],0
  je     .switch
  mov    [.first],r15d
  mov    eax,[rbx+PTH.points.count]
  sub    eax,r15d
  mov    [.count],eax
  jmp    .switch
.gap:
  addsd  xmm13,[.part]
  mov    r14d,2
.switch:
  mov    [.whole],0
  inc    edi
  xor    eax,eax
  cmp    edi,[r13+PTHDASH.count]
  cmovae edi,eax
  pth_pattern xmm0
  addsd  xmm7,xmm0
  test   r14d,r14d
  jz     .walk
  movaps xmm0,xmm8
  addsd  xmm0,xmm13
  comisd xmm0,[.limit]
  jbe    .walk
  xor    r14d,r14d                               ; genau am Ende beginnt keiner mehr
  jmp    .end

.vertex:
  subsd  xmm7,xmm5
  addsd  xmm8,xmm12
  cmp    r14d,1
  jne    .arrived
  addsd  xmm14,xmm5
  mov    rdx,[.target]
  mov    r8d,[.flags]
  pth_extend
.arrived:
  cvtps2pd xmm10,qword [.target]
  jmp    .segment

.end:
  mov    rsi,[.next]
  cmp    r14d,1
  jne    .subpath
  cmp    [.closed],0
  je     .subpath
  cmp    [.whole],0
  jne    .uncut
  cmp    [.count],0
  je     .subpath
  mov    edi,1                                   ; den Strich am Anfang hier anhängen und dort streichen
.merge:
  cmp    [rbx+PTH.failed],0
  jne    .done
  cmp    edi,[.count]
  jae    .merged
  mov    eax,[.first]
  add    eax,edi
  shl    rax,4
  add    rax,[rbx+PTH.points.data]
  mov    rdx,qword [rax+PTHPOINT.x]
  mov    r8d,[rax+PTHPOINT.flags]
  fastcall pth_AddPoint,rbx,rdx,r8d
  inc    edi
  jmp    .merge
.merged:
  mov    edi,[.first]
  shl    rdi,4
  add    rdi,[rbx+PTH.points.data]
  mov    esi,[.count]
  sub    [rbx+PTH.points.count],esi
  mov    ecx,[rbx+PTH.points.count]
  sub    ecx,[.first]
  shl    rsi,4
  add    rsi,rdi
  add    ecx,ecx
  rep    movsq
  mov    rsi,[.next]
  jmp    .subpath

.uncut:                                          ; ein Strich, der ganz herumreicht
  mov    [rbx+PTH.points.count],r15d
  mov    rsi,[.start]
.copy:
  fastcall pth_AddPoint,rbx,qword [rsi+PTHPOINT.x],[rsi+PTHPOINT.flags]
  add    rsi,sizeof.PTHPOINT
  cmp    rsi,[.next]
  jb     .copy
  jmp    .subpath
.done:
  mov    eax,1
  ret
.solid:
  xor    eax,eax
  ret
endp

; Kanten der Kontur, sie ist danach mit PTH_NONZERO zu füllen. Zerstört: flüchtige Register
func pth_StrokeEdges uses rbx rsi rdi r12 r13 r14 r15 xmm6, pth:i, stroke:i
  locals
    .context PTHCONTEXT
    .first   dq ?                                ; Richtung der ersten Strecke
    .origin  dq ?                                ; Punkt, an dem sie beginnt
    .start   dq ?                                ; erster PTHPOINT des Teilpfads
    .rest    dd ?
    .flags   dd ?                                ; vom letzten Punkt
  endl
  ; rsi = PTHPOINT, r12 = letzter Punkt, r13 = letzte Richtung, r14d = 1: es gibt schon eine Strecke
  ; r15d = 1: die schließende Strecke ist dran
  mov    rbx,rcx
  mov    [rbx+PTH.edges.count],0
  mov    [.context.pth],rbx
  mov    eax,[rdx+PTHSTROKE.half]
  mov    [.context.half],eax
  mov    eax,[rdx+PTHSTROKE.miter]
  mov    [.context.miter],eax
  mov    eax,[rdx+PTHSTROKE.join]
  mov    [.context.join],eax
  mov    eax,[rdx+PTHSTROKE.cap]
  mov    [.context.cap],eax
  fastcall pth_StrokeInit,addr .context

  mov    rsi,[rbx+PTH.points.data]
  mov    eax,[rbx+PTH.points.count]
  mov    [.rest],eax
.subpath:
  dec    [.rest]
  js     .done
  mov    [.start],rsi
  mov    r12,qword [rsi+PTHPOINT.x]
  xor    r13d,r13d
  xor    r14d,r14d
  xor    r15d,r15d
  mov    [.flags],0
.point:
  add    rsi,sizeof.PTHPOINT
  cmp    [.rest],0
  je     .end
  test   [rsi+PTHPOINT.flags],PTH_START
  jnz    .end
  dec    [.rest]
  mov    rdi,qword [rsi+PTHPOINT.x]
  mov    eax,[rsi+PTHPOINT.flags]
  test   eax,PTH_TANGENT
  jnz    .tangent
.segment:                                        ; von r12 nach rdi
  mov    edx,[.flags]
  mov    [.flags],eax
  movq   xmm0,rdi
  movq   xmm1,r12
  subps  xmm0,xmm1
  movaps xmm1,xmm0
  mulps  xmm1,xmm1
  pshufd xmm2,xmm1,055h
  addss  xmm1,xmm2
  ucomiss xmm1,[pth_shortest]
  jbe    .skipped                                ; ohne Länge oder NaN
  sqrtss xmm1,xmm1
  pshufd xmm1,xmm1,0
  divps  xmm0,xmm1
  movq   rax,xmm0
  test   r14d,r14d
  jnz    .join
  mov    r14d,1
  mov    [.first],rax
  mov    [.origin],r12
  mov    r13,rax
  jmp    .quad
.join:
  mov    r8,r13
  mov    r13,rax
  mov    eax,PTH_AUTO
  test   edx,PTH_SMOOTH
  cmovz  eax,[.context.join]
  fastcall pth_Join,addr .context,r12,r8,r13,eax
.quad:
  mov    r8,rdi
  xchg   r12,rdi
  fastcall pth_Quad,addr .context,rdi,r8,r13
.advance:
  test   r15d,r15d
  jz     .point
  jmp    .closed
.skipped:
  and    [.flags],edx                            ; r12 bleibt stehen, eine echte Ecke auch
  jmp    .advance
.tangent:                                        ; nur die Richtung ändert sich
  mov    edx,[.flags]
  mov    [.flags],eax
  test   r14d,r14d
  jnz    .turn
  mov    r14d,1
  mov    [.first],rdi
  mov    [.origin],r12
  mov    r13,rdi
  jmp    .point
.turn:
  mov    r8,r13
  mov    r13,rdi
  mov    eax,PTH_AUTO
  test   edx,PTH_SMOOTH
  cmovz  eax,[.context.join]
  fastcall pth_Join,addr .context,r12,r8,r13,eax
  jmp    .point

.end:
  mov    rax,[.start]
  test   [rax+PTHPOINT.flags],PTH_CLOSED
  jz     .open
  mov    r15d,1
  mov    rdi,qword [rax+PTHPOINT.x]
  xor    eax,eax
  jmp    .segment
.closed:
  test   r14d,r14d
  jz     .dot
  fastcall pth_Join,addr .context,[.origin],r13,[.first],[.context.join]
  jmp    .subpath
.open:
  test   r14d,r14d
  jz     .dot
  movq   xmm0,[.first]
  xorps  xmm0,dqword [pth_negative]
  movq   r8,xmm0
  fastcall pth_Cap,addr .context,[.origin],r8
  fastcall pth_Cap,addr .context,r12,r13
  jmp    .subpath
.dot:                                            ; Teilpfad ohne Länge: nur die Enden sind zu sehen
  cmp    [.context.cap],PTH_BUTT
  je     .subpath
  mov    r8d,3F800000h                           ; Richtung (1, 0)
  fastcall pth_Cap,addr .context,r12,r8
  mov    r8d,0BF800000h
  fastcall pth_Cap,addr .context,r12,r8
  jmp    .subpath
.done:
  ret
endp

; Wählt das Vieleck für runde Ecken und Enden. Zerstört: flüchtige Register
func pth_StrokeInit, context:i
  mov    rdx,[rcx+PTHCONTEXT.pth]                ; größte Streckung durch die Matrix
  movups xmm0,dqword [rdx+PTH.matrix]
  mulps  xmm0,xmm0
  pshufd xmm1,xmm0,0F5h
  addps  xmm0,xmm1                               ; a*a + b*b, darüber c*c + d*d
  pshufd xmm1,xmm0,0AAh
  maxss  xmm0,xmm1
  sqrtss xmm0,xmm0
  mulss  xmm0,[rcx+PTHCONTEXT.half]
  mulss  xmm0,[pth_pixel]                        ; Radius in Pixeln

  ; Knick mit dem Kosinus c: Abweichung ohne runde Ecke = Radius*(1-c)/4, erlaubt ist 1/16
  movss  xmm1,[pth_quarter]
  divss  xmm1,xmm0
  movss  xmm2,[pth_one]
  subss  xmm2,xmm1
  movss  [rcx+PTHCONTEXT.flat],xmm2

  lea    rdx,[pth_circles]
.circle:
  ucomiss xmm0,dword [rdx]
  jbe    .found
  add    rdx,16
  cmp    dword [rdx+12],0
  jne    .circle
  sub    rdx,16
.found:
  mov    eax,[rdx+4]
  mov    [rcx+PTHCONTEXT.cosine],eax
  mov    eax,[rdx+8]
  mov    [rcx+PTHCONTEXT.sine],eax
  mov    eax,[rdx+12]
  mov    [rcx+PTHCONTEXT.sides],eax
  ret
endp

; Rechteck um eine Strecke. Eingabe: direction = ihre Richtung mit Länge 1
; Zerstört: flüchtige Register
func pth_Quad uses rbx rsi rdi r12 r13, context:i, p0:i, p1:i, direction:i
  locals
    .side dq ?                                   ; Abstand der linken Kante von der Mitte
  endl
  mov    rbx,[rcx+PTHCONTEXT.pth]
  movq   xmm0,r9
  pshufd xmm0,xmm0,0E1h
  xorps  xmm0,dqword [pth_negative_x]            ; (-y, x)
  movss  xmm1,[rcx+PTHCONTEXT.half]
  pshufd xmm1,xmm1,0
  mulps  xmm0,xmm1
  movq   [.side],xmm0
  movq   xmm1,rdx
  addps  xmm1,xmm0
  movq   rdx,xmm1
  fastcall pth_Map,rbx,rdx
  mov    rsi,rax
  movq   xmm0,[p1]
  movq   xmm1,[.side]
  addps  xmm0,xmm1
  movq   rdx,xmm0
  fastcall pth_Map,rbx,rdx
  mov    rdi,rax
  movq   xmm0,[p1]
  movq   xmm1,[.side]
  subps  xmm0,xmm1
  movq   rdx,xmm0
  fastcall pth_Map,rbx,rdx
  mov    r12,rax
  movq   xmm0,[p0]
  movq   xmm1,[.side]
  subps  xmm0,xmm1
  movq   rdx,xmm0
  fastcall pth_Map,rbx,rdx
  mov    r13,rax
  fastcall pth_AddEdge,rbx,rsi,rdi
  fastcall pth_AddEdge,rbx,rdi,r12
  fastcall pth_AddEdge,rbx,r12,r13
  fastcall pth_AddEdge,rbx,r13,rsi
  ret
endp

; Ende einer offenen Linie. Eingabe: direction zeigt nach außen, zerstört: flüchtige Register
func pth_Cap, context:i, point:i, direction:i
  cmp    [rcx+PTHCONTEXT.cap],PTH_ROUND
  jb     .done
  je     .round
  movq   xmm0,r8
  movss  xmm1,[rcx+PTHCONTEXT.half]
  pshufd xmm1,xmm1,0
  mulps  xmm0,xmm1
  movq   xmm1,rdx
  addps  xmm0,xmm1
  movq   r8,xmm0
  fastcall pth_Quad,rcx,rdx,r8,[direction]
  ret
.round:
  fastcall pth_Circle,rcx,rdx
.done:
  ret
endp

; Kreis mit dem Radius der Kontur. Zerstört: flüchtige Register
func pth_Circle uses rbx rsi rdi r12 xmm6 xmm7 xmm8, context:i, point:i
  ; xmm6 = Radius zur aktuellen Ecke, xmm7 und xmm8 = Drehung
  mov    rbx,[rcx+PTHCONTEXT.pth]
  movss  xmm6,[rcx+PTHCONTEXT.half]
  movss  xmm7,[rcx+PTHCONTEXT.cosine]
  pshufd xmm7,xmm7,0
  movss  xmm8,[rcx+PTHCONTEXT.sine]
  pshufd xmm8,xmm8,0
  xorps  xmm8,dqword [pth_negative_y]            ; im selben Sinn wie pth_Quad
  mov    esi,[rcx+PTHCONTEXT.sides]
  movq   xmm0,rdx
  addps  xmm0,xmm6
  movq   rdx,xmm0
  fastcall pth_Map,rbx,rdx
  mov    r12,rax
  mov    rdi,rax
.corner:
  dec    esi
  jz     .close
  pshufd xmm0,xmm6,0E1h
  mulps  xmm0,xmm8
  mulps  xmm6,xmm7
  addps  xmm6,xmm0
  movq   xmm0,[point]
  addps  xmm0,xmm6
  movq   rdx,xmm0
  fastcall pth_Map,rbx,rdx
  mov    rdx,rdi
  mov    rdi,rax
  fastcall pth_AddEdge,rbx,rdx,rax
  jmp    .corner
.close:
  fastcall pth_AddEdge,rbx,rdi,r12
  ret
endp

; Kreisausschnitt einer runden Ecke. Ein ganzer Kreis stünde über das gerade Ende einer Linie hinaus, die kurz nach
; der Ecke aufhört.
; Eingabe: begin, stop = von der Mitte zu den Enden des Bogens, höchstens ein halber Kreis im Sinn von pth_Circle
; Zerstört: flüchtige Register
func pth_Arc uses rbx rsi rdi r12 xmm6 xmm7 xmm8, context:i, point:i, begin:i, stop:i
  ; xmm6 bis xmm8 wie in pth_Circle, r12 = Mitte, rdi = letzte Ecke
  mov    rbx,[rcx+PTHCONTEXT.pth]
  movss  xmm7,[rcx+PTHCONTEXT.cosine]
  pshufd xmm7,xmm7,0
  movss  xmm8,[rcx+PTHCONTEXT.sine]
  pshufd xmm8,xmm8,0
  xorps  xmm8,dqword [pth_negative_y]
  mov    esi,[rcx+PTHCONTEXT.sides]
  movq   xmm6,r8
  fastcall pth_Map,rbx,rdx
  mov    r12,rax
  mov    rdi,rax
.corner:
  movq   xmm0,[point]
  addps  xmm0,xmm6
  movq   rdx,xmm0
  fastcall pth_Map,rbx,rdx
  mov    rdx,rdi
  mov    rdi,rax
  fastcall pth_AddEdge,rbx,rdx,rax
  dec    esi
  jz     .close
  pshufd xmm0,xmm6,0E1h
  mulps  xmm0,xmm8
  mulps  xmm6,xmm7
  addps  xmm6,xmm0
  movq   xmm0,[stop]                             ; liegt stop noch vor uns?
  pshufd xmm0,xmm0,0E1h
  mulps  xmm0,xmm6
  pshufd xmm1,xmm0,055h
  ucomiss xmm1,xmm0
  ja     .corner
.close:
  movq   xmm0,[point]
  movq   xmm1,[stop]
  addps  xmm0,xmm1
  movq   rdx,xmm0
  fastcall pth_Map,rbx,rdx
  mov    rsi,rax
  fastcall pth_AddEdge,rbx,rdi,rax
  fastcall pth_AddEdge,rbx,rsi,r12
  ret
endp

; Füllt die Lücke auf der Außenseite einer Ecke.
; Eingabe: before und after = Richtungen mit Länge 1, zerstört: flüchtige Register
func pth_Join uses rbx rsi rdi r12 r13, context:i, point:i, before:i, after:i, join:l
  movq   xmm0,r8
  movq   xmm1,r9
  movaps xmm2,xmm0
  mulps  xmm2,xmm1
  pshufd xmm3,xmm2,055h
  addss  xmm2,xmm3                               ; xmm2 = Kosinus
  pshufd xmm4,xmm1,0E1h
  mulps  xmm4,xmm0
  pshufd xmm5,xmm4,055h
  subss  xmm4,xmm5                               ; xmm4 = Sinus, > 0: nach links
  mov    eax,[join]
  cmp    eax,PTH_AUTO
  jne    .chosen
  mov    eax,PTH_BEVEL
  ucomiss xmm2,[rcx+PTHCONTEXT.flat]
  jae    .chosen
  mov    eax,PTH_ROUND
.chosen:                                         ; Außenseite: rechts, wenn es nach links geht
  mov    rbx,[rcx+PTHCONTEXT.pth]
  movss  xmm3,[rcx+PTHCONTEXT.half]
  pshufd xmm3,xmm3,0
  xorps  xmm5,xmm5
  ucomiss xmm4,xmm5
  jbe    .right
  xorps  xmm3,dqword [pth_negative]
  movaps xmm4,xmm0                               ; vertauscht, damit der Umlaufsinn stimmt
  movaps xmm0,xmm1
  movaps xmm1,xmm4
.right:
  pshufd xmm0,xmm0,0E1h
  xorps  xmm0,dqword [pth_negative_x]
  mulps  xmm0,xmm3
  pshufd xmm1,xmm1,0E1h
  xorps  xmm1,dqword [pth_negative_x]
  mulps  xmm1,xmm3                               ; xmm0, xmm1 = von der Mitte zu den Ecken der Strecken
  cmp    eax,PTH_ROUND
  je     .round
  movq   xmm5,rdx
  addps  xmm0,xmm5
  addps  xmm1,xmm5
  movq   [before],xmm0
  movq   [after],xmm1
  xor    esi,esi                                 ; rsi = Spitze oder 0
  cmp    eax,PTH_MITER
  jne    .bevel
  addss  xmm2,[pth_one]                          ; Länge der Spitze im Quadrat = 2 / (1 + Kosinus)
  movss  xmm3,[rcx+PTHCONTEXT.miter]
  mulss  xmm3,xmm3
  mulss  xmm3,xmm2
  ucomiss xmm3,[pth_two]
  jb     .bevel
  ucomiss xmm2,[pth_reversal]
  jb     .bevel
  subps  xmm0,xmm5
  subps  xmm1,xmm5
  addps  xmm0,xmm1
  pshufd xmm2,xmm2,0
  divps  xmm0,xmm2
  addps  xmm0,xmm5
  movq   rdx,xmm0
  fastcall pth_Map,rbx,rdx
  mov    rsi,rax
  mov    r13d,1
  jmp    .map
.bevel:
  xor    r13d,r13d
.map:
  fastcall pth_Map,rbx,[point]
  mov    r12,rax
  fastcall pth_Map,rbx,[before]
  mov    rdi,rax
  fastcall pth_AddEdge,rbx,r12,rax
  test   r13d,r13d
  jz     .no_tip
  fastcall pth_AddEdge,rbx,rdi,rsi
  mov    rdi,rsi
.no_tip:
  fastcall pth_Map,rbx,[after]
  mov    rsi,rax
  fastcall pth_AddEdge,rbx,rdi,rax
  fastcall pth_AddEdge,rbx,rsi,r12
  ret
.round:
  movq   r8,xmm0
  movq   r9,xmm1
  fastcall pth_Arc,rcx,rdx,r8,r9
  ret
endp

; Fläche einer Unterzeile von r10d bis eax zählen. Zerstört: rax, rcx, r11
macro pth_span
{ local ..empty
  cmp    eax,r10d
  jle    ..empty
  cmp    [.low],r10d
  cmovle r11d,[.low]
  cmovg  r11d,r10d
  mov    [.low],r11d
  cmp    [.high],eax
  cmovge r11d,[.high]
  cmovl  r11d,eax
  mov    [.high],r11d
  mov    ecx,r10d
  shr    ecx,8
  movzx  r11d,r10b
  add    [r12+rcx*4+4],r11d
  neg    r11d
  add    r11d,256
  add    [r12+rcx*4],r11d
  mov    ecx,eax
  shr    ecx,8
  movzx  r11d,al
  sub    [r12+rcx*4+4],r11d
  sub    r11d,256
  add    [r12+rcx*4],r11d
 ..empty: }

; Füllt, was die Kanten umschließen. Sie sind danach verbraucht.
; Eingabe: rule = PTH_NONZERO oder PTH_EVENODD, paint = PTHPAINT, zerstört: flüchtige Register
func pth_Render uses rbx rsi rdi r12 r13 r14 r15, pth:i, rule:l, paint:i
  locals
    .block  dq ?                                 ; Speicher für Fächer, aktive Kanten, Summen und Maske
    .heads  dq ?
    .mask   dq ?
    .left   dq ?                                 ; Clip links und Breite in 1/256 Pixel
    .width  dd ?
    .low    dd ?                                 ; berührter Bereich der Zeile
    .high   dd ?
    .count  dd ?
    .bottom dd ?                                 ; Unterzeile, bei der Schluss ist
    .spare  dq ?                                 ; Platz für noch einmal alle aktiven Kanten
    .digits rd 256
  endl
  mov    rbx,rcx
  mov    r8d,[rbx+PTH.edges.count]
  test   r8d,r8d
  jz     .done
  cmp    [rbx+PTH.failed],0
  jne    .done
  mov    rsi,[rbx+PTH.edges.data]
  mov    eax,[rbx+PTH.right]
  sub    eax,[rbx+PTH.left]
  jle    .done
  mov    edi,eax                                 ; edi = Breite in Pixeln
  shl    eax,8
  mov    [.width],eax
  movsxd rax,[rbx+PTH.left]
  shl    rax,8
  mov    [.left],rax

  mov    r15d,7FFFFFFFh                          ; r15d = erste Unterzeile, auf ganze Zeilen gerundet
  xor    edx,edx
  mov    rax,rsi
  mov    ecx,r8d
.range:
  cmp    r15d,[rax+PTHEDGE.key]
  cmovg  r15d,[rax+PTHEDGE.key]
  cmp    edx,[rax+PTHEDGE.last]
  cmovl  edx,[rax+PTHEDGE.last]
  add    rax,sizeof.PTHEDGE
  dec    ecx
  jnz    .range
  and    r15d,-PTH_SUBLINES
  add    edx,PTH_SUBLINES-1
  and    edx,-PTH_SUBLINES
  mov    [.bottom],edx

  ; Ein Block für alles: aktive Kanten (r13), Fächer (r9), Summen (r12), Maske und Platz zum Sortieren
  sub    edx,r15d
  mov    r9d,edx
  shl    r9,2
  shl    r8,3
  lea    r12,[r8+r9]
  lea    rcx,[rdi*4+8]
  add    rcx,r12
  mov    r13,rcx
  add    rcx,rdi
  add    rcx,7
  and    rcx,-8
  mov    [.mask],r13
  mov    [.heads],r8
  mov    [.spare],rcx
  add    rcx,r8
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .failed
  mov    [.block],rax
  mov    r13,rax
  add    r12,rax
  add    [.mask],rax
  add    [.spare],rax
  mov    r9,[.heads]
  add    r9,rax

  mov    ecx,[rbx+PTH.edges.count]               ; rückwärts, damit die erste Kante vorn liegt
.sort:
  mov    eax,ecx
  dec    eax
  shl    rax,5
  add    rax,rsi
  mov    edx,[rax+PTHEDGE.key]
  sub    edx,r15d
  mov    r8d,[r9+rdx*4]
  mov    [rax+PTHEDGE.next],r8d
  mov    [r9+rdx*4],ecx
  dec    ecx
  jnz    .sort
  mov    rdi,r9                                  ; rdi = Fach der nächsten Unterzeile
  xor    r14d,r14d                               ; r14d = Anzahl aktiver Kanten

.row:
  mov    eax,[.width]
  mov    [.low],eax
  mov    [.high],0
.subline:
  mov    eax,[rdi]
  add    rdi,4
.append:
  test   eax,eax
  jz     .appended
  lea    ecx,[rax-1]
  shl    rcx,5
  add    rcx,rsi
  mov    [r13+r14*8],rcx
  inc    r14d
  mov    eax,[rcx+PTHEDGE.next]
  jmp    .append

  ; Schnittpunkte bestimmen und einsortieren, abgelaufene Kanten entfernen. Die Reihenfolge ändert
  ; sich von einer Unterzeile zur nächsten kaum
.appended:
  xor    edx,edx
  xor    r8d,r8d
  mov    r11d,r14d
  shl    r11d,4
  add    r11d,64                                 ; r11d = so viele Schritte sind Einfügen erlaubt
.active:
  cmp    edx,r14d
  jae    .sorted
  mov    rcx,[r13+rdx*8]
  inc    edx
  cmp    [rcx+PTHEDGE.last],r15d
  jle    .active
  mov    rax,[rcx+PTHEDGE.x]
  mov    r9,rax
  add    r9,[rcx+PTHEDGE.step]
  mov    [rcx+PTHEDGE.x],r9
  sar    rax,32
  sub    rax,[.left]
  mov    r9d,0
  cmovs  rax,r9
  mov    r9d,[.width]
  cmp    rax,r9
  cmovg  rax,r9
  mov    [rcx+PTHEDGE.key],eax
  mov    r9d,r8d
  test   r11d,r11d                               ; zu viele: den Rest nur noch sammeln
  js     .insert
.shift:
  test   r9d,r9d
  jz     .insert
  mov    r10,[r13+r9*8-8]
  cmp    [r10+PTHEDGE.key],eax
  jle    .insert
  mov    [r13+r9*8],r10
  dec    r9d
  dec    r11d
  jmp    .shift
.insert:
  mov    [r13+r9*8],rcx
  inc    r8d
  jmp    .active

.sorted:
  mov    r14d,r8d
  test   r11d,r11d
  js     .digits_sort
.ordered:
  xor    edx,edx
  xor    r9d,r9d                                 ; r9d = Windungszahl, r10d = Beginn der Fläche
.walk:
  cmp    edx,r14d
  jae    .walked
  mov    rcx,[r13+rdx*8]
  inc    edx
  mov    eax,r9d
  add    r9d,[rcx+PTHEDGE.winding]
  mov    r11d,r9d
  and    r11d,[rule]
  test   eax,[rule]
  jnz    .inside
  test   r11d,r11d
  jz     .walk
  mov    r10d,[rcx+PTHEDGE.key]
  jmp    .walk
.inside:
  test   r11d,r11d
  jnz    .walk
  mov    eax,[rcx+PTHEDGE.key]
  pth_span
  jmp    .walk
.walked:
  test   r9d,[rule]                              ; der rechte Rand liegt außerhalb des Clips
  jz     .counted
  mov    eax,[.width]
  pth_span
.counted:
  inc    r15d
  test   r15d,PTH_SUBLINES-1
  jnz    .subline

  mov    r8d,[.high]
  mov    r9d,[.low]
  cmp    r8d,r9d
  jle    .next
  shr    r9d,8                                   ; r9d = erster Pixel, r8d = Anzahl
  add    r8d,255
  shr    r8d,8
  sub    r8d,r9d
  lea    rcx,[r12+r9*4]
  mov    r11,[.mask]
  xor    edx,edx
  xor    r10d,r10d
.sum:
  add    edx,[rcx+r10*4]
  mov    dword [rcx+r10*4],0
  imul   eax,edx,255
  add    eax,2048
  shr    eax,12
  mov    [r11+r10],al
  inc    r10d
  cmp    r10d,r8d
  jb     .sum
  mov    qword [rcx+r10*4],0
  add    r9d,[rbx+PTH.left]
  mov    r10d,r15d
  shr    r10d,4
  dec    r10d
  add    r10d,[rbx+PTH.top]
  mov    [.count],r8d
  fastcall pth_PaintRow,[rbx+PTH.canvas],[paint],r9d,r10d,[.count],r11
.next:
  cmp    r15d,[.bottom]
  jl     .row
  fastcall mem_Free,[.block]
  jmp    .done
.failed:
  mov    [rbx+PTH.failed],1
.done:
  mov    [rbx+PTH.edges.count],0
  ret

  ; Sortiert r14d Kanten ab r13 nach key, je Durchgang acht Bit, bei gleichem key wie beim Einfügen in ihrer
  ; bisherigen Reihenfolge
.digits_sort:
  xor    ecx,ecx                                 ; ecx = erstes Bit der Ziffer
.pass:
  lea    r10,[.digits]
  xorps  xmm0,xmm0
  mov    eax,256*4-16
.clear:
  movups [r10+rax],xmm0
  sub    eax,16
  jns    .clear
  xor    edx,edx
.tally:                                          ; wie oft kommt jede Ziffer vor?
  mov    r8,[r13+rdx*8]
  mov    eax,[r8+PTHEDGE.key]
  shr    eax,cl
  movzx  eax,al
  inc    dword [r10+rax*4]
  inc    edx
  cmp    edx,r14d
  jb     .tally
  xor    edx,edx
  xor    eax,eax
.place:                                          ; dann beginnen ihre Kanten hinter denen aller kleineren
  mov    r8d,[r10+rax*4]
  mov    [r10+rax*4],edx
  add    edx,r8d
  inc    eax
  cmp    eax,256
  jb     .place
  mov    r11,[.spare]
  xor    edx,edx
.scatter:
  mov    r8,[r13+rdx*8]
  mov    eax,[r8+PTHEDGE.key]
  shr    eax,cl
  movzx  eax,al
  mov    r9d,[r10+rax*4]
  inc    dword [r10+rax*4]
  mov    [r11+r9*8],r8
  inc    edx
  cmp    edx,r14d
  jb     .scatter
  mov    [.spare],r13
  mov    r13,r11
  add    ecx,8
  cmp    ecx,32
  jae    .ordered
  mov    eax,[.width]                            ; größer ist kein key
  shr    eax,cl
  jnz    .pass
  jmp    .ordered
endp

; Färbt einen Teil einer Zeile.
; Eingabe: x, y = erster Pixel, mask = Deckung je Pixel, wird nicht verändert
; Zerstört: flüchtige Register
func pth_PaintRow uses rbx rsi rdi r12, canvas:i, paint:i, x:l, y:l, count:l, mask:i
  locals
    .colors rd GFX_CHUNK
  endl
  movsxd rax,[rcx+GFXCANVAS.stride]
  movsxd r9,r9d
  imul   rax,r9
  add    rax,[rcx+GFXCANVAS.bits]
  movsxd r8,r8d
  lea    rdi,[rax+r8*4]
  mov    rbx,rdx
  mov    rsi,[mask]
  cmp    [rbx+PTHPAINT.type],PTH_SOLID
  jne    .chunk
  fastcall gfx_SpanMask,rdi,rsi,[count],[rbx+PTHPAINT.color]
  ret
.chunk:
  mov    r12d,GFX_CHUNK
  cmp    r12d,[count]
  cmovg  r12d,[count]
  fastcall pth_GradientRow,addr .colors,rbx,[x],[y],r12d
  fastcall gfx_MaskColors,addr .colors,rsi,r12d
  fastcall gfx_SpanPixels,rdi,addr .colors,r12d
  add    rsi,r12
  lea    rdi,[rdi+r12*4]
  add    [x],r12d
  sub    [count],r12d
  jnz    .chunk
  ret
endp

; Schreibt die Farben eines Verlaufs für die Pixel ab (x, y). Geschrieben wird immer ein Vielfaches
; von vier.
; Eingabe: count > 0, zerstört: flüchtige Register
func pth_GradientRow uses rbx xmm6 xmm7 xmm8, target:i, paint:i, x:l, y:l, count:l
  ; xmm6, xmm7 = Lage im Verlauf für die Pixelnummern in xmm5, xmm0, xmm1 = Änderung je Pixel
  cvtsi2ss xmm2,r8d
  cvtsi2ss xmm3,r9d
  addss  xmm2,[pth_half]
  addss  xmm3,[pth_half]
  movss  xmm0,[rdx+PTHPAINT.matrix]
  movss  xmm1,[rdx+PTHPAINT.matrix+4]
  movaps xmm6,xmm0
  mulss  xmm6,xmm2
  mulss  xmm2,xmm1
  movss  xmm4,[rdx+PTHPAINT.matrix+8]
  mulss  xmm4,xmm3
  addss  xmm6,xmm4
  addss  xmm6,[rdx+PTHPAINT.matrix+16]
  mulss  xmm3,[rdx+PTHPAINT.matrix+12]
  addss  xmm2,xmm3
  addss  xmm2,[rdx+PTHPAINT.matrix+20]
  pshufd xmm0,xmm0,0
  pshufd xmm1,xmm1,0
  pshufd xmm6,xmm6,0
  pshufd xmm7,xmm2,0
  movaps xmm5,dqword [pth_numbers]
  mov    r8d,[rdx+PTHPAINT.type]
  mov    rdx,[rdx+PTHPAINT.colors]
  mov    r9d,[count]
.four:
  movaps xmm2,xmm5
  mulps  xmm2,xmm0
  addps  xmm2,xmm6
  cmp    r8d,PTH_LINEAR
  je     .linear
  movaps xmm3,xmm5
  mulps  xmm3,xmm1
  addps  xmm3,xmm7
  mulps  xmm2,xmm2
  mulps  xmm3,xmm3
  addps  xmm2,xmm3
  sqrtps xmm2,xmm2
.linear:
  minps  xmm2,dqword [pth_ones]
  xorps  xmm3,xmm3
  maxps  xmm2,xmm3
  mulps  xmm2,dqword [pth_indices]
  cvtps2dq xmm2,xmm2
  movq   rax,xmm2
  punpckhqdq xmm2,xmm2
  mov    r10d,eax
  shr    rax,32
  mov    r10d,[rdx+r10*4]
  mov    eax,[rdx+rax*4]
  mov    [rcx],r10d
  mov    [rcx+4],eax
  movq   rax,xmm2
  mov    r10d,eax
  shr    rax,32
  mov    r10d,[rdx+r10*4]
  mov    eax,[rdx+rax*4]
  mov    [rcx+8],r10d
  mov    [rcx+12],eax
  addps  xmm5,dqword [pth_fours]
  add    rcx,16
  sub    r9d,4
  jg     .four
  ret
endp

postpone
{
section '.data' data readable writeable align 16

pth_largest    dd 4 dup 536870912.0              ; PTH_RIGHT
pth_smallest   dd 4 dup -536870912.0
pth_three      dd 4 dup 3.0
pth_ones       dd 4 dup 1.0
pth_fours      dd 4 dup 4.0
pth_indices    dd 4 dup 255.0
pth_numbers    dd 0.0,1.0,2.0,3.0
pth_negative   dd 4 dup 80000000h
pth_negative_x dd 80000000h,0,0,0
pth_negative_y dd 0,80000000h,0,0

; Kreise als Vielecke: bis zu welchem Radius in Pixeln, Kosinus und Sinus je Ecke, Ecken. Der Abstand
; zum Kreis bleibt unter 1/16 Pixel: Ecken = Pi * Wurzel(8 * Radius)
pth_circles:
  dd 0.81,0.707106781,0.707106781,8
  dd 3.24,0.923879533,0.382683432,16
  dd 12.96,0.980785280,0.195090322,32
  dd 51.87,0.995184727,0.098017140,64
  dd 207.50,0.998795456,0.049067674,128
  dd 1.0e30,0.999698819,0.024541229,256
  dd 0,0,0,0
pth_flatness   dd 0.002197265625                 ; (3/4 / 16)^2, 16 = Abweichung in 1/256 Pixel
pth_fine       dd 6.0
pth_pieces     dd 255.0                          ; PTH_PIECES-1
pth_pixel      dd 0.00390625                     ; 1/256
pth_quarter    dd 0.25
pth_half       dd 0.5
pth_one        dd 1.0
pth_two        dd 2.0
pth_shortest   dd 1.0e-20                        ; Quadrat der kürzesten Strecke mit einer Richtung
pth_reversal   dd 1.0e-6                         ; 1 + Kosinus, darunter geht es genau zurück

align 16
pth_absolute   dd 4 dup 7FFFFFFFh
pth_same       dq 1.0
pth_longest    dq 1.0e30                         ; längere Pfade bleiben durchgezogen
pth_nothing    dq 1.0e-10                        ; Wurzel von pth_shortest
pth_exact      dq 5.0e-7                         ; Anteil am Teilpfad, größer als die Rundung in FLOAT
pth_near       dq 9.5367431640625e-7             ; 2^-20: Anteil an der größten Koordinate, 8 bis 16 Stufen eines FLOAT
pth_dashes     dq 65536.0
assert PTH_DASHES = 65536
}
