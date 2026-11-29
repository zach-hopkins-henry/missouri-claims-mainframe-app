      *-----------------------
       IDENTIFICATION DIVISION.
      *-----------------------
       PROGRAM-ID.    DBACCSS.
       AUTHOR.        Zach Henry.
      *--------------------
       ENVIRONMENT DIVISION.
      *--------------------
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.

           SELECT MO-CLAIMS-DB ASSIGN TO MOCLAIMS
              ORGANIZATION IS INDEXED
              ACCESS MODE IS DYNAMIC
              RECORD KEY IS DB-RECORD-ID
              FILE STATUS IS WS-VSAM-STAT.

      *-------------
       DATA DIVISION.
      *-------------
       FILE SECTION.

       FD  MO-CLAIMS-DB.
       01  FD-VSAM-RECORD.
           05 DB-RECORD-ID         PIC 9(8).
           05 DB-CLAIM-DATE        PIC X(10).
           05 DB-CLAIM-DATA        PIC X(1990).

       WORKING-STORAGE SECTION.

       01  WS-FILE-FLAGS.
           05 WS-VSAM-STAT         PIC X(2) VALUE ZEROES.
           05 WS-FILE-OPEN-FLAG    PIC X(1) VALUE 'N'.
              88 WS-FILE-IS-OPEN   VALUE 'Y'.
              88 WS-FILE-IS-CLOSED VALUE 'N'.

       01  WS-ERROR-HANDLING.
           05 WS-ERR-MSG           PIC X(50) VALUE SPACES.
           05 WS-ERR-CDE           PIC X(2) VALUE SPACES.
           05 WS-ERR-PROC          PIC X(15) VALUE SPACES.

       LINKAGE SECTION.

       COPY MOCLAIMS.

      *------------------
       PROCEDURE DIVISION USING LS-DB-COMM-AREA.
      *------------------
       A0001-MAIN.

           PERFORM B0001-INIT-REQUEST THRU B0001-EXIT.

           EVALUATE TRUE
              WHEN REQ-SINGLE-ID
                 PERFORM C0001-GET-SINGLE-REC THRU C0001-EXIT
              WHEN REQ-ALL-RECORDS
                 PERFORM D0001-GET-NEXT-REC THRU D0001-EXIT
              WHEN REQ-CLOSE-FILE
                 PERFORM Z0001-CLOSE-FILE THRU Z0001-EXIT
              WHEN OTHER
                 SET STAT-INVALID-REQ TO TRUE
                 MOVE 'INVALID REQUEST TYPE (USE ONE, ALL, CLS)'
                    TO LS-ERROR-MSG

           END-EVALUATE.

       A0001-MAIN-EXIT.
           GOBACK.

       B0001-INIT-REQUEST.

           INITIALIZE LS-VSAM-RECORD.
           MOVE SPACES TO LS-RETURN-STATUS.
           MOVE SPACES TO LS-ERROR-MSG.
           INITIALIZE WS-ERROR-HANDLING.

       B0001-EXIT.
           EXIT.

       C0001-GET-SINGLE-REC.

           IF WS-FILE-IS-CLOSED
              PERFORM E0001-OPEN-FILE THRU E0001-EXIT
           END-IF.

           IF WS-VSAM-STAT = '00'
             AND WS-VSAM-STAT NOT = '04'
             AND WS-VSAM-STAT NOT = '23'
              MOVE LS-REQ-RECORD-ID TO DB-RECORD-ID
              READ MO-CLAIMS-DB
                 INVALID KEY
                    SET STAT-NOT-FOUND TO TRUE
                    MOVE 'RECORD ID NOT FOUND IN DATABASE'
                       TO LS-ERROR-MSG
                 NOT INVALID KEY
                    SET STAT-OK TO TRUE
                    MOVE FD-VSAM-RECORD TO LS-VSAM-RECORD
              END-READ

              IF WS-VSAM-STAT NOT = '00' AND WS-VSAM-STAT NOT = '23'
                 MOVE 'RANDOM READ ERROR' TO WS-ERR-MSG
                 MOVE WS-VSAM-STAT TO WS-ERR-CDE
                 MOVE 'C0001-READ' TO WS-ERR-PROC
                 PERFORM Y0001-ERR-HANDLING THRU Y0001-EXIT
              END-IF

              PERFORM Z0001-CLOSE-FILE THRU Z0001-EXIT

           END-IF.

       C0001-EXIT.
           EXIT.

       D0001-GET-NEXT-REC.

           IF WS-FILE-IS-CLOSED
              PERFORM E0001-OPEN-FILE THRU E0001-EXIT
           END-IF.

           IF WS-VSAM-STAT = '00' OR WS-VSAM-STAT = '04'
              READ MO-CLAIMS-DB NEXT RECORD
                 AT END
                    PERFORM Z0001-CLOSE-FILE THRU Z0001-EXIT
                    SET STAT-EOF TO TRUE
                    MOVE 'END OF VSAM DATABASE REACHED'
                       TO LS-ERROR-MSG
                 NOT AT END
                    IF WS-VSAM-STAT = '00' OR WS-VSAM-STAT = '04'
                       SET STAT-OK TO TRUE
                       MOVE FD-VSAM-RECORD TO LS-VSAM-RECORD
                    ELSE
                       MOVE 'SEQUENTIAL READ ERROR' TO WS-ERR-MSG
                       MOVE WS-VSAM-STAT TO WS-ERR-CDE
                       MOVE 'D0001-READNEXT' TO WS-ERR-PROC
                       PERFORM Y0001-ERR-HANDLING THRU Y0001-EXIT
                       PERFORM Z0001-CLOSE-FILE THRU Z0001-EXIT
                    END-IF
              END-READ

           END-IF.

       D0001-EXIT.
           EXIT.

       E0001-OPEN-FILE.

           OPEN INPUT MO-CLAIMS-DB.

           IF WS-VSAM-STAT = '00'
              SET WS-FILE-IS-OPEN TO TRUE
           ELSE
              MOVE 'OPEN VSAM FILE FAILED' TO WS-ERR-MSG
              MOVE WS-VSAM-STAT TO WS-ERR-CDE
              MOVE 'E0001-OPEN' TO WS-ERR-PROC
              PERFORM Y0001-ERR-HANDLING THRU Y0001-EXIT

           END-IF.

       E0001-EXIT.
           EXIT.

       Y0001-ERR-HANDLING.

           MOVE WS-ERR-CDE TO LS-RETURN-STATUS.
           MOVE WS-ERR-MSG TO LS-ERROR-MSG.

           DISPLAY '********************************'.
           DISPLAY '      DBACCSS ERROR REPORT      '.
           DISPLAY '********************************'.
           DISPLAY '       PROC  : ' WS-ERR-PROC.
           DISPLAY '       STATUS: ' WS-ERR-CDE.
           DISPLAY '       MSG   : ' WS-ERR-MSG.
           DISPLAY '********************************'.

       Y0001-EXIT.
           EXIT.

       Z0001-CLOSE-FILE.

           IF WS-FILE-IS-OPEN
              CLOSE MO-CLAIMS-DB
              SET WS-FILE-IS-CLOSED TO TRUE
              IF WS-VSAM-STAT NOT = '00'
                 MOVE 'CLOSE VSAM FILE FAILED' TO WS-ERR-MSG
                 MOVE WS-VSAM-STAT TO WS-ERR-CDE
                 MOVE 'Z0001-CLOSE' TO WS-ERR-PROC
                 PERFORM Y0001-ERR-HANDLING THRU Y0001-EXIT
              END-IF

           END-IF.

       Z0001-EXIT.
           EXIT.
