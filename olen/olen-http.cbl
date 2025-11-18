      *>handles http parsing, response building, and c runtime integration
       IDENTIFICATION DIVISION.
       PROGRAM-ID. OLEN-HTTP.
       AUTHOR. tiramisu.
       DATE-WRITTEN. 2024.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-HTTP-REQUEST-BUFFER     PIC X(10000).
       01  WS-HTTP-RESPONSE-BUFFER    PIC X(10000).
       01  WS-BUFFER-POS              PIC 9(5) COMP.
       01  WS-LINE-END                PIC X(2) VALUE X"0D0A".
       01  WS-SPACE                   PIC X VALUE SPACE.
       01  WS-COLON                   PIC X VALUE ":".
       01  WS-SLASH                   PIC X VALUE "/".
       01  WS-QUESTION                PIC X VALUE "?".
       01  WS-AMPERSAND               PIC X VALUE "&".
       01  WS-EQUALS                  PIC X VALUE "=".
       01  WS-I                       PIC 9(5) COMP.
       01  WS-J                       PIC 9(5) COMP.
       01  WS-K                       PIC 9(5) COMP.
       01  WS-LEN                     PIC 9(5) COMP.
       01  WS-FOUND                   PIC X.
           88  WS-FOUND-TRUE          VALUE "Y".
           88  WS-FOUND-FALSE         VALUE "N".
       01  WS-HEADER-NAME             PIC X(50).
       01  WS-HEADER-VALUE            PIC X(255).
       01  WS-STATUS-STR              PIC X(10).
       01  WS-LENGTH-STR              PIC X(10).

       LINKAGE SECTION.
           COPY "olen-context.cpy" REPLACING ==01  OLEN-CONTEXT.== BY ==01  LK-CONTEXT.==.
       01  LK-REQUEST-BUFFER          PIC X(10000).
       01  LK-REQUEST-LENGTH          PIC 9(5) COMP.
       01  LK-STATUS                  PIC 9(3) COMP.
       01  LK-BODY                    PIC X(10000).
       01  LK-HEADER-NAME             PIC X(50).
       01  LK-HEADER-VALUE            PIC X(255).
       01  LK-PARAM-NAME              PIC X(50).
       01  LK-PARAM-VALUE             PIC X(255).

       PROCEDURE DIVISION.
       
       ENTRY "OLEN-PARSE-REQUEST" USING LK-CONTEXT LK-REQUEST-BUFFER 
                                LK-REQUEST-LENGTH.
       OLEN-PARSE-REQUEST-ENTRY.
      *>parse http request into context
           INITIALIZE LK-CONTEXT
           SET OLEN-NOT-HANDLED OF LK-CONTEXT TO TRUE
           MOVE ZERO TO OLEN-STATUS OF LK-CONTEXT
           
      *>parse request line (method path http/version)
           PERFORM PARSE-REQUEST-LINE
           
      *>parse headers
           PERFORM PARSE-HEADERS
           
      *>parse body (if present)
           PERFORM PARSE-BODY
           
           GOBACK.

       PARSE-REQUEST-LINE.
      *>find first space (end of method)
           MOVE 1 TO WS-I
           PERFORM UNTIL WS-I > LK-REQUEST-LENGTH
               OR WS-I > 10
               OR LK-REQUEST-BUFFER(WS-I:1) = WS-SPACE
               ADD 1 TO WS-I
           END-PERFORM
           
           IF WS-I <= 10
               SUBTRACT 1 FROM WS-I
               MOVE LK-REQUEST-BUFFER(1:WS-I) TO 
                   OLEN-METHOD OF LK-CONTEXT
               ADD 2 TO WS-I
           END-IF
           
      *>find path (until space or ?)
           MOVE WS-I TO WS-J
           PERFORM UNTIL WS-J > LK-REQUEST-LENGTH
               OR LK-REQUEST-BUFFER(WS-J:1) = WS-SPACE
               OR LK-REQUEST-BUFFER(WS-J:1) = WS-QUESTION
               ADD 1 TO WS-J
           END-PERFORM
           
           COMPUTE WS-LEN = WS-J - WS-I
           IF WS-LEN > 0 AND WS-LEN <= 500
               MOVE LK-REQUEST-BUFFER(WS-I:WS-LEN) TO 
                   OLEN-PATH OF LK-CONTEXT
           END-IF
           
      *>check for query string
           IF WS-J <= LK-REQUEST-LENGTH 
              AND LK-REQUEST-BUFFER(WS-J:1) = WS-QUESTION
               ADD 1 TO WS-J
               MOVE WS-J TO WS-K
               PERFORM UNTIL WS-K > LK-REQUEST-LENGTH
                   OR LK-REQUEST-BUFFER(WS-K:1) = WS-SPACE
                   ADD 1 TO WS-K
               END-PERFORM
               COMPUTE WS-LEN = WS-K - WS-J
               IF WS-LEN > 0 AND WS-LEN <= 1000
                   MOVE LK-REQUEST-BUFFER(WS-J:WS-LEN) TO 
                       OLEN-QUERY-STRING OF LK-CONTEXT
               END-IF
           END-IF
           .

       PARSE-HEADERS.
      *>find end of request line (crlf)
           MOVE 1 TO WS-I
           PERFORM UNTIL WS-I > LK-REQUEST-LENGTH - 1
               IF LK-REQUEST-BUFFER(WS-I:2) = WS-LINE-END
                   ADD 2 TO WS-I
                   EXIT PERFORM
               END-IF
               ADD 1 TO WS-I
           END-PERFORM
           
      *>parse headers line by line
           PERFORM UNTIL WS-I > LK-REQUEST-LENGTH - 1
      *>check for end of headers (blank line)
               IF LK-REQUEST-BUFFER(WS-I:2) = WS-LINE-END
                   ADD 2 TO WS-I
                   EXIT PERFORM
               END-IF
               
      *>find end of header line
               MOVE WS-I TO WS-J
               PERFORM UNTIL WS-J > LK-REQUEST-LENGTH - 1
                   IF LK-REQUEST-BUFFER(WS-J:2) = WS-LINE-END
                       EXIT PERFORM
                   END-IF
                   ADD 1 TO WS-J
               END-PERFORM
               
      *>parse header name:value
               PERFORM PARSE-HEADER-LINE
               
               COMPUTE WS-I = WS-J + 2
           END-PERFORM
           .

       PARSE-HEADER-LINE.
      *>find colon
           MOVE WS-I TO WS-K
           SET WS-FOUND-FALSE TO TRUE
           PERFORM UNTIL WS-K >= WS-J
               IF LK-REQUEST-BUFFER(WS-K:1) = WS-COLON
                   SET WS-FOUND-TRUE TO TRUE
                   EXIT PERFORM
               END-IF
               ADD 1 TO WS-K
           END-PERFORM
           
           IF WS-FOUND-TRUE
      *>extract header name
               COMPUTE WS-LEN = WS-K - WS-I
               IF WS-LEN > 0 AND WS-LEN <= 50
                   MOVE LK-REQUEST-BUFFER(WS-I:WS-LEN) TO 
                       WS-HEADER-NAME
                   ADD 1 TO WS-K
      *>skip spaces after colon
                   PERFORM UNTIL WS-K >= WS-J
                       OR LK-REQUEST-BUFFER(WS-K:1) <> WS-SPACE
                       ADD 1 TO WS-K
                   END-PERFORM
      *>extract header value
                   COMPUTE WS-LEN = WS-J - WS-K
                   IF WS-LEN > 0 AND WS-LEN <= 255
                       MOVE LK-REQUEST-BUFFER(WS-K:WS-LEN) TO 
                           WS-HEADER-VALUE
                       
      *>store common headers
                       IF FUNCTION UPPER-CASE(WS-HEADER-NAME) = "HOST"
                           MOVE WS-HEADER-VALUE TO 
                               OLEN-HEADER-HOST OF LK-CONTEXT
                       END-IF
                       IF FUNCTION UPPER-CASE(WS-HEADER-NAME) = 
                          "CONTENT-TYPE"
                           MOVE WS-HEADER-VALUE TO 
                               OLEN-HEADER-CONTENT-TYPE OF LK-CONTEXT
                       END-IF
                       IF FUNCTION UPPER-CASE(WS-HEADER-NAME) = 
                          "USER-AGENT"
                           MOVE WS-HEADER-VALUE TO 
                               OLEN-HEADER-USER-AGENT OF LK-CONTEXT
                       END-IF
                       IF FUNCTION UPPER-CASE(WS-HEADER-NAME) = "ACCEPT"
                           MOVE WS-HEADER-VALUE TO 
                               OLEN-HEADER-ACCEPT OF LK-CONTEXT
                       END-IF
                   END-IF
               END-IF
           END-IF
           .

       PARSE-BODY.
      *>body starts after blank line (crlf crlf)
      *>ws-i should be at start of body now
           IF WS-I <= LK-REQUEST-LENGTH
               COMPUTE WS-LEN = LK-REQUEST-LENGTH - WS-I + 1
               IF WS-LEN > 0 AND WS-LEN <= 10000
                   MOVE LK-REQUEST-BUFFER(WS-I:WS-LEN) TO 
                       OLEN-BODY OF LK-CONTEXT
                   MOVE WS-LEN TO 
                       OLEN-BODY-LENGTH OF LK-CONTEXT
               END-IF
           END-IF
           .

       ENTRY "OLEN-SET-RESPONSE-STATUS" USING LK-CONTEXT LK-STATUS.
       OLEN-SET-STATUS-ENTRY.
           MOVE LK-STATUS TO OLEN-STATUS OF LK-CONTEXT
           GOBACK.

       ENTRY "OLEN-SET-RESPONSE-BODY" USING LK-CONTEXT LK-BODY.
       OLEN-SET-BODY-ENTRY.
           MOVE LK-BODY TO OLEN-RESPONSE-BODY OF LK-CONTEXT
           MOVE FUNCTION LENGTH(FUNCTION TRIM(LK-BODY)) TO 
               OLEN-RESPONSE-BODY-LENGTH OF LK-CONTEXT
           GOBACK.

       ENTRY "OLEN-SET-RESPONSE-HEADER" USING LK-CONTEXT LK-HEADER-NAME LK-HEADER-VALUE.
       OLEN-SET-HEADER-ENTRY.
           IF OLEN-RESP-HEADER-COUNT OF LK-CONTEXT < 10
               ADD 1 TO OLEN-RESP-HEADER-COUNT OF LK-CONTEXT
               SET OLEN-HEADER-IDX TO 
                   OLEN-RESP-HEADER-COUNT OF LK-CONTEXT
               MOVE LK-HEADER-NAME TO 
                   OLEN-RESP-HEADER-NAME OF LK-CONTEXT(OLEN-HEADER-IDX)
               MOVE LK-HEADER-VALUE TO 
                   OLEN-RESP-HEADER-VALUE OF LK-CONTEXT(OLEN-HEADER-IDX)
           END-IF
           GOBACK.

       ENTRY "OLEN-SET-JSON-RESPONSE" USING LK-CONTEXT LK-BODY.
       OLEN-SET-JSON-ENTRY.
      *>set json response with proper content type
           MOVE "application/json" TO 
               OLEN-RESP-CONTENT-TYPE OF LK-CONTEXT
           MOVE LK-BODY TO OLEN-RESPONSE-BODY OF LK-CONTEXT
           MOVE FUNCTION LENGTH(FUNCTION TRIM(LK-BODY)) TO 
               OLEN-RESPONSE-BODY-LENGTH OF LK-CONTEXT
           GOBACK.

       ENTRY "OLEN-GET-PARAM" USING LK-CONTEXT LK-PARAM-NAME LK-PARAM-VALUE.
       OLEN-GET-PARAM-ENTRY.
      *>get route parameter by name
           MOVE SPACES TO LK-PARAM-VALUE
           SET WS-FOUND-FALSE TO TRUE
           
           PERFORM VARYING OLEN-PARAM-IDX FROM 1 BY 1
               UNTIL OLEN-PARAM-IDX > 
                     OLEN-PARAM-COUNT OF LK-CONTEXT
               IF FUNCTION UPPER-CASE(
                  OLEN-PARAM-NAME OF LK-CONTEXT(OLEN-PARAM-IDX)) = 
                  FUNCTION UPPER-CASE(LK-PARAM-NAME)
                   MOVE OLEN-PARAM-VALUE OF LK-CONTEXT(OLEN-PARAM-IDX)
                       TO LK-PARAM-VALUE
                   SET WS-FOUND-TRUE TO TRUE
                   EXIT PERFORM
               END-IF
           END-PERFORM
           
           GOBACK.

       ENTRY "OLEN-GET-QUERY-PARAM" USING LK-CONTEXT LK-PARAM-NAME LK-PARAM-VALUE.
       OLEN-GET-QUERY-PARAM-ENTRY.
      *>get query parameter by name
           MOVE SPACES TO LK-PARAM-VALUE
           SET WS-FOUND-FALSE TO TRUE
           
      *>parse query string
           IF OLEN-QUERY-STRING OF LK-CONTEXT NOT = SPACES
               PERFORM PARSE-QUERY-STRING
           END-IF
           
           GOBACK.

       PARSE-QUERY-STRING.
      *>simple query string parsing: name=value&name2=value2
           MOVE 1 TO WS-I
           MOVE OLEN-QUERY-STRING OF LK-CONTEXT TO WS-HTTP-REQUEST-BUFFER
           
           PERFORM UNTIL WS-I > FUNCTION LENGTH(WS-HTTP-REQUEST-BUFFER)
      *>find parameter name
               MOVE WS-I TO WS-J
               PERFORM UNTIL WS-J > 
                         FUNCTION LENGTH(WS-HTTP-REQUEST-BUFFER)
                   OR WS-HTTP-REQUEST-BUFFER(WS-J:1) = WS-EQUALS
                   OR WS-HTTP-REQUEST-BUFFER(WS-J:1) = WS-AMPERSAND
                   ADD 1 TO WS-J
               END-PERFORM
               
               IF WS-HTTP-REQUEST-BUFFER(WS-J:1) = WS-EQUALS
      *>found name=value pair
                   COMPUTE WS-LEN = WS-J - WS-I
                   IF WS-LEN > 0 AND WS-LEN <= 50
                       MOVE WS-HTTP-REQUEST-BUFFER(WS-I:WS-LEN) TO 
                           WS-HEADER-NAME
                       
                       IF FUNCTION UPPER-CASE(WS-HEADER-NAME) = 
                          FUNCTION UPPER-CASE(LK-PARAM-NAME)
      *>found matching parameter
                           ADD 1 TO WS-J
                           MOVE WS-J TO WS-K
                           PERFORM UNTIL WS-K > 
                                     FUNCTION LENGTH(WS-HTTP-REQUEST-BUFFER)
                               OR WS-HTTP-REQUEST-BUFFER(WS-K:1) = 
                                  WS-AMPERSAND
                               ADD 1 TO WS-K
                           END-PERFORM
                           
                           COMPUTE WS-LEN = WS-K - WS-J
                           IF WS-LEN > 0 AND WS-LEN <= 255
                               MOVE WS-HTTP-REQUEST-BUFFER(WS-J:WS-LEN) TO 
                                   LK-PARAM-VALUE
                               SET WS-FOUND-TRUE TO TRUE
                               EXIT PERFORM
                           END-IF
                       END-IF
                   END-IF
               END-IF
               
      *>move to next parameter
               IF WS-HTTP-REQUEST-BUFFER(WS-J:1) = WS-AMPERSAND
                   ADD 1 TO WS-J
               END-IF
               MOVE WS-J TO WS-I
           END-PERFORM
           .

       ENTRY "OLEN-BUILD-RESPONSE" USING LK-CONTEXT LK-REQUEST-BUFFER.
       OLEN-BUILD-RESPONSE-ENTRY.
      *>build http response from context
           INITIALIZE LK-REQUEST-BUFFER
           MOVE 1 TO WS-BUFFER-POS
           
      *>determine status text based on code
           IF OLEN-STATUS OF LK-CONTEXT = 200
               MOVE "OK" TO WS-HEADER-VALUE
           ELSE
               IF OLEN-STATUS OF LK-CONTEXT = 404
                   MOVE "Not Found" TO WS-HEADER-VALUE
               ELSE
                   IF OLEN-STATUS OF LK-CONTEXT = 400
                       MOVE "Bad Request" TO WS-HEADER-VALUE
                   ELSE
                       IF OLEN-STATUS OF LK-CONTEXT = 500
                           MOVE "Internal Server Error" TO WS-HEADER-VALUE
                       ELSE
                           IF OLEN-STATUS OF LK-CONTEXT = 201
                               MOVE "Created" TO WS-HEADER-VALUE
                           ELSE
                               MOVE "OK" TO WS-HEADER-VALUE
                           END-IF
                       END-IF
                   END-IF
               END-IF
           END-IF
           
      *>build status line: HTTP/1.1 status reason
           MOVE OLEN-STATUS OF LK-CONTEXT TO WS-STATUS-STR
           STRING "HTTP/1.1 " DELIMITED BY SIZE
                  FUNCTION TRIM(WS-STATUS-STR) DELIMITED BY SIZE
                  " " DELIMITED BY SIZE
                  WS-HEADER-VALUE DELIMITED BY SIZE
                  WS-LINE-END DELIMITED BY SIZE
                  INTO LK-REQUEST-BUFFER
                  WITH POINTER WS-BUFFER-POS
           END-STRING
           
      *>add content-type header
           IF OLEN-RESP-CONTENT-TYPE OF LK-CONTEXT NOT = SPACES
               STRING "Content-Type: " DELIMITED BY SIZE
                      OLEN-RESP-CONTENT-TYPE OF LK-CONTEXT 
                          DELIMITED BY SIZE
                      WS-LINE-END DELIMITED BY SIZE
                      INTO LK-REQUEST-BUFFER
                      WITH POINTER WS-BUFFER-POS
               END-STRING
           ELSE
               STRING "Content-Type: text/plain" DELIMITED BY SIZE
                      WS-LINE-END DELIMITED BY SIZE
                      INTO LK-REQUEST-BUFFER
                      WITH POINTER WS-BUFFER-POS
               END-STRING
           END-IF
           
      *>add content-length header
           MOVE OLEN-RESPONSE-BODY-LENGTH OF LK-CONTEXT TO WS-LENGTH-STR
           STRING "Content-Length: " DELIMITED BY SIZE
                  FUNCTION TRIM(WS-LENGTH-STR) 
                      DELIMITED BY SIZE
                  WS-LINE-END DELIMITED BY SIZE
                  INTO LK-REQUEST-BUFFER
                  WITH POINTER WS-BUFFER-POS
           END-STRING
           
      *>add custom headers
           PERFORM VARYING OLEN-HEADER-IDX FROM 1 BY 1
               UNTIL OLEN-HEADER-IDX > 
                     OLEN-RESP-HEADER-COUNT OF LK-CONTEXT
               STRING OLEN-RESP-HEADER-NAME OF LK-CONTEXT(OLEN-HEADER-IDX)
                      DELIMITED BY SIZE
                      ": " DELIMITED BY SIZE
                      OLEN-RESP-HEADER-VALUE OF LK-CONTEXT(OLEN-HEADER-IDX)
                      DELIMITED BY SIZE
                      WS-LINE-END DELIMITED BY SIZE
                      INTO LK-REQUEST-BUFFER
                      WITH POINTER WS-BUFFER-POS
               END-STRING
           END-PERFORM
           
      *>blank line before body
           STRING WS-LINE-END DELIMITED BY SIZE
                  INTO LK-REQUEST-BUFFER
                  WITH POINTER WS-BUFFER-POS
           END-STRING
           
      *>add body
           IF OLEN-RESPONSE-BODY-LENGTH OF LK-CONTEXT > 0
               STRING OLEN-RESPONSE-BODY OF LK-CONTEXT
                      (1:OLEN-RESPONSE-BODY-LENGTH OF LK-CONTEXT)
                      DELIMITED BY SIZE
                      INTO LK-REQUEST-BUFFER
                      WITH POINTER WS-BUFFER-POS
               END-STRING
           END-IF
           
      *>add null terminator for c compatibility
           IF WS-BUFFER-POS <= 10000
               MOVE X"00" TO LK-REQUEST-BUFFER(WS-BUFFER-POS:1)
           END-IF
           
           GOBACK.

       END PROGRAM OLEN-HTTP.

