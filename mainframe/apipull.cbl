      *-----------------------
       IDENTIFICATION DIVISION.
      *-----------------------
       PROGRAM-ID.    APIPULL.
       AUTHOR.        Zach Henry.
      *--------------------
       ENVIRONMENT DIVISION.
      *--------------------
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.

           SELECT CSV-FILE-1 ASSIGN TO CSVIN1
              ORGANIZATION IS SEQUENTIAL
              FILE STATUS IS WS-CSV-STAT.

           SELECT CSV-FILE-2 ASSIGN TO CSVIN2
              ORGANIZATION IS SEQUENTIAL
              FILE STATUS IS WS-CSV-STAT.

           SELECT CSV-FILE-3 ASSIGN TO CSVIN3
              ORGANIZATION IS SEQUENTIAL
              FILE STATUS IS WS-CSV-STAT.

           SELECT CSV-FILE-4 ASSIGN TO CSVIN4
              ORGANIZATION IS SEQUENTIAL
              FILE STATUS IS WS-CSV-STAT.

           SELECT CSV-FILE-5 ASSIGN TO CSVIN5
              ORGANIZATION IS SEQUENTIAL
              FILE STATUS IS WS-CSV-STAT.

           SELECT MO-CLAIMS-DB ASSIGN TO MOCLAIMS
              ORGANIZATION IS INDEXED
              ACCESS MODE IS RANDOM
              RECORD KEY IS DB-RECORD-ID
              FILE STATUS IS WS-VSAM-STAT.

      *-------------
       DATA DIVISION.
      *-------------
       FILE SECTION.

       FD  CSV-FILE-1 RECORDING MODE IS V RECORD VARYING 1 TO 1000.
       01  CSV-REC-1               PIC X(1000).

       FD  CSV-FILE-2 RECORDING MODE IS V RECORD VARYING 1 TO 1000.
       01  CSV-REC-2               PIC X(1000).

       FD  CSV-FILE-3 RECORDING MODE IS V RECORD VARYING 1 TO 1000.
       01  CSV-REC-3               PIC X(1000).

       FD  CSV-FILE-4 RECORDING MODE IS V RECORD VARYING 1 TO 1000.
       01  CSV-REC-4               PIC X(1000).

       FD  CSV-FILE-5 RECORDING MODE IS V RECORD VARYING 1 TO 1000.
       01  CSV-REC-5               PIC X(1000).

       FD  MO-CLAIMS-DB.
       01  VSAM-RECORD.
           05 DB-RECORD-ID         PIC 9(8).
           05 DB-CLAIM-DATE        PIC X(10).
           05 DB-CLAIM-DATA.
              10 DB-AGE-GROUP.
                 15 DB-AGE-COUNT   PIC 9(2).
                 15 DB-AGE-ITEM OCCURS 9 TIMES INDEXED BY AGE-IDX.
                    20 DB-AGE-HDR  PIC X(10).
                    20 DB-AGE-VAL  PIC X(10).
              10 DB-ETH-GROUP.
                 15 DB-ETH-COUNT   PIC 9(2).
                 15 DB-ETH-ITEM OCCURS 3 TIMES INDEXED BY ETH-IDX.
                    20 DB-ETH-HDR  PIC X(30).
                    20 DB-ETH-VAL  PIC X(10).
              10 DB-IND-GROUP.
                 15 DB-IND-COUNT   PIC 9(2).
                 15 DB-IND-ITEM OCCURS 21 TIMES INDEXED BY IND-IDX.
                    20 DB-IND-HDR  PIC X(50).
                    20 DB-IND-VAL  PIC X(10).
              10 DB-RACE-GROUP.
                 15 DB-RACE-COUNT  PIC 9(2).
                 15 DB-RACE-ITEM OCCURS 6 TIMES INDEXED BY RACE-IDX.
                    20 DB-RACE-HDR PIC X(50).
                    20 DB-RACE-VAL PIC X(10).
              10 DB-SEX-GROUP.
                 15 DB-SEX-COUNT   PIC 9(2).
                 15 DB-SEX-ITEM OCCURS 3 TIMES INDEXED BY SEX-IDX.
                    20 DB-SEX-HDR  PIC X(10).
                    20 DB-SEX-VAL  PIC X(10).

       WORKING-STORAGE SECTION.

       01  WS-FILE-FLAGS.
           05 WS-CSV-STAT          PIC X(2) VALUE SPACES.
           05 WS-VSAM-STAT         PIC X(2) VALUE SPACES.
           05 WS-API-IDX           PIC 9(1) VALUE 0.
           05 WS-RECS-PROCESSED    PIC 9(5) VALUE 0.
           05 WS-FATAL-ERR-FLAG    PIC X(1) VALUE 'N'.
              88 WS-FATAL-ERROR             VALUE 'Y'.
              88 WS-NO-FATAL-ERROR          VALUE 'N'.
           05 WS-EOF-CSV-FLAG      PIC X(1) VALUE 'N'.
              88 EOF-CSV                    VALUE 'Y'.
              88 NOT-EOF-CSV                VALUE 'N'.

       01  WS-CSV-WORK.
           05 WS-LINE-BUFFER       PIC X(1000) VALUE SPACES.
           05 WS-LINE-LEN          PIC 9(4) VALUE 0.
           05 WS-LINE-NUM          PIC 9(5) VALUE 0.

       01  WS-PARSED-COLUMNS.
           05 WS-COL-COUNT         PIC 9(2) VALUE 0.
           05 WS-COL-IDX           PIC 9(2) VALUE 0.
           05 WS-SCAN-POS          PIC 9(4) VALUE 1.
           05 WS-HDR-COLS.
              10 WS-HDR-VAL OCCURS 25 TIMES PIC X(50).
           05 WS-ROW-COLS.
              10 WS-ROW-VAL OCCURS 25 TIMES PIC X(50).

       01  WS-PARSED-RECORD.
           05 PAR-REC-ID           PIC X(8) VALUE SPACES.
           05 PAR-CLAIM-DATE       PIC X(10) VALUE SPACES.
           05 PAR-CAT-COUNT        PIC 9(2) VALUE 0.
           05 PAR-CAT-ITEMS OCCURS 21 TIMES.
              10 PAR-ITEM-HDR      PIC X(50) VALUE SPACES.
              10 PAR-ITEM-VAL      PIC X(10) VALUE SPACES.

       01  WS-ERROR-HANDLING.
           05 WS-ERR-MSG           PIC X(50) VALUE SPACES.
           05 WS-ERR-CDE           PIC X(2) VALUE SPACES.
           05 WS-ERR-PROC          PIC X(15) VALUE SPACES.

      *------------------
       PROCEDURE DIVISION.
      *------------------
       A0001-MAIN.

           PERFORM B0001-INIT-PROGRAM THRU B0001-EXIT.

           IF WS-NO-FATAL-ERROR
              PERFORM VARYING WS-API-IDX FROM 1 BY 1
                    UNTIL WS-API-IDX > 5 OR WS-FATAL-ERROR
                 PERFORM C0001-PROCESS-CSV-FILE THRU C0001-EXIT
              END-PERFORM
           END-IF.

           PERFORM Z0001-CLEANUP-EXIT THRU Z0001-EXIT.

       A0001-MAIN-EXIT.
           STOP RUN.

       B0001-INIT-PROGRAM.

           OPEN I-O MO-CLAIMS-DB.

           IF WS-VSAM-STAT NOT = '00'
              SET WS-FATAL-ERROR TO TRUE
              MOVE 'OPEN I-O MOCLAIMS FAILED' TO WS-ERR-MSG
              MOVE WS-VSAM-STAT TO WS-ERR-CDE
              MOVE 'B0001-OPEN' TO WS-ERR-PROC
              PERFORM Y0001-ERR-HANDLING THRU Y0001-EXIT
           END-IF.

       B0001-EXIT.
           EXIT.

       C0001-PROCESS-CSV-FILE.

           SET NOT-EOF-CSV TO TRUE.
           MOVE 0 TO WS-LINE-NUM.
           INITIALIZE WS-HDR-COLS.

           PERFORM D0001-OPEN-CSV THRU D0001-EXIT.

           IF WS-CSV-STAT NOT = '00'
              MOVE 'OPEN INPUT CSV FAILED' TO WS-ERR-MSG
              MOVE WS-CSV-STAT TO WS-ERR-CDE
              MOVE 'C0001-OPENCSV' TO WS-ERR-PROC
              PERFORM Y0001-ERR-HANDLING THRU Y0001-EXIT
           ELSE
              PERFORM UNTIL EOF-CSV
                 PERFORM E0001-READ-CSV-LINE THRU E0001-EXIT

                 IF NOT-EOF-CSV AND WS-LINE-LEN > 0
                    ADD 1 TO WS-LINE-NUM
                    IF WS-LINE-NUM = 1
                       PERFORM G0001-SPLIT-CSV-LINE THRU G0001-EXIT
                       MOVE WS-ROW-COLS TO WS-HDR-COLS
                    ELSE
                       PERFORM G0001-SPLIT-CSV-LINE THRU G0001-EXIT
                       PERFORM H0001-BUILD-RECORD THRU H0001-EXIT
                       IF PAR-REC-ID IS NUMERIC
                          PERFORM I0001-UPSERT-VSAM THRU I0001-EXIT
                       END-IF
                    END-IF
                 END-IF
              END-PERFORM

              PERFORM F0001-CLOSE-CSV THRU F0001-EXIT

           END-IF.

       C0001-EXIT.
           EXIT.

       D0001-OPEN-CSV.

           EVALUATE WS-API-IDX
              WHEN 1 OPEN INPUT CSV-FILE-1
              WHEN 2 OPEN INPUT CSV-FILE-2
              WHEN 3 OPEN INPUT CSV-FILE-3
              WHEN 4 OPEN INPUT CSV-FILE-4
              WHEN 5 OPEN INPUT CSV-FILE-5
           END-EVALUATE.

       D0001-EXIT.
           EXIT.

       E0001-READ-CSV-LINE.

           MOVE SPACES TO WS-LINE-BUFFER.
           MOVE 0 TO WS-LINE-LEN

           EVALUATE WS-API-IDX
              WHEN 1
                 READ CSV-FILE-1 INTO WS-LINE-BUFFER
                    AT END SET EOF-CSV TO TRUE
                 END-READ
              WHEN 2
                 READ CSV-FILE-2 INTO WS-LINE-BUFFER
                    AT END SET EOF-CSV TO TRUE
                 END-READ
              WHEN 3
                 READ CSV-FILE-3 INTO WS-LINE-BUFFER
                    AT END SET EOF-CSV TO TRUE
                 END-READ
              WHEN 4
                 READ CSV-FILE-4 INTO WS-LINE-BUFFER
                    AT END SET EOF-CSV TO TRUE
                 END-READ
              WHEN 5
                 READ CSV-FILE-5 INTO WS-LINE-BUFFER
                    AT END SET EOF-CSV TO TRUE
                 END-READ
           END-EVALUATE.

           IF NOT-EOF-CSV
              INSPECT FUNCTION REVERSE(WS-LINE-BUFFER)
                 TALLYING WS-LINE-LEN FOR LEADING SPACES
              COMPUTE WS-LINE-LEN =
                 LENGTH OF WS-LINE-BUFFER - WS-LINE-LEN
           END-IF.

       E0001-EXIT.
           EXIT.

       F0001-CLOSE-CSV.

           EVALUATE WS-API-IDX
              WHEN 1 CLOSE CSV-FILE-1
              WHEN 2 CLOSE CSV-FILE-2
              WHEN 3 CLOSE CSV-FILE-3
              WHEN 4 CLOSE CSV-FILE-4
              WHEN 5 CLOSE CSV-FILE-5
           END-EVALUATE.

       F0001-EXIT.
           EXIT.

       G0001-SPLIT-CSV-LINE.

           INITIALIZE WS-ROW-COLS.
           MOVE 2 TO WS-SCAN-POS.
           MOVE 0 TO WS-COL-COUNT.

           PERFORM VARYING WS-COL-IDX FROM 1 BY 1 UNTIL WS-COL-IDX > 25
                       OR WS-SCAN-POS > WS-LINE-LEN
              UNSTRING WS-LINE-BUFFER
                 DELIMITED BY '","' OR '"'
                 INTO WS-ROW-VAL(WS-COL-IDX)
                 WITH POINTER WS-SCAN-POS
              END-UNSTRING
              ADD 1 TO WS-COL-COUNT
           END-PERFORM.

       G0001-EXIT.
           EXIT.

       H0001-BUILD-RECORD.

           INITIALIZE WS-PARSED-RECORD.
           IF WS-ROW-VAL(1)(1:1) = '"'
              MOVE WS-ROW-VAL(1)(2:8) TO PAR-REC-ID
              MOVE WS-ROW-VAL(2)(2:10) TO PAR-CLAIM-DATE
           ELSE
              MOVE WS-ROW-VAL(1)(1:8) TO PAR-REC-ID
              MOVE WS-ROW-VAL(2)(1:10) TO PAR-CLAIM-DATE
           END-IF.
           MOVE 0 TO PAR-CAT-COUNT.

           PERFORM VARYING WS-COL-IDX FROM 3 BY 1
                    UNTIL WS-COL-IDX > WS-COL-COUNT
                       OR PAR-CAT-COUNT >= 21
              ADD 1 TO PAR-CAT-COUNT
              MOVE WS-HDR-VAL(WS-COL-IDX)
                 TO PAR-ITEM-HDR(PAR-CAT-COUNT)
              MOVE WS-ROW-VAL(WS-COL-IDX)
                 TO PAR-ITEM-VAL(PAR-CAT-COUNT)
           END-PERFORM.

       H0001-EXIT.
           EXIT.

       I0001-UPSERT-VSAM.

           INITIALIZE VSAM-RECORD.
           COMPUTE DB-RECORD-ID = FUNCTION NUMVAL(PAR-REC-ID).

           READ MO-CLAIMS-DB
              INVALID KEY
                 INITIALIZE VSAM-RECORD
                 COMPUTE DB-RECORD-ID = FUNCTION NUMVAL(PAR-REC-ID)
                 MOVE PAR-CLAIM-DATE TO DB-CLAIM-DATE
                 PERFORM J0001-POPULATE-CATEGORY THRU J0001-EXIT
                 WRITE VSAM-RECORD
                 IF WS-VSAM-STAT = '00'
                    ADD 1 TO WS-RECS-PROCESSED
                 ELSE
                    MOVE 'VSAM WRITE FAILED' TO WS-ERR-MSG
                    MOVE WS-VSAM-STAT TO WS-ERR-CDE
                    MOVE 'I0001-WRITE' TO WS-ERR-PROC
                    PERFORM Y0001-ERR-HANDLING THRU Y0001-EXIT
                 END-IF
              NOT INVALID KEY
                 PERFORM J0001-POPULATE-CATEGORY THRU J0001-EXIT
                 REWRITE VSAM-RECORD
                 IF WS-VSAM-STAT = '00'
                    ADD 1 TO WS-RECS-PROCESSED
                 ELSE
                    MOVE 'VSAM REWRITE FAILED' TO WS-ERR-MSG
                    MOVE WS-VSAM-STAT TO WS-ERR-CDE
                    MOVE 'I0001-REWRITE' TO WS-ERR-PROC
                    PERFORM Y0001-ERR-HANDLING THRU Y0001-EXIT
                 END-IF

           END-READ.

       I0001-EXIT.
           EXIT.

       J0001-POPULATE-CATEGORY.

           EVALUATE WS-API-IDX
              WHEN 1
                 MOVE PAR-CAT-COUNT TO DB-AGE-COUNT
                 PERFORM VARYING WS-COL-IDX FROM 1 BY 1
                          UNTIL WS-COL-IDX > PAR-CAT-COUNT
                             OR WS-COL-IDX > 9
                    MOVE PAR-ITEM-HDR(WS-COL-IDX)
                       TO DB-AGE-HDR(WS-COL-IDX)
                    MOVE PAR-ITEM-VAL(WS-COL-IDX)
                       TO DB-AGE-VAL(WS-COL-IDX)
                 END-PERFORM
              WHEN 2
                 MOVE PAR-CAT-COUNT TO DB-ETH-COUNT
                 PERFORM VARYING WS-COL-IDX FROM 1 BY 1
                          UNTIL WS-COL-IDX > PAR-CAT-COUNT
                             OR WS-COL-IDX > 3
                    MOVE PAR-ITEM-HDR(WS-COL-IDX)
                       TO DB-ETH-HDR(WS-COL-IDX)
                    MOVE PAR-ITEM-VAL(WS-COL-IDX)
                       TO DB-ETH-VAL(WS-COL-IDX)
                 END-PERFORM
              WHEN 3
                 MOVE PAR-CAT-COUNT TO DB-IND-COUNT
                 PERFORM VARYING WS-COL-IDX FROM 1 BY 1
                          UNTIL WS-COL-IDX > PAR-CAT-COUNT
                             OR WS-COL-IDX > 21
                    MOVE PAR-ITEM-HDR(WS-COL-IDX)
                       TO DB-IND-HDR(WS-COL-IDX)
                    MOVE PAR-ITEM-VAL(WS-COL-IDX)
                       TO DB-IND-VAL(WS-COL-IDX)
                 END-PERFORM
              WHEN 4
                 MOVE PAR-CAT-COUNT TO DB-RACE-COUNT
                 PERFORM VARYING WS-COL-IDX FROM 1 BY 1
                          UNTIL WS-COL-IDX > PAR-CAT-COUNT
                             OR WS-COL-IDX > 6
                    MOVE PAR-ITEM-HDR(WS-COL-IDX)
                       TO DB-RACE-HDR(WS-COL-IDX)
                    MOVE PAR-ITEM-VAL(WS-COL-IDX)
                       TO DB-RACE-VAL(WS-COL-IDX)
                 END-PERFORM
              WHEN 5
                 MOVE PAR-CAT-COUNT TO DB-SEX-COUNT
                 PERFORM VARYING WS-COL-IDX FROM 1 BY 1
                          UNTIL WS-COL-IDX > PAR-CAT-COUNT
                             OR WS-COL-IDX > 3
                    MOVE PAR-ITEM-HDR(WS-COL-IDX)
                       TO DB-SEX-HDR(WS-COL-IDX)
                    MOVE PAR-ITEM-VAL(WS-COL-IDX)
                       TO DB-SEX-VAL(WS-COL-IDX)
                 END-PERFORM

           END-EVALUATE.

       J0001-EXIT.
           EXIT.

       Y0001-ERR-HANDLING.

           DISPLAY '********************************'.
           DISPLAY '    CICS / VSAM ERROR REPORT    '.
           DISPLAY '********************************'.
           DISPLAY '    API # : ' WS-API-IDX.
           DISPLAY '    PROC  : ' WS-ERR-PROC.
           DISPLAY '    CODE  : ' WS-ERR-CDE.
           DISPLAY '    MSG   : ' WS-ERR-MSG.
           DISPLAY '********************************'.

       Y0001-EXIT.
           EXIT.

       Z0001-CLEANUP-EXIT.

           CLOSE MO-CLAIMS-DB.
           DISPLAY '=================================================='.
           DISPLAY '  APIPULL COMPLETE - UPSERTS: ' WS-RECS-PROCESSED.
           DISPLAY '=================================================='.

       Z0001-EXIT.
           EXIT.
