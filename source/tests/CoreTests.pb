; CoreTests.pb - prüft src\core: Start und Ende, Fehlercodes, Objekte, Handles, Speicherzählung

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/CoreFixture.pbi"
UseModule Fixture

#Blocks = 0 : #Capacity = 1 : #Destroyed = 2
#Cycles = 100000
#Many   = 1000
#Limit  = 1 << 20

Global ThreadResult, ThreadError, ThreadHandle

Procedure CheckError(expected, name$)
  CheckQuad(LastError(), expected, name$ + ", Fehlercode")
EndProcedure

Procedure InitThread(*unused)
  ThreadResult = Init()
  ThreadError = LastError()
EndProcedure

Procedure ShutdownThread(*unused)
  ThreadResult = Shutdown()
  ThreadError = LastError()
EndProcedure

Procedure FreeThread(*unused)
  ThreadResult = ObjectFree(ThreadHandle)
  ThreadError = LastError()
EndProcedure

Procedure RunThread(*procedure)
  Protected thread = CreateThread(*procedure, 0)
  If thread = 0 Or WaitThread(thread, 10000) = 0
    PrintN("FAIL  Thread lief nicht") : End 1
  EndIf
EndProcedure

Procedure.q PrivateBytes()
  Protected info.PROCESS_MEMORY_COUNTERS
  info\cb = SizeOf(PROCESS_MEMORY_COUNTERS)
  If GetProcessMemoryInfo_(GetCurrentProcess_(), @info, info\cb) = 0
    PrintN("FAIL  GetProcessMemoryInfo") : End 1
  EndIf
  ProcedureReturn info\PagefileUsage
EndProcedure

Define i, a, b, old, *data, ok, before.q, growth.q
Dim handles(#Limit)

; --- Vor Init ---

CheckQuad(Shutdown(), -1, "Shutdown ohne Init")
CheckError(#ErrorCode_NotInitialized, "Shutdown ohne Init")
CheckQuad(ObjectCreate(0, 0), 0, "Objekt ohne Init")
CheckError(#ErrorCode_NotInitialized, "Objekt ohne Init")

; --- Init, Fehlercodes, Threads ---

CheckQuad(Init(), 1, "Init")
CheckError(#ErrorCode_None, "Init")
CheckQuad(ObjectGet(#Limit, -1), 0, "Handle bei leerer Tabelle")
CheckError(#ErrorCode_InvalidHandle, "Handle bei leerer Tabelle")
CheckQuad(Init(), 0, "zweites Init")
CheckError(#ErrorCode_AlreadyInitialized, "zweites Init")
CheckError(#ErrorCode_AlreadyInitialized, "LastError ändert nichts")
a = ObjectCreate(0, 0)
CheckError(#ErrorCode_None, "Erfolg setzt den Fehlercode zurück")

ThreadHandle = a
RunThread(@InitThread())
CheckQuad(ThreadResult, 0, "Init im fremden Thread")
CheckQuad(ThreadError, #ErrorCode_WrongThread, "Init im fremden Thread, Fehlercode")
RunThread(@FreeThread())
CheckQuad(ThreadResult, 0, "Freigabe im fremden Thread")
CheckQuad(ThreadError, #ErrorCode_WrongThread, "Freigabe im fremden Thread, Fehlercode")
RunThread(@ShutdownThread())
CheckQuad(ThreadResult, -1, "Shutdown im fremden Thread")
CheckError(#ErrorCode_None, "fremder Thread lässt den UI-Thread unberührt")

; --- Handles ---

*data = ObjectGet(a, 0)
Check(Bool(*data <> 0 And *data & 15 = 0), "Objekt gefunden, auf 16 Byte ausgerichtet")
CheckQuad(PeekQ(*data + 16), 0, "Objekt ist genullt")
CheckQuad(ObjectGet(a, 1), 0, "falscher Typ")
CheckError(#ErrorCode_WrongType, "falscher Typ")
CheckQuad(ObjectFree(a), 1, "Freigabe")
CheckQuad(ObjectFree(a), 0, "doppelte Freigabe")
CheckError(#ErrorCode_InvalidHandle, "doppelte Freigabe")
b = ObjectCreate(0, 0)
CheckQuad(b & (#Limit - 1), a & (#Limit - 1), "Platz wird wiederverwendet")
CheckQuad(ObjectGet(a, -1), 0, "altes Handle auf neu belegtem Platz")
CheckError(#ErrorCode_InvalidHandle, "altes Handle auf neu belegtem Platz")

ok = #True
For i = 0 To 63 ; jedes einzelne gekippte Bit macht das Handle ungültig
  If ObjectGet(b ! (1 << i), -1) Or LastError() <> #ErrorCode_InvalidHandle : ok = #False : EndIf
Next
Check(ok, "Handle mit einem gekippten Bit")
Check(Bool(ObjectGet(0, -1) = 0 And ObjectGet(-1, -1) = 0 And ObjectGet(1, -1) = 0 And ObjectGet($8000000000000000, -1) = 0), "Handle 0, -1, 1 und Minimum")
Check(Bool(ObjectGet(b, 0) <> 0), "gültiges Handle blieb gültig")
ObjectFree(b)

; --- destroy ---

a = ObjectCreate(1, 0)
b = ObjectCreate(1, 0)
ObjectSetChild(a, b)
CheckQuad(ObjectFree(a), 1, "Objekt mit Kind freigeben")
CheckQuad(Counter(#Destroyed), 2, "destroy einmal je Objekt, eigenes Handle schon ungültig")
CheckQuad(ObjectGet(b, -1), 0, "Kind ist mit freigegeben")

; --- Viele Objekte: Tabelle wächst, alles bleibt auffindbar ---

For i = 0 To #Many - 1
  handles(i) = ObjectCreate(0, 8)
  PokeQ(ObjectGet(handles(i), 0) + 24, i)
Next
ok = #True
For i = 0 To #Many - 1
  *data = ObjectGet(handles(i), 0)
  If *data = 0 : ok = #False : Break : EndIf
  If PeekQ(*data + 24) <> i : ok = #False : EndIf
Next
Check(ok, "1000 Objekte überstehen das Wachsen der Tabelle")
For i = 0 To #Many - 1 Step 2 : ObjectFree(handles(i)) : Next
ok = #True
For i = 0 To #Many - 1
  If Bool(ObjectGet(handles(i), 0) <> 0) <> i & 1 : ok = #False : EndIf
Next
Check(ok, "nur die freigegebenen sind ungültig")
For i = 1 To #Many - 1 Step 2 : ObjectFree(handles(i)) : Next
CheckQuad(Counter(#Blocks), 1, "nur die Tabelle ist noch belegt")

; --- Abnahme: 100.000 Zyklen ohne Leck ---

old = ObjectCreate(0, 100) : ObjectFree(old)
before = PrivateBytes()
ok = #True
For i = 1 To #Cycles
  a = ObjectCreate(i & 1, i & 1023)
  If a = 0 Or a = old Or ObjectFree(a) = 0 Or ObjectGet(a, -1) : ok = #False : Break : EndIf
Next
growth = PrivateBytes() - before
Check(ok, "100.000 Zyklen, jedes alte Handle abgewiesen")
CheckQuad(Counter(#Blocks), 1, "100.000 Zyklen, keine Blöcke übrig")
CheckQuad(ObjectGet(old, -1), 0, "Handle von vor den Zyklen")
Check(Bool(growth < 262144), "100.000 Zyklen, Prozessspeicher", ": " + Str(growth) + " Byte mehr")

; --- Speichermangel ---

CheckQuad(ObjectCreate(0, 1 << 60), 0, "riesiges Objekt")
CheckError(#ErrorCode_OutOfMemory, "riesiges Objekt")
CheckQuad(Counter(#Blocks), 1, "riesiges Objekt hinterlässt nichts")
CheckQuad(Shutdown(), 0, "Shutdown ohne Leck")

Init()
FailAlloc(1)
CheckQuad(ObjectCreate(0, 0), 0, "kein Speicher für die Tabelle")
CheckError(#ErrorCode_OutOfMemory, "kein Speicher für die Tabelle")
FailAlloc(2)
CheckQuad(ObjectCreate(0, 0), 0, "kein Speicher für das Objekt")
CheckError(#ErrorCode_OutOfMemory, "kein Speicher für das Objekt")
i = 0
Repeat
  handles(i) = ObjectCreate(0, 0) : i + 1
Until i = Counter(#Capacity)
CheckQuad(ObjectGet(#Limit + i, -1), 0, "Handle direkt hinter der vollen Tabelle")
FailAlloc(1)
CheckQuad(ObjectCreate(0, 0), 0, "kein Speicher zum Wachsen")
Check(Bool(ObjectGet(handles(0), 0) And ObjectGet(handles(i - 1), 0)), "alte Tabelle bleibt danach gültig")
handles(i) = ObjectCreate(0, 0)
Check(Bool(handles(i)), "danach geht es weiter")

; --- Höchstzahl ---

ok = #True
For i = i + 1 To #Limit - 1
  handles(i) = ObjectCreate(0, 0)
  If handles(i) = 0 : ok = #False : Break : EndIf
Next
Check(ok, "1.048.576 Objekte gleichzeitig")
CheckQuad(ObjectCreate(0, 0), 0, "ein Objekt zu viel")
CheckError(#ErrorCode_OutOfMemory, "ein Objekt zu viel")
Check(Bool(ObjectGet(handles(0), 0) And ObjectGet(handles(#Limit - 1), 0)), "erstes und letztes gültig")

; --- Shutdown räumt auf ---

old = handles(0)
CheckQuad(Shutdown(), 0, "Shutdown gibt vergessene Objekte frei")
CheckError(#ErrorCode_None, "Shutdown")
CheckQuad(Shutdown(), -1, "zweites Shutdown")
CheckQuad(Init(), 1, "erneutes Init")
a = ObjectCreate(0, 0)
CheckQuad(ObjectGet(old, -1), 0, "Handle von vor dem Shutdown")
b = Counter(#Destroyed)
a = ObjectCreate(1, 0)
ObjectSetChild(a, ObjectCreate(1, 0))
CheckQuad(Shutdown(), 0, "Shutdown mit Eltern und Kind")
CheckQuad(Counter(#Destroyed), b + 2, "Shutdown ruft destroy genau einmal je Objekt")

Init()
Leak() : Leak()
CheckQuad(Shutdown(), 2, "echte Lecks werden gezählt")
Init()
CheckQuad(Shutdown(), 0, "Zählung beginnt danach neu")

; --- ErrorSet, nur für das Modul AUI ---

CheckQuad(ErrorSet(5), 0, "ErrorSet ohne Init")
CheckError(#ErrorCode_NotInitialized, "ErrorSet ohne Init")
Init()
CheckQuad(ErrorSet(5), 1, "ErrorSet")
CheckError(5, "ErrorSet")
Shutdown()

CheckAllFunctions()
TestEnd()
