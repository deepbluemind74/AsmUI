; Vorlage für die Deklarationen des Prüfkörpers, siehe CoreFixture.asm

DeclareModule Fixture
  @CONSTANTS@

  Import #PB_Compiler_FilePath + "CoreFixture.obj"
    @API@
  EndImport
EndDeclareModule

Module Fixture
EndModule
