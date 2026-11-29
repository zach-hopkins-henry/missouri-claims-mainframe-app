       01  LS-DB-COMM-Area.
           05 LS-REQ-CONTROL.
              10 LS-REQ-TYPE             PIC X(3).
                 88 REQ-SINGLE-ID        VALUE 'ONE'.
                 88 REQ-ALL-RECORDS      VALUE 'ALL'.
                 88 REQ-CLOSE-FILE       VALUE 'CLS'.
              10 LS-REQ-RECORD-ID        PIC 9(8).
              10 LS-RETURN-STATUS        PIC X(2).
                 88 STAT-OK              VALUE '00'.
                 88 STAT-EOF             VALUE '10'.
                 88 STAT-NOT-FOUND       VALUE '23'.
                 88 STAT-INVALID-REQ     VALUE '99'.
              10 LS-ERROR-MSG            PIC X(50).

           05 LS-VSAM-RECORD.
              10 LS-RECORD-ID            PIC 9(8).
              10 LS-CLAIM-DATE           PIC X(10).
              10 LS-CLAIM-DATA.
                 15 LS-AGE-GROUP.
                   20 LS-AGE-COUNT       PIC 9(2).
                   20 LS-AGE-ITEM OCCURS 9 TIMES INDEXED BY L-AGE-IDX.
                      25 LS-AGE-HDR      PIC X(10).
                      25 LS-AGE-VAL      PIC X(10).
                 15 LS-ETH-GROUP.
                   20 LS-ETH-COUNT       PIC 9(2).
                   20 LS-ETH-ITEM OCCURS 3 TIMES INDEXED BY L-ETH-IDX.
                      25 LS-ETH-HDR      PIC X(30).
                      25 LS-ETH-VAL      PIC X(10).
                 15 LS-IND-GROUP.
                   20 LS-IND-COUNT       PIC 9(2).
                   20 LS-IND-ITEM OCCURS 21 TIMES INDEXED BY L-IND-IDX.
                      25 LS-IND-HDR      PIC X(50).
                      25 LS-IND-VAL      PIC X(10).
                 15 LS-RACE-GROUP.
                   20 LS-RACE-COUNT       PIC 9(2).
                   20 LS-RACE-ITEM OCCURS 6 TIMES INDEXED BY L-RACE-IDX.
                      25 LS-RACE-HDR      PIC X(50).
                      25 LS-RACE-VAL      PIC X(10).
                 15 LS-SEX-GROUP.
                   20 LS-SEX-COUNT       PIC 9(2).
                   20 LS-SEX-ITEM OCCURS 3 TIMES INDEXED BY L-SEX-IDX.
                      25 LS-SEX-HDR      PIC X(10).
                      25 LS-SEX-VAL      PIC X(10).

