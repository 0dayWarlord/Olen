      *>this copybook defines the olen-context data structure
      *>used throughout the framework for request/response handling
      01  OLEN-CONTEXT.
          05  OLEN-REQUEST.
              10  OLEN-METHOD                PIC X(10).
                  88  OLEN-METHOD-GET        VALUE "GET".
                  88  OLEN-METHOD-POST       VALUE "POST".
                  88  OLEN-METHOD-PUT        VALUE "PUT".
                  88  OLEN-METHOD-DELETE     VALUE "DELETE".
                  88  OLEN-METHOD-PATCH      VALUE "PATCH".
              10  OLEN-PATH                  PIC X(500).
              10  OLEN-QUERY-STRING          PIC X(1000).
              10  OLEN-HEADERS.
                  15  OLEN-HEADER-HOST       PIC X(255).
                  15  OLEN-HEADER-CONTENT-TYPE PIC X(100).
                  15  OLEN-HEADER-USER-AGENT PIC X(255).
                  15  OLEN-HEADER-ACCEPT     PIC X(255).
              10  OLEN-BODY                  PIC X(10000).
              10  OLEN-BODY-LENGTH           PIC 9(5) COMP.
          05  OLEN-RESPONSE.
              10  OLEN-STATUS                PIC 9(3) COMP.
              10  OLEN-RESPONSE-HEADERS.
                  15  OLEN-RESP-CONTENT-TYPE PIC X(100).
                  15  OLEN-RESP-HEADER-COUNT PIC 9(2) COMP.
                  15  OLEN-RESP-HEADER-TABLE OCCURS 10 TIMES
                      INDEXED BY OLEN-HEADER-IDX.
                      20  OLEN-RESP-HEADER-NAME  PIC X(50).
                      20  OLEN-RESP-HEADER-VALUE PIC X(255).
              10  OLEN-RESPONSE-BODY         PIC X(10000).
              10  OLEN-RESPONSE-BODY-LENGTH  PIC 9(5) COMP.
          05  OLEN-PARAMS.
              10  OLEN-PARAM-COUNT           PIC 9(2) COMP.
              10  OLEN-PARAM-TABLE OCCURS 20 TIMES
                  INDEXED BY OLEN-PARAM-IDX.
                  15  OLEN-PARAM-NAME        PIC X(50).
                  15  OLEN-PARAM-VALUE       PIC X(255).
          05  OLEN-STATE.
              10  OLEN-IS-HANDLED            PIC X.
                  88  OLEN-HANDLED           VALUE "Y".
                  88  OLEN-NOT-HANDLED       VALUE "N".
              10  OLEN-MIDDLEWARE-INDEX      PIC 9(2) COMP.

