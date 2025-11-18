      *>handles plugin registration and initialization
       IDENTIFICATION DIVISION.
       PROGRAM-ID. OLEN-PLUGIN.
       AUTHOR. tiramisu.
       DATE-WRITTEN. 2024.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  OLEN-MAX-PLUGINS           PIC 9(2) VALUE 16.
       01  OLEN-PLUGIN-COUNT          PIC 9(2) IS EXTERNAL.
       01  OLEN-PLUGIN-TABLE          IS EXTERNAL.
           05  OLEN-PLUGIN-ENTRY OCCURS 16 TIMES
               INDEXED BY OLEN-PLUGIN-IDX.
               10  OLEN-PLUGIN-NAME       PIC X(30).

       LINKAGE SECTION.
       01  LK-PLUGIN-NAME             PIC X(30).

       PROCEDURE DIVISION.
       
       ENTRY "OLEN-REGISTER-PLUGIN" USING LK-PLUGIN-NAME.
       OLEN-REGISTER-PLUGIN-ENTRY.
      *>register a plugin
           IF OLEN-PLUGIN-COUNT >= OLEN-MAX-PLUGINS
               DISPLAY "ERROR: Maximum plugins exceeded"
               GOBACK
           END-IF
           
           ADD 1 TO OLEN-PLUGIN-COUNT
           SET OLEN-PLUGIN-IDX TO OLEN-PLUGIN-COUNT
           MOVE LK-PLUGIN-NAME TO 
               OLEN-PLUGIN-NAME(OLEN-PLUGIN-IDX)
           
      *>call the plugin's initialization function
      *>plugin init function should use olen's public api to register
      *>routes, middleware, etc
           CALL LK-PLUGIN-NAME
           
           GOBACK.

       END PROGRAM OLEN-PLUGIN.

