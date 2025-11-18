      *>handles route registration and dispatch
       IDENTIFICATION DIVISION.
       PROGRAM-ID. OLEN-ROUTING.
       AUTHOR. tiramisu.
       DATE-WRITTEN. 2024.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
      *>maximum number of routes
       01  OLEN-MAX-ROUTES            PIC 9(2) VALUE 64.
       01  OLEN-ROUTE-COUNT           PIC 9(2) IS EXTERNAL.
       
      *>route table structure
       01  OLEN-ROUTE-TABLE           IS EXTERNAL.
           05  OLEN-ROUTE OCCURS 64 TIMES
               INDEXED BY OLEN-ROUTE-IDX.
               10  OLEN-ROUTE-METHOD      PIC X(10).
               10  OLEN-ROUTE-PATH        PIC X(500).
               10  OLEN-ROUTE-HANDLER     PIC X(30).
               10  OLEN-ROUTE-MIDDLEWARE-COUNT PIC 9(2).
               10  OLEN-ROUTE-MIDDLEWARE  PIC X(30) OCCURS 10 TIMES.
       
       01  WS-TEMP-PATH                PIC X(500).
       01  WS-TEMP-METHOD              PIC X(10).
       01  WS-INCOMING-METHOD          PIC X(10).
       01  WS-INCOMING-PATH            PIC X(500).
       01  WS-STORED-METHOD            PIC X(10).
       01  WS-STORED-PATH              PIC X(500).
       01  WS-FOUND                    PIC X.
           88  WS-ROUTE-FOUND          VALUE "Y".
           88  WS-ROUTE-NOT-FOUND      VALUE "N".
       01  WS-MATCHED-ROUTE            PIC 9(2).
       01  WS-PATH-LEN                 PIC 9(4).
       01  WS-PARAM-START              PIC 9(4).
       01  WS-PARAM-END                PIC 9(4).
       01  WS-PARAM-NAME               PIC X(50).
       01  WS-PARAM-VALUE              PIC X(255).
       01  WS-I                        PIC 9(4).
       01  WS-J                        PIC 9(4).
       01  WS-PARAM-COUNT              PIC 9(2).

       LINKAGE SECTION.
       01  LK-METHOD                   PIC X(10).
       01  LK-PATH                     PIC X(500).
       01  LK-HANDLER                  PIC X(30).
           COPY "olen-context.cpy" REPLACING ==01  OLEN-CONTEXT.== BY ==01  LK-CONTEXT.==.

       PROCEDURE DIVISION.

       ENTRY "OLEN-INIT-ROUTING".
       OLEN-INIT-ROUTING-ENTRY.
      *>initialize the routing system
           MOVE ZERO TO OLEN-ROUTE-COUNT
           GOBACK.

       ENTRY "OLEN-REGISTER-ROUTE" USING LK-METHOD LK-PATH LK-HANDLER.
       OLEN-REGISTER-ROUTE-ENTRY.
           IF OLEN-ROUTE-COUNT >= OLEN-MAX-ROUTES
               DISPLAY "ERROR: Maximum routes exceeded"
               GOBACK
           END-IF
           
           ADD 1 TO OLEN-ROUTE-COUNT
           SET OLEN-ROUTE-IDX TO OLEN-ROUTE-COUNT
           MOVE LK-METHOD TO OLEN-ROUTE-METHOD(OLEN-ROUTE-IDX)
           MOVE LK-PATH TO OLEN-ROUTE-PATH(OLEN-ROUTE-IDX)
           MOVE LK-HANDLER TO OLEN-ROUTE-HANDLER(OLEN-ROUTE-IDX)
           MOVE ZERO TO OLEN-ROUTE-MIDDLEWARE-COUNT(OLEN-ROUTE-IDX)
           
           GOBACK.

       ENTRY "OLEN-FIND-ROUTE" USING LK-METHOD LK-PATH.
       OLEN-FIND-ROUTE-ENTRY.
           SET WS-ROUTE-NOT-FOUND TO TRUE
           MOVE ZERO TO WS-MATCHED-ROUTE
           
           PERFORM VARYING OLEN-ROUTE-IDX FROM 1 BY 1
               UNTIL OLEN-ROUTE-IDX > OLEN-ROUTE-COUNT
               
      *>compare route method and path
               MOVE OLEN-ROUTE-METHOD(OLEN-ROUTE-IDX) TO WS-STORED-METHOD
               MOVE LK-METHOD TO WS-INCOMING-METHOD
               MOVE OLEN-ROUTE-PATH(OLEN-ROUTE-IDX) TO WS-STORED-PATH  
               MOVE LK-PATH TO WS-INCOMING-PATH
               
               IF WS-STORED-METHOD = WS-INCOMING-METHOD
                   IF WS-STORED-PATH = WS-INCOMING-PATH
                       SET WS-ROUTE-FOUND TO TRUE
                       MOVE OLEN-ROUTE-IDX TO WS-MATCHED-ROUTE
                       EXIT PERFORM
                   END-IF
               END-IF
           END-PERFORM
           
           GOBACK.

       ENTRY "OLEN-DISPATCH" USING LK-CONTEXT.
       OLEN-DISPATCH-ENTRY.
      *>find matching route
           CALL "OLEN-FIND-ROUTE" USING BY REFERENCE 
               OLEN-METHOD OF LK-CONTEXT
               OLEN-PATH OF LK-CONTEXT
           END-CALL
           
           IF WS-ROUTE-NOT-FOUND
      *>404 not found
               MOVE 404 TO OLEN-STATUS OF LK-CONTEXT
               MOVE "Not Found" TO OLEN-RESPONSE-BODY OF LK-CONTEXT
               MOVE 9 TO OLEN-RESPONSE-BODY-LENGTH OF LK-CONTEXT
               SET OLEN-HANDLED OF LK-CONTEXT TO TRUE
               GOBACK
           END-IF
           
      *>validate matched route index
           IF WS-MATCHED-ROUTE = 0 OR WS-MATCHED-ROUTE > OLEN-ROUTE-COUNT
               MOVE 500 TO OLEN-STATUS OF LK-CONTEXT
               MOVE "Internal Server Error" TO 
                   OLEN-RESPONSE-BODY OF LK-CONTEXT
               MOVE 21 TO OLEN-RESPONSE-BODY-LENGTH OF LK-CONTEXT
               SET OLEN-HANDLED OF LK-CONTEXT TO TRUE
               GOBACK
           END-IF
           
      *>call the handler (handler name is stored in route table)
      *>note: in cobol, we'll use call with the handler name
           SET OLEN-ROUTE-IDX TO WS-MATCHED-ROUTE
           
      *>validate handler name is not empty
           IF OLEN-ROUTE-HANDLER(OLEN-ROUTE-IDX) = SPACES
               MOVE 500 TO OLEN-STATUS OF LK-CONTEXT
               MOVE "Internal Server Error" TO 
                   OLEN-RESPONSE-BODY OF LK-CONTEXT
               MOVE 21 TO OLEN-RESPONSE-BODY-LENGTH OF LK-CONTEXT
               SET OLEN-HANDLED OF LK-CONTEXT TO TRUE
               GOBACK
           END-IF
           
           CALL OLEN-ROUTE-HANDLER(OLEN-ROUTE-IDX) USING 
               BY REFERENCE LK-CONTEXT
               ON EXCEPTION
                   MOVE 500 TO OLEN-STATUS OF LK-CONTEXT
                   MOVE "Handler Not Found" TO 
                       OLEN-RESPONSE-BODY OF LK-CONTEXT
                   MOVE 17 TO OLEN-RESPONSE-BODY-LENGTH OF LK-CONTEXT
                   SET OLEN-HANDLED OF LK-CONTEXT TO TRUE
           END-CALL
           
           GOBACK.

       END PROGRAM OLEN-ROUTING.

