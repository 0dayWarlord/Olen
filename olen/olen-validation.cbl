      *>provides schema-like validation helpers
       IDENTIFICATION DIVISION.
       PROGRAM-ID. OLEN-VALIDATION.
       AUTHOR. tiramisu.
       DATE-WRITTEN. 2024.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-TEMP-INT                PIC S9(9) COMP.
       01  WS-TEMP-STR                PIC X(255).
       01  WS-LEN                     PIC 9(5) COMP.
       01  WS-IS-NUMERIC              PIC X.
           88  WS-NUMERIC-TRUE        VALUE "Y".
           88  WS-NUMERIC-FALSE       VALUE "N".
       01  WS-I                       PIC 9(5) COMP.

       LINKAGE SECTION.
           COPY "olen-context.cpy" REPLACING ==01  OLEN-CONTEXT.== BY ==01  LK-CONTEXT.==.
       01  LK-PARAM-NAME              PIC X(50).
       01  LK-MIN-VALUE               PIC S9(9) COMP.
       01  LK-MAX-VALUE               PIC S9(9) COMP.
       01  LK-FIELD-VALUE             PIC X(255).
       01  LK-FIELD-NAME              PIC X(50).
       01  LK-MIN-LENGTH              PIC 9(5) COMP.
       01  LK-MAX-LENGTH              PIC 9(5) COMP.
       01  LK-VALIDATION-RESULT       PIC X.
           88  LK-VALID               VALUE "Y".
           88  LK-INVALID             VALUE "N".

       PROCEDURE DIVISION.
       
       ENTRY "OLEN-VALIDATE-INT-PARAM" USING LK-CONTEXT LK-PARAM-NAME 
                                LK-MIN-VALUE LK-MAX-VALUE 
                                LK-VALIDATION-RESULT.
       OLEN-VALIDATE-INT-PARAM-ENTRY.
      *>validate an integer parameter from route params
           SET LK-INVALID TO TRUE
           
      *>get parameter value
           CALL "OLEN-GET-PARAM" USING
               BY REFERENCE LK-CONTEXT
               BY REFERENCE LK-PARAM-NAME
               BY REFERENCE WS-TEMP-STR
           END-CALL
           
           IF WS-TEMP-STR = SPACES
               GOBACK
           END-IF
           
      *>check if numeric
           PERFORM CHECK-NUMERIC
           
           IF WS-NUMERIC-FALSE
               GOBACK
           END-IF
           
      *>convert to integer
           COMPUTE WS-TEMP-INT = FUNCTION NUMVAL(WS-TEMP-STR)
           
      *>check range
           IF WS-TEMP-INT >= LK-MIN-VALUE 
              AND WS-TEMP-INT <= LK-MAX-VALUE
               SET LK-VALID TO TRUE
           END-IF
           
           GOBACK.

       CHECK-NUMERIC.
           SET WS-NUMERIC-FALSE TO TRUE
           MOVE FUNCTION LENGTH(FUNCTION TRIM(WS-TEMP-STR)) TO WS-LEN
           
           IF WS-LEN = 0
               EXIT PARAGRAPH
           END-IF
           
      *>simple numeric check - all characters should be digits or minus sign
           MOVE 1 TO WS-I
           SET WS-NUMERIC-TRUE TO TRUE
           PERFORM UNTIL WS-I > WS-LEN
               IF WS-TEMP-STR(WS-I:1) NOT NUMERIC
                   AND WS-TEMP-STR(WS-I:1) NOT = "-"
                   SET WS-NUMERIC-FALSE TO TRUE
                   EXIT PERFORM
               END-IF
               ADD 1 TO WS-I
           END-PERFORM
           .

       ENTRY "OLEN-VALIDATE-REQUIRED-FIELD" USING LK-FIELD-VALUE LK-FIELD-NAME 
                                LK-VALIDATION-RESULT.
       OLEN-VALIDATE-REQUIRED-FIELD-ENTRY.
      *>validate that a required field is not empty
           SET LK-INVALID TO TRUE
           
           IF FUNCTION TRIM(LK-FIELD-VALUE) NOT = SPACES
               SET LK-VALID TO TRUE
           END-IF
           
           GOBACK.

       ENTRY "OLEN-VALIDATE-STRING-LENGTH" USING LK-FIELD-VALUE LK-MIN-LENGTH 
                                LK-MAX-LENGTH LK-VALIDATION-RESULT.
       OLEN-VALIDATE-STRING-LENGTH-ENTRY.
      *>validate string length
           SET LK-INVALID TO TRUE
           
           MOVE FUNCTION LENGTH(FUNCTION TRIM(LK-FIELD-VALUE)) TO WS-LEN
           
           IF WS-LEN >= LK-MIN-LENGTH AND WS-LEN <= LK-MAX-LENGTH
               SET LK-VALID TO TRUE
           END-IF
           
           GOBACK.

       ENTRY "OLEN-VALIDATE-BOOLEAN" USING LK-FIELD-VALUE LK-VALIDATION-RESULT.
       OLEN-VALIDATE-BOOLEAN-ENTRY.
      *>validate boolean (from "true"/"false" text)
           SET LK-INVALID TO TRUE
           
           IF FUNCTION UPPER-CASE(FUNCTION TRIM(LK-FIELD-VALUE)) = 
              "TRUE" OR "FALSE"
               SET LK-VALID TO TRUE
           END-IF
           
           GOBACK.

       END PROGRAM OLEN-VALIDATION.

