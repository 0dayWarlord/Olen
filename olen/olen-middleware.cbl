      *>handles middleware pipeline execution
       IDENTIFICATION DIVISION.
       PROGRAM-ID. OLEN-MIDDLEWARE.
       AUTHOR. tiramisu.
       DATE-WRITTEN. 2024.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  OLEN-MAX-MIDDLEWARE        PIC 9(2) VALUE 32.
       01  OLEN-MIDDLEWARE-COUNT      PIC 9(2) IS EXTERNAL.
       01  OLEN-MIDDLEWARE-TABLE      IS EXTERNAL.
           05  OLEN-MIDDLEWARE-ENTRY OCCURS 32 TIMES
               INDEXED BY OLEN-MIDDLEWARE-IDX.
               10  OLEN-MIDDLEWARE-NAME   PIC X(30).

       LINKAGE SECTION.
       01  LK-MIDDLEWARE-NAME         PIC X(30).
           COPY "olen-context.cpy" REPLACING ==01  OLEN-CONTEXT.== BY ==01  LK-CONTEXT.==.

       PROCEDURE DIVISION.
       
       ENTRY "OLEN-USE-MIDDLEWARE" USING LK-MIDDLEWARE-NAME.
       OLEN-USE-MIDDLEWARE-ENTRY.
      *>register a middleware
           IF OLEN-MIDDLEWARE-COUNT >= OLEN-MAX-MIDDLEWARE
               DISPLAY "ERROR: Maximum middleware exceeded"
               GOBACK
           END-IF
           
           ADD 1 TO OLEN-MIDDLEWARE-COUNT
           SET OLEN-MIDDLEWARE-IDX TO OLEN-MIDDLEWARE-COUNT
           MOVE LK-MIDDLEWARE-NAME TO 
               OLEN-MIDDLEWARE-NAME(OLEN-MIDDLEWARE-IDX)
           
           GOBACK.

       ENTRY "OLEN-INIT-MIDDLEWARE".
       OLEN-INIT-MIDDLEWARE-ENTRY.
      *>initialize middleware system
           MOVE ZERO TO OLEN-MIDDLEWARE-COUNT
           GOBACK.

       ENTRY "OLEN-EXECUTE-MIDDLEWARE" USING LK-CONTEXT.
       OLEN-EXECUTE-MIDDLEWARE-ENTRY.
      *>execute middleware chain
           MOVE 1 TO OLEN-MIDDLEWARE-INDEX OF LK-CONTEXT
           
      *>skip if no middleware registered
           IF OLEN-MIDDLEWARE-COUNT = 0
               GOBACK
           END-IF
           
           PERFORM UNTIL OLEN-MIDDLEWARE-INDEX OF LK-CONTEXT > 
                         OLEN-MIDDLEWARE-COUNT
               OR OLEN-HANDLED OF LK-CONTEXT
               
               SET OLEN-MIDDLEWARE-IDX TO 
                   OLEN-MIDDLEWARE-INDEX OF LK-CONTEXT
               
      *>call the middleware
               CALL OLEN-MIDDLEWARE-NAME(OLEN-MIDDLEWARE-IDX)
                   USING BY REFERENCE LK-CONTEXT
                   ON EXCEPTION
                       CONTINUE
               END-CALL
               
      *>if middleware didn't handle the request, continue
               IF OLEN-NOT-HANDLED OF LK-CONTEXT
                   ADD 1 TO OLEN-MIDDLEWARE-INDEX OF LK-CONTEXT
               ELSE
                   EXIT PERFORM
               END-IF
           END-PERFORM
           
           GOBACK.

       END PROGRAM OLEN-MIDDLEWARE.

