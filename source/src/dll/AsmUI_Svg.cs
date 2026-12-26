// AsmUI_Svg.cs - Bilder und Oberflächen aus SVG für AsmUI @VERSION_TEXT@, C# und andere .NET-Sprachen, Windows x64
//
// Erzeugt von tools\Build.ps1, zusammen mit AsmUI.cs übersetzen. Jede Funktion heißt wie in Referenz.md, statt
// AUISvg::Load() also AUISvg.Load(). asmui.dll und asmui_svg.dll gehören neben das Programm und müssen aus derselben
// Version stammen, sonst liefert hier alles 0 und AUI.LastError() AUI.ErrorCode_WrongVersion.

using System;
using System.Runtime.InteropServices;

public static class AUISvg
{
    // IntPtr steht für Handles
    @API@

    // Der Text gehört AsmUI, .NET bekommt eine Kopie
    static string Text(IntPtr text)
    {
        return text == IntPtr.Zero ? "" : Marshal.PtrToStringUni(text);
    }

    static class Native
    {
        const string Dll = "asmui_svg.dll";

        @NATIVE@
    }
}
