      *>core framework initialization and request handling
       IDENTIFICATION DIVISION.
       PROGRAM-ID. OLEN-MAIN.
       AUTHOR. tiramisu.
       DATE-WRITTEN. 2024.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-INITIALIZED             PIC X.
           88  WS-INIT-TRUE           VALUE "Y".
           88  WS-INIT-FALSE          VALUE "N".
       01  WS-PORT                    PIC 9(5) COMP.
       01  WS-REQUEST-BUFFER          PIC X(10000).
       01  WS-RESPONSE-BUFFER         PIC X(10000).
       01  WS-METHOD                  PIC X(10).
       01  WS-PATH                    PIC X(500).
       01  WS-HANDLER                 PIC X(30).
           COPY "olen-context.cpy" REPLACING ==01  OLEN-CONTEXT.== BY ==01  WS-CONTEXT.==.

       LINKAGE SECTION.
      *>c runtime request structure (sizes must match C exactly)
       01  LK-C-REQUEST.
           05  LK-C-METHOD            PIC X(11).
           05  LK-C-PATH              PIC X(501).
           05  LK-C-QUERY             PIC X(1001).
           05  LK-C-HEADERS           PIC X(2000).
           05  LK-C-BODY              PIC X(10001).
           05  LK-C-BODY-LEN          PIC S9(9) COMP.
           05  LK-C-REQ-LEN           PIC S9(9) COMP.
           05  LK-C-REQ-BUF           PIC X(10001).
      *>c runtime response structure
       01  LK-C-RESPONSE.
           05  LK-C-STATUS            PIC S9(9) COMP.
           05  LK-C-RESP-HEADERS      PIC X(2000).
           05  LK-C-RESP-BODY         PIC X(10001).
           05  LK-C-RESP-BODY-LEN     PIC S9(9) COMP.
           05  LK-C-RESP-BUF          PIC X(10001).
      *>for route registration
       01  LK-METHOD                  PIC X(10).
       01  LK-PATH                    PIC X(500).
       01  LK-HANDLER                 PIC X(30).
       01  LK-PORT                    PIC 9(5) COMP.

       PROCEDURE DIVISION.
       
       ENTRY "INIT-OLEN".
       INIT-OLEN-ENTRY.
      *>initialize the olen framework
           SET WS-INIT-FALSE TO TRUE
           
      *>initialize routing table
           CALL "OLEN-INIT-ROUTING"
      *>initialize middleware chain (handled by middleware module)
      *>initialize plugins (handled by plugin module)
           
           SET WS-INIT-TRUE TO TRUE
           DISPLAY "Olen framework initialized"
           
           GOBACK.

       ENTRY "OLEN-LISTEN" USING LK-PORT.
       OLEN-LISTEN-ENTRY.
      *>start the http server
      *>this will be called from the main program
      *>the actual listening is done by the c runtime
      *>this procedure just validates and stores the port
           IF LK-PORT < 1 OR LK-PORT > 65535
               DISPLAY "ERROR: Invalid port number"
               GOBACK
           END-IF
           
           MOVE LK-PORT TO WS-PORT
           DISPLAY "Starting Olen server on port " WS-PORT
           
      *>the c runtime main() will handle the actual server loop
      *>this is just a placeholder that the cobol code can call
           
           GOBACK.

       ENTRY "OLEN-HANDLE-REQUEST" USING LK-C-REQUEST LK-C-RESPONSE.
       OLEN-HANDLE-REQUEST-ENTRY.
      *>handle an http request from the c runtime
      *>this is the main entry point called by the c http server
           
      *>initialize context
           INITIALIZE WS-CONTEXT
           SET OLEN-NOT-HANDLED OF WS-CONTEXT TO TRUE
           
      *>copy pre-parsed data from c runtime
           MOVE LK-C-METHOD TO OLEN-METHOD OF WS-CONTEXT
           MOVE LK-C-PATH TO OLEN-PATH OF WS-CONTEXT
           MOVE LK-C-QUERY TO OLEN-QUERY-STRING OF WS-CONTEXT
           MOVE LK-C-BODY TO OLEN-BODY OF WS-CONTEXT
           MOVE LK-C-BODY-LEN TO OLEN-BODY-LENGTH OF WS-CONTEXT
           
      *>convert null bytes from c to spaces for cobol compatibility
           INSPECT OLEN-METHOD OF WS-CONTEXT 
               REPLACING ALL X"00" BY SPACE
           INSPECT OLEN-PATH OF WS-CONTEXT 
               REPLACING ALL X"00" BY SPACE
           INSPECT OLEN-QUERY-STRING OF WS-CONTEXT 
               REPLACING ALL X"00" BY SPACE
           
      *>trim to remove leading/trailing spaces
           MOVE FUNCTION TRIM(OLEN-METHOD OF WS-CONTEXT) 
               TO OLEN-METHOD OF WS-CONTEXT
           MOVE FUNCTION TRIM(OLEN-PATH OF WS-CONTEXT) 
               TO OLEN-PATH OF WS-CONTEXT
           MOVE FUNCTION TRIM(OLEN-QUERY-STRING OF WS-CONTEXT) 
               TO OLEN-QUERY-STRING OF WS-CONTEXT
           
      *>execute middleware chain
           CALL "OLEN-EXECUTE-MIDDLEWARE" USING
               BY REFERENCE WS-CONTEXT
           END-CALL
           
      *>if not handled by middleware, dispatch to route
           IF OLEN-NOT-HANDLED OF WS-CONTEXT
               CALL "OLEN-DISPATCH" USING
                   BY REFERENCE WS-CONTEXT
               END-CALL
           END-IF
           
      *>build http response
           CALL "OLEN-BUILD-RESPONSE" USING
               BY REFERENCE WS-CONTEXT
               BY REFERENCE WS-RESPONSE-BUFFER
           END-CALL
           
      *>copy response to c structure
      *>initialize response structure first to avoid garbage in upper bytes
           INITIALIZE LK-C-RESPONSE
           
      *>copy status as a full 4-byte integer
           COMPUTE LK-C-STATUS = OLEN-STATUS OF WS-CONTEXT
           MOVE OLEN-RESPONSE-BODY OF WS-CONTEXT TO LK-C-RESP-BODY
           COMPUTE LK-C-RESP-BODY-LEN = 
               OLEN-RESPONSE-BODY-LENGTH OF WS-CONTEXT
           MOVE WS-RESPONSE-BUFFER TO LK-C-RESP-BUF
           
           GOBACK.

       ENTRY "OLEN-REGISTER-GET" USING LK-PATH LK-HANDLER.
       OLEN-REGISTER-GET-ENTRY.
      *>register a get route
           MOVE "GET" TO WS-METHOD
           MOVE LK-PATH TO WS-PATH
           MOVE LK-HANDLER TO WS-HANDLER
           CALL "OLEN-REGISTER-ROUTE" USING
               BY REFERENCE WS-METHOD
               BY REFERENCE WS-PATH
               BY REFERENCE WS-HANDLER
           END-CALL
           GOBACK.

       ENTRY "OLEN-REGISTER-POST" USING LK-PATH LK-HANDLER.
       OLEN-REGISTER-POST-ENTRY.
      *>register a post route
           MOVE "POST" TO WS-METHOD
           MOVE LK-PATH TO WS-PATH
           MOVE LK-HANDLER TO WS-HANDLER
           CALL "OLEN-REGISTER-ROUTE" USING
               BY REFERENCE WS-METHOD
               BY REFERENCE WS-PATH
               BY REFERENCE WS-HANDLER
           END-CALL
           GOBACK.

       ENTRY "OLEN-REGISTER-PUT" USING LK-PATH LK-HANDLER.
       OLEN-REGISTER-PUT-ENTRY.
      *>register a put route
           MOVE "PUT" TO WS-METHOD
           MOVE LK-PATH TO WS-PATH
           MOVE LK-HANDLER TO WS-HANDLER
           CALL "OLEN-REGISTER-ROUTE" USING
               BY REFERENCE WS-METHOD
               BY REFERENCE WS-PATH
               BY REFERENCE WS-HANDLER
           END-CALL
           GOBACK.

       ENTRY "OLEN-REGISTER-DELETE" USING LK-PATH LK-HANDLER.
       OLEN-REGISTER-DELETE-ENTRY.
      *>register a delete route
           MOVE "DELETE" TO WS-METHOD
           MOVE LK-PATH TO WS-PATH
           MOVE LK-HANDLER TO WS-HANDLER
           CALL "OLEN-REGISTER-ROUTE" USING
               BY REFERENCE WS-METHOD
               BY REFERENCE WS-PATH
               BY REFERENCE WS-HANDLER
           END-CALL
           GOBACK.

       END PROGRAM OLEN-MAIN.

