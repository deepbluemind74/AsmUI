// AsmUI.cs - AsmUI @VERSION_TEXT@ für C# und andere .NET-Sprachen, Windows x64
//
// Erzeugt von tools\Build.ps1. Jede Funktion heißt wie in Referenz.md, statt AUI::ButtonCreate() also
// AUI.ButtonCreate(), jede Konstante ebenso: AUI.Event_Click statt AUI::#Event_Click. Was für andere Sprachen anders
// ist, steht dort unter "Andere Sprachen". asmui.dll gehört neben das Programm, und dieses muss als x64 laufen.

using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class AUI
{
    public const int Version_Binding = @VERSION@; // muss zu Version() passen

    @CONSTANTS@

    // Bekommt die Ereignisse, siehe EventSetCallback(). window ist das Fenster, in dem die View liegt, type = Event_...,
    // handle = Control oder View, info = der Wert aus EventSetCallback()
    [UnmanagedFunctionPointer(CallingConvention.Winapi)]
    public delegate void EventProc(IntPtr window, int type, IntPtr handle, IntPtr info);

    // Ein eigenes Control, siehe CustomCreate(). message = Custom_...
    [UnmanagedFunctionPointer(CallingConvention.Winapi)]
    public delegate int CustomProc(IntPtr control, IntPtr info, int message, int value, float x, float y);

    // IntPtr steht für Handles, Fenster und Zeiger
    @API@

    // Was AsmUI aufruft, darf .NET nicht wegräumen
    static readonly HashSet<Delegate> kept = new HashSet<Delegate>();

    static T Keep<T>(T callback) where T : class
    {
        Delegate method = callback as Delegate;
        if (method != null) lock (kept) kept.Add(method);
        return callback;
    }

    // Texte gehören AsmUI, .NET bekommt eine Kopie
    static string Text(IntPtr text)
    {
        return text == IntPtr.Zero ? "" : Marshal.PtrToStringUni(text);
    }

    static class Native
    {
        const string Dll = "asmui.dll";

        @NATIVE@
    }
}
