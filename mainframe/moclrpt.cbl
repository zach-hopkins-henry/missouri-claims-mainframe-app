      *-----------------------
       IDENTIFICATION DIVISION.
      *-----------------------
       PROGRAM-ID.    MOCLRPT.
       AUTHOR.        Zach Henry.
      *--------------------
       ENVIRONMENT DIVISION.
      *--------------------
       CONFIGURATION SECTION.
      *-------------
       DATA DIVISION.
      *-------------
       WORKING-STORAGE SECTION.

       COPY MOCLAIMS.

       01  WS-PROGRAM-CONTROLS.
           05 WS-RECORDS-PRINTED      PIC 9(5) VALUE 0.
           05 WS-SUB                  PIC S9(4) COMP VALUE 0.
           05 WS-PARM-CLEAN           PIC X(8) VALUE SPACES.

       01  WS-REPORT-BANNERS.
           05 WS-DIV-HEAVY            PIC X(65) VALUE ALL '='.
           05 WS-DIV-LIGHT            PIC X(65) VALUE ALL '-'.

       01  WS-DETAIL-LINE.
           05 FILLER                  PIC X(4) VALUE '    '.
           05 WS-DET-HEADER           PIC X(50) VALUE SPACES.
           05 FILLER                  PIC X(3) VALUE ' : '.
           05 WS-DET-VALUE            PIC X(15) VALUE SPACES.

       01  WS-ERROR-HANDLING.
           05 WS-ERR-MSG              PIC X(50) VALUE SPACES.
           05 WS-ERR-CDE              PIC X(2) VALUE SPACES.
           05 WS-ERR-PROC             PIC X(15) VALUE SPACES.

       01  WS-SORT-CONTROL.
           05 WS-REC-COUNT            PIC 9(3) VALUE 0.
           05 WS-SORT-IDX             PIC 9(3) VALUE 0.
           05 WS-SORT-TABLE.
              10 WS-SORT-ENTRY OCCURS 300 TIMES.
                 15 WS-SORT-DATE      PIC 9(8).
                 15 WS-SORT-REC-DATA  PIC X(2008).

       LINKAGE SECTION.

       01  LS-JCL-PARM.
           05 LS-PARM-LEN             PIC S9(4) COMP.
           05 LS-PARM-DATA            PIC X(100).

      *------------------
       PROCEDURE DIVISION USING LS-JCL-PARM.
      *------------------
       A0001-MAIN.

           PERFORM B0001-INIT-PROGRAM THRU B0001-EXIT.
           PERFORM C0001-PARSE-JCL-PARM THRU C0001-EXIT.

           IF STAT-INVALID-REQ
              MOVE LS-ERROR-MSG TO WS-ERR-MSG
              MOVE LS-RETURN-STATUS TO WS-ERR-CDE
              MOVE 'C0001-PARM' TO WS-ERR-PROC
              PERFORM Y0001-ERR-HANDLING THRU Y0001-EXIT
           ELSE
              PERFORM D0001-PRINT-REPORT-HDR THRU D0001-EXIT

              IF REQ-SINGLE-ID
                 PERFORM E0001-PROC-SINGLE-REC THRU E0001-EXIT
              ELSE
                 PERFORM F0001-PROC-ALL-RECS THRU F0001-EXIT
              END-IF

              PERFORM Z0001-PRINT-SUMMARY THRU Z0001-EXIT

           END-IF.

       A0001-MAIN-EXIT.
           STOP RUN.

       B0001-INIT-PROGRAM.

           INITIALIZE LS-DB-COMM-AREA.
           INITIALIZE WS-PROGRAM-CONTROLS.
           INITIALIZE WS-ERROR-HANDLING.

       B0001-EXIT.
           EXIT.

       C0001-PARSE-JCL-PARM.

           IF LS-PARM-LEN = 0
              SET REQ-ALL-RECORDS TO TRUE
           ELSE
              MOVE SPACES TO WS-PARM-CLEAN
              IF LS-PARM-LEN <= 8
                 MOVE LS-PARM-DATA(1:LS-PARM-LEN) TO WS-PARM-CLEAN
              ELSE
                 MOVE LS-PARM-DATA(1:8) TO WS-PARM-CLEAN
              END-IF

              IF FUNCTION UPPER-CASE(WS-PARM-CLEAN) = 'ALL'
                 SET REQ-ALL-RECORDS TO TRUE
              ELSE
                 IF WS-PARM-CLEAN(1:8) IS NUMERIC
                    SET REQ-SINGLE-ID TO TRUE
                    COMPUTE LS-REQ-RECORD-ID =
                       FUNCTION NUMVAL(WS-PARM-CLEAN)
                 ELSE
                    SET STAT-INVALID-REQ TO TRUE
                    MOVE 'PARM MUST BE ALL OR 8-DIGIT RECORD-ID'
                       TO LS-ERROR-MSG
                 END-IF
              END-IF

           END-IF.

       C0001-EXIT.
           EXIT.

       D0001-PRINT-REPORT-HDR.

           DISPLAY WS-DIV-HEAVY.
           DISPLAY '  STATE OF MISSOURI - MONTHLY UNEMPLOYMENT CLAIMS'.
           IF REQ-SINGLE-ID
              DISPLAY '  REPORT MODE: SINGLE RECORD LOOKUP ('
                      LS-REQ-RECORD-ID ')'
           ELSE
              DISPLAY '  REPORT MODE: FULL DATABASE REPORT (ALL)'
           END-IF.
           DISPLAY WS-DIV-HEAVY.

       D0001-EXIT.
           EXIT.

       E0001-PROC-SINGLE-REC.

           CALL 'DBACCSS' USING LS-DB-COMM-AREA.

           EVALUATE TRUE
              WHEN STAT-OK
                 PERFORM G0001-PRINT-CLAIM-REC THRU G0001-EXIT
                 ADD 1 TO WS-RECORDS-PRINTED
              WHEN STAT-NOT-FOUND
                 DISPLAY '  NO RECORD FOUND FOR RECORD ID: '
                         LS-REQ-RECORD-ID
              WHEN OTHER
                 MOVE LS-ERROR-MSG TO WS-ERR-MSG
                 MOVE LS-RETURN-STATUS TO WS-ERR-CDE
                 MOVE 'E0001-CALL' TO WS-ERR-PROC
                 PERFORM Y0001-ERR-HANDLING THRU Y0001-EXIT
           END-EVALUATE.

       E0001-EXIT.
           EXIT.

       F0001-PROC-ALL-RECS.

           MOVE 0 TO WS-REC-COUNT.

           PERFORM UNTIL STAT-EOF
              SET REQ-ALL-RECORDS TO TRUE
              CALL 'DBACCSS' USING LS-DB-COMM-AREA

              EVALUATE TRUE
                 WHEN STAT-OK
                    IF LS-RECORD-ID NOT = 00000000
                       AND WS-REC-COUNT < 300
                       ADD 1 TO WS-REC-COUNT
                       STRING LS-RECORD-ID(5:4)
                             LS-RECORD-ID(1:4)
                          DELIMITED BY SIZE
                          INTO WS-SORT-DATE(WS-REC-COUNT)
                       END-STRING
                       MOVE LS-VSAM-RECORD
                          TO WS-SORT-REC-DATA(WS-REC-COUNT)
                    END-IF
                 WHEN STAT-EOF
                    CONTINUE
                 WHEN OTHER
                    MOVE LS-ERROR-MSG TO WS-ERR-MSG
                    MOVE LS-RETURN-STATUS TO WS-ERR-CDE
                    MOVE 'F0001-LOOP' TO WS-ERR-PROC
                    PERFORM Y0001-ERR-HANDLING THRU Y0001-EXIT
                    SET STAT-EOF TO TRUE
              END-EVALUATE

           END-PERFORM.

           IF WS-REC-COUNT > 0
              SORT WS-SORT-ENTRY
                 ON DESCENDING KEY WS-SORT-DATE
              PERFORM VARYING WS-SORT-IDX FROM 1 BY 1
                          UNTIL WS-SORT-IDX > WS-REC-COUNT
                 IF WS-SORT-DATE(WS-SORT-IDX) > 0
                    MOVE WS-SORT-REC-DATA(WS-SORT-IDX)
                       TO LS-VSAM-RECORD
                    PERFORM G0001-PRINT-CLAIM-REC THRU G0001-EXIT
                    ADD 1 TO WS-RECORDS-PRINTED
                 END-IF
              END-PERFORM

           END-IF.

       F0001-EXIT.
           EXIT.

       G0001-PRINT-CLAIM-REC.

           DISPLAY ' '.
           DISPLAY WS-DIV-LIGHT.
           DISPLAY '  RECORD ID : ' LS-RECORD-ID
                   '   |   CLAIM DATE : ' LS-CLAIM-DATE.
           DISPLAY WS-DIV-LIGHT.

      *    1. BY AGE
           DISPLAY '  [ BY AGE ]'.
           PERFORM VARYING WS-SUB FROM 1 BY 1
                 UNTIL WS-SUB > LS-AGE-COUNT
              MOVE LS-AGE-HDR(WS-SUB) TO WS-DET-HEADER
              MOVE LS-AGE-VAL(WS-SUB) TO WS-DET-VALUE
              DISPLAY WS-DETAIL-LINE
           END-PERFORM.

      *    2. BY ETHNICITY
           DISPLAY '  [ BY ETHNICITY ]'.
           PERFORM VARYING WS-SUB FROM 1 BY 1
                 UNTIL WS-SUB > LS-ETH-COUNT
              MOVE LS-ETH-HDR(WS-SUB) TO WS-DET-HEADER
              MOVE LS-ETH-VAL(WS-SUB) TO WS-DET-VALUE
              DISPLAY WS-DETAIL-LINE
           END-PERFORM.

      *    3. BY INDUSTRY
           DISPLAY '  [ BY INDUSTRY ]'.
           PERFORM VARYING WS-SUB FROM 1 BY 1
                 UNTIL WS-SUB > LS-IND-COUNT
              MOVE LS-IND-HDR(WS-SUB) TO WS-DET-HEADER
              MOVE LS-IND-VAL(WS-SUB) TO WS-DET-VALUE
              DISPLAY WS-DETAIL-LINE
           END-PERFORM.

      *    4. BY RACE
           DISPLAY '  [ BY RACE ]'.
           PERFORM VARYING WS-SUB FROM 1 BY 1
                 UNTIL WS-SUB > LS-RACE-COUNT
              MOVE LS-RACE-HDR(WS-SUB) TO WS-DET-HEADER
              MOVE LS-RACE-VAL(WS-SUB) TO WS-DET-VALUE
              DISPLAY WS-DETAIL-LINE
           END-PERFORM.

      *    5. BY SEX
           DISPLAY '  [ BY SEX ]'.
           PERFORM VARYING WS-SUB FROM 1 BY 1
                 UNTIL WS-SUB > LS-SEX-COUNT
              MOVE LS-SEX-HDR(WS-SUB) TO WS-DET-HEADER
              MOVE LS-SEX-VAL(WS-SUB) TO WS-DET-VALUE
              DISPLAY WS-DETAIL-LINE
           END-PERFORM.

       G0001-EXIT.
           EXIT.

       Y0001-ERR-HANDLING.

           DISPLAY '********************************'.
           DISPLAY '      MOCLRPT ERROR REPORT      '.
           DISPLAY '********************************'.
           DISPLAY '      PROC  : ' WS-ERR-PROC.
           DISPLAY '      STATUS: ' WS-ERR-CDE.
           DISPLAY '      MSG   : ' WS-ERR-MSG.
           DISPLAY '********************************'.

       Y0001-EXIT.
           EXIT.

       Z0001-PRINT-SUMMARY.

           DISPLAY ' '.
           DISPLAY WS-DIV-HEAVY.
           DISPLAY '  END OF REPORT - TOTAL RECORDS PRINTED: '
                   WS-RECORDS-PRINTED.
           DISPLAY WS-DIV-HEAVY.

       Z0001-EXIT.
           EXIT.
